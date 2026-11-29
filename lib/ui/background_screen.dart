/// Màn "Nền": tách người (trên máy) rồi làm mờ nền, đổi màu, thay ảnh nền,
/// hoặc cắt dán trong suốt.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../ml/image_io.dart';
import '../ml/segment_service.dart';
import '../render/textures.dart';
import 'editor_controller.dart';
import 'mask_screen.dart';
import 'tokens.dart';
import 'widgets/common.dart';

enum _Mode { blur, color, image, transparent }

const List<int> _bgColors = [
  0xFFFFFFFF,
  0xFFF4F1EC,
  0xFFFFE4E9,
  0xFFE3F2FD,
  0xFFE8F5E9,
  0xFFFFF3E0,
  0xFF5B3021,
  0xFF0F5531,
  0xFF1C1C1E,
  0xFF2962FF,
  0xFFD50000,
];

class BackgroundScreen extends StatefulWidget {
  const BackgroundScreen({super.key, required this.controller});
  final EditorController controller;

  @override
  State<BackgroundScreen> createState() => _BackgroundScreenState();
}

class _BackgroundScreenState extends State<BackgroundScreen> {
  PersonMask? _mask;
  ui.Image? _maskImage;
  ui.Image? _bgImage;
  bool _loading = true;
  String? _error;
  _Mode _mode = _Mode.blur;
  double _blur = 50;
  int _color = 0xFFFFFFFF;

