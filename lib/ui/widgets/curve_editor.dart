/// Bộ chỉnh đường cong: kéo điểm, chạm vào đường để thêm điểm, kéo ra ngoài để xoá.
library;

import 'package:flutter/material.dart';

import '../../core/curves.dart';
import '../../core/recipe.dart';
import '../tokens.dart';

class CurveEditor extends StatefulWidget {
  const CurveEditor({
    super.key,
    required this.points,
    required this.onChanged,
    required this.onStart,
    this.color = Ui.textHi,
    this.height = 190,
  });
  final List<CurvePoint> points;
  final ValueChanged<List<CurvePoint>> onChanged;
  final VoidCallback onStart;
  final Color color;
  final double height;

  @override
  State<CurveEditor> createState() => _CurveEditorState();
}

class _CurveEditorState extends State<CurveEditor> {
  int? _dragIndex;

  Offset _toView(CurvePoint p, Size s) => Offset(p.x * s.width, (1 - p.y) * s.height);
  CurvePoint _toCurve(Offset o, Size s) => CurvePoint((o.dx / s.width).clamp(0.0, 1.0), (1 - o.dy / s.height).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(
        builder: (context, c) {
          final size = Size(c.maxWidth, c.maxHeight);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (d) {
              widget.onStart();
              final pts = widget.points;
              int? nearest;
              var best = 22.0;
              for (var i = 0; i < pts.length; i++) {
                final dist = (_toView(pts[i], size) - d.localPosition).distance;
                if (dist < best) {
                  best = dist;
                  nearest = i;
                }
              }
              if (nearest != null) {
                _dragIndex = nearest;
                return;
              }
              final x = (d.localPosition.dx / size.width).clamp(0.02, 0.98);
              final (next, idx) = curveInsert(pts, x);
              _dragIndex = idx;
              widget.onChanged(next);
            },
            onPanUpdate: (d) {
              final i = _dragIndex;
              if (i == null) return;
              final pts = widget.points;
              // Kéo một điểm giữa ra khỏi vùng > 40 px: xoá điểm đó.
              final outside = d.localPosition.dy < -40 || d.localPosition.dy > size.height + 40;
              if (outside && i > 0 && i < pts.length - 1) {
                final next = [...pts]..removeAt(i);
                _dragIndex = null;
                widget.onChanged(next);
                return;
              }
              final p = _toCurve(d.localPosition, size);
              widget.onChanged(curveWithPoint(pts, i, p.x, p.y));
            },
            onPanEnd: (_) => _dragIndex = null,
            child: CustomPaint(size: size, painter: _CurvePainter(widget.points, widget.color)),
          );
        },
      ),
    );
  }
}

class _CurvePainter extends CustomPainter {
  _CurvePainter(this.points, this.color);
  final List<CurvePoint> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = Ui.raised;
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)), bg);
    final grid = Paint()
      ..color = Ui.line
      ..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      canvas.drawLine(Offset(size.width * i / 4, 0), Offset(size.width * i / 4, size.height), grid);
      canvas.drawLine(Offset(0, size.height * i / 4), Offset(size.width, size.height * i / 4), grid);
    }
    canvas.drawLine(Offset(0, size.height), Offset(size.width, 0), grid..color = Ui.textLow.withValues(alpha: 0.5));
    final curve = MonotoneCurve(points);
    final path = Path();
    for (var i = 0; i <= 100; i++) {
      final x = i / 100;
      final y = curve.evaluate(x);
      final o = Offset(x * size.width, (1 - y) * size.height);
      if (i == 0) {
        path.moveTo(o.dx, o.dy);
      } else {
        path.lineTo(o.dx, o.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = color,
    );
    for (final p in points) {
      final o = Offset(p.x * size.width, (1 - p.y) * size.height);
      canvas.drawCircle(o, 7, Paint()..color = Ui.bg);
      canvas.drawCircle(o, 5.5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _CurvePainter old) => old.points != points || old.color != color;
}
