/// Tạo hình khuôn mặt bằng lưới biến dạng (mesh warp), thuần Dart.
///
/// Mỗi tham số làm đẹp sinh ra một hoặc vài "phép đẩy" cục bộ. Tổng các phép
/// đẩy cho biết mỗi điểm ảnh gốc dịch đi đâu; lưới tam giác phủ cả ảnh được
/// dịch theo rồi vẽ bằng `Canvas.drawVertices` (GPU), cả xem trước lẫn xuất.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'face.dart';
import 'recipe.dart';

/// Hàm suy giảm mượt: 1 ở tâm, 0 tại mép, đạo hàm 0 ở cả hai đầu.
double falloff(double t) {
  if (t >= 1) return 0;
  if (t <= 0) return 1;
  final u = 1 - t * t;
  return u * u;
}

abstract class WarpOp {
  Pt delta(Pt p);
}

/// Phóng/thu quanh một tâm: k > 0 phóng, k < 0 thu.
class RadialScaleOp implements WarpOp {
  RadialScaleOp(this.center, this.radius, this.k);
  final Pt center;
  final double radius;
  final double k;

  @override
  Pt delta(Pt p) {
    final d = p - center;
    final t = d.length / radius;
    if (t >= 1) return const Pt(0, 0);
    return d * (k * falloff(t));
  }
}

/// Co giãn theo từng trục trong một ê-líp.
class EllipseScaleOp implements WarpOp {
  EllipseScaleOp(this.center, this.rx, this.ry, this.kx, this.ky, {this.angle = 0});
  final Pt center;
  final double rx;
  final double ry;
  final double kx;
  final double ky;
  final double angle;

  @override
  Pt delta(Pt p) {
    final d = p - center;
    final c = math.cos(angle), s = math.sin(angle);
    final lx = d.x * c + d.y * s;
    final ly = -d.x * s + d.y * c;
    final t = math.sqrt((lx * lx) / (rx * rx) + (ly * ly) / (ry * ry));
    if (t >= 1) return const Pt(0, 0);
    final f = falloff(t);
    final ox = lx * kx * f, oy = ly * ky * f;
    return Pt(ox * c - oy * s, ox * s + oy * c);
  }
}

/// Đẩy mọi điểm trong vùng tròn theo một véc-tơ (như công cụ liquify).
class PushOp implements WarpOp {
  PushOp(this.center, this.radius, this.vector);
  final Pt center;
  final double radius;
  final Pt vector;

  @override
  Pt delta(Pt p) {
    final t = (p - center).length / radius;
    if (t >= 1) return const Pt(0, 0);
    return vector * falloff(t);
  }
}

/// Gọn mặt: kéo hai mép hàm vào giữa, mạnh nhất ngang miệng, tắt dần lên mắt.
class FaceSlimOp implements WarpOp {
  FaceSlimOp(this.face, this.strength);
  final FaceGeometry face;

  /// Dương là gọn, âm là nở.
  final double strength;

  @override
  Pt delta(Pt p) {
    final eyeY = face.eyeMid.y;
    final chinY = face.chin.y;
    if (p.y < eyeY - face.faceHeight * 0.05 || p.y > chinY + face.faceHeight * 0.2) return const Pt(0, 0);
    final edges = face.ovalEdgesAt(p.y.clamp(eyeY, chinY - 1));
    if (edges == null) return const Pt(0, 0);
    final sigma = face.faceWidth * 0.2;
    final cx = face.faceCenter.x;
    // Trọng số dọc: 0 ở mắt, 1 từ ngang mũi xuống cằm.
    final v = ((p.y - eyeY) / (face.noseTip.y - eyeY)).clamp(0.0, 1.0);
    final vw = v * v * (3 - 2 * v);
    final maxShift = strength * face.faceWidth * 0.045;
    double near(double edge) {
      final d = (p.x - edge) / sigma;
      return math.exp(-d * d);
    }

    var dx = 0.0;
    if (p.x < cx) {
      dx += near(edges.$1) * maxShift;
    } else {
      dx -= near(edges.$2) * maxShift;
    }
    // Phần dưới cằm cũng gọn theo để đường viền không gãy.
    final belowChin = p.y > chinY ? falloff((p.y - chinY) / (face.faceHeight * 0.2)) : 1.0;
    return Pt(dx * vw * belowChin, 0);
  }
}

/// Toàn bộ trường biến dạng của một ảnh.
class WarpField {
  WarpField(this.ops);
  final List<WarpOp> ops;

  bool get isEmpty => ops.isEmpty;

  Pt map(Pt p) {
    var out = p;
    for (final op in ops) {
      out = out + op.delta(p);
    }
    return out;
  }

  /// Từ tham số làm đẹp sinh ra các phép đẩy cho mọi khuôn mặt.
  static WarpField fromBeauty(Beauty b, List<FaceGeometry> faces) {
    final ops = <WarpOp>[];
    for (final f in faces) {
      _opsForFace(b, f, ops);
    }
    return WarpField(ops);
  }