  EditorController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _segment();
  }

  @override
  void dispose() {
    _maskImage?.dispose();
    _bgImage?.dispose();
    super.dispose();
  }

  Future<void> _segment() async {
    try {
      final m = await _c.segmentPerson();
      if (!mounted) return;
      if (m == null) {
        setState(() {
          _loading = false;
          _error = 'Không tách được người trong ảnh. Bạn vẫn có thể tự tô vùng giữ lại.';
          _mask = PersonMask(
            Uint8List(_c.previewSize.width.toInt() * _c.previewSize.height.toInt()),
            _c.previewSize.width.toInt(),
            _c.previewSize.height.toInt(),
          );
        });
        await _rebuildMaskImage();
        return;
      }
      _mask = m;
      await _rebuildMaskImage();
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Lỗi tách nền: $e';
        });
      }
    }
  }

  Future<void> _rebuildMaskImage() async {
    final m = _mask;
    if (m == null) return;
    final rgba = Uint8List(m.width * m.height * 4);
    for (var i = 0; i < m.width * m.height; i++) {
      rgba[i * 4 + 3] = m.data[i];
    }
    final img = await imageFromRgba(rgba, m.width, m.height);
    if (!mounted) {
      img.dispose();
      return;
    }
    _maskImage?.dispose();
    setState(() => _maskImage = img);
  }

  Future<void> _editMask() async {
    final m = _mask;
    if (m == null) return;
    final result = await Navigator.of(context).push<Uint8List>(
      MaterialPageRoute(
        builder: (_) => MaskScreen(
          image: _c.base!.preview,
          title: 'Sửa vùng giữ lại',
          hint: 'Tô thêm phần người bị mất; "Xoá nét" để bỏ phần nền bị dính.',
          initialMask: m.data,
          applyLabel: 'Xong',
          maskColor: const Color(0x8034C759),
        ),
      ),
    );
    if (result == null || !mounted) return;
    _mask = PersonMask(result, m.width, m.height);
    await _rebuildMaskImage();
  }

  Future<void> _pickBackground() async {
    final p = await ImageIO.pick();
    if (p == null) return;
    final img = await decodeImageBytes(p.bytes, maxSide: 4096);
    if (!mounted) {
      img.dispose();
      return;
    }
    _bgImage?.dispose();
    setState(() {
      _bgImage = img;
      _mode = _Mode.image;
    });
  }

  Future<void> _apply() async {
    final m = _mask;
    if (m == null) return;
    if (_mode == _Mode.transparent) {
      // Xuất PNG trong suốt ngay, không đổi ảnh đang sửa.
      final nav = Navigator.of(context);
      final messenger = ScaffoldMessenger.of(context);
      await _c.applyBackground(mask: m, transparent: true);
      try {
        final img = await _c.renderFinal();
        final bytes = await ImageIO.encode(img, png: true);
        img.dispose();
        await ImageIO.saveToGallery(bytes, png: true);
        messenger.showSnackBar(const SnackBar(content: Text('Đã lưu ảnh cắt dán (PNG trong suốt) vào thư viện.')));
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text('Không lưu được: $e')));
      }
      // Ảnh đang sửa giữ nguyên nền cũ; bản cắt dán đã nằm trong thư viện.
      _c.undo();
      nav.pop();
      return;
    }
    Navigator.of(context).pop();
    await _c.applyBackground(
      mask: m,
      color: _mode == _Mode.color ? _color : null,
      backgroundImage: _mode == _Mode.image ? _bgImage : null,
      blurStrength: _blur / 100,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Ui.bg,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded)),
                  const Expanded(child: Text('Nền', style: Ui.title)),
                  if (_mask != null) IconButton(tooltip: 'Sửa vùng giữ lại', onPressed: _editMask, icon: const Icon(Icons.brush_rounded)),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: PrimaryButton(label: _mode == _Mode.transparent ? 'Lưu PNG' : 'Áp dụng', onTap: _mask == null ? null : _apply),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: Ui.accent),
                          SizedBox(height: 12),
                          Text('Đang tách người khỏi nền…', style: Ui.small),
                        ],
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, c) {
                        final img = _c.base!.preview;
                        final k = math.min(c.maxWidth / img.width, c.maxHeight / img.height);
                        final view = Rect.fromCenter(
                          center: Offset(c.maxWidth / 2, c.maxHeight / 2),
                          width: img.width * k,
                          height: img.height * k,
                        );
                        return CustomPaint(
                          size: Size(c.maxWidth, c.maxHeight),
                          painter: _BgPainter(img, _maskImage, _bgImage, view, _mode, _blur / 100, _color),
                        );
                      },
                    ),
            ),
            ColoredBox(
              color: Ui.panel,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Text(_error!, style: Ui.small, textAlign: TextAlign.center),
                    ),
                  SizedBox(
                    height: 56,
                    child: switch (_mode) {
                      _Mode.blur => ValueSlider(
                        label: 'Độ mờ',
                        value: _blur,
                        min: 5,
                        max: 100,
                        onChanged: (v) => setState(() => _blur = v),
                      ),
                      _Mode.color => Center(
                        child: SwatchRow(colors: _bgColors, value: _color, onChanged: (v) => setState(() => _color = v), title: 'Màu nền'),
                      ),
                      _Mode.image => Center(
                        child: PrimaryButton(
                          label: _bgImage == null ? 'Chọn ảnh nền' : 'Đổi ảnh nền',
                          icon: Icons.image_rounded,
                          primary: false,
                          onTap: _pickBackground,
                        ),
                      ),
                      _Mode.transparent => const Center(
                        child: Text('Lưu người đã tách thành PNG trong suốt, dùng làm sticker.', style: Ui.small),
                      ),
                    },
                  ),
                  SizedBox(
                    height: 78,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ToolButton(
                          icon: Icons.blur_on_rounded,
                          label: 'Mờ nền',
                          selected: _mode == _Mode.blur,
                          onTap: () => setState(() => _mode = _Mode.blur),
                        ),
                        ToolButton(
                          icon: Icons.format_color_fill_rounded,
                          label: 'Màu nền',
                          selected: _mode == _Mode.color,
                          onTap: () => setState(() => _mode = _Mode.color),
                        ),
                        ToolButton(
                          icon: Icons.wallpaper_rounded,
                          label: 'Ảnh nền',
                          selected: _mode == _Mode.image,
                          onTap: () {
                            setState(() => _mode = _Mode.image);
                            if (_bgImage == null) _pickBackground();
                          },
                        ),
                        ToolButton(
                          icon: Icons.content_cut_rounded,
                          label: 'Cắt dán',
                          selected: _mode == _Mode.transparent,
                          onTap: () => setState(() => _mode = _Mode.transparent),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BgPainter extends CustomPainter {
  _BgPainter(this.image, this.mask, this.bg, this.view, this.mode, this.blur, this.color);
  final ui.Image image;
  final ui.Image? mask;
  final ui.Image? bg;
  final Rect view;
  final _Mode mode;
  final double blur;
  final int color;

  @override
  void paint(Canvas canvas, Size size) {
    final src = Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
    final paint = Paint()..filterQuality = FilterQuality.medium;
    canvas.save();
    canvas.clipRect(view);
    switch (mode) {
      case _Mode.blur:
        final sigma = view.width * 0.03 * blur.clamp(0.05, 1.0);
        canvas.drawImageRect(
          image,
          src,
          view,
          Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.clamp),
        );
      case _Mode.color:
        canvas.drawRect(view, Paint()..color = Color(color));
      case _Mode.image:
        final b = bg;
        if (b == null) {
          canvas.drawRect(view, Paint()..color = Ui.raised);
        } else {
          final bw = b.width.toDouble(), bh = b.height.toDouble();
          final k = math.max(view.width / bw, view.height / bh);
          final dw = bw * k, dh = bh * k;
          canvas.drawImageRect(
            b,
            Rect.fromLTWH(0, 0, bw, bh),
            Rect.fromLTWH(view.center.dx - dw / 2, view.center.dy - dh / 2, dw, dh),
            paint,
          );
        }
      case _Mode.transparent:
        _checker(canvas, view);
    }
    final m = mask;
    if (m == null) {
      canvas.drawImageRect(image, src, view, paint);
    } else {
      canvas.saveLayer(view, Paint());
      canvas.drawImageRect(image, src, view, paint);
      canvas.drawImageRect(m, Rect.fromLTWH(0, 0, m.width.toDouble(), m.height.toDouble()), view, Paint()..blendMode = BlendMode.dstIn);
      canvas.restore();
    }
    canvas.restore();
  }

  void _checker(Canvas canvas, Rect r) {
    canvas.drawRect(r, Paint()..color = const Color(0xFFBFBFBF));
    const s = 14.0;
    final p = Paint()..color = const Color(0xFF8F8F8F);
    for (var y = r.top; y < r.bottom; y += s) {
      final odd = ((y - r.top) ~/ s).isOdd;
      for (var x = r.left; x < r.right; x += s * 2) {
        canvas.drawRect(Rect.fromLTWH(x + (odd ? s : 0), y, s, s).intersect(r), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BgPainter old) => true;
}
