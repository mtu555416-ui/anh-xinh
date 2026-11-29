/// Trạng thái của một phiên chỉnh ảnh: ảnh nền (các phiên bản), công thức,
/// lớp phủ, khung, hoàn tác/làm lại, và các thao tác "nướng" vào ảnh nền
/// (cắt, xoá vật thể, thay nền).
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../core/face.dart';
import '../core/inpaint.dart';
import '../core/overlays.dart';
import '../core/recipe.dart';
import '../ml/face_service.dart';
import '../ml/image_io.dart';
import '../ml/segment_service.dart';
import '../render/overlay_painter.dart';
import '../render/photo_renderer.dart';
import '../render/shader_pipeline.dart';
import '../render/textures.dart';

/// Một phiên bản ảnh nền (sau cắt/xoá/thay nền). Giữ cả bản đầy đủ và bản xem trước.
class BaseVersion {
  BaseVersion({required this.full, required this.preview, required this.faces, required this.previewFaces, this.workPath});
  final ui.Image full;
  final ui.Image preview;

  /// Mặt theo toạ độ ảnh đầy đủ.
  final List<FaceGeometry> faces;
  final List<FaceGeometry> previewFaces;

  /// File JPEG tạm của bản xem trước để ML Kit đọc.
  String? workPath;

  double get scale => full.width / preview.width;

  void dispose() {
    full.dispose();
    preview.dispose();
  }
}

class _Snapshot {
  _Snapshot(this.recipe, this.overlays, this.frame, this.baseIndex);

  _Snapshot shifted(int delta) => _Snapshot(recipe, overlays, frame, baseIndex + delta);
  final String recipe;
  final String overlays;
  final FrameStyle frame;
  final int baseIndex;
}

class EditorController extends ChangeNotifier {
  EditorController({
    required this.shaders,
    required this.faceService,
    required this.segmentService,
    this.maxFullSide = 4096,
    this.maxPreviewSide = 1440,
  }) : renderer = PhotoRenderer(shaders) {
    renderer.addListener(notifyListeners);
  }

  final StudioShaders shaders;
  final FaceService faceService;
  final SegmentService segmentService;
  final PhotoRenderer renderer;
  final OverlayPainter overlayPainter = OverlayPainter();
  final int maxFullSide;
  final int maxPreviewSide;

  final List<BaseVersion> _bases = [];
  int _baseIndex = -1;

  EditRecipe recipe = EditRecipe();
  List<OverlayItem> overlays = [];
  FrameStyle frame = FrameStyle.none;
  String? selectedOverlayId;

  /// Giữ để so sánh trước/sau.
  bool showOriginal = false;

  void setShowOriginal(bool v) {
    if (showOriginal == v) return;
    showOriginal = v;
    notifyListeners();
  }

  bool _loading = false;
  bool get loading => _loading;
  String? status;

  BaseVersion? get base => _baseIndex >= 0 && _baseIndex < _bases.length ? _bases[_baseIndex] : null;
  bool get hasImage => base != null;
  Size get previewSize => base == null ? Size.zero : Size(base!.preview.width.toDouble(), base!.preview.height.toDouble());
  List<FaceGeometry> get previewFaces => base?.previewFaces ?? const [];
  bool get hasFace => previewFaces.isNotEmpty;

  OverlayItem? get selectedOverlay {
    for (final o in overlays) {
      if (o.id == selectedOverlayId) return o;
    }
    return null;
  }

  // ------------------------------------------------------------------ nạp ảnh

  Future<void> loadBytes(Uint8List bytes) async {
    _setLoading(true, 'Đang mở ảnh…');
    try {
      final full = await decodeImageBytes(bytes, maxSide: maxFullSide);
      await _pushBase(full, resetEdits: true);
    } finally {
      _setLoading(false);
    }
  }

  void _setLoading(bool v, [String? s]) {
    _loading = v;
    status = s;
    notifyListeners();
  }

