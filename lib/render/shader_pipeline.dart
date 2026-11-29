/// Nạp shader và đổ tham số công thức vào uniform.
library;

import 'dart:ui' as ui;

import '../core/face.dart';
import '../core/recipe.dart';

class StudioShaders {
  StudioShaders._(this.photo, this.blur);
  final ui.FragmentProgram photo;
  final ui.FragmentProgram blur;

  static StudioShaders? _instance;

  static Future<StudioShaders> load() async {
    final cached = _instance;
    if (cached != null) return cached;
    final photo = await ui.FragmentProgram.fromAsset('shaders/photo.frag');
    final blur = await ui.FragmentProgram.fromAsset('shaders/blur.frag');
    return _instance = StudioShaders._(photo, blur);
  }
}

/// Ghi uniform theo đúng thứ tự khai báo trong `shaders/photo.frag`.
class PhotoUniforms {
  PhotoUniforms(this.shader);
  final ui.FragmentShader shader;
  int _i = 0;

  void _f(double v) => shader.setFloat(_i++, v);
  void _v4(double a, double b, double c, double d) {
    _f(a);
    _f(b);
    _f(c);
    _f(d);
  }

  /// [faces] theo toạ độ điểm ảnh của ảnh đang vẽ (đã co theo ảnh xem trước).
  void write({
    required double width,
    required double height,
    required EditRecipe recipe,
    required List<FaceGeometry> faces,
    required bool lutEnabled,
    required bool curveEnabled,
    double grainSeed = 1,
    double extraGrain = 0,
    double extraVignette = 0,
  }) {
    final a = recipe.adjust;
    double n(double v) => (v / 100).clamp(-1.0, 1.0);
    _i = 0;
    _f(width); // uSize (vec2)
    _f(height);
    _v4(n(a.exposure), n(a.brightness), n(a.contrast), n(a.saturation));
    _v4(n(a.vibrance), n(a.temperature), n(a.tint), n(a.highlights));
    _v4(n(a.shadows), n(a.whites), n(a.blacks), n(a.sharpen).clamp(0, 1));
    final filter = recipe.filter;
    final grain = (n(a.grain) + extraGrain * (filter.strength / 100)).clamp(0.0, 1.0);
    final vignette = (n(a.vignette) + extraVignette * (filter.strength / 100)).clamp(-1.0, 1.0);
    _v4(n(a.clarity), n(a.fade).clamp(0, 1), grain, vignette);
    final b = recipe.beauty;
    _v4(n(a.dehaze), lutEnabled ? (filter.strength / 100).clamp(0, 1) : 0, (b.smooth / 100).clamp(0, 1), (b.whiten / 100).clamp(0, 1));
    _v4(a.splitShadowHue, (a.splitShadowAmount / 100).clamp(0, 1), a.splitHighlightHue, (a.splitHighlightAmount / 100).clamp(0, 1));
    // 24 giá trị HSL → 6 vec4, theo đúng thứ tự dải 0..7 × (h, s, l).
    for (var k = 0; k < 24; k++) {
      _f(n(a.hsl[k]));
    }
    for (var k = 0; k < 4; k++) {
      if (k < faces.length) {
        final f = faces[k];
        final cx = (f.faceCenter.x) / width;
        final cy = (f.faceCenter.y) / height;
        // Bán kính ê-líp phủ cả trán và cằm; rx theo bề rộng mặt.
        _v4(cx, cy, f.faceWidth * 0.62 / width, f.faceHeight * 0.68 / height);
      } else {
        _v4(0, 0, 0, 0);
      }
    }
    _v4(faces.length.clamp(0, 4).toDouble(), grainSeed, lutEnabled ? 1 : 0, curveEnabled ? 1 : 0);
  }

  /// Ảnh theo thứ tự khai báo sampler: uImage, uBlur, uCurve, uLut, uMask.
  void images(ui.Image image, ui.Image blur, ui.Image curve, ui.Image lut, ui.Image mask) {
    shader.setImageSampler(0, image, filterQuality: ui.FilterQuality.low);
    shader.setImageSampler(1, blur, filterQuality: ui.FilterQuality.low);
    shader.setImageSampler(2, curve, filterQuality: ui.FilterQuality.low);
    shader.setImageSampler(3, lut, filterQuality: ui.FilterQuality.low);
    shader.setImageSampler(4, mask, filterQuality: ui.FilterQuality.low);
  }
}

/// Uniform của blur.frag: uSize (2), uDir (2), uStep (1), sampler uImage.
void writeBlurUniforms(ui.FragmentShader shader, double w, double h, double dx, double dy, double step, ui.Image src) {
  shader
    ..setFloat(0, w)
    ..setFloat(1, h)
    ..setFloat(2, dx)
    ..setFloat(3, dy)
    ..setFloat(4, step)
    ..setImageSampler(0, src, filterQuality: ui.FilterQuality.low);
}
