/// Bộ vẽ ảnh: ghép các giai đoạn thành một hàm `paint` cho xem trước và một
/// hàm `renderImage` cho xuất, dùng chung mã nên kết quả giống nhau.
///
/// Giai đoạn A (tạo hình + trang điểm) và bản làm mờ của A chỉ tính lại khi
/// tham số liên quan đổi; mọi thao tác chỉnh màu chỉ đổi uniform nên vẽ tức thì.
library;

import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../core/curves.dart';
import '../core/face.dart';
import '../core/filters.dart';
import '../core/recipe.dart';
import 'face_stage.dart';
import 'shader_pipeline.dart';
import 'skin_mask.dart';
import 'textures.dart';

class PhotoRenderer extends ChangeNotifier {
  PhotoRenderer(this.shaders);

  final StudioShaders shaders;

  ui.Image? _base;
  List<FaceGeometry> _faces = const [];

  ui.Image? _stageA;
  bool _stageAOwned = false;
  String _stageAKey = '';
  ui.Image? _blur;
  ui.Image? _curve;
  String _curveKey = '';
  ui.Image? _lut;
  String _lutKey = '';
  ui.Image? _mask;
  bool _maskDirty = true;

  int _job = 0;
  bool _busy = false;

  /// Một shader dùng lại cho mọi lần vẽ xem trước; chỉ đổi uniform.
  late final ui.FragmentShader _previewShader = shaders.photo.fragmentShader();

  /// Có giai đoạn nào đang tính lại không (để hiện vòng xoay nhỏ).
  bool get busy => _busy;

  ui.Image? get base => _base;
  List<FaceGeometry> get faces => _faces;

  /// Đặt ảnh nền và mặt (toạ độ điểm ảnh của ảnh này). Không giải phóng ảnh cũ.
  void setBase(ui.Image image, List<FaceGeometry> faces) {
    _job++;
    _base = image;
    _faces = faces;
    _dropStageA();
    _mask?.dispose();
    _mask = null;
    _maskDirty = true;
    notifyListeners();
  }

  void _dropStageA() {
    if (_stageAOwned) _stageA?.dispose();
    _stageA = null;
    _stageAOwned = false;
    _stageAKey = '';
    _blur?.dispose();
    _blur = null;
  }

  /// Khoá của giai đoạn A: mọi tham số làm đẹp/trang điểm **trừ** mịn da và
  /// trắng da (hai thứ đó làm trong shader, không cần dựng lại A).
  static String _stageKey(EditRecipe r) {
    final b = r.beauty.toJson()
      ..remove('smooth')
      ..remove('whiten')
      ..remove('blemish');
    return jsonEncode({'b': b, 'm': r.makeup.toJson()});
  }

  bool _running = false;
  EditRecipe? _pending;

  /// Đảm bảo các texture phụ thuộc công thức đã sẵn sàng; tính lại nếu cần.
  /// Trả về ngay; khi xong sẽ `notifyListeners()`. Chỉ một việc chạy tại một
  /// thời điểm; kéo thanh trượt liên tục chỉ giữ lại công thức mới nhất.
  void prepare(EditRecipe recipe) {
    if (_base == null) return;
    if (_running) {
      _pending = recipe.clone();
      return;
    }
    if (!_needsWork(recipe)) return;
    _runLoop(recipe.clone());
  }

  bool _needsWork(EditRecipe recipe) =>
      _maskDirty ||
      _stageKey(recipe) != _stageAKey ||
      jsonEncode(recipe.adjust.toJson()['curves']) != _curveKey ||
      recipe.filter.id != _lutKey;

