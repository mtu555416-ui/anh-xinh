/// Bộ filter dựng sẵn, định nghĩa bằng tham số và nướng thành bảng LUT 3D.
///
/// Mỗi filter là một chuỗi phép biến đổi màu thuần Dart. Khi người dùng chọn
/// filter, app nướng LUT 32×32×32 (xong trong vài chục mili giây) rồi shader
/// tra bảng — nên đổi filter hay kéo cường độ đều tức thì.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'curves.dart';
import 'recipe.dart';

class FilterDef {
  const FilterDef({
    required this.id,
    required this.name,
    required this.category,
    this.exposure = 0,
    this.contrast = 0,
    this.saturation = 0,
    this.vibrance = 0,
    this.temperature = 0,
    this.tint = 0,
    this.fade = 0,
    this.master = const [],
    this.red = const [],
    this.green = const [],
    this.blue = const [],
    this.shadowHue = 0,
    this.shadowAmount = 0,
    this.highlightHue = 0,
    this.highlightAmount = 0,
    this.hueShift = const [],
    this.satShift = const [],
    this.mono = false,
    this.monoWeights = const [0.3, 0.59, 0.11],
    this.grain = 0,
    this.vignette = 0,
  });

  final String id;
  final String name;
  final String category;
  final double exposure;
  final double contrast;
  final double saturation;
  final double vibrance;
  final double temperature;
  final double tint;
  final double fade;

  /// Điểm đường cong (x, y) 0..1; rỗng là đường thẳng.
  final List<List<double>> master;
  final List<List<double>> red;
  final List<List<double>> green;
  final List<List<double>> blue;
  final double shadowHue;
  final double shadowAmount;
  final double highlightHue;
  final double highlightAmount;

  /// Dịch sắc độ theo 8 dải (độ), và đổi độ rực theo 8 dải (−1..1).
  final List<double> hueShift;
  final List<double> satShift;
  final bool mono;
  final List<double> monoWeights;

  /// Phần không nướng được vào LUT: áp qua uniform khi filter được chọn.
  final double grain;
  final double vignette;
}

const List<String> kFilterCategories = [
  'Tự nhiên',
  'Phim',
  'Hồng Kông',
  'Nhật',
  'Hàn',
  'Retro',
  'Đen trắng',
  'Ẩm thực',
  'Phong cảnh',
  'Cyber',
];