  /// Tạo bản xem trước, nhận diện mặt, đẩy vào danh sách phiên bản.
  Future<void> _pushBase(ui.Image full, {bool resetEdits = false}) async {
    final (pw, ph) = fitWithin(full.width, full.height, maxPreviewSide);
    final preview = await resizeImage(full, pw, ph);
    status = 'Đang nhận diện khuôn mặt…';
    notifyListeners();
    final workPath = await ImageIO.writeTemp(preview, name: 'work');
    List<FaceGeometry> previewFaces = const [];
    try {
      previewFaces = await faceService.detect(workPath);
    } catch (_) {
      previewFaces = const [];
    }
    final scale = full.width / preview.width;
    final version = BaseVersion(
      full: full,
      preview: preview,
      faces: [for (final f in previewFaces) f.transformed(scale)],
      previewFaces: previewFaces,
      workPath: workPath,
    );
    // Bỏ các phiên bản "làm lại" phía sau.
    while (_bases.length > _baseIndex + 1) {
      final v = _bases.removeLast();
      if (!_snapshotsUse(_bases.length)) v.dispose();
    }
    _bases.add(version);
    _baseIndex = _bases.length - 1;
    // Giữ tối đa 4 phiên bản ảnh nền để không tràn bộ nhớ; hoàn tác lùi xa hơn
    // sẽ không khôi phục được các bước cắt/xoá/thay nền cũ nhất.
    while (_bases.length > 4) {
      _bases.removeAt(0).dispose();
      _baseIndex--;
      _undo.removeWhere((s) => s.baseIndex == 0);
      _redo.removeWhere((s) => s.baseIndex == 0);
      for (final list in [_undo, _redo]) {
        for (var i = 0; i < list.length; i++) {
          list[i] = list[i].shifted(-1);
        }
      }
    }
    if (resetEdits) {
      recipe = EditRecipe();
      overlays = [];
      frame = FrameStyle.none;
      selectedOverlayId = null;
      _undo.clear();
      _redo.clear();
    }
    renderer.setBase(preview, previewFaces);
    renderer.prepare(recipe);
    notifyListeners();
  }

  bool _snapshotsUse(int index) => _undo.any((s) => s.baseIndex == index) || _redo.any((s) => s.baseIndex == index);

  // ----------------------------------------------------------------- hoàn tác

  final List<_Snapshot> _undo = [];
  final List<_Snapshot> _redo = [];
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  _Snapshot _snap() => _Snapshot(jsonEncode(recipe.toJson()), jsonEncode(overlays.map((o) => o.toJson()).toList()), frame, _baseIndex);

  void _restore(_Snapshot s) {
    recipe = EditRecipe.fromJson((jsonDecode(s.recipe) as Map).cast<String, dynamic>());
    overlays = [for (final o in jsonDecode(s.overlays) as List) OverlayItem.fromJson((o as Map).cast<String, dynamic>())];
    frame = s.frame;
    if (s.baseIndex != _baseIndex && s.baseIndex >= 0 && s.baseIndex < _bases.length) {
      _baseIndex = s.baseIndex;
      renderer.setBase(base!.preview, base!.previewFaces);
    }
    if (selectedOverlay == null) selectedOverlayId = null;
    renderer.prepare(recipe);
  }

  /// Ghi mốc hoàn tác trước một thay đổi (hoặc khi bắt đầu kéo thanh trượt).
  void checkpoint() {
    _undo.add(_snap());
    if (_undo.length > 60) _undo.removeAt(0);
    _redo.clear();
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(_snap());
    _restore(_undo.removeLast());
    notifyListeners();
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(_snap());
    _restore(_redo.removeLast());
    notifyListeners();
  }

  /// Thay đổi có ghi mốc hoàn tác.
  void edit(VoidCallback change) {
    checkpoint();
    change();
    touch();
  }

  /// Báo vẽ lại sau một bước kéo (mốc đã ghi khi bắt đầu kéo).
  void touch() {
    renderer.prepare(recipe);
    notifyListeners();
  }

  void resetAll() => edit(() {
    recipe = EditRecipe();
    overlays = [];
    frame = FrameStyle.none;
    selectedOverlayId = null;
  });

