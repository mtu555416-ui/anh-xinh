/// Đường cong tông màu: nội suy đơn điệu qua các điểm điều khiển, xuất bảng 256.
library;

import 'dart:typed_data';

import 'recipe.dart';

/// Nội suy Fritsch–Carlson: mượt như spline nhưng không vượt quá các điểm,
/// nên đường cong không bao giờ "gợn sóng" giữa hai điểm người dùng đặt.
class MonotoneCurve {
  MonotoneCurve(List<CurvePoint> points) {
    final pts = [...points]..sort((a, b) => a.x.compareTo(b.x));
    _x = [for (final p in pts) p.x.clamp(0.0, 1.0)];
    _y = [for (final p in pts) p.y.clamp(0.0, 1.0)];
    final n = _x.length;
    _m = List<double>.filled(n, 0);
    if (n == 1) return;
    final d = List<double>.filled(n - 1, 0);
    for (var i = 0; i < n - 1; i++) {
      final h = _x[i + 1] - _x[i];
      d[i] = h <= 1e-9 ? 0 : (_y[i + 1] - _y[i]) / h;
    }
    _m[0] = d[0];
    _m[n - 1] = d[n - 2];
    for (var i = 1; i < n - 1; i++) {
      _m[i] = d[i - 1] * d[i] <= 0 ? 0 : (d[i - 1] + d[i]) / 2;
    }
    for (var i = 0; i < n - 1; i++) {
      if (d[i] == 0) {
        _m[i] = 0;
        _m[i + 1] = 0;
        continue;
      }
      final a = _m[i] / d[i];
      final b = _m[i + 1] / d[i];
      final s = a * a + b * b;
      if (s > 9) {
        final t = 3 / (s <= 0 ? 1 : _sqrt(s));
        _m[i] = t * a * d[i];
        _m[i + 1] = t * b * d[i];
      }
    }
  }

  late final List<double> _x;
  late final List<double> _y;
  late final List<double> _m;

  static double _sqrt(double v) {
    // Newton đơn giản để không kéo dart:math vào file nhỏ này.
    var r = v;
    for (var i = 0; i < 30; i++) {
      r = 0.5 * (r + v / r);
    }
    return r;
  }

  double evaluate(double x) {
    final n = _x.length;
    if (n == 0) return x;
    if (n == 1) return _y[0];
    if (x <= _x[0]) return _y[0];
    if (x >= _x[n - 1]) return _y[n - 1];
    var lo = 0, hi = n - 1;
    while (hi - lo > 1) {
      final mid = (lo + hi) >> 1;
      if (_x[mid] <= x) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final h = _x[hi] - _x[lo];
    if (h <= 1e-9) return _y[lo];
    final t = (x - _x[lo]) / h;
    final t2 = t * t, t3 = t2 * t;
    final h00 = 2 * t3 - 3 * t2 + 1;
    final h10 = t3 - 2 * t2 + t;
    final h01 = -2 * t3 + 3 * t2;
    final h11 = t3 - t2;
    return (h00 * _y[lo] + h10 * h * _m[lo] + h01 * _y[hi] + h11 * h * _m[hi]).clamp(0.0, 1.0);
  }

  /// Bảng 256 giá trị 0..255.
  Uint8List toTable() {
    final out = Uint8List(256);
    for (var i = 0; i < 256; i++) {
      out[i] = (evaluate(i / 255) * 255).round().clamp(0, 255);
    }
    return out;
  }
}

/// Bảng tra 256×1 RGBA cho shader: R/G/B là từng kênh đã ghép với kênh tổng,
/// A chứa kênh tổng riêng (để dùng cho mục đích khác nếu cần).
Uint8List buildCurveTexture(List<List<CurvePoint>> curves) {
  final master = MonotoneCurve(curves[0]);
  final r = MonotoneCurve(curves[1]);
  final g = MonotoneCurve(curves[2]);
  final b = MonotoneCurve(curves[3]);
  final out = Uint8List(256 * 4);
  for (var i = 0; i < 256; i++) {
    final x = i / 255;
    final m = master.evaluate(x);
    out[i * 4] = (r.evaluate(m) * 255).round().clamp(0, 255);
    out[i * 4 + 1] = (g.evaluate(m) * 255).round().clamp(0, 255);
    out[i * 4 + 2] = (b.evaluate(m) * 255).round().clamp(0, 255);
    out[i * 4 + 3] = (m * 255).round().clamp(0, 255);
  }
  return out;
}

/// Thêm hoặc di chuyển điểm trên đường cong, giữ thứ tự x và hai điểm đầu/cuối.
List<CurvePoint> curveWithPoint(List<CurvePoint> curve, int index, double x, double y) {
  final pts = [...curve];
  final isEnd = index == 0 || index == pts.length - 1;
  final nx = isEnd ? pts[index].x : x.clamp(pts[index - 1].x + 0.02, pts[index + 1].x - 0.02);
  pts[index] = CurvePoint(nx.clamp(0.0, 1.0), y.clamp(0.0, 1.0));
  return pts;
}

/// Chèn điểm mới tại x; trả chỉ số của điểm vừa thêm.
(List<CurvePoint>, int) curveInsert(List<CurvePoint> curve, double x) {
  final pts = [...curve];
  var i = 1;
  while (i < pts.length && pts[i].x < x) {
    i++;
  }
  final y = MonotoneCurve(curve).evaluate(x);
  pts.insert(i, CurvePoint(x, y));
  return (pts, i);
}
