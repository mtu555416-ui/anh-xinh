/// Màn cắt, xoay, lật và chỉnh thẳng.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'editor_controller.dart';
import 'tokens.dart';
import 'widgets/common.dart';

class CropScreen extends StatefulWidget {
  const CropScreen({super.key, required this.controller});
  final EditorController controller;

  @override
  State<CropScreen> createState() => _CropScreenState();
}

enum _Drag { none, move, tl, tr, bl, br, l, r, t, b }

class _CropScreenState extends State<CropScreen> {
  Rect _rect = const Rect.fromLTWH(0, 0, 1, 1);
  double _straighten = 0;
  int _turns = 0;
  bool _flipH = false, _flipV = false;
  double? _aspect; // null = tự do, theo không gian ảnh đã xoay (w/h)
  _Drag _drag = _Drag.none;
  Rect _rect0 = Rect.zero;
  Offset _p0 = Offset.zero;

  static const _ratios = <String, double?>{
    'Tự do': null,
    '1:1': 1,
    '4:5': 0.8,
    '3:4': 0.75,
    '9:16': 9 / 16,
    '16:9': 16 / 9,
    '4:3': 4 / 3,
    '3:2': 1.5,
  };
  String _ratioName = 'Tự do';

  ui.Image get _img => widget.controller.base!.preview;
  double get _rw => _turns.isOdd ? _img.height.toDouble() : _img.width.toDouble();
  double get _rh => _turns.isOdd ? _img.width.toDouble() : _img.height.toDouble();

  Rect _fit(Size box) {
    final k = math.min((box.width - 32) / _rw, (box.height - 32) / _rh);
    final w = _rw * k, h = _rh * k;
    return Rect.fromLTWH((box.width - w) / 2, (box.height - h) / 2, w, h);
  }

  /// Khung cắt trên màn hình.
  Rect _cropOnScreen(Rect fit) => Rect.fromLTWH(
    fit.left + _rect.left * fit.width,
    fit.top + _rect.top * fit.height,
    _rect.width * fit.width,
    _rect.height * fit.height,
  );

  void _setAspect(double? a) {
    setState(() {
      _aspect = a;
      if (a == null) return;
      // Khung lớn nhất có tỉ lệ a nằm trong ảnh đã xoay, căn giữa.
      final imgAspect = _rw / _rh;
      double w, h;
      if (a > imgAspect) {
        w = 1;
        h = imgAspect / a;
      } else {
        h = 1;
        w = a / imgAspect;
      }
      _rect = Rect.fromLTWH((1 - w) / 2, (1 - h) / 2, w, h);
    });
  }

  void _onPanStart(DragStartDetails d, Rect fit) {
    final r = _cropOnScreen(fit);
    final p = d.localPosition;
    const grab = 28.0;
    bool near(Offset a) => (a - p).distance < grab;
    _rect0 = _rect;
    _p0 = p;
    if (near(r.topLeft)) {
      _drag = _Drag.tl;
    } else if (near(r.topRight)) {
      _drag = _Drag.tr;
    } else if (near(r.bottomLeft)) {
      _drag = _Drag.bl;
    } else if (near(r.bottomRight)) {
      _drag = _Drag.br;
    } else if ((p.dx - r.left).abs() < grab && p.dy > r.top && p.dy < r.bottom) {
      _drag = _Drag.l;
    } else if ((p.dx - r.right).abs() < grab && p.dy > r.top && p.dy < r.bottom) {
      _drag = _Drag.r;
    } else if ((p.dy - r.top).abs() < grab && p.dx > r.left && p.dx < r.right) {
      _drag = _Drag.t;
    } else if ((p.dy - r.bottom).abs() < grab && p.dx > r.left && p.dx < r.right) {
      _drag = _Drag.b;
    } else if (r.contains(p)) {
      _drag = _Drag.move;
    } else {
      _drag = _Drag.none;
    }
  }

