/// Bảng "Chữ", "Sticker" và "Khung".
library;

import 'package:flutter/material.dart';

import '../../core/overlays.dart';
import '../../render/overlay_painter.dart';
import '../editor_controller.dart';
import '../tokens.dart';
import '../widgets/common.dart';

const List<int> _textColors = [
  0xFFFFFFFF,
  0xFF111111,
  0xFFFF6B8A,
  0xFFF4C70F,
  0xFF5B3021,
  0xFF0F5531,
  0xFF1E88E5,
  0xFF8E24AA,
  0xFFFF7043,
  0xFF26A69A,
];
const Map<String, String> _fonts = {
  'Be Vietnam Pro': 'Be Vietnam',
  'Anton': 'Anton',
  'Playfair Display': 'Playfair',
  'Lobster': 'Lobster',
  'Pacifico': 'Pacifico',
  'Dancing Script': 'Dancing',
};

class TextPanel extends StatelessWidget {
  const TextPanel({super.key, required this.controller, required this.onEditText});
  final EditorController controller;
  final ValueChanged<TextOverlay> onEditText;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final sel = c.selectedOverlay;
    if (sel is! TextOverlay) {
      return SizedBox(
        height: 134,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PrimaryButton(label: 'Thêm chữ', icon: Icons.add_rounded, onTap: () => onEditText(c.addText())),
            const SizedBox(height: 10),
            const Text('Chạm chữ trên ảnh để chọn; chạm lần nữa để sửa nội dung.', style: Ui.small, textAlign: TextAlign.center),
          ],
        ),
      );
    }
    final t = sel;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              Chip2(label: 'Sửa chữ', icon: Icons.edit_rounded, selected: true, onTap: () => onEditText(t)),
              const SizedBox(width: 6),
              for (final s in TextStylePreset.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Chip2(label: s.label, selected: t.style == s, onTap: () => c.edit(() => t.style = s)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        ChipRow<String>(options: _fonts, value: t.fontFamily, onSelected: (f) => c.edit(() => t.fontFamily = f)),
        const SizedBox(height: 6),
        Row(
          children: [
            const SizedBox(width: 12),
            const Text('Chữ', style: Ui.small),
            const SizedBox(width: 6),
            Expanded(
              child: SwatchRow(colors: _textColors, value: t.color, onChanged: (v) => c.edit(() => t.color = v)),
            ),
          ],
        ),
        if (t.style != TextStylePreset.plain)
          Row(
            children: [
              const SizedBox(width: 12),
              const Text('Nền', style: Ui.small),
              const SizedBox(width: 6),
              Expanded(
                child: SwatchRow(colors: _textColors, value: t.accent, onChanged: (v) => c.edit(() => t.accent = v), title: 'Màu nền/viền'),
              ),
            ],
          ),
        ValueSlider(
          label: 'Cỡ chữ',
          value: t.fontSizePx,
          min: 10,
          max: c.previewSize.width * 0.5,
          onStart: c.checkpoint,
          onChanged: (v) {
            t.fontSizePx = v;
            c.touch();
          },
        ),
        ValueSlider(
          label: 'Độ mờ',
          value: t.opacity * 100,
          min: 5,
          max: 100,
          onStart: c.checkpoint,
          onChanged: (v) {
            t.opacity = v / 100;
            c.touch();
          },
        ),
        _OverlayActions(controller: c, id: t.id),
      ],
    );
  }
}

class StickerPanel extends StatefulWidget {
  const StickerPanel({super.key, required this.controller, required this.onPickImage});
  final EditorController controller;
  final VoidCallback onPickImage;

  @override
  State<StickerPanel> createState() => _StickerPanelState();
}

