/// Xoá vật thể / xoá mụn: lấp vùng được tô bằng màu xung quanh, thuần Dart.
///
/// Thuật toán: kim tự tháp đa phân giải. Ở mức thô, vùng cần lấp được khuếch
/// tán từ biên vào trong tới khi ổn định; kết quả làm giá trị khởi tạo cho
/// mức mịn hơn, rồi khuếch tán tiếp vài vòng để lấy lại chi tiết biên. Cuối
/// cùng trộn hạt từ vùng lân cận để chỗ lấp không bị "nhựa".
///
/// Hợp với mụn, nốt ruồi, dây điện, chữ nhỏ, người ở xa. Vùng lớn và nhiều
/// họa tiết cần mô hình AI (xem `GenerativeService`).
library;

import 'dart:math' as math;
import 'dart:typed_data';

/// Ảnh RGBA và mặt nạ (255 = cần lấp). Trả ảnh RGBA mới cùng kích thước.
Uint8List inpaintRgba(Uint8List rgba, Uint8List mask, int width, int height, {int seed = 7}) {
  if (rgba.length != width * height * 4 || mask.length != width * height) {
    throw ArgumentError('Kích thước ảnh và mặt nạ không khớp.');
  }
  // Hộp bao vùng mặt nạ (nới thêm lề) để chỉ xử lý phần cần thiết.
  var l = width, t = height, r = -1, b = -1;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      if (mask[y * width + x] > 127) {
        if (x < l) l = x;
        if (x > r) r = x;
        if (y < t) t = y;
        if (y > b) b = y;
      }
    }
  }
  if (r < 0) return Uint8List.fromList(rgba);
  final pad = math.max(16, math.max(r - l, b - t) ~/ 2);
  l = math.max(0, l - pad);
  t = math.max(0, t - pad);
  r = math.min(width - 1, r + pad);
  b = math.min(height - 1, b + pad);
  final w = r - l + 1, h = b - t + 1;

  // Cắt vùng làm việc sang số thực.
  final img = Float32List(w * h * 3);
  final m = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final si = ((t + y) * width + (l + x));
      final di = y * w + x;
      img[di * 3] = rgba[si * 4].toDouble();
      img[di * 3 + 1] = rgba[si * 4 + 1].toDouble();
      img[di * 3 + 2] = rgba[si * 4 + 2].toDouble();
      m[di] = mask[si] > 127 ? 1 : 0;
    }
  }

  final filled = _pyramidFill(img, m, w, h);
  _addGrain(filled, img, m, w, h, seed);

  final out = Uint8List.fromList(rgba);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final di = y * w + x;
      if (m[di] == 0) continue;
      final si = ((t + y) * width + (l + x)) * 4;
      out[si] = filled[di * 3].round().clamp(0, 255);
      out[si + 1] = filled[di * 3 + 1].round().clamp(0, 255);
      out[si + 2] = filled[di * 3 + 2].round().clamp(0, 255);
    }
  }
  return out;
}