  static void _opsForFace(Beauty b, FaceGeometry f, List<WarpOp> ops) {
    double s(double v) => v / 100;
    final fw = f.faceWidth;
    final fh = f.faceHeight;
    final ew = f.eyeWidth;

    if (b.faceSlim != 0) ops.add(FaceSlimOp(f, s(b.faceSlim)));
    if (b.jaw != 0) {
      // Góc hàm: điểm trên viền ở ngang miệng.
      final e = f.ovalEdgesAt(f.mouthCenter.y);
      if (e != null) {
        final k = -s(b.jaw) * fw * 0.05;
        ops.add(PushOp(Pt(e.$1, f.mouthCenter.y), fw * 0.28, Pt(-k, 0)));
        ops.add(PushOp(Pt(e.$2, f.mouthCenter.y), fw * 0.28, Pt(k, 0)));
      }
    }
    if (b.cheekbone != 0) {
      final k = -s(b.cheekbone) * fw * 0.04;
      final e = f.ovalEdgesAt(f.noseTip.y - fh * 0.05);
      if (e != null) {
        ops.add(PushOp(Pt(e.$1, f.noseTip.y - fh * 0.05), fw * 0.22, Pt(-k, 0)));
        ops.add(PushOp(Pt(e.$2, f.noseTip.y - fh * 0.05), fw * 0.22, Pt(k, 0)));
      }
    }
    if (b.chinLength != 0) {
      ops.add(PushOp(f.chin, fw * 0.4, Pt(0, s(b.chinLength) * fh * 0.06)));
    }
    if (b.chinWidth != 0) {
      ops.add(EllipseScaleOp(Pt(f.chin.x, f.chin.y - fh * 0.06), fw * 0.42, fh * 0.2, s(b.chinWidth) * 0.18, 0));
    }
    if (b.forehead != 0) {
      ops.add(PushOp(f.foreheadTop, fw * 0.55, Pt(0, -s(b.forehead) * fh * 0.06)));
    }
    if (b.headSize != 0) {
      ops.add(RadialScaleOp(f.faceCenter, fh * 1.0, s(b.headSize) * 0.08));
    }
    if (b.eyeSize != 0) {
      ops.add(RadialScaleOp(f.leftEye, ew * 1.25, s(b.eyeSize) * 0.22));
      ops.add(RadialScaleOp(f.rightEye, ew * 1.25, s(b.eyeSize) * 0.22));
    }
    if (b.eyeDistance != 0) {
      final k = s(b.eyeDistance) * ew * 0.18;
      ops.add(PushOp(f.leftEye, ew * 1.4, Pt(-k, 0)));
      ops.add(PushOp(f.rightEye, ew * 1.4, Pt(k, 0)));
    }
    if (b.eyeTilt != 0) {
      final k = -s(b.eyeTilt) * ew * 0.15;
      ops.add(PushOp(Pt(f.leftEye.x - ew * 0.5, f.leftEye.y), ew * 0.7, Pt(0, k)));
      ops.add(PushOp(Pt(f.rightEye.x + ew * 0.5, f.rightEye.y), ew * 0.7, Pt(0, k)));
    }
    if (b.noseWidth != 0) {
      ops.add(EllipseScaleOp(f.noseTip, fw * 0.2, fh * 0.12, -s(b.noseWidth) * 0.22, 0));
    }
    if (b.noseBridge != 0) {
      final mid = f.noseTop.lerp(f.noseTip, 0.5);
      ops.add(EllipseScaleOp(mid, fw * 0.14, fh * 0.22, -s(b.noseBridge) * 0.2, 0));
    }
    if (b.noseLength != 0) {
      ops.add(PushOp(f.noseTip, fw * 0.22, Pt(0, s(b.noseLength) * fh * 0.04)));
    }
    if (b.mouthSize != 0) {
      ops.add(RadialScaleOp(f.mouthCenter, f.mouthWidth * 0.9, s(b.mouthSize) * 0.2));
    }
    if (b.lipThickness != 0) {
      ops.add(EllipseScaleOp(f.mouthCenter, f.mouthWidth * 0.8, f.mouthWidth * 0.4, 0, s(b.lipThickness) * 0.25));
    }
    if (b.smile != 0) {
      final k = s(b.smile) * f.mouthWidth * 0.12;
      ops.add(PushOp(f.mouthLeft, f.mouthWidth * 0.45, Pt(-k * 0.4, -k)));
      ops.add(PushOp(f.mouthRight, f.mouthWidth * 0.45, Pt(k * 0.4, -k)));
    }
  }
}

/// Lưới tam giác phủ ảnh, đã biến dạng.
class WarpMesh {
  WarpMesh._(this.cols, this.rows, this.positions, this.textureCoords, this.indices);

  final int cols;
  final int rows;

  /// Toạ độ đích (điểm ảnh), xen kẽ x, y.
  final Float32List positions;

  /// Toạ độ nguồn (điểm ảnh), xen kẽ x, y.
  final Float32List textureCoords;
  final Uint16List indices;

  /// Dựng lưới cho ảnh [width]×[height]; [cellPx] là cỡ ô mong muốn.
  static WarpMesh build(WarpField field, double width, double height, {double cellPx = 24}) {
    final cols = math.max(2, (width / cellPx).ceil());
    final rows = math.max(2, (height / cellPx).ceil());
    final n = (cols + 1) * (rows + 1);
    final pos = Float32List(n * 2);
    final tex = Float32List(n * 2);
    var i = 0;
    for (var r = 0; r <= rows; r++) {
      for (var c = 0; c <= cols; c++) {
        final x = width * c / cols, y = height * r / rows;
        final src = Pt(x, y);
        // Điểm trên mép ảnh không dịch, để không lộ viền trống.
        final onEdge = c == 0 || r == 0 || c == cols || r == rows;
        final dst = onEdge ? src : field.map(src);
        tex[i] = x;
        tex[i + 1] = y;
        pos[i] = dst.x;
        pos[i + 1] = dst.y;
        i += 2;
      }
    }
    final idx = Uint16List(cols * rows * 6);
    var k = 0;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final a = r * (cols + 1) + c;
        final b = a + 1;
        final d = a + cols + 1;
        final e = d + 1;
        idx[k++] = a;
        idx[k++] = b;
        idx[k++] = d;
        idx[k++] = b;
        idx[k++] = e;
        idx[k++] = d;
      }
    }
    return WarpMesh._(cols, rows, pos, tex, idx);
  }
}