const List<FilterDef> kFilters = [
  FilterDef(id: 'none', name: 'Gốc', category: 'Tự nhiên'),
  FilterDef(
    id: 'trongtreo',
    name: 'Trong trẻo',
    category: 'Tự nhiên',
    exposure: 0.12,
    contrast: 0.06,
    saturation: 0.05,
    temperature: -0.04,
    master: [
      [0, 0.02],
      [0.5, 0.52],
      [1, 1],
    ],
  ),
  FilterDef(
    id: 'sua',
    name: 'Sữa',
    category: 'Tự nhiên',
    exposure: 0.18,
    contrast: -0.12,
    saturation: -0.08,
    fade: 0.12,
    temperature: 0.03,
  ),
  FilterDef(
    id: 'hongdao',
    name: 'Hồng đào',
    category: 'Tự nhiên',
    exposure: 0.1,
    saturation: 0.08,
    tint: 0.08,
    temperature: 0.05,
    highlightHue: 350,
    highlightAmount: 0.12,
  ),
  FilterDef(
    id: 'nang',
    name: 'Nắng',
    category: 'Tự nhiên',
    exposure: 0.15,
    contrast: 0.1,
    vibrance: 0.15,
    temperature: 0.12,
    highlightHue: 45,
    highlightAmount: 0.15,
  ),
  FilterDef(
    id: 'phimam',
    name: 'Phim ấm',
    category: 'Phim',
    contrast: 0.12,
    saturation: 0.05,
    temperature: 0.1,
    fade: 0.08,
    shadowHue: 200,
    shadowAmount: 0.1,
    highlightHue: 40,
    highlightAmount: 0.2,
    grain: 0.25,
    red: [
      [0, 0.03],
      [0.5, 0.53],
      [1, 0.98],
    ],
    blue: [
      [0, 0.06],
      [0.5, 0.48],
      [1, 0.94],
    ],
  ),
  FilterDef(
    id: 'phimlanh',
    name: 'Phim lạnh',
    category: 'Phim',
    contrast: 0.1,
    saturation: -0.05,
    temperature: -0.1,
    fade: 0.1,
    shadowHue: 210,
    shadowAmount: 0.18,
    grain: 0.25,
  ),
  FilterDef(
    id: 'fuji',
    name: 'Fuji xanh',
    category: 'Phim',
    contrast: 0.08,
    saturation: 0.06,
    hueShift: [0, 0, -6, 12, 8, 0, 0, 0],
    satShift: [0, 0, -0.1, 0.15, 0.1, 0, 0, 0],
    shadowHue: 190,
    shadowAmount: 0.12,
    grain: 0.2,
  ),
  FilterDef(
    id: 'cine',
    name: 'Điện ảnh',
    category: 'Phim',
    contrast: 0.18,
    saturation: -0.05,
    fade: 0.06,
    shadowHue: 195,
    shadowAmount: 0.3,
    highlightHue: 30,
    highlightAmount: 0.25,
    vignette: 0.25,
  ),
  FilterDef(
    id: 'hk90',
    name: 'Hồng Kông 90s',
    category: 'Hồng Kông',
    contrast: 0.25,
    saturation: 0.12,
    exposure: -0.05,
    shadowHue: 150,
    shadowAmount: 0.22,
    highlightHue: 10,
    highlightAmount: 0.2,
    grain: 0.35,
    vignette: 0.3,
    red: [
      [0, 0],
      [0.4, 0.45],
      [1, 1],
    ],
  ),
  FilterDef(
    id: 'neon',
    name: 'Neon đêm',
    category: 'Hồng Kông',
    contrast: 0.2,
    saturation: 0.25,
    exposure: -0.08,
    shadowHue: 260,
    shadowAmount: 0.3,
    highlightHue: 320,
    highlightAmount: 0.18,
    vignette: 0.35,
  ),
  FilterDef(
    id: 'nhatnhat',
    name: 'Nhật nhạt',
    category: 'Nhật',
    exposure: 0.1,
    contrast: -0.15,
    saturation: -0.12,
    fade: 0.18,
    temperature: -0.05,
    shadowHue: 180,
    shadowAmount: 0.12,
  ),
  FilterDef(
    id: 'momang',
    name: 'Mơ màng',
    category: 'Nhật',
    exposure: 0.2,
    contrast: -0.2,
    saturation: -0.05,
    fade: 0.22,
    tint: 0.06,
    highlightHue: 330,
    highlightAmount: 0.1,
  ),
  FilterDef(
    id: 'hanmin',
    name: 'Hàn mịn',
    category: 'Hàn',
    exposure: 0.14,
    contrast: -0.06,
    saturation: -0.04,
    temperature: 0.02,
    tint: 0.04,
    fade: 0.06,
    satShift: [0, -0.15, -0.1, 0, 0, 0, 0, 0],
  ),
  FilterDef(
    id: 'kem',
    name: 'Kem',
    category: 'Hàn',
    exposure: 0.12,
    contrast: -0.1,
    saturation: -0.1,
    temperature: 0.08,
    fade: 0.14,
    highlightHue: 40,
    highlightAmount: 0.12,
  ),
  FilterDef(
    id: 'codien',
    name: 'Cổ điển',
    category: 'Retro',
    contrast: 0.08,
    saturation: -0.2,
    temperature: 0.12,
    fade: 0.15,
    highlightHue: 45,
    highlightAmount: 0.3,
    shadowHue: 25,
    shadowAmount: 0.15,
    grain: 0.4,
    vignette: 0.3,
  ),
  FilterDef(
    id: 'sepia',
    name: 'Nâu đỏ',
    category: 'Retro',
    mono: true,
    highlightHue: 35,
    highlightAmount: 0.45,
    shadowHue: 25,
    shadowAmount: 0.35,
    contrast: 0.05,
    grain: 0.3,
  ),
  FilterDef(
    id: 'ovang',
    name: 'Ố vàng',
    category: 'Retro',
    exposure: 0.05,
    contrast: -0.05,
    saturation: -0.15,
    temperature: 0.2,
    fade: 0.2,
    green: [
      [0, 0.02],
      [0.5, 0.5],
      [1, 0.95],
    ],
    blue: [
      [0, 0.1],
      [0.5, 0.45],
      [1, 0.85],
    ],
    grain: 0.45,
  ),
  FilterDef(id: 'bw', name: 'Trắng đen', category: 'Đen trắng', mono: true, contrast: 0.12),
  FilterDef(
    id: 'thanchi',
    name: 'Than chì',
    category: 'Đen trắng',
    mono: true,
    contrast: 0.35,
    monoWeights: [0.45, 0.45, 0.1],
    grain: 0.3,
    vignette: 0.3,
  ),
  FilterDef(
    id: 'bac',
    name: 'Bạc',
    category: 'Đen trắng',
    mono: true,
    contrast: -0.05,
    fade: 0.18,
    exposure: 0.08,
    monoWeights: [0.25, 0.6, 0.15],
  ),
  FilterDef(
    id: 'ngonmieng',
    name: 'Ngon miệng',
    category: 'Ẩm thực',
    exposure: 0.08,
    contrast: 0.12,
    vibrance: 0.25,
    temperature: 0.1,
    satShift: [0.25, 0.3, 0.15, 0, 0, 0, 0, 0],
  ),
  FilterDef(
    id: 'xanhrung',
    name: 'Xanh rừng',
    category: 'Phong cảnh',
    contrast: 0.12,
    vibrance: 0.15,
    hueShift: [0, 0, 8, 10, 0, 0, 0, 0],
    satShift: [0, 0, 0.1, 0.3, 0.1, 0, 0, 0],
    shadowHue: 170,
    shadowAmount: 0.1,
  ),
  FilterDef(
    id: 'bien',
    name: 'Biển',
    category: 'Phong cảnh',
    exposure: 0.06,
    contrast: 0.1,
    vibrance: 0.2,
    temperature: -0.08,
    satShift: [0, 0, 0, 0, 0.3, 0.25, 0, 0],
    hueShift: [0, 0, 0, 0, -8, -6, 0, 0],
  ),
  FilterDef(
    id: 'cybertim',
    name: 'Cyber tím',
    category: 'Cyber',
    contrast: 0.2,
    saturation: 0.15,
    shadowHue: 250,
    shadowAmount: 0.4,
    highlightHue: 185,
    highlightAmount: 0.25,
    vignette: 0.2,
  ),
  FilterDef(
    id: 'lanhthep',
    name: 'Lạnh thép',
    category: 'Cyber',
    contrast: 0.22,
    saturation: -0.3,
    temperature: -0.15,
    shadowHue: 215,
    shadowAmount: 0.25,
    grain: 0.2,
  ),
];

