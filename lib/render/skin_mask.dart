/// Mặt nạ vùng da mặt (texture xám) cho shader mịn da / trắng da.
///
/// Trắng = da cần làm mịn: trong đường viền mặt, trừ mắt, lông mày, môi và
/// lỗ mũi; mép mềm. Chỉ phụ thuộc hình học mặt nên dựng một lần cho mỗi ảnh
/// nền, ở độ phân giải thấp (cạnh dài ≤ 512) vì chỉ cần hình dáng.
///
/// Không có mặt: trả `null`, shader sẽ dùng riêng mặt nạ màu da ở mức nhẹ.
library;

import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:vector_math/vector_math_64.dart' show Matrix4;

import '../core/face.dart';

class SkinMask {
  static const int maxSide = 512;

  static Future<ui.Image?> build(int width, int height, List<FaceGeometry> faces) async {
    if (faces.isEmpty) return null;
    final k = width > height ? maxSide / width : maxSide / height;
    final scale = k < 1 ? k : 1.0;
    final mw = (width * scale).round().clamp(2, maxSide), mh = (height * scale).round().clamp(2, maxSide);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(Rect.fromLTWH(0, 0, mw.toDouble(), mh.toDouble()), Paint()..color = const Color(0xFF000000));
    canvas.scale(scale);
    for (final f in faces) {
      _paintFace(canvas, f);
    }
    final pic = recorder.endRecording();
    final img = await pic.toImage(mw, mh);
    pic.dispose();
    return img;
  }

  static void _paintFace(Canvas canvas, FaceGeometry f) {
    final ew = f.eyeWidth;
    final oval = f.oval;
    final Path face;
    if (oval.length >= 8) {
      face = _smooth(oval);
    } else {
      face = Path()
        ..addOval(Rect.fromCenter(center: Offset(f.faceCenter.x, f.faceCenter.y), width: f.faceWidth * 1.05, height: f.faceHeight * 1.15));
    }
    // Mặt + cổ: viền mặt phủ xuống dưới cằm một chút để quai hàm/cổ cũng mịn.
    final neck = Path()
      ..addOval(Rect.fromCenter(center: Offset(f.chin.x, f.chin.y + f.faceHeight * 0.08), width: f.faceWidth * 0.75, height: f.faceHeight * 0.36));
    final region = Path.combine(PathOperation.union, face, neck);
    canvas.drawPath(
      region,
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, f.faceWidth * 0.045),
    );
    // Khoét: mắt, lông mày, môi, lỗ mũi — mép mềm nhỏ.
    final cut = Paint()
      ..color = const Color(0xFF000000)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, ew * 0.05);
    for (final left in [true, false]) {
      final eye = f.eyePolygon(left: left);
      if (eye.length >= 6) {
        canvas.drawPath(_inflate(_smooth(eye), 1.25, 1.6), cut);
      }
      final brow = f.browPolygon(left: left);
      if (brow.length >= 6) {
        canvas.drawPath(_inflate(_smooth(brow), 1.08, 1.5), cut);
      }
    }
    final upper = f.upperLipPolygon(), lower = f.lowerLipPolygon();
    if (upper.length >= 6 && lower.length >= 6) {
      final lips = Path()
        ..addPath(_smooth(upper), Offset.zero)
        ..addPath(_smooth(lower), Offset.zero);
      canvas.drawPath(_inflate(lips, 1.06, 1.18), cut);
    }
    final nb = f.contours[Contour.noseBottom] ?? const [];
    if (nb.length >= 3) {
      for (final p in [nb.first, nb.last]) {
        canvas.drawCircle(Offset(p.x, p.y), ew * 0.1, cut);
      }
    } else {
      canvas.drawCircle(Offset(f.noseTip.x - ew * 0.3, f.noseTip.y), ew * 0.1, cut);
      canvas.drawCircle(Offset(f.noseTip.x + ew * 0.3, f.noseTip.y), ew * 0.1, cut);
    }
  }

  /// Phóng đường theo tâm hộp bao, theo hai trục riêng.
  static Path _inflate(Path p, double sx, double sy) {
    final b = p.getBounds();
    final m = Matrix4.identity()
      ..translateByDouble(b.center.dx, b.center.dy, 0, 1)
      ..scaleByDouble(sx, sy, 1, 1)
      ..translateByDouble(-b.center.dx, -b.center.dy, 0, 1);
    return p.transform(m.storage);
  }

  static Path _smooth(List<Pt> pts) {
    final path = Path()..moveTo(pts[0].x, pts[0].y);
    final n = pts.length;
    for (var i = 0; i < n; i++) {
      final p0 = pts[(i - 1 + n) % n], p1 = pts[i], p2 = pts[(i + 1) % n], p3 = pts[(i + 2) % n];
      final c1 = Pt(p1.x + (p2.x - p0.x) / 6, p1.y + (p2.y - p0.y) / 6);
      final c2 = Pt(p2.x - (p3.x - p1.x) / 6, p2.y - (p3.y - p1.y) / 6);
      path.cubicTo(c1.x, c1.y, c2.x, c2.y, p2.x, p2.y);
    }
    path.close();
    return path;
  }
}