class _StickerPanelState extends State<StickerPanel> {
  bool _emoji = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final sel = c.selectedOverlay;
    if (sel is StickerOverlay || sel is ImageOverlay) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (sel is StickerOverlay && !sel.isEmoji)
            SwatchRow(colors: _textColors, value: sel.color, onChanged: (v) => c.edit(() => sel.color = v)),
          ValueSlider(
            label: 'Kích thước',
            value: sel is StickerOverlay ? sel.sizePx : (sel as ImageOverlay).widthPx,
            min: 24,
            max: c.previewSize.width,
            onStart: c.checkpoint,
            onChanged: (v) {
              if (sel is StickerOverlay) {
                sel.sizePx = v;
              } else if (sel is ImageOverlay) {
                sel.widthPx = v;
              }
              c.touch();
            },
          ),
          ValueSlider(
            label: 'Độ mờ',
            value: sel!.opacity * 100,
            min: 5,
            max: 100,
            onStart: c.checkpoint,
            onChanged: (v) {
              sel.opacity = v / 100;
              c.touch();
            },
          ),
          Row(
            children: [
              const SizedBox(width: 12),
              Chip2(
                label: 'Lật',
                icon: Icons.flip_rounded,
                selected: false,
                onTap: () => c.edit(() {
                  if (sel is StickerOverlay) sel.flipX = !sel.flipX;
                  if (sel is ImageOverlay) sel.flipX = !sel.flipX;
                }),
              ),
              Expanded(
                child: _OverlayActions(controller: c, id: sel.id),
              ),
            ],
          ),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 96,
          child: _emoji
              ? GridView.count(
                  crossAxisCount: 8,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  children: [
                    for (final e in kEmojiStickers)
                      GestureDetector(
                        onTap: () => c.addSticker('emoji:$e'),
                        child: Center(child: Text(e, style: const TextStyle(fontSize: 26))),
                      ),
                  ],
                )
              : ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  children: [
                    for (final e in kVectorStickers.entries)
                      GestureDetector(
                        onTap: () => c.addSticker(e.key),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Column(
                            children: [
                              Container(
                                width: 60,
                                height: 60,
                                decoration: BoxDecoration(color: Ui.raised, borderRadius: BorderRadius.circular(12)),
                                padding: const EdgeInsets.all(10),
                                child: CustomPaint(painter: _StickerThumb(e.key)),
                              ),
                              const SizedBox(height: 4),
                              Text(e.value, style: Ui.tiny),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const SizedBox(width: 12),
            Chip2(label: 'Hình', selected: !_emoji, onTap: () => setState(() => _emoji = false)),
            const SizedBox(width: 6),
            Chip2(label: 'Emoji', selected: _emoji, onTap: () => setState(() => _emoji = true)),
            const SizedBox(width: 6),
            Chip2(label: 'Ảnh từ máy', icon: Icons.image_rounded, selected: false, onTap: widget.onPickImage),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _StickerThumb extends CustomPainter {
  _StickerThumb(this.id);
  final String id;
  @override
  void paint(Canvas canvas, Size size) => VectorStickers.paint(canvas, id, size, Ui.textHi);
  @override
  bool shouldRepaint(covariant _StickerThumb old) => old.id != id;
}

class _OverlayActions extends StatelessWidget {
  const _OverlayActions({required this.controller, required this.id});
  final EditorController controller;
  final String id;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Chip2(label: 'Nhân bản', icon: Icons.copy_rounded, selected: false, onTap: () => controller.duplicateOverlay(id)),
          const SizedBox(width: 6),
          Chip2(label: 'Xoá', icon: Icons.delete_outline_rounded, selected: false, onTap: () => controller.removeOverlay(id)),
          const SizedBox(width: 6),
          Chip2(label: 'Xong', icon: Icons.check_rounded, selected: true, onTap: () => controller.selectOverlay(null)),
        ],
      ),
    );
  }
}

class FramePanel extends StatelessWidget {
  const FramePanel({super.key, required this.controller});
  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return SizedBox(
      height: 110,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          for (final f in FrameStyle.values)
            GestureDetector(
              onTap: () => c.edit(() => c.frame = f),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  children: [
                    Container(
                      width: 64,
                      height: 76,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: Ui.raised,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: c.frame == f ? Ui.accent : Ui.lineSoft, width: c.frame == f ? 1.5 : 1),
                      ),
                      child: CustomPaint(painter: _FrameThumb(f)),
                    ),
                    const SizedBox(height: 5),
                    Text(f.label, style: Ui.tiny, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FrameThumb extends CustomPainter {
  _FrameThumb(this.style);
  final FrameStyle style;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF6C7A89));
    OverlayPainter.paintFrame(canvas, style, size, dateText: "28 11 '26");
  }

  @override
  bool shouldRepaint(covariant _FrameThumb old) => old.style != style;
}