FilterDef filterById(String id) {
  for (final f in kFilters) {
    if (f.id == id) return f;
  }
  return kFilters.first;
}

// ----------------------------------------------------------- toán màu thuần

double _clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

List<double> rgbToHsl(double r, double g, double b) {
  final mx = math.max(r, math.max(g, b));
  final mn = math.min(r, math.min(g, b));
  final l = (mx + mn) / 2;
  final d = mx - mn;
  if (d < 1e-6) return [0, 0, l];
  final s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn);
  double h;
  if (mx == r) {
    h = (g - b) / d + (g < b ? 6 : 0);
  } else if (mx == g) {
    h = (b - r) / d + 2;
  } else {
    h = (r - g) / d + 4;
  }
  return [h * 60, s, l];
}

double _hue2rgb(double p, double q, double t) {
  var tt = t;
  if (tt < 0) tt += 1;
  if (tt > 1) tt -= 1;
  if (tt < 1 / 6) return p + (q - p) * 6 * tt;
  if (tt < 1 / 2) return q;
  if (tt < 2 / 3) return p + (q - p) * (2 / 3 - tt) * 6;
  return p;
}

List<double> hslToRgb(double h, double s, double l) {
  if (s <= 0) return [l, l, l];
  final q = l < 0.5 ? l * (1 + s) : l + s - l * s;
  final p = 2 * l - q;
  final hh = ((h % 360) + 360) % 360 / 360;
  return [_hue2rgb(p, q, hh + 1 / 3), _hue2rgb(p, q, hh), _hue2rgb(p, q, hh - 1 / 3)];
}