Float32List _pyramidFill(Float32List img, Uint8List mask, int w, int h) {
  if (w <= 8 || h <= 8) {
    final out = Float32List.fromList(img);
    _diffuse(out, mask, w, h, 200);
    return out;
  }
  // Xuống một mức.
  final w2 = (w + 1) ~/ 2, h2 = (h + 1) ~/ 2;
  final img2 = Float32List(w2 * h2 * 3);
  final m2 = Uint8List(w2 * h2);
  for (var y = 0; y < h2; y++) {
    for (var x = 0; x < w2; x++) {
      var n = 0, nm = 0;
      final acc = [0.0, 0.0, 0.0];
      for (var dy = 0; dy < 2; dy++) {
        for (var dx = 0; dx < 2; dx++) {
          final sx = math.min(w - 1, x * 2 + dx), sy = math.min(h - 1, y * 2 + dy);
          final si = sy * w + sx;
          if (mask[si] == 0) {
            acc[0] += img[si * 3];
            acc[1] += img[si * 3 + 1];
            acc[2] += img[si * 3 + 2];
            n++;
          } else {
            nm++;
          }
        }
      }
      final di = y * w2 + x;
      if (n > 0) {
        img2[di * 3] = acc[0] / n;
        img2[di * 3 + 1] = acc[1] / n;
        img2[di * 3 + 2] = acc[2] / n;
      }
      // Ô chỉ có điểm mặt nạ thì vẫn cần lấp ở mức thô.
      m2[di] = nm == 4 ? 1 : 0;
    }
  }
  final coarse = _pyramidFill(img2, m2, w2, h2);
  // Lên lại: điểm mặt nạ lấy giá trị thô (nội suy song tuyến), điểm ngoài giữ gốc.
  final out = Float32List.fromList(img);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final di = y * w + x;
      if (mask[di] == 0) continue;
      final fx = (x - 0.5) / 2, fy = (y - 0.5) / 2;
      final x0 = fx.floor().clamp(0, w2 - 1), y0 = fy.floor().clamp(0, h2 - 1);
      final x1 = math.min(w2 - 1, x0 + 1), y1 = math.min(h2 - 1, y0 + 1);
      final tx = (fx - x0).clamp(0.0, 1.0), ty = (fy - y0).clamp(0.0, 1.0);
      for (var c = 0; c < 3; c++) {
        final a = coarse[(y0 * w2 + x0) * 3 + c], bb = coarse[(y0 * w2 + x1) * 3 + c];
        final cc = coarse[(y1 * w2 + x0) * 3 + c], d = coarse[(y1 * w2 + x1) * 3 + c];
        out[di * 3 + c] = (a * (1 - tx) + bb * tx) * (1 - ty) + (cc * (1 - tx) + d * tx) * ty;
      }
    }
  }
  _diffuse(out, mask, w, h, 12);
  return out;
}

/// Khuếch tán: mỗi điểm mặt nạ lấy trung bình 4 láng giềng, lặp [iterations] lần.
void _diffuse(Float32List img, Uint8List mask, int w, int h, int iterations) {
  final idx = <int>[];
  for (var i = 0; i < w * h; i++) {
    if (mask[i] == 1) idx.add(i);
  }
  if (idx.isEmpty) return;
  final tmp = Float32List(idx.length * 3);
  for (var it = 0; it < iterations; it++) {
    for (var k = 0; k < idx.length; k++) {
      final i = idx[k];
      final x = i % w, y = i ~/ w;
      var n = 0;
      double r = 0, g = 0, b = 0;
      void add(int j) {
        r += img[j * 3];
        g += img[j * 3 + 1];
        b += img[j * 3 + 2];
        n++;
      }

      if (x > 0) add(i - 1);
      if (x < w - 1) add(i + 1);
      if (y > 0) add(i - w);
      if (y < h - 1) add(i + w);
      tmp[k * 3] = r / n;
      tmp[k * 3 + 1] = g / n;
      tmp[k * 3 + 2] = b / n;
    }
    for (var k = 0; k < idx.length; k++) {
      final i = idx[k];
      img[i * 3] = tmp[k * 3];
      img[i * 3 + 1] = tmp[k * 3 + 1];
      img[i * 3 + 2] = tmp[k * 3 + 2];
    }
  }
}

