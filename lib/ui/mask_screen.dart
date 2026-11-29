/// Màn tô mặt nạ bằng cọ: dùng cho "Xoá vật thể" và sửa mặt nạ tách nền.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/inpaint.dart';
import '../render/textures.dart';
import 'tokens.dart';
import 'widgets/common.dart';

class _Stroke {
  _Stroke(this.radius, this.erase);
  final double radius;
  final bool erase;
  final List<Offset> points = [];
}

/// Trả về mặt nạ 8-bit theo kích thước [image], hoặc null nếu huỷ.
class MaskScreen extends StatefulWidget {
  const MaskScreen({
    super.key,
    required this.image,
    required this.title,
    required this.hint,
    this.initialMask,
    this.applyLabel = 'Áp dụng',
    this.maskColor = const Color(0x80FF3B30),
  });

  final ui.Image image;
  final String title;
  final String hint;
  final Uint8List? initialMask;
  final String applyLabel;
  final Color maskColor;

  @override
  State<MaskScreen> createState() => _MaskScreenState();
}

class _MaskScreenState extends State<MaskScreen> {
  final List<_Stroke> _strokes = [];
  double _brush = 6; // % bề rộng ảnh
  bool _erase = false;
  bool _move = false;
  ui.Image? _initialImage;

  double _zoom = 1;
  Offset _pan = Offset.zero;
  double _zoom0 = 1;
  Offset _pan0 = Offset.zero;
  Offset _focal0 = Offset.zero;

  int get _w => widget.image.width;
  int get _h => widget.image.height;

  @override
  void initState() {
    super.initState();
    final m = widget.initialMask;
    if (m != null) _buildInitialImage(m);
  }

  Future<void> _buildInitialImage(Uint8List m) async {
    final rgba = Uint8List(_w * _h * 4);
    final c = widget.maskColor;
    for (var i = 0; i < _w * _h; i++) {
      rgba[i * 4] = (c.r * 255).round();
      rgba[i * 4 + 1] = (c.g * 255).round();
      rgba[i * 4 + 2] = (c.b * 255).round();
      rgba[i * 4 + 3] = (m[i] * c.a).round();
    }
    final img = await imageFromRgba(rgba, _w, _h);
    if (!mounted) {
      img.dispose();
      return;
    }
    setState(() => _initialImage = img);
  }

  @override
  void dispose() {
    _initialImage?.dispose();
    super.dispose();
  }

  Rect _view(Size box) {
    final k = math.min(box.width / _w, box.height / _h) * _zoom;
    return Rect.fromCenter(center: box.center(Offset.zero) + _pan, width: _w * k, height: _h * k);
  }

  Offset _toImage(Offset p, Size box) {
    final r = _view(box);
    return Offset((p.dx - r.left) / r.width * _w, (p.dy - r.top) / r.height * _h);
  }

  Uint8List _buildMask() {
    final mask = widget.initialMask != null ? Uint8List.fromList(widget.initialMask!) : Uint8List(_w * _h);
    for (final s in _strokes) {
      final r = s.radius / 100 * _w;
      for (var i = 0; i < s.points.length; i++) {
        final p = s.points[i];
        paintMaskDot(mask, _w, _h, p.dx, p.dy, r, erase: s.erase);
        if (i > 0) {
          // Nối hai điểm liên tiếp để nét không đứt khi kéo nhanh.
          final q = s.points[i - 1];
          final d = (p - q).distance;
          final steps = (d / (r * 0.5)).ceil();
          for (var k = 1; k < steps; k++) {
            final m = Offset.lerp(q, p, k / steps)!;
            paintMaskDot(mask, _w, _h, m.dx, m.dy, r, erase: s.erase);
          }
        }
      }
    }
    return mask;
  }