/// Trọng số của sắc độ [h] (độ) đối với 8 dải màu, tổng bằng 1.
List<double> hueBandWeights(double h) {
  const centers = [0.0, 30.0, 60.0, 120.0, 180.0, 240.0, 285.0, 330.0];
  final w = List<double>.filled(8, 0);
  var sum = 0.0;
  for (var i = 0; i < 8; i++) {
    var d = (h - centers[i]).abs() % 360;
    if (d > 180) d = 360 - d;
    final width = i == 0 || i == 1 ? 30.0 : 45.0;
    final v = d >= width ? 0.0 : 0.5 + 0.5 * math.cos(math.pi * d / width);
    w[i] = v;
    sum += v;
  }
  if (sum > 0) {
    for (var i = 0; i < 8; i++) {
      w[i] /= sum;
    }
  }
  return w;
}

/// Áp một filter lên một màu (r, g, b trong 0..1).
List<double> applyFilterToColor(FilterDef f, double r0, double g0, double b0, {List<MonotoneCurve>? curves}) {
  var r = r0, g = g0, b = b0;
  // Phơi sáng.
  if (f.exposure != 0) {
    final k = math.pow(2, f.exposure).toDouble();
    r *= k;
    g *= k;
    b *= k;
  }
  // Nhiệt độ và sắc hồng-lục.
  if (f.temperature != 0) {
    r += f.temperature * 0.12;
    b -= f.temperature * 0.12;
  }
  if (f.tint != 0) {
    g -= f.tint * 0.1;
    r += f.tint * 0.04;
    b += f.tint * 0.04;
  }
  r = _clamp01(r);
  g = _clamp01(g);
  b = _clamp01(b);
  // Tương phản quanh 0.5.
  if (f.contrast != 0) {
    final k = 1 + f.contrast;
    r = _clamp01((r - 0.5) * k + 0.5);
    g = _clamp01((g - 0.5) * k + 0.5);
    b = _clamp01((b - 0.5) * k + 0.5);
  }
  // Đường cong.
  if (curves != null) {
    final m = curves[0];
    r = curves[1].evaluate(m.evaluate(r));
    g = curves[2].evaluate(m.evaluate(g));
    b = curves[3].evaluate(m.evaluate(b));
  }
  // Đen trắng.
  if (f.mono) {
    final y = r * f.monoWeights[0] + g * f.monoWeights[1] + b * f.monoWeights[2];
    r = y;
    g = y;
    b = y;
  }
  // Độ rực và dải màu.
  if (!f.mono && (f.saturation != 0 || f.vibrance != 0 || f.hueShift.isNotEmpty || f.satShift.isNotEmpty)) {
    final hsl = rgbToHsl(r, g, b);
    var h = hsl[0], s = hsl[1];
    final l = hsl[2];
    if (f.hueShift.isNotEmpty || f.satShift.isNotEmpty) {
      final w = hueBandWeights(h);
      var dh = 0.0, ds = 0.0;
      for (var i = 0; i < 8; i++) {
        if (f.hueShift.length == 8) dh += w[i] * f.hueShift[i];
        if (f.satShift.length == 8) ds += w[i] * f.satShift[i];
      }
      h += dh;
      s = _clamp01(s * (1 + ds));
    }
    if (f.saturation != 0) s = _clamp01(s * (1 + f.saturation));
    if (f.vibrance != 0) s = _clamp01(s + f.vibrance * (1 - s) * s * 2);
    final rgb = hslToRgb(h, s, l);
    r = rgb[0];
    g = rgb[1];
    b = rgb[2];
  }
  // Tách tông theo độ sáng.
  if (f.shadowAmount != 0 || f.highlightAmount != 0) {
    final lum = 0.2126 * r + 0.7152 * g + 0.0722 * b;
    if (f.shadowAmount != 0) {
      final c = hslToRgb(f.shadowHue, 1, 0.5);
      final w = f.shadowAmount * (1 - lum) * (1 - lum);
      r = _clamp01(r + (c[0] - 0.5) * w);
      g = _clamp01(g + (c[1] - 0.5) * w);
      b = _clamp01(b + (c[2] - 0.5) * w);
    }
    if (f.highlightAmount != 0) {
      final c = hslToRgb(f.highlightHue, 1, 0.5);
      final w = f.highlightAmount * lum * lum;
      r = _clamp01(r + (c[0] - 0.5) * w);
      g = _clamp01(g + (c[1] - 0.5) * w);
      b = _clamp01(b + (c[2] - 0.5) * w);
    }
  }
  // Phai màu: nâng điểm đen.
  if (f.fade != 0) {
    r = r * (1 - f.fade * 0.6) + f.fade * 0.12;
    g = g * (1 - f.fade * 0.6) + f.fade * 0.12;
    b = b * (1 - f.fade * 0.6) + f.fade * 0.12;
  }
  return [_clamp01(r), _clamp01(g), _clamp01(b)];
}