  Future<void> _runLoop(EditRecipe first) async {
    _running = true;
    _busy = true;
    notifyListeners();
    var recipe = first;
    try {
      while (true) {
        final job = ++_job;
        await _run(recipe, job);
        final next = _pending;
        _pending = null;
        if (next == null || !_needsWork(next)) break;
        recipe = next;
      }
    } finally {
      _running = false;
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> _run(EditRecipe recipe, int job) async {
    final base = _base;
    if (base == null) return;
    if (_maskDirty) {
      final m = await SkinMask.build(base.width, base.height, _faces) ?? await whiteImage();
      if (job != _job) {
        m.dispose();
        return;
      }
      _mask?.dispose();
      _mask = m;
      _maskDirty = false;
      notifyListeners();
    }
    final curveKey = jsonEncode(recipe.adjust.toJson()['curves']);
    if (curveKey != _curveKey) {
      final tex = await imageFromRgba(buildCurveTexture(recipe.adjust.curves), 256, 1);
      if (job != _job) {
        tex.dispose();
        return;
      }
      _curve?.dispose();
      _curve = tex;
      _curveKey = curveKey;
      notifyListeners();
    }
    final lutKey = recipe.filter.id;
    if (lutKey != _lutKey) {
      final def = filterById(lutKey);
      final bytes = await compute(bakeFilterLut, def);
      final tex = await imageFromRgba(bytes, kLutTextureWidth, kLutTextureHeight);
      if (job != _job) {
        tex.dispose();
        return;
      }
      _lut?.dispose();
      _lut = tex;
      _lutKey = lutKey;
      notifyListeners();
    }
    final key = _stageKey(recipe);
    if (key != _stageAKey) {
      final a = await FaceStage.render(base: base, faces: _faces, beauty: recipe.beauty, makeup: recipe.makeup);
      // Ảnh nền đã đổi trong lúc tính: bỏ kết quả.
      if (job != _job || !identical(base, _base)) {
        if (!identical(a, base)) a.dispose();
        return;
      }
      if (_stageAOwned) _stageA?.dispose();
      _stageA = a;
      _stageAOwned = !identical(a, base);
      _stageAKey = key;
      notifyListeners();
      final blur = await buildBlur(shaders, a, smoothingSigma(a.width, a.height, _faces));
      if (job != _job || !identical(a, _stageA)) {
        blur.dispose();
        return;
      }
      _blur?.dispose();
      _blur = blur;
      notifyListeners();
    }
  }

  /// Vẽ ảnh đã chỉnh vào [dst] trên [canvas]. Đồng bộ: dùng những gì đã sẵn.
  void paint(Canvas canvas, Rect dst, EditRecipe recipe, {bool original = false}) {
    final base = _base;
    if (base == null) return;
    final src = Rect.fromLTWH(0, 0, base.width.toDouble(), base.height.toDouble());
    if (original) {
      canvas.drawImageRect(base, src, dst, Paint()..filterQuality = FilterQuality.medium);
      return;
    }
    final a = (_stageAKey == _stageKey(recipe) ? _stageA : null) ?? _stageA ?? base;
    final blur = _blur ?? a;
    final curve = _curve;
    final lut = _lut;
    final mask = _mask;
    if (curve == null || lut == null || mask == null) {
      // Lần vẽ đầu tiên: chưa có texture phụ, vẽ tạm ảnh thô.
      canvas.drawImageRect(a, src, dst, Paint()..filterQuality = FilterQuality.medium);
      return;
    }
    final def = filterById(recipe.filter.id);
    final shader = _previewShader;
    PhotoUniforms(shader)
      ..write(
        width: base.width.toDouble(),
        height: base.height.toDouble(),
        recipe: recipe,
        faces: _faces,
        lutEnabled: _lutKey == recipe.filter.id && recipe.filter.id != 'none',
        curveEnabled: !recipe.adjust.curves.every(Adjustments.isCurveIdentity),
        extraGrain: def.grain,
        extraVignette: def.vignette,
      )
      ..images(a, blur, curve, lut, mask);
    canvas.save();
    canvas.translate(dst.left, dst.top);
    canvas.scale(dst.width / base.width, dst.height / base.height);
    canvas.drawRect(src, Paint()..shader = shader);
    canvas.restore();
  }

  /// Xuất ảnh đầy đủ (không dùng cache của xem trước).
  static Future<ui.Image> renderImage({
    required StudioShaders shaders,
    required ui.Image base,
    required List<FaceGeometry> faces,
    required EditRecipe recipe,
  }) async {
    final w = base.width, h = base.height;
    final a = await FaceStage.render(base: base, faces: faces, beauty: recipe.beauty, makeup: recipe.makeup);
    final blur = (recipe.beauty.smooth > 0 || recipe.adjust.clarity != 0) ? await buildBlur(shaders, a, smoothingSigma(w, h, faces)) : a;
    final mask = await SkinMask.build(w, h, faces) ?? await whiteImage();
    final curve = await imageFromRgba(buildCurveTexture(recipe.adjust.curves), 256, 1);
    final def = filterById(recipe.filter.id);
    final lut = await imageFromRgba(await compute(bakeFilterLut, def), kLutTextureWidth, kLutTextureHeight);
    final shader = shaders.photo.fragmentShader();
    PhotoUniforms(shader)
      ..write(
        width: w.toDouble(),
        height: h.toDouble(),
        recipe: recipe,
        faces: faces,
        lutEnabled: recipe.filter.id != 'none',
        curveEnabled: !recipe.adjust.curves.every(Adjustments.isCurveIdentity),
        extraGrain: def.grain,
        extraVignette: def.vignette,
      )
      ..images(a, blur, curve, lut, mask);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..shader = shader);
    final pic = recorder.endRecording();
    final out = await pic.toImage(w, h);
    pic.dispose();
    shader.dispose();
    curve.dispose();
    lut.dispose();
    mask.dispose();
    if (!identical(blur, a)) blur.dispose();
    if (!identical(a, base)) a.dispose();
    return out;
  }

  /// Bán kính làm mờ (σ, px) cho mịn da: theo bề rộng mặt để lỗ chân lông
  /// biến mất nhưng nét mắt/môi còn; không có mặt thì theo cỡ ảnh.
  static double smoothingSigma(int w, int h, List<FaceGeometry> faces) {
    if (faces.isEmpty) return ((w > h ? w : h) / 400).clamp(2.0, 10.0);
    var fw = 0.0;
    for (final f in faces) {
      if (f.faceWidth > fw) fw = f.faceWidth;
    }
    return (fw / 95).clamp(2.0, 14.0);
  }

  /// Bản làm mờ Gauss của [src] với σ ≈ [sigma] px (hai lần ngang/dọc).
  /// Với σ lớn, làm ở độ phân giải thấp hơn cho nhanh (kernel 13 mẫu, σ≈3 mẫu).
  static Future<ui.Image> buildBlur(StudioShaders shaders, ui.Image src, double sigma) async {
    final down = (sigma / 3).clamp(1.0, 4.0);
    final w = (src.width / down).round().clamp(2, src.width), h = (src.height / down).round().clamp(2, src.height);
    final small = down > 1.01 ? await resizeImage(src, w, h, quality: FilterQuality.medium) : src;
    final step = (sigma / down / 3).clamp(0.5, 3.0);
    final pass1 = await _blurPass(shaders, small, 1, 0, step);
    if (!identical(small, src)) small.dispose();
    final pass2 = await _blurPass(shaders, pass1, 0, 1, step);
    pass1.dispose();
    return pass2;
  }

  static Future<ui.Image> _blurPass(StudioShaders shaders, ui.Image src, double dx, double dy, double step) async {
    final shader = shaders.blur.fragmentShader();
    writeBlurUniforms(shader, src.width.toDouble(), src.height.toDouble(), dx, dy, step, src);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(Rect.fromLTWH(0, 0, src.width.toDouble(), src.height.toDouble()), Paint()..shader = shader);
    final pic = recorder.endRecording();
    final out = await pic.toImage(src.width, src.height);
    pic.dispose();
    shader.dispose();
    return out;
  }

  /// Giải mã thumbnail filter: áp LUT lên ảnh nhỏ bằng CPU (thuần Dart).
  static Future<ui.Image> filterThumbnail(Uint8List rgba, int w, int h, FilterDef def) async {
    final lut = await compute(bakeFilterLut, def);
    final out = Uint8List(rgba.length);
    for (var i = 0; i < rgba.length; i += 4) {
      final c = sampleLut(lut, rgba[i], rgba[i + 1], rgba[i + 2]);
      out[i] = c[0];
      out[i + 1] = c[1];
      out[i + 2] = c[2];
      out[i + 3] = 255;
    }
    return imageFromRgba(out, w, h);
  }

  @override
  void dispose() {
    _job++;
    _dropStageA();
    _previewShader.dispose();
    _curve?.dispose();
    _lut?.dispose();
    _mask?.dispose();
    super.dispose();
  }
}
