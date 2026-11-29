/// Màn chỉnh ảnh chính: ảnh xem trước ở trên, bảng công cụ và thanh chế độ ở dưới.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/overlays.dart';
import '../ml/generative_service.dart';
import '../ml/image_io.dart';
import 'background_screen.dart';
import 'crop_screen.dart';
import 'editor_controller.dart';
import 'mask_screen.dart';
import 'panels/adjust_panel.dart';
import 'panels/beauty_panel.dart';
import 'panels/filter_panel.dart';
import 'panels/makeup_panel.dart';
import 'panels/overlay_panel.dart';
import 'panels/quick_panel.dart';
import 'tokens.dart';
import 'widgets/common.dart';
import 'widgets/preview_canvas.dart';

enum EditorTab { quick, filter, adjust, beauty, reshape, makeup, text, sticker, frame, crop, background, eraser, ai }

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, required this.controller, this.generative, this.initialTab = EditorTab.quick});
  final EditorController controller;
  final GenerativeService? generative;

  /// Tab mở đầu (dùng cho ảnh chụp giao diện trong test).
  final EditorTab initialTab;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late EditorTab _tab = widget.initialTab;
  bool _blemishMode = false;
  bool _showFaces = false;

  EditorController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onChange);
  }

  @override
  void dispose() {
    _c.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    if (!mounted) return;
    final sel = _c.selectedOverlay;
    if (sel is TextOverlay && _tab != EditorTab.text) _tab = EditorTab.text;
    if ((sel is StickerOverlay || sel is ImageOverlay) && _tab != EditorTab.sticker) _tab = EditorTab.sticker;
    setState(() {});
  }

  CanvasMode get _canvasMode {
    if (_tab == EditorTab.text || _tab == EditorTab.sticker) return CanvasMode.overlay;
    if (_tab == EditorTab.beauty && _blemishMode) return CanvasMode.tap;
    return CanvasMode.view;
  }

  void _selectTab(EditorTab t) {
    if (t == EditorTab.crop) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => CropScreen(controller: _c)));
      return;
    }
    if (t == EditorTab.background) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => BackgroundScreen(controller: _c)));
      return;
    }
    if (t == EditorTab.eraser) {
      _openEraser();
      return;
    }
    setState(() {
      _tab = t;
      if (t != EditorTab.beauty) _blemishMode = false;
      if (t != EditorTab.text && t != EditorTab.sticker) _c.selectOverlay(null);
    });
  }

  Future<void> _openEraser() async {
    final mask = await Navigator.of(context).push<Uint8List>(
      MaterialPageRoute(
        builder: (_) => MaskScreen(
          image: _c.base!.preview,
          title: 'Xoá vật thể',
          hint: 'Tô lên vật thể, chữ, dây điện hoặc người lạ cần xoá. Vùng nhỏ cho kết quả tốt nhất.',
        ),
      ),
    );
    if (mask == null || !mounted) return;
    await _c.applyInpaint(mask);
  }

  Future<void> _editText(TextOverlay t) async {
    _c.selectOverlay(t.id);
    final ctrl = TextEditingController(text: t.text == 'Nhập chữ' ? '' : t.text);
    final result = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Ui.panel,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: ctrl,
                autofocus: true,
                minLines: 1,
                maxLines: 4,
                style: Ui.body.copyWith(fontSize: 15),
                textInputAction: TextInputAction.newline,
                decoration: const InputDecoration(hintText: 'Nhập chữ hiển thị trên ảnh'),
              ),
            ),
            const SizedBox(width: 8),
            PrimaryButton(label: 'Xong', onTap: () => Navigator.of(ctx).pop(ctrl.text)),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (result == null) return;
    if (result.trim().isEmpty) {
      _c.removeOverlay(t.id);
    } else {
      _c.edit(() => t.text = result);
    }
  }

  Future<void> _pickImageOverlay() async {
    final p = await ImageIO.pick();
    if (p == null) return;
    await _c.addImageOverlay(p.path, p.bytes);
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator(color: Ui.accent)),
    );
    try {
      final img = await _c.renderFinal();
      final bytes = await ImageIO.encode(img, quality: 95);
      img.dispose();
      await ImageIO.saveToGallery(bytes);
      messenger.showSnackBar(const SnackBar(content: Text('Đã lưu vào thư viện ảnh (album XiTu).')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Không lưu được: $e')));
    } finally {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
    }
  }

  Future<void> _runAi(GenerativeCapability cap) async {
    final g = widget.generative;
    if (g == null) return;
    final messenger = ScaffoldMessenger.of(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator(color: Ui.accent)),
    );
    try {
      final img = await _c.renderFinal();
      final bytes = await ImageIO.encode(img, quality: 92);
      img.dispose();
      final out = await g.run(cap.id, bytes);
      await _c.loadBytes(out);
      messenger.showSnackBar(SnackBar(content: Text('Đã áp ${cap.label}.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Không chạy được: $e')));
    } finally {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
    }
  }

  Future<bool> _confirmLeave() async {
    if (!_c.canUndo) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Ui.panel,
        title: const Text('Bỏ các chỉnh sửa?', style: Ui.title),
        content: const Text('Ảnh chưa được lưu. Thoát sẽ mất các thay đổi.', style: Ui.small),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Ở lại', style: TextStyle(color: Ui.textMid)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Thoát',
              style: TextStyle(color: Ui.danger, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final caps = widget.generative?.capabilities ?? const [];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmLeave()) navigator.pop();
      },
      child: Scaffold(
        backgroundColor: Ui.bg,
        body: SafeArea(
          child: Column(
            children: [
              _topBar(),
              Expanded(
                child: Stack(
                  children: [
                    PreviewCanvas(
                      controller: _c,
                      mode: _canvasMode,
                      showFaceBoxes: _showFaces,
                      onEditText: _editText,
                      onTapImage: (p) => _c.healSpot(p),
                    ),
                    Positioned(
                      top: 12,
                      left: 0,
                      right: 0,
                      child: IgnorePointer(
                        child: AnimatedOpacity(
                          duration: Ui.fast,
                          opacity: (_c.loading || _c.renderer.busy) ? 1 : 0,
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                              decoration: BoxDecoration(
                                color: const Color(0xCC121110),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: Ui.line),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const SizedBox(width: 11, height: 11, child: CircularProgressIndicator(strokeWidth: 1.5)),
                                  const SizedBox(width: 9),
                                  Text(_c.status ?? 'Đang xử lý…', style: Ui.tiny.copyWith(color: Ui.textHi, letterSpacing: 0.3)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IgnorePointer(
                ignoring: !_c.hasImage,
                child: Opacity(
                  opacity: _c.hasImage ? 1 : 0.4,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(color: Ui.panel, border: Border(top: BorderSide(color: Ui.line))),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 6),
                        AnimatedSize(duration: const Duration(milliseconds: 180), curve: Ui.ease, alignment: Alignment.bottomCenter, child: _panel(caps)),
                        Container(height: 1, color: Ui.lineSoft),
                        _tabBar(caps),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return SizedBox(
      height: 52,
      child: Row(
        children: [
          const SizedBox(width: 4),
          _IconAction(
            tooltip: 'Đóng',
            icon: Icons.close_rounded,
            onTap: () async {
              final navigator = Navigator.of(context);
              if (await _confirmLeave()) navigator.pop();
            },
          ),
          const Spacer(),
          _IconAction(tooltip: 'Hoàn tác', icon: Icons.undo_rounded, onTap: _c.canUndo ? _c.undo : null),
          _IconAction(tooltip: 'Làm lại', icon: Icons.redo_rounded, onTap: _c.canRedo ? _c.redo : null),
          _IconAction(
            tooltip: 'Hiện viền mặt đã nhận diện',
            icon: Icons.face_retouching_natural_outlined,
            color: _showFaces ? Ui.accent : null,
            onTap: () => setState(() => _showFaces = !_showFaces),
          ),
          GestureDetector(
            onTapDown: (_) => _c.setShowOriginal(true),
            onTapUp: (_) => _c.setShowOriginal(false),
            onTapCancel: () => _c.setShowOriginal(false),
            child: Tooltip(
              message: 'Giữ để xem ảnh gốc',
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Icon(Icons.compare_rounded, size: 22, color: _c.showOriginal ? Ui.accent : Ui.textHi),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: PrimaryButton(label: 'Lưu', onTap: _c.hasImage ? _save : null),
          ),
        ],
      ),
    );
  }

  Widget _panel(List<GenerativeCapability> caps) {
    return switch (_tab) {
      EditorTab.quick => QuickPanel(controller: _c),
      EditorTab.filter => FilterPanel(controller: _c),
      EditorTab.adjust => AdjustPanel(controller: _c),
      EditorTab.beauty => BeautyPanel(controller: _c, reshape: false, onBlemishMode: (v) => setState(() => _blemishMode = v)),
      EditorTab.reshape => BeautyPanel(controller: _c, reshape: true, onBlemishMode: (_) {}),
      EditorTab.makeup => MakeupPanel(controller: _c),
      EditorTab.text => TextPanel(controller: _c, onEditText: _editText),
      EditorTab.sticker => StickerPanel(controller: _c, onPickImage: _pickImageOverlay),
      EditorTab.frame => FramePanel(controller: _c),
      EditorTab.ai => SizedBox(
        height: 110,
        child: ToolRow(
          children: [for (final cap in caps) ToolButton(icon: Icons.auto_fix_high_rounded, label: cap.label, onTap: () => _runAi(cap))],
        ),
      ),
      _ => const SizedBox(height: 100),
    };
  }

  Widget _tabBar(List<GenerativeCapability> caps) {
    final tabs = <(EditorTab, String, IconData)>[
      (EditorTab.quick, 'Một chạm', Icons.auto_awesome_rounded),
      (EditorTab.filter, 'Filter', Icons.filter_vintage_rounded),
      (EditorTab.adjust, 'Chỉnh', Icons.tune_rounded),
      (EditorTab.beauty, 'Làm đẹp', Icons.face_retouching_natural_rounded),
      (EditorTab.reshape, 'Tạo hình', Icons.face_rounded),
      (EditorTab.makeup, 'Trang điểm', Icons.brush_rounded),
      (EditorTab.crop, 'Cắt', Icons.crop_rotate_rounded),
      (EditorTab.background, 'Nền', Icons.wallpaper_rounded),
      (EditorTab.eraser, 'Xoá vật', Icons.auto_fix_normal_rounded),
      (EditorTab.text, 'Chữ', Icons.title_rounded),
      (EditorTab.sticker, 'Sticker', Icons.emoji_emotions_rounded),
      (EditorTab.frame, 'Khung', Icons.crop_square_rounded),
      if (caps.isNotEmpty) (EditorTab.ai, 'AI', Icons.smart_toy_rounded),
    ];
    return SizedBox(
      height: 72,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        children: [
          for (final t in tabs)
            GestureDetector(
              onTap: () => _selectTab(t.$1),
              behavior: HitTestBehavior.opaque,
              child: SizedBox(
                width: 72,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(t.$3, size: 22, color: _tab == t.$1 ? Ui.accent : Ui.textMid),
                    const SizedBox(height: 6),
                    Text(
                      t.$2,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: _tab == t.$1 ? FontWeight.w600 : FontWeight.w500,
                        color: _tab == t.$1 ? Ui.textHi : Ui.textMid,
                        letterSpacing: 0.1,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 5),
                    AnimatedContainer(
                      duration: Ui.fast,
                      curve: Ui.ease,
                      width: _tab == t.$1 ? 16 : 0,
                      height: 1.5,
                      decoration: BoxDecoration(color: Ui.accent, borderRadius: BorderRadius.circular(1)),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction({required this.icon, required this.onTap, this.tooltip, this.color});
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final child = GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: AnimatedOpacity(
          duration: Ui.fast,
          opacity: onTap == null ? 0.3 : 1,
          child: Icon(icon, size: 22, color: color ?? Ui.textHi),
        ),
      ),
    );
    return tooltip == null ? child : Tooltip(message: tooltip!, child: child);
  }
}