  // ----------------------------------------------------------------- lớp phủ

  String _newId(String prefix) {
    var i = 1;
    while (overlays.any((o) => o.id == '$prefix$i')) {
      i++;
    }
    return '$prefix$i';
  }

  TextOverlay addText([String text = 'Nhập chữ']) {
    final w = previewSize.width;
    final t = TextOverlay(id: _newId('T'), text: text, fontSizePx: (w * 0.07).roundToDouble(), cy: 0.78);
    edit(() {
      overlays.add(t);
      selectedOverlayId = t.id;
    });
    return t;
  }

  StickerOverlay addSticker(String stickerId) {
    final w = previewSize.width;
    final s = StickerOverlay(id: _newId('S'), stickerId: stickerId, sizePx: (w * 0.22).roundToDouble(), cy: 0.4);
    edit(() {
      overlays.add(s);
      selectedOverlayId = s.id;
    });
    return s;
  }

  Future<ImageOverlay?> addImageOverlay(String path, Uint8List bytes) async {
    final img = await decodeImageBytes(bytes, maxSide: 2048);
    overlayPainter.images[path] = img;
    final w = previewSize.width;
    final o = ImageOverlay(id: _newId('I'), path: path, widthPx: (w * 0.4).roundToDouble(), aspectRatio: img.width / img.height, cy: 0.45);
    edit(() {
      overlays.add(o);
      selectedOverlayId = o.id;
    });
    return o;
  }

  void removeOverlay(String id) => edit(() {
    overlays.removeWhere((o) => o.id == id);
    if (selectedOverlayId == id) selectedOverlayId = null;
  });

  void duplicateOverlay(String id) {
    final src = overlays.where((o) => o.id == id).firstOrNull;
    if (src == null) return;
    final prefix = switch (src) {
      TextOverlay() => 'T',
      StickerOverlay() => 'S',
      ImageOverlay() => 'I',
    };
    final copy = src.clone()
      ..id = _newId(prefix)
      ..cy = (src.cy + 0.05).clamp(0.0, 1.0);
    edit(() {
      overlays.add(copy);
      selectedOverlayId = copy.id;
    });
  }

  void selectOverlay(String? id) {
    if (selectedOverlayId == id) return;
    selectedOverlayId = id;
    notifyListeners();
  }

  OverlayItem? overlayAt(Offset p, {double slop = 0}) {
    for (final o in overlays.reversed) {
      if (overlayPainter.hitTest(o, previewSize, p, slop: slop)) return o;
    }
    return null;
  }

  // -------------------------------------------------------------- vẽ xem trước

  /// Vẽ toàn bộ (ảnh + lớp phủ + khung) vào [dst]; `selected` không vẽ khung chọn.
  void paintPreview(Canvas canvas, Rect dst) {
    final b = base;
    if (b == null) return;
    renderer.paint(canvas, dst, recipe, original: showOriginal);
    if (showOriginal) return;
    canvas.save();
    canvas.translate(dst.left, dst.top);
    final k = dst.width / b.preview.width;
    canvas.scale(k);
    overlayPainter.paintAll(canvas, overlays, previewSize);
    OverlayPainter.paintFrame(canvas, frame, previewSize);
    canvas.restore();
  }

  // ------------------------------------------------------------------- xuất

  /// Ảnh cuối cùng ở độ phân giải đầy đủ.
  Future<ui.Image> renderFinal() async {
    final b = base!;
    final image = await PhotoRenderer.renderImage(shaders: shaders, base: b.full, faces: b.faces, recipe: recipe);
    if (overlays.isEmpty && frame == FrameStyle.none) return image;
    final k = b.scale;
    final fullSize = Size(b.full.width.toDouble(), b.full.height.toDouble());
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImage(image, Offset.zero, Paint());
    canvas.save();
    canvas.scale(k);
    overlayPainter.paintAll(canvas, overlays, previewSize);
    canvas.restore();
    OverlayPainter.paintFrame(canvas, frame, fullSize);
    final pic = recorder.endRecording();
    final out = await pic.toImage(b.full.width, b.full.height);
    pic.dispose();
    image.dispose();
    return out;
  }