  bool get _hasContent => _strokes.isNotEmpty || widget.initialMask != null;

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
                  Expanded(child: Text(widget.title, style: Ui.title)),
                  IconButton(
                    tooltip: 'Hoàn tác nét',
                    onPressed: _strokes.isEmpty ? null : () => setState(() => _strokes.removeLast()),
                    icon: const Icon(Icons.undo_rounded),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: PrimaryButton(
                      label: widget.applyLabel,
                      onTap: _hasContent ? () => Navigator.of(context).pop(_buildMask()) : null,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) {
                  final box = Size(c.maxWidth, c.maxHeight);
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onScaleStart: (d) {
                      _zoom0 = _zoom;
                      _pan0 = _pan;
                      _focal0 = d.localFocalPoint;
                      if (!_move && d.pointerCount == 1) {
                        setState(() => _strokes.add(_Stroke(_brush, _erase)..points.add(_toImage(d.localFocalPoint, box))));
                      }
                    },
                    onScaleUpdate: (d) {
                      if (_move || d.pointerCount > 1) {
                        if (_strokes.isNotEmpty && _strokes.last.points.length <= 1 && d.pointerCount > 1) _strokes.removeLast();
                        setState(() {
                          _zoom = (_zoom0 * d.scale).clamp(1.0, 6.0);
                          _pan = _zoom <= 1.001 ? Offset.zero : _pan0 + (d.localFocalPoint - _focal0);
                        });
                        return;
                      }
                      if (_strokes.isEmpty) return;
                      setState(() => _strokes.last.points.add(_toImage(d.localFocalPoint, box)));
                    },
                    child: CustomPaint(size: box, painter: _MaskPainter(widget.image, _initialImage, _strokes, _view(box), widget.maskColor)),
                  );
                },
              ),
            ),
            ColoredBox(
              color: Ui.panel,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Text(widget.hint, style: Ui.small, textAlign: TextAlign.center),
                  ),
                  ValueSlider(label: 'Cỡ cọ', value: _brush, min: 1, max: 25, onChanged: (v) => setState(() => _brush = v)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                    child: Row(
                      children: [
                        Chip2(
                          label: 'Tô',
                          icon: Icons.brush_rounded,
                          selected: !_erase && !_move,
                          onTap: () => setState(() {
                            _erase = false;
                            _move = false;
                          }),
                        ),
                        const SizedBox(width: 6),
                        Chip2(
                          label: 'Xoá nét',
                          icon: Icons.auto_fix_off_rounded,
                          selected: _erase && !_move,
                          onTap: () => setState(() {
                            _erase = true;
                            _move = false;
                          }),
                        ),
                        const SizedBox(width: 6),
                        Chip2(
                          label: 'Di chuyển',
                          icon: Icons.pan_tool_alt_rounded,
                          selected: _move,
                          onTap: () => setState(() => _move = true),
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

class _MaskPainter extends CustomPainter {
  _MaskPainter(this.image, this.initial, this.strokes, this.view, this.color);
  final ui.Image image;
  final ui.Image? initial;
  final List<_Stroke> strokes;
  final Rect view;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final src = Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
    canvas.drawImageRect(image, src, view, Paint()..filterQuality = FilterQuality.medium);
    canvas.save();
    canvas.clipRect(view);
    canvas.translate(view.left, view.top);
    final k = view.width / image.width;
    canvas.scale(k);
    canvas.saveLayer(src, Paint());
    if (initial != null) canvas.drawImage(initial!, Offset.zero, Paint());
    for (final s in strokes) {
      final r = s.radius / 100 * image.width;
      final p = Paint()
        ..color = s.erase ? const Color(0xFF000000) : color
        ..blendMode = s.erase ? BlendMode.dstOut : BlendMode.srcOver
        ..strokeWidth = r * 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      if (s.points.length == 1) {
        canvas.drawCircle(s.points.first, r, p..style = PaintingStyle.fill);
      } else {
        final path = Path()..moveTo(s.points.first.dx, s.points.first.dy);
        for (final q in s.points.skip(1)) {
          path.lineTo(q.dx, q.dy);
        }
        canvas.drawPath(path, p);
      }
    }
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MaskPainter old) => true;
}