  void _onPanUpdate(DragUpdateDetails d, Rect fit) {
    if (_drag == _Drag.none) return;
    final dx = (d.localPosition.dx - _p0.dx) / fit.width;
    final dy = (d.localPosition.dy - _p0.dy) / fit.height;
    var r = _rect0;
    const minSize = 0.08;
    if (_drag == _Drag.move) {
      r = r.shift(Offset(dx.clamp(-r.left, 1 - r.right), dy.clamp(-r.top, 1 - r.bottom)));
      setState(() => _rect = r);
      return;
    }
    var l = r.left, t = r.top, rr = r.right, b = r.bottom;
    switch (_drag) {
      case _Drag.tl:
        l += dx;
        t += dy;
      case _Drag.tr:
        rr += dx;
        t += dy;
      case _Drag.bl:
        l += dx;
        b += dy;
      case _Drag.br:
        rr += dx;
        b += dy;
      case _Drag.l:
        l += dx;
      case _Drag.r:
        rr += dx;
      case _Drag.t:
        t += dy;
      case _Drag.b:
        b += dy;
      default:
        break;
    }
    l = l.clamp(0.0, rr - minSize);
    t = t.clamp(0.0, b - minSize);
    rr = rr.clamp(l + minSize, 1.0);
    b = b.clamp(t + minSize, 1.0);
    if (_aspect != null) {
      // Khoá tỉ lệ: suy chiều cao từ chiều rộng (hoặc ngược lại) theo trục đang kéo.
      final a = _aspect! * _rh / _rw; // tỉ lệ trong không gian 0..1
      final horizontal =
          _drag == _Drag.l || _drag == _Drag.r || _drag == _Drag.tl || _drag == _Drag.tr || _drag == _Drag.bl || _drag == _Drag.br;
      if (horizontal) {
        final h = (rr - l) / a;
        if (_drag == _Drag.tl || _drag == _Drag.tr || _drag == _Drag.t) {
          t = b - h;
        } else {
          b = t + h;
        }
      } else {
        final w = (b - t) * a;
        if (_drag == _Drag.l) {
          l = rr - w;
        } else {
          rr = l + w;
        }
      }
      if (l < 0 || t < 0 || rr > 1 || b > 1) return;
    }
    setState(() => _rect = Rect.fromLTRB(l, t, rr, b));
  }