  // ----------------------------------------------------------- nướng vào nền

  /// Áp công thức + lớp phủ hiện tại vào ảnh nền, bắt đầu một lớp chỉnh mới.
  /// Dùng trước các thao tác cần ảnh "phẳng" (cắt, thay nền, xoá).
  Future<void> flatten() async {
    if (base == null) return;
    final identity = recipe.adjust.isIdentity && recipe.beauty.isIdentity && recipe.makeup.isIdentity && recipe.filter.isIdentity;
    if (identity && overlays.isEmpty && frame == FrameStyle.none) return;
    _setLoading(true, 'Đang áp các chỉnh sửa…');
    try {
      checkpoint();
      final flat = await renderFinal();
      recipe = EditRecipe();
      overlays = [];
      frame = FrameStyle.none;
      selectedOverlayId = null;
      await _pushBase(flat);
    } finally {
      _setLoading(false);
    }
  }

  /// Cắt/xoay: [rect] theo tỉ lệ 0..1 của ảnh **sau khi** xoay [degrees] và lật.
  Future<void> applyCrop({required Rect rect, double degrees = 0, bool flipH = false, bool flipV = false, int quarterTurns = 0}) async {
    final b = base;
    if (b == null) return;
    await flatten();
    final src = base!.full;
    _setLoading(true, 'Đang cắt…');
    try {
      checkpoint();
      final out = await _cropImage(src, rect, degrees, flipH, flipV, quarterTurns);
      await _pushBase(out);
    } finally {
      _setLoading(false);
    }
  }

  static Future<ui.Image> _cropImage(ui.Image src, Rect rect, double degrees, bool flipH, bool flipV, int quarterTurns) async {
    final sw = src.width.toDouble(), sh = src.height.toDouble();
    final turned = quarterTurns.isOdd;
    final rw = turned ? sh : sw, rh = turned ? sw : sh;
    // Khung sau khi xoay thẳng: phóng để không lộ góc trống.
    final rad = degrees * math.pi / 180;
    final cosA = math.cos(rad).abs(), sinA = math.sin(rad).abs();
    final zoom = math.max((rw * cosA + rh * sinA) / rw, (rw * sinA + rh * cosA) / rh);
    final cw = math.max(2, (rect.width * rw).round()), ch = math.max(2, (rect.height * rh).round());
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.translate(-rect.left * rw, -rect.top * rh);
    canvas.translate(rw / 2, rh / 2);
    canvas.scale(zoom);
    canvas.rotate(rad);
    canvas.rotate(quarterTurns * math.pi / 2);
    canvas.scale(flipH ? -1 : 1, flipV ? -1 : 1);
    canvas.translate(-sw / 2, -sh / 2);
    canvas.drawImage(src, Offset.zero, Paint()..filterQuality = FilterQuality.high);
    final pic = recorder.endRecording();
    final ew = math.max(2, cw & ~1), eh = math.max(2, ch & ~1);
    final out = await pic.toImage(ew, eh);
    pic.dispose();
    return out;
  }

  /// Xoá vật thể: [mask] theo kích thước ảnh xem trước (255 = xoá).
  ///
  /// Làm trực tiếp trên ảnh nền, **không** nướng công thức: các thanh trượt
  /// làm đẹp/màu đang kéo vẫn giữ nguyên (xoá mụn rồi mịn da tiếp được).
  Future<void> applyInpaint(Uint8List previewMask) async {
    final b = base;
    if (b == null) return;
    final src = b;
    _setLoading(true, 'Đang xoá…');
    try {
      checkpoint();
      final fullMask = resizeMask(previewMask, src.preview.width, src.preview.height, src.full.width, src.full.height);
      final rgba = await rgbaFromImage(src.full);
      final healed = await compute(_inpaintJob, _InpaintArgs(rgba, fullMask, src.full.width, src.full.height));
      final out = await imageFromRgba(healed, src.full.width, src.full.height);
      await _pushBase(out);
    } finally {
      _setLoading(false);
    }
  }