/// Lấy "hạt" (chênh lệch so với trung bình cục bộ) từ các điểm ngoài mặt nạ
/// gần đó và cộng vào vùng đã lấp để bề mặt có cùng độ nhám với xung quanh.
void _addGrain(Float32List filled, Float32List original, Uint8List mask, int w, int h, int seed) {
  final rnd = math.Random(seed);
  final donors = <int>[];
  for (var i = 0; i < w * h; i++) {
    if (mask[i] == 0) donors.add(i);
  }
  if (donors.length < 16) return;
  double localMean(Float32List src, int i, int c) {
    final x = i % w, y = i ~/ w;
    var n = 0;
    var s = 0.0;
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        final xx = x + dx, yy = y + dy;
        if (xx < 0 || yy < 0 || xx >= w || yy >= h) continue;
        s += src[(yy * w + xx) * 3 + c];
        n++;
      }
    }
    return s / n;
  }

  for (var i = 0; i < w * h; i++) {
    if (mask[i] == 0) continue;
    final d = donors[rnd.nextInt(donors.length)];
    for (var c = 0; c < 3; c++) {
      final grain = original[d * 3 + c] - localMean(original, d, c);
      filled[i * 3 + c] = (filled[i * 3 + c] + grain * 0.6).clamp(0.0, 255.0);
    }
  }
}

/// Vẽ một nét tròn mềm lên mặt nạ 8-bit (giá trị 255 = chọn).
void paintMaskDot(Uint8List mask, int width, int height, double cx, double cy, double radius, {bool erase = false}) {
  final x0 = math.max(0, (cx - radius).floor()), x1 = math.min(width - 1, (cx + radius).ceil());
  final y0 = math.max(0, (cy - radius).floor()), y1 = math.min(height - 1, (cy + radius).ceil());
  for (var y = y0; y <= y1; y++) {
    for (var x = x0; x <= x1; x++) {
      final dx = x - cx, dy = y - cy;
      if (dx * dx + dy * dy <= radius * radius) mask[y * width + x] = erase ? 0 : 255;
    }
  }
}

/// Làm mềm biên mặt nạ bằng hộp trung bình bán kính [radius] (tách hai chiều).
Uint8List featherMask(Uint8List mask, int width, int height, int radius) {
  if (radius <= 0) return Uint8List.fromList(mask);
  final tmp = Uint16List(width * height);
  final out = Uint8List(width * height);
  final win = radius * 2 + 1;
  for (var y = 0; y < height; y++) {
    var sum = 0;
    for (var x = -radius; x <= radius; x++) {
      sum += mask[y * width + x.clamp(0, width - 1)];
    }
    for (var x = 0; x < width; x++) {
      tmp[y * width + x] = sum ~/ win;
      final add = (x + radius + 1).clamp(0, width - 1), rem = (x - radius).clamp(0, width - 1);
      sum += mask[y * width + add] - mask[y * width + rem];
    }
  }
  for (var x = 0; x < width; x++) {
    var sum = 0;
    for (var y = -radius; y <= radius; y++) {
      sum += tmp[y.clamp(0, height - 1) * width + x];
    }
    for (var y = 0; y < height; y++) {
      out[y * width + x] = sum ~/ win;
      final add = (y + radius + 1).clamp(0, height - 1), rem = (y - radius).clamp(0, height - 1);
      sum += tmp[add * width + x] - tmp[rem * width + x];
    }
  }
  return out;
}

/// Thu/phóng mặt nạ 8-bit về kích thước khác (nội suy song tuyến).
Uint8List resizeMask(Uint8List mask, int sw, int sh, int dw, int dh) {
  final out = Uint8List(dw * dh);
  for (var y = 0; y < dh; y++) {
    final fy = (y + 0.5) * sh / dh - 0.5;
    final y0 = fy.floor().clamp(0, sh - 1), y1 = math.min(sh - 1, y0 + 1);
    final ty = (fy - y0).clamp(0.0, 1.0);
    for (var x = 0; x < dw; x++) {
      final fx = (x + 0.5) * sw / dw - 0.5;
      final x0 = fx.floor().clamp(0, sw - 1), x1 = math.min(sw - 1, x0 + 1);
      final tx = (fx - x0).clamp(0.0, 1.0);
      final a = mask[y0 * sw + x0], b = mask[y0 * sw + x1], c = mask[y1 * sw + x0], d = mask[y1 * sw + x1];
      out[y * dw + x] = ((a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty).round().clamp(0, 255);
    }
  }
  return out;
}