/// Kích thước một chiều của LUT 3D.
const int kLutSize = 32;

/// Chiều rộng ảnh LUT: 32 lát 32×32 xếp ngang → 1024×32 RGBA.
int get kLutTextureWidth => kLutSize * kLutSize;
int get kLutTextureHeight => kLutSize;

List<MonotoneCurve>? _curvesOf(FilterDef f) {
  if (f.master.isEmpty && f.red.isEmpty && f.green.isEmpty && f.blue.isEmpty) return null;
  List<CurvePoint> pts(List<List<double>> p) =>
      p.isEmpty ? const [CurvePoint(0, 0), CurvePoint(1, 1)] : [for (final q in p) CurvePoint(q[0], q[1])];
  return [MonotoneCurve(pts(f.master)), MonotoneCurve(pts(f.red)), MonotoneCurve(pts(f.green)), MonotoneCurve(pts(f.blue))];
}

/// Nướng LUT 3D thành ảnh RGBA 1024×32. Ô (r, g, b) nằm ở x = b·32 + r, y = g.
Uint8List bakeFilterLut(FilterDef f) {
  final out = Uint8List(kLutSize * kLutSize * kLutSize * 4);
  final curves = _curvesOf(f);
  final w = kLutTextureWidth;
  for (var bi = 0; bi < kLutSize; bi++) {
    for (var gi = 0; gi < kLutSize; gi++) {
      for (var ri = 0; ri < kLutSize; ri++) {
        final c = f.id == 'none'
            ? [ri / (kLutSize - 1), gi / (kLutSize - 1), bi / (kLutSize - 1)]
            : applyFilterToColor(f, ri / (kLutSize - 1), gi / (kLutSize - 1), bi / (kLutSize - 1), curves: curves);
        final idx = (gi * w + bi * kLutSize + ri) * 4;
        out[idx] = (c[0] * 255).round();
        out[idx + 1] = (c[1] * 255).round();
        out[idx + 2] = (c[2] * 255).round();
        out[idx + 3] = 255;
      }
    }
  }
  return out;
}

/// Tra LUT thuần Dart (để kiểm tra và để làm ảnh thu nhỏ của filter).
List<int> sampleLut(Uint8List lut, int r, int g, int b) {
  int q(int v) => (v * (kLutSize - 1) / 255).round();
  final idx = (q(g) * kLutTextureWidth + q(b) * kLutSize + q(r)) * 4;
  return [lut[idx], lut[idx + 1], lut[idx + 2]];
}