  /// Xoá mụn một chạm tại điểm [p] (toạ độ ảnh xem trước).
  Future<void> healSpot(Offset p, {double radiusFraction = 0.012}) async {
    final b = base;
    if (b == null) return;
    final mask = Uint8List(b.preview.width * b.preview.height);
    paintMaskDot(mask, b.preview.width, b.preview.height, p.dx, p.dy, b.preview.width * radiusFraction);
    await applyInpaint(mask);
  }

  /// Tách người: trả mặt nạ theo kích thước ảnh xem trước (null nếu không có người).
  Future<PersonMask?> segmentPerson() async {
    final b = base;
    if (b == null) return null;
    await flatten();
    final cur = base!;
    final path = cur.workPath ?? await ImageIO.writeTemp(cur.preview, name: 'seg');
    cur.workPath = path;
    final m = await segmentService.segment(path);
    if (m == null) return null;
    return m.resized(cur.preview.width, cur.preview.height);
  }

  /// Thay nền. [mask] theo kích thước xem trước. [background] là một trong:
  /// màu đục, ảnh, hoặc null = làm mờ nền với [blurStrength] 0..1.
  Future<void> applyBackground({
    required PersonMask mask,
    int? color,
    ui.Image? backgroundImage,
    double blurStrength = 0.5,
    bool transparent = false,
    int feather = 2,
  }) async {
    final b = base;
    if (b == null) return;
    _setLoading(true, 'Đang thay nền…');
    try {
      checkpoint();
      final full = b.full;
      final w = full.width, h = full.height;
      final fm = mask.resized(w, h).feathered(feather * (w ~/ mask.width).clamp(1, 8));
      final maskRgba = Uint8List(w * h * 4);
      for (var i = 0; i < w * h; i++) {
        maskRgba[i * 4 + 3] = fm.data[i];
      }
      final maskImg = await imageFromRgba(maskRgba, w, h);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final rect = Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
      if (!transparent) {
        if (backgroundImage != null) {
          final bw = backgroundImage.width.toDouble(), bh = backgroundImage.height.toDouble();
          final k = math.max(w / bw, h / bh);
          final dw = bw * k, dh = bh * k;
          canvas.drawImageRect(
            backgroundImage,
            Rect.fromLTWH(0, 0, bw, bh),
            Rect.fromLTWH((w - dw) / 2, (h - dh) / 2, dw, dh),
            Paint()..filterQuality = FilterQuality.high,
          );
        } else if (color != null) {
          canvas.drawRect(rect, Paint()..color = Color(color));
        } else {
          final sigma = w * 0.03 * blurStrength.clamp(0.05, 1.0);
          canvas.saveLayer(rect, Paint());
          canvas.drawImage(
            full,
            Offset.zero,
            Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.clamp),
          );
          canvas.restore();
        }
      }
      canvas.saveLayer(rect, Paint());
      canvas.drawImage(full, Offset.zero, Paint());
      canvas.drawImage(maskImg, Offset.zero, Paint()..blendMode = BlendMode.dstIn);
      canvas.restore();
      final pic = recorder.endRecording();
      final out = await pic.toImage(w, h);
      pic.dispose();
      maskImg.dispose();
      await _pushBase(out);
    } finally {
      _setLoading(false);
    }
  }

  @override
  void dispose() {
    renderer.removeListener(notifyListeners);
    renderer.dispose();
    overlayPainter.dispose();
    for (final img in overlayPainter.images.values) {
      img.dispose();
    }
    for (final b in _bases) {
      b.dispose();
    }
    super.dispose();
  }
}

class _InpaintArgs {
  const _InpaintArgs(this.rgba, this.mask, this.width, this.height);
  final Uint8List rgba;
  final Uint8List mask;
  final int width;
  final int height;
}

Uint8List _inpaintJob(_InpaintArgs a) => inpaintRgba(a.rgba, a.mask, a.width, a.height);
