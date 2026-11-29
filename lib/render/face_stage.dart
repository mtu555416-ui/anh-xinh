/// Giai đoạn A của pipeline: tạo hình (warp) → sửa mặt cục bộ → trang điểm.
///
/// Đầu vào là ảnh nền và hình học mặt theo toạ độ điểm ảnh của ảnh đó; đầu ra
/// là một `ui.Image` cùng kích thước. Dùng cho cả xem trước và xuất.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:vector_math/vector_math_64.dart' show Matrix4;

import '../core/face.dart';
import '../core/recipe.dart';
import '../core/warp.dart';

class FaceStage {
  /// Dựng ảnh giai đoạn A. Trả chính [base] nếu không cần làm gì.
  static Future<ui.Image> render({
    required ui.Image base,
    required List<FaceGeometry> faces,
    required Beauty beauty,
    required Makeup makeup,
  }) async {
    final w = base.width.toDouble(), h = base.height.toDouble();
    final needsWarp = beauty.needsWarp && faces.isNotEmpty;
    final needsFace = faces.isNotEmpty && (beauty.needsFaceMask || !makeup.isIdentity);
    if (!needsWarp && !needsFace) return base;

    // 1) Warp.
    ui.Image warped = base;
    var warpedFaces = faces;
    bool disposeWarped = false;
    if (needsWarp) {
      final field = WarpField.fromBeauty(beauty, faces);
      final mesh = WarpMesh.build(field, w, h, cellPx: math.max(8, w / 56));
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF000000));
      final vertices = ui.Vertices.raw(
        ui.VertexMode.triangles,
        mesh.positions,
        textureCoordinates: mesh.textureCoords,
        indices: mesh.indices,
      );
      final paint = Paint()
        ..shader = ui.ImageShader(base, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage)
        ..filterQuality = FilterQuality.medium
        ..isAntiAlias = false;
      canvas.drawVertices(vertices, BlendMode.srcOver, paint);
      vertices.dispose();
      final pic = recorder.endRecording();
      warped = await pic.toImage(base.width, base.height);
      pic.dispose();
      disposeWarped = true;
      // Điểm mặt đi theo cùng trường biến dạng để trang điểm nằm đúng chỗ.
      warpedFaces = [for (final f in faces) _mapFace(f, field)];
    }

    if (!needsFace) return warped;

    // 2) Sửa cục bộ + trang điểm.
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImage(warped, Offset.zero, Paint());
    for (final f in warpedFaces) {
      _retouch(canvas, warped, f, beauty);
      _makeup(canvas, f, makeup);
    }
    final pic = recorder.endRecording();
    final out = await pic.toImage(base.width, base.height);
    pic.dispose();
    if (disposeWarped) warped.dispose();
    return out;
  }

  static FaceGeometry _mapFace(FaceGeometry f, WarpField field) => FaceGeometry(
    contours: {
      for (final e in f.contours.entries) e.key: [for (final p in e.value) field.map(p)],
    },
    box: f.box,
    rollDegrees: f.rollDegrees,
  );

  static Path _poly(List<Pt> pts, {bool close = true}) {
    final path = Path();
    if (pts.isEmpty) return path;
    path.moveTo(pts.first.x, pts.first.y);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].x, pts[i].y);
    }
    if (close) path.close();
    return path;
  }

  /// Đường mượt qua các điểm (Catmull-Rom).
  static Path _smooth(List<Pt> pts, {bool close = true}) {
    if (pts.length < 3) return _poly(pts, close: close);
    final path = Path()..moveTo(pts[0].x, pts[0].y);
    final n = pts.length;
    final count = close ? n : n - 1;
    for (var i = 0; i < count; i++) {
      final p0 = pts[(i - 1 + n) % n], p1 = pts[i], p2 = pts[(i + 1) % n], p3 = pts[(i + 2) % n];
      if (!close && i == 0) {
        _curveSeg(path, p1, p1, p2, p3);
      } else if (!close && i == n - 2) {
        _curveSeg(path, p0, p1, p2, p2);
      } else {
        _curveSeg(path, p0, p1, p2, p3);
      }
    }
    if (close) path.close();
    return path;
  }

  static void _curveSeg(Path path, Pt p0, Pt p1, Pt p2, Pt p3) {
    final c1 = Pt(p1.x + (p2.x - p0.x) / 6, p1.y + (p2.y - p0.y) / 6);
    final c2 = Pt(p2.x - (p3.x - p1.x) / 6, p2.y - (p3.y - p1.y) / 6);
    path.cubicTo(c1.x, c1.y, c2.x, c2.y, p2.x, p2.y);
  }

  static Path _ellipse(Pt c, double rx, double ry) =>
      Path()..addOval(Rect.fromCenter(center: Offset(c.x, c.y), width: rx * 2, height: ry * 2));

  // --------------------------------------------------------------- sửa cục bộ

  static void _retouch(Canvas canvas, ui.Image img, FaceGeometry f, Beauty b) {
    final ew = f.eyeWidth;
    // Trắng răng: giảm vàng, sáng lên trong khoảng miệng.
    if (b.teethWhiten > 0) {
      final inner = f.mouthInnerPolygon();
      if (inner.length >= 6) {
        final k = b.teethWhiten / 100;
        canvas.save();
        canvas.clipPath(_smooth(inner));
        canvas.drawImage(
          img,
          Offset.zero,
          Paint()..colorFilter = ColorFilter.matrix(_matrix(saturation: 1 - 0.7 * k, brightness: 0.12 * k, blueBoost: 0.06 * k)),
        );
        canvas.restore();
      }
    }
    // Sáng mắt: tăng tương phản/sáng trong lòng mắt.
    if (b.eyeBright > 0) {
      final k = b.eyeBright / 100;
      for (final left in [true, false]) {
        final poly = f.eyePolygon(left: left);
        if (poly.length < 6) continue;
        canvas.save();
        canvas.clipPath(_smooth(poly));
        canvas.drawImage(img, Offset.zero, Paint()..colorFilter = ColorFilter.matrix(_matrix(contrast: 1 + 0.35 * k, brightness: 0.1 * k)));
        canvas.restore();
      }
    }
    // Quầng thâm: làm mờ + sáng nhẹ vùng dưới mắt, mép mềm.
    if (b.darkCircles > 0) {
      final k = b.darkCircles / 100;
      for (final eye in [f.leftEye, f.rightEye]) {
        final c = Pt(eye.x, eye.y + ew * 0.42);
        final region = _ellipse(c, ew * 0.62, ew * 0.26);
        canvas.saveLayer(region.getBounds().inflate(ew * 0.3), Paint());
        canvas.drawImage(
          img,
          Offset.zero,
          Paint()
            ..imageFilter = ui.ImageFilter.blur(sigmaX: ew * 0.12, sigmaY: ew * 0.12)
            ..colorFilter = ColorFilter.matrix(_matrix(brightness: 0.06 * k, saturation: 0.85)),
        );
        // Mặt nạ mềm: giữ phần trong ê-líp theo gradient.
        canvas.drawPath(
          region,
          Paint()
            ..blendMode = BlendMode.dstIn
            ..shader = ui.Gradient.radial(
              Offset(c.x, c.y),
              ew * 0.62,
              [Color.fromRGBO(0, 0, 0, 0.85 * k), const Color(0x00000000)],
              const [0.45, 1.0],
              TileMode.clamp,
              Matrix4.diagonal3Values(1, 0.42, 1).storage,
              Offset(c.x, c.y),
            ),
        );
        canvas.restore();
      }
    }
  }

  static List<double> _matrix({double saturation = 1, double brightness = 0, double contrast = 1, double blueBoost = 0}) {
    const lr = 0.2126, lg = 0.7152, lb = 0.0722;
    final s = saturation;
    final sr = (1 - s) * lr, sg = (1 - s) * lg, sb = (1 - s) * lb;
    final t = (1 - contrast) / 2 * 255 + brightness * 255;
    return [
      (sr + s) * contrast,
      sg * contrast,
      sb * contrast,
      0,
      t,
      sr * contrast,
      (sg + s) * contrast,
      sb * contrast,
      0,
      t,
      sr * contrast,
      sg * contrast,
      (sb + s) * contrast,
      0,
      t + blueBoost * 255,
      0,
      0,
      0,
      1,
      0,
    ];
  }

  // ----------------------------------------------------------------- trang điểm

  static void _makeup(Canvas canvas, FaceGeometry f, Makeup m) {
    final ew = f.eyeWidth;
    final blurSmall = MaskFilter.blur(BlurStyle.normal, ew * 0.05);
    final blurMid = MaskFilter.blur(BlurStyle.normal, ew * 0.18);

    // Son môi.
    if (m.lipAmount > 0) {
      final upper = f.upperLipPolygon(), lower = f.lowerLipPolygon();
      if (upper.length >= 6 && lower.length >= 6) {
        final k = m.lipAmount / 100;
        final color = Color(m.lipColor);
        final lips = Path()
          ..addPath(_smooth(upper), Offset.zero)
          ..addPath(_smooth(lower), Offset.zero);
        canvas.drawPath(
          lips,
          Paint()
            ..color = color.withValues(alpha: 0.75 * k)
            ..blendMode = BlendMode.multiply
            ..maskFilter = blurSmall,
        );
        if (m.lipStyle == 1) {
          // Bóng: điểm sáng mềm ở giữa môi dưới.
          final c = f.mouthCenter;
          canvas.drawPath(
            lips,
            Paint()
              ..blendMode = BlendMode.screen
              ..maskFilter = blurMid
              ..shader = ui.Gradient.radial(Offset(c.x, c.y + f.mouthWidth * 0.12), f.mouthWidth * 0.3, [
                Color.fromRGBO(255, 255, 255, 0.5 * k),
                const Color(0x00FFFFFF),
              ]),
          );
        } else if (m.lipStyle == 2) {
          // Nhoè ombré: đậm trong, nhạt ngoài.
          final c = f.mouthCenter;
          canvas.drawPath(
            lips,
            Paint()
              ..blendMode = BlendMode.multiply
              ..maskFilter = blurMid
              ..shader = ui.Gradient.radial(Offset(c.x, c.y), f.mouthWidth * 0.5, [
                color.withValues(alpha: 0.5 * k),
                color.withValues(alpha: 0),
              ]),
          );
        }
      }
    }

    // Má hồng.
    if (m.blushAmount > 0) {
      final k = m.blushAmount / 100;
      final color = Color(m.blushColor);
      for (final cheek in [f.leftCheek, f.rightCheek]) {
        final c = Pt(cheek.x, cheek.y + ew * 0.1);
        canvas.drawCircle(
          Offset(c.x, c.y),
          ew * 0.95,
          Paint()
            ..blendMode = BlendMode.softLight
            ..shader = ui.Gradient.radial(
              Offset(c.x, c.y),
              ew * 0.95,
              [color.withValues(alpha: 0.9 * k), color.withValues(alpha: 0)],
              const [0.0, 1.0],
            ),
        );
        canvas.drawCircle(
          Offset(c.x, c.y),
          ew * 0.7,
          Paint()
            ..blendMode = BlendMode.multiply
            ..shader = ui.Gradient.radial(Offset(c.x, c.y), ew * 0.7, [color.withValues(alpha: 0.35 * k), color.withValues(alpha: 0)]),
        );
      }
    }

    // Phấn mắt: vùng trên mí mắt, mềm.
    if (m.eyeshadowAmount > 0) {
      final k = m.eyeshadowAmount / 100;
      final color = Color(m.eyeshadowColor);
      for (final left in [true, false]) {
        final poly = f.eyePolygon(left: left);
        if (poly.length < 6) continue;
        final b = boundsOf(poly);
        final cx = (b[0] + b[2]) / 2, top = b[1];
        final lid = Path()..addOval(Rect.fromCenter(center: Offset(cx, top - ew * 0.12), width: ew * 1.5, height: ew * 0.62));
        canvas.save();
        // Không tô vào trong mắt.
        canvas.clipPath(Path.combine(PathOperation.difference, lid, _smooth(poly)));
        canvas.drawPath(
          lid,
          Paint()
            ..blendMode = BlendMode.multiply
            ..maskFilter = blurMid
            ..shader = ui.Gradient.radial(Offset(cx, top), ew * 0.8, [color.withValues(alpha: 0.7 * k), color.withValues(alpha: 0)]),
        );
        canvas.restore();
      }
    }

    // Kẻ mắt: nét dọc mí trên, dày dần ra đuôi mắt.
    if (m.eyelinerAmount > 0) {
      final k = m.eyelinerAmount / 100;
      final color = Color(m.eyelinerColor);
      for (final left in [true, false]) {
        final poly = f.eyePolygon(left: left);
        if (poly.length < 8) continue;
        final top = _upperEyelid(poly);
        if (top.length < 3) continue;
        final path = _smooth(top, close: false);
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = ew * 0.05 * (0.6 + 0.8 * k)
            ..strokeCap = StrokeCap.round
            ..color = color.withValues(alpha: 0.9 * k)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, ew * 0.012),
        );
        // Đuôi mắt kéo dài ra ngoài.
        final outer = left ? top.first : top.last;
        final dir = left ? -1.0 : 1.0;
        canvas.drawLine(
          Offset(outer.x, outer.y),
          Offset(outer.x + dir * ew * 0.18 * k, outer.y - ew * 0.08 * k),
          Paint()
            ..strokeWidth = ew * 0.04 * (0.6 + 0.8 * k)
            ..strokeCap = StrokeCap.round
            ..color = color.withValues(alpha: 0.9 * k),
        );
      }
    }

    // Lông mày: tô đậm trong đa giác lông mày.
    if (m.browAmount > 0) {
      final k = m.browAmount / 100;
      final color = Color(m.browColor);
      for (final left in [true, false]) {
        final poly = f.browPolygon(left: left);
        if (poly.length < 6) continue;
        canvas.drawPath(
          _smooth(poly),
          Paint()
            ..color = color.withValues(alpha: 0.55 * k)
            ..blendMode = BlendMode.multiply
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, ew * 0.04),
        );
      }
    }

    // Tạo khối: tối hai bên hàm và cánh mũi.
    if (m.contourAmount > 0) {
      final k = m.contourAmount / 100;
      const shade = Color(0xFF7A5A48);
      for (final side in [-1.0, 1.0]) {
        final y0 = f.noseTip.y - f.faceHeight * 0.02, y1 = f.chin.y - f.faceHeight * 0.05;
        final e0 = f.ovalEdgesAt(y0), e1 = f.ovalEdgesAt(y1);
        if (e0 == null || e1 == null) continue;
        final x0 = side < 0 ? e0.$1 : e0.$2, x1 = side < 0 ? e1.$1 : e1.$2;
        final path = Path()
          ..moveTo(x0, y0)
          ..lineTo(x1, y1);
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = f.faceWidth * 0.14
            ..strokeCap = StrokeCap.round
            ..blendMode = BlendMode.multiply
            ..color = shade.withValues(alpha: 0.35 * k)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, f.faceWidth * 0.08),
        );
      }
    }

    // Bắt sáng: sống mũi, đỉnh gò má, cung mày.
    if (m.highlightAmount > 0) {
      final k = m.highlightAmount / 100;
      final paint = Paint()
        ..blendMode = BlendMode.softLight
        ..color = Color.fromRGBO(255, 250, 240, 0.7 * k)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, ew * 0.2);
      canvas.drawLine(
        Offset(f.noseTop.x, f.noseTop.y),
        Offset(f.noseTip.x, f.noseTip.y - ew * 0.15),
        Paint()
          ..blendMode = BlendMode.softLight
          ..color = Color.fromRGBO(255, 250, 240, 0.7 * k)
          ..strokeWidth = ew * 0.22
          ..strokeCap = StrokeCap.round
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, ew * 0.15),
      );
      for (final cheek in [f.leftCheek, f.rightCheek]) {
        canvas.drawOval(Rect.fromCenter(center: Offset(cheek.x, cheek.y - ew * 0.25), width: ew * 1.1, height: ew * 0.45), paint);
      }
    }
  }

  /// Nửa trên của viền mắt (từ khoé ngoài tới khoé trong, đi qua mí trên).
  static List<Pt> _upperEyelid(List<Pt> poly) {
    final b = boundsOf(poly);
    final midY = (b[1] + b[3]) / 2;
    final top = poly.where((p) => p.y <= midY + (b[3] - b[1]) * 0.1).toList()..sort((a, c) => a.x.compareTo(c.x));
    return top;
  }
}
