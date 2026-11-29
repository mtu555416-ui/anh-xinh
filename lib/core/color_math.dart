/// Toán màu thuần Dart (không phụ thuộc Flutter) để chạy được cả trong test.
///
/// Màu được lưu dạng số nguyên ARGB 0xAARRGGBB.
library;

import 'dart:math' as math;

/// Đọc `#RGB`, `#RRGGBB` hoặc `#AARRGGBB`. Trả `null` nếu sai định dạng.
int? parseHexColor(String? input) {
  if (input == null) return null;
  var s = input.trim();
  if (s.startsWith('#')) s = s.substring(1);
  if (s.length == 3) {
    s = s.split('').map((c) => '$c$c').join();
  }
  if (s.length == 6) s = 'FF$s';
  if (s.length != 8) return null;
  final v = int.tryParse(s, radix: 16);
  return v;
}

/// Xuất `#RRGGBB` (bỏ alpha) — đúng định dạng studio-plan yêu cầu.
String toHexColor(int argb) {
  final rgb = argb & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

int withAlpha(int argb, double opacity) {
  final a = (opacity.clamp(0.0, 1.0) * 255).round();
  return (a << 24) | (argb & 0xFFFFFF);
}

int _r(int c) => (c >> 16) & 0xFF;
int _g(int c) => (c >> 8) & 0xFF;
int _b(int c) => c & 0xFF;

double _toLinear(int channel) {
  final c = channel / 255.0;
  return c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
}

int _toSrgb(double linear) {
  final l = linear.clamp(0.0, 1.0);
  final c = l <= 0.0031308 ? l * 12.92 : 1.055 * math.pow(l, 1 / 2.4) - 0.055;
  return (c * 255).round().clamp(0, 255);
}

/// Độ sáng tương đối theo sRGB (WCAG).
double relativeLuminance(int argb) => 0.2126 * _toLinear(_r(argb)) + 0.7152 * _toLinear(_g(argb)) + 0.0722 * _toLinear(_b(argb));

/// Tỉ lệ tương phản WCAG giữa hai màu phẳng, đục (1..21).
double contrastRatio(int a, int b) {
  final la = relativeLuminance(a);
  final lb = relativeLuminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

const int kInkLight = 0xFFFFFFFF;
const int kInkDark = 0xFF1A1A1A;
const int kInkBlack = 0xFF000000;

/// Chọn màu chữ đọc rõ nhất trên nền [background]: trắng hoặc gần-đen.
/// Ở dải nền trung tính mà cả hai đều chưa đạt [minRatio] thì dùng đen tuyền —
/// với trắng và đen tuyền, luôn có ít nhất một màu đạt 4.5:1.
int bestInkOn(int background, {double minRatio = 4.5}) {
  final light = contrastRatio(kInkLight, background);
  final dark = contrastRatio(kInkDark, background);
  if (light >= dark && light >= minRatio) return kInkLight;
  if (dark > light && dark >= minRatio) return kInkDark;
  return light >= contrastRatio(kInkBlack, background) ? kInkLight : kInkBlack;
}

/// Màu trong không gian OKLCH: L 0..1, C ≥ 0, h theo độ 0..360.
class Oklch {
  const Oklch(this.l, this.c, this.h);
  final double l;
  final double c;
  final double h;

  static Oklch fromArgb(int argb) {
    final r = _toLinear(_r(argb));
    final g = _toLinear(_g(argb));
    final b = _toLinear(_b(argb));
    final l_ = _cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
    final m_ = _cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
    final s_ = _cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
    final ll = 0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_;
    final aa = 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_;
    final bb = 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_;
    final c = math.sqrt(aa * aa + bb * bb);
    var h = math.atan2(bb, aa) * 180 / math.pi;
    if (h < 0) h += 360;
    return Oklch(ll, c, h);
  }

  List<double> _linearRgb(double chroma) {
    final hr = h * math.pi / 180;
    final aa = chroma * math.cos(hr);
    final bb = chroma * math.sin(hr);
    final l_ = l + 0.3963377774 * aa + 0.2158037573 * bb;
    final m_ = l - 0.1055613458 * aa - 0.0638541728 * bb;
    final s_ = l - 0.0894841775 * aa - 1.2914855480 * bb;
    final ll = l_ * l_ * l_;
    final mm = m_ * m_ * m_;
    final ss = s_ * s_ * s_;
    return [
      4.0767416621 * ll - 3.3077115913 * mm + 0.2309699292 * ss,
      -1.2684380046 * ll + 2.6097574011 * mm - 0.3413193965 * ss,
      -0.0041960863 * ll - 0.7034186147 * mm + 1.7076147010 * ss,
    ];
  }

  static bool _inGamut(List<double> rgb) => rgb.every((v) => v >= -0.0005 && v <= 1.0005);

  /// Đổi về sRGB đục. Nếu màu nằm ngoài gam, giảm dần độ rực (giữ L và h).
  int toArgb() {
    var rgb = _linearRgb(c);
    if (!_inGamut(rgb)) {
      var lo = 0.0;
      var hi = c;
      for (var i = 0; i < 24; i++) {
        final mid = (lo + hi) / 2;
        if (_inGamut(_linearRgb(mid))) {
          lo = mid;
        } else {
          hi = mid;
        }
      }
      rgb = _linearRgb(lo);
    }
    return 0xFF000000 | (_toSrgb(rgb[0]) << 16) | (_toSrgb(rgb[1]) << 8) | _toSrgb(rgb[2]);
  }
}

double _cbrt(double v) => v < 0 ? -math.pow(-v, 1 / 3).toDouble() : math.pow(v, 1 / 3).toDouble();

/// Trắng, đen, xám: không mang sắc độ nên không xoay theo tông mới.
bool isNeutralColor(int argb) => Oklch.fromArgb(argb).c < 0.03;

/// Chuyển [color] sang tông mới khi màu chủ đạo đổi từ [oldSeed] sang [newSeed].
///
/// Giữ độ sáng riêng của [color] (để thứ bậc đậm/nhạt không đổi), xoay sắc độ
/// theo đúng góc mà màu chủ đạo đã xoay và co giãn độ rực theo cùng tỉ lệ.
int rethemeColor(int color, int oldSeed, int newSeed) {
  if (color == oldSeed) return newSeed | 0xFF000000;
  final src = Oklch.fromArgb(color);
  if (src.c < 0.03) return color;
  final from = Oklch.fromArgb(oldSeed);
  final to = Oklch.fromArgb(newSeed);
  if (from.c < 0.03) return color;
  final ratio = (to.c / math.max(from.c, 0.02)).clamp(0.0, 1.6);
  var h = (src.h + (to.h - from.h)) % 360;
  if (h < 0) h += 360;
  return Oklch(src.l, src.c * ratio, h).toArgb();
}

/// HSV (h 0..360, s/v 0..1) → ARGB đục. Dùng cho bảng chọn màu.
int hsvToArgb(double h, double s, double v) {
  final hh = ((h % 360) + 360) % 360 / 60;
  final c = v * s;
  final x = c * (1 - ((hh % 2) - 1).abs());
  final m = v - c;
  double r = 0, g = 0, b = 0;
  switch (hh.floor()) {
    case 0:
      r = c;
      g = x;
    case 1:
      r = x;
      g = c;
    case 2:
      g = c;
      b = x;
    case 3:
      g = x;
      b = c;
    case 4:
      r = x;
      b = c;
    default:
      r = c;
      b = x;
  }
  int ch(double f) => ((f + m) * 255).round().clamp(0, 255);
  return 0xFF000000 | (ch(r) << 16) | (ch(g) << 8) | ch(b);
}

/// ARGB → [h, s, v].
List<double> argbToHsv(int argb) {
  final r = _r(argb) / 255, g = _g(argb) / 255, b = _b(argb) / 255;
  final mx = math.max(r, math.max(g, b));
  final mn = math.min(r, math.min(g, b));
  final d = mx - mn;
  double h = 0;
  if (d > 0) {
    if (mx == r) {
      h = 60 * (((g - b) / d) % 6);
    } else if (mx == g) {
      h = 60 * ((b - r) / d + 2);
    } else {
      h = 60 * ((r - g) / d + 4);
    }
  }
  if (h < 0) h += 360;
  return [h, mx == 0 ? 0 : d / mx, mx];
}