  Future<void> _apply() async {
    Navigator.of(context).pop();
    await widget.controller.applyCrop(rect: _rect, degrees: _straighten, flipH: _flipH, flipV: _flipV, quarterTurns: _turns);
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
                  const Expanded(child: Text('Cắt & xoay', style: Ui.title)),
                  IconButton(
                    tooltip: 'Đặt lại',
                    onPressed: () => setState(() {
                      _rect = const Rect.fromLTWH(0, 0, 1, 1);
                      _straighten = 0;
                      _turns = 0;
                      _flipH = false;
                      _flipV = false;
                      _aspect = null;
                      _ratioName = 'Tự do';
                    }),
                    icon: const Icon(Icons.restart_alt_rounded),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: PrimaryButton(label: 'Áp dụng', onTap: _apply),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) {
                  final box = Size(c.maxWidth, c.maxHeight);
                  final fit = _fit(box);
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanStart: (d) => _onPanStart(d, fit),
                    onPanUpdate: (d) => _onPanUpdate(d, fit),
                    onPanEnd: (_) => _drag = _Drag.none,
                    child: CustomPaint(
                      size: box,
                      painter: _CropPainter(
                        image: _img,
                        fit: fit,
                        crop: _cropOnScreen(fit),
                        turns: _turns,
                        flipH: _flipH,
                        flipV: _flipV,
                        degrees: _straighten,
                      ),
                    ),
                  );
                },
              ),
            ),
            ColoredBox(
              color: Ui.panel,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ValueSlider(
                    label: 'Chỉnh thẳng',
                    value: _straighten,
                    min: -45,
                    max: 45,
                    onChanged: (v) => setState(() => _straighten = v),
                  ),
                  ChipRow<String>(
                    options: {for (final k in _ratios.keys) k: k},
                    value: _ratioName,
                    onSelected: (k) {
                      _ratioName = k;
                      _setAspect(_ratios[k]);
                    },
                  ),
                  SizedBox(
                    height: 72,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ToolButton(
                          icon: Icons.rotate_90_degrees_ccw_rounded,
                          label: 'Xoay trái',
                          onTap: () => setState(() => _turns = (_turns + 3) % 4),
                        ),
                        ToolButton(
                          icon: Icons.rotate_90_degrees_cw_rounded,
                          label: 'Xoay phải',
                          onTap: () => setState(() => _turns = (_turns + 1) % 4),
                        ),
                        ToolButton(
                          icon: Icons.flip_rounded,
                          label: 'Lật ngang',
                          selected: _flipH,
                          onTap: () => setState(() => _flipH = !_flipH),
                        ),
                        ToolButton(
                          icon: Icons.flip_camera_android_rounded,
                          label: 'Lật dọc',
                          selected: _flipV,
                          onTap: () => setState(() => _flipV = !_flipV),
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

class _CropPainter extends CustomPainter {
  _CropPainter({
    required this.image,
    required this.fit,
    required this.crop,
    required this.turns,
    required this.flipH,
    required this.flipV,
    required this.degrees,
  });
  final ui.Image image;
  final Rect fit;
  final Rect crop;
  final int turns;
  final bool flipH;
  final bool flipV;
  final double degrees;

  @override
  void paint(Canvas canvas, Size size) {
    final sw = image.width.toDouble(), sh = image.height.toDouble();
    final turned = turns.isOdd;
    final rw = turned ? sh : sw, rh = turned ? sw : sh;
    final k = fit.width / rw;
    final rad = degrees * math.pi / 180;
    final cosA = math.cos(rad).abs(), sinA = math.sin(rad).abs();
    final zoom = math.max((rw * cosA + rh * sinA) / rw, (rw * sinA + rh * cosA) / rh);
    canvas.save();
    canvas.clipRect(fit);
    canvas.translate(fit.center.dx, fit.center.dy);
    canvas.scale(k * zoom);
    canvas.rotate(rad);
    canvas.rotate(turns * math.pi / 2);
    canvas.scale(flipH ? -1 : 1, flipV ? -1 : 1);
    canvas.translate(-sw / 2, -sh / 2);
    canvas.drawImage(image, Offset.zero, Paint()..filterQuality = FilterQuality.medium);
    canvas.restore();

    // Che phần ngoài khung cắt.
    final outer = Path()..addRect(Offset.zero & size);
    final inner = Path()..addRect(crop);
    canvas.drawPath(Path.combine(PathOperation.difference, outer, inner), Paint()..color = const Color(0x99000000));
    final line = Paint()
      ..color = Colors.white70
      ..strokeWidth = 1;
    for (var i = 1; i < 3; i++) {
      canvas.drawLine(Offset(crop.left + crop.width * i / 3, crop.top), Offset(crop.left + crop.width * i / 3, crop.bottom), line);
      canvas.drawLine(Offset(crop.left, crop.top + crop.height * i / 3), Offset(crop.right, crop.top + crop.height * i / 3), line);
    }
    canvas.drawRect(
      crop,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white,
    );
    final h = Paint()
      ..color = Colors.white
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const L = 18.0;
    for (final c in [crop.topLeft, crop.topRight, crop.bottomLeft, crop.bottomRight]) {
      final sx = c.dx == crop.left ? 1 : -1, sy = c.dy == crop.top ? 1 : -1;
      canvas.drawLine(c, c + Offset(L * sx, 0), h);
      canvas.drawLine(c, c + Offset(0, L * sy), h);
    }
  }

  @override
  bool shouldRepaint(covariant _CropPainter old) => true;
}
