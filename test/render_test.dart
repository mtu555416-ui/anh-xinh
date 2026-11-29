/// Kiểm tra bằng ảnh thật: chạy toàn bộ pipeline (giai đoạn A → mờ → shader
/// → lớp phủ) trên các ảnh chân dung trong `test/fixtures/` với mốc mặt đã
/// tính sẵn, ghi PNG ra `test/output/` và in độ lệch so với ảnh gốc.
///
/// Chạy: `flutter test test/render_test.dart`. Ảnh ra để người xem đánh giá
/// bằng mắt; các `expect` chỉ chặn trường hợp "không có tác dụng".
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:anh_xinh/core/face.dart';
import 'package:anh_xinh/core/overlays.dart';
import 'package:anh_xinh/core/recipe.dart';
import 'package:anh_xinh/ml/face_service.dart';
import 'package:anh_xinh/ml/segment_service.dart';
import 'package:anh_xinh/render/shader_pipeline.dart';
import 'package:anh_xinh/render/skin_mask.dart';
import 'package:anh_xinh/ui/editor_controller.dart';
import 'package:anh_xinh/ui/panels/quick_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

/// Dịch vụ mặt trả mốc đã tính sẵn cho ảnh đang nạp.
class FixtureFaceService implements FaceService {
  List<FaceGeometry> faces = const [];
  @override
  Future<List<FaceGeometry>> detect(String imagePath) async => faces;
  @override
  Future<void> dispose() async {}
}

class _Variant {
  const _Variant(this.name, this.setup, {this.needsFace = false, this.minDiff = 0.5});
  final String name;
  final Future<void> Function(EditorController c) setup;
  final bool needsFace;

  /// Độ lệch trung bình tối thiểu (0..255) so với ảnh gốc; dưới mức này coi
  /// như "không có tác dụng".
  final double minDiff;
}

final List<_Variant> _variants = [
  _Variant('00_original', (c) async {}, minDiff: 0),
  _Variant('01_smooth100', (c) async => c.recipe.beauty.smooth = 100, needsFace: true, minDiff: 0.6),
  _Variant('02_whiten100', (c) async => c.recipe.beauty.whiten = 100, needsFace: true, minDiff: 2),
  _Variant('03_smooth60_whiten40', (c) async => c.recipe.beauty
    ..smooth = 60
    ..whiten = 40, needsFace: true),
  _Variant('04_retouch', (c) async => c.recipe.beauty
    ..teethWhiten = 100
    ..eyeBright = 100
    ..darkCircles = 100, needsFace: true, minDiff: 0.05),
  _Variant('05_reshape', (c) async => c.recipe.beauty
    ..faceSlim = 80
    ..eyeSize = 80
    ..noseWidth = 80
    ..chinLength = 50
    ..headSize = 40, needsFace: true, minDiff: 0.3),
  _Variant('06_makeup', (c) async => c.recipe.makeup
    ..lipAmount = 80
    ..lipStyle = 1
    ..blushAmount = 70
    ..eyeshadowAmount = 70
    ..eyelinerAmount = 80
    ..browAmount = 60
    ..contourAmount = 60
    ..highlightAmount = 60, needsFace: true, minDiff: 0.3),
  _Variant('07_preset_goddess', (c) async => kQuickPresets.firstWhere((p) => p.id == 'goddess').apply(c.recipe), minDiff: 1),
  _Variant('08_preset_natural', (c) async => kQuickPresets.firstWhere((p) => p.id == 'natural').apply(c.recipe), minDiff: 0.5),
  _Variant('09_filter_hk90', (c) async => c.recipe.filter
    ..id = 'hk90'
    ..strength = 100, minDiff: 2),
  _Variant('10_filter_hanmin_50', (c) async => c.recipe.filter
    ..id = 'hanmin'
    ..strength = 50, minDiff: 0.5),
  _Variant('11_adjust', (c) async => c.recipe.adjust
    ..exposure = 10
    ..contrast = 15
    ..saturation = 15
    ..temperature = -15
    ..highlights = -30
    ..shadows = 25
    ..vignette = 40, minDiff: 2),
  _Variant('11b_sharpen_clarity_grain', (c) async => c.recipe.adjust
    ..sharpen = 60
    ..clarity = 50
    ..grain = 40, minDiff: 1),
  _Variant('12a_hsl', (c) async {
    final a = c.recipe.adjust;
    a.hsl[0] = 60; // đỏ: xoay sắc
    a.hsl[1] = 40; // đỏ: tăng rực
    a.hsl[5] = -40; // cam: giảm sáng
    a.hsl[10] = -60; // lục: giảm rực
    a.hsl[16] = 50; // lam: tăng rực
  }, minDiff: 0.5),
  _Variant('12b_curves', (c) async {
    final a = c.recipe.adjust;
    a.curves[0]
      ..clear()
      ..addAll(const [CurvePoint(0, 0), CurvePoint(0.25, 0.18), CurvePoint(0.75, 0.85), CurvePoint(1, 1)]);
    a.curves[3]
      ..clear()
      ..addAll(const [CurvePoint(0, 0.08), CurvePoint(0.5, 0.52), CurvePoint(1, 0.95)]);
  }, minDiff: 1),
  _Variant('12c_split', (c) async => c.recipe.adjust
    ..splitShadowHue = 220
    ..splitShadowAmount = 50
    ..splitHighlightHue = 40
    ..splitHighlightAmount = 50, minDiff: 1),
  _Variant('13_overlays_frame', (c) async {
    c.addText('Xin chào XiTu')
      ..style = TextStylePreset.neon
      ..fontFamily = 'Pacifico'
      ..color = 0xFFFFE9F0
      ..accent = 0xFFFF4D8D;
    c.addSticker('heart')
      ..cx = 0.82
      ..cy = 0.14;
    c.addSticker('emoji:✨')
      ..cx = 0.18
      ..cy = 0.12;
    c.frame = FrameStyle.polaroid;
  }, minDiff: 1),
  _Variant('14_frame_film', (c) async => c.frame = FrameStyle.film, minDiff: 1),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final fixtures = listFixtures();
  final summary = <String, Map<String, double>>{};

  for (final fx in fixtures) {
    testWidgets('pipeline trên ${fx.name}', (tester) async {
      await tester.runAsync(() async {
        await loadTestFonts();
        final shaders = await StudioShaders.load();
        final faceService = FixtureFaceService()..faces = fx.faces;
        final c = EditorController(
          shaders: shaders,
          faceService: faceService,
          segmentService: NoSegmentService(),
          maxPreviewSide: 2048,
        );
        await c.loadBytes(fx.bytes);
        expect(c.hasImage, isTrue);
        expect(c.base!.preview.width, fx.width, reason: 'xem trước phải bằng ảnh gốc để mốc mặt khớp');
        expect(c.hasFace, isTrue, reason: 'fixture có mặt');

        final original = await c.renderFinal();
        final origRgba = await rgba(original);
        await savePng(original, '${fx.name}/00_original');
        original.dispose();
        final result = <String, double>{};
        final problems = <String>[];
        // Độ lệch đo trong hộp mặt (phóng 1.2) để các hiệu ứng mặt không bị
        // "pha loãng" bởi nền.
        final fb = fx.faces.first.box;
        final faceRect = _inflate(fb, 1.2, fx.width, fx.height);

        for (final v in _variants) {
          if (v.name == '00_original') continue;
          c.recipe = EditRecipe();
          c.overlays = [];
          c.frame = FrameStyle.none;
          await v.setup(c);
          c.touch();
          // Đường xem trước: chờ renderer tính xong rồi vẽ qua paintPreview.
          await waitIdle(c);
          final preview = await paintPreviewToImage(c);
          final prevRgba = await rgba(preview);
          await savePng(preview, '${fx.name}/${v.name}_preview');
          preview.dispose();
          // Đường xuất.
          final out = await c.renderFinal();
          final outRgba = await rgba(out);
          await savePng(out, '${fx.name}/${v.name}');
          out.dispose();
          final d = meanAbsDiffIn(origRgba, outRgba, fx.width, v.needsFace || v.name.startsWith('0') ? faceRect : null);
          final dp = meanAbsDiff(prevRgba, outRgba);
          result[v.name] = d;
          result['${v.name}@preview_vs_final'] = dp;
          // ignore: avoid_print
          print('${fx.name} ${v.name}: lệch so gốc=${d.toStringAsFixed(2)}  xem trước≠xuất=${dp.toStringAsFixed(2)}');
          if (d <= v.minDiff) problems.add('${v.name} không có tác dụng (lệch ${d.toStringAsFixed(2)} ≤ ${v.minDiff})');
          if (dp >= 3.0) problems.add('${v.name}: xem trước và ảnh xuất khác nhau (${dp.toStringAsFixed(2)})');
        }

        // Xoá mụn một chạm: inpaint giữa má, công thức đang kéo phải giữ nguyên.
        c.recipe = EditRecipe();
        c.overlays = [];
        c.frame = FrameStyle.none;
        c.recipe.beauty.smooth = 70;
        final f = fx.faces.first;
        final cheek = f.contours[Contour.leftCheek]?.first ?? Pt(f.faceCenter.x - f.faceWidth * 0.25, f.faceCenter.y + f.faceHeight * 0.1);
        await c.healSpot(Offset(cheek.x, cheek.y), radiusFraction: 0.03);
        expect(c.recipe.beauty.smooth, 70, reason: 'xoá mụn không được xoá các chỉnh đang kéo');
        final healed = await c.renderFinal();
        await savePng(healed, '${fx.name}/15_healspot_smooth70');
        healed.dispose();

        // Mặt nạ vùng da (hình học) × mặt nạ màu da (tính lại bằng CPU như shader).
        final region = await SkinMask.build(fx.width, fx.height, fx.faces);
        final skin = await skinMaskImage(origRgba, fx.width, fx.height, region == null ? null : await rgba(region), region?.width ?? 1, region?.height ?? 1);
        await savePng(skin, '${fx.name}/90_skin_mask');
        skin.dispose();
        region?.dispose();

        // Không nhận diện được mặt: mịn da vẫn phải có tác dụng (đường dự phòng).
        faceService.faces = const [];
        await c.loadBytes(fx.bytes);
        expect(c.hasFace, isFalse);
        c.recipe.beauty.smooth = 100;
        final nf = await c.renderFinal();
        final nfRgba = await rgba(nf);
        await savePng(nf, '${fx.name}/16_smooth100_noface');
        nf.dispose();
        final dn = meanAbsDiffIn(origRgba, nfRgba, fx.width, faceRect);
        result['16_smooth100_noface'] = dn;
        if (dn <= 0.3) problems.add('mịn da không mặt không có tác dụng ($dn)');

        summary[fx.name] = result;
        c.dispose();
        expect(problems, isEmpty, reason: problems.join('\n'));
      });
    }, timeout: const Timeout(Duration(minutes: 15)));
  }

  tearDownAll(() async {
    final f = File('${outputDir.path}/summary.json');
    await f.create(recursive: true);
    await f.writeAsString(const JsonEncoder.withIndent('  ').convert(summary));
  });
}

List<int> _inflate(List<double> box, double k, int w, int h) {
  final cx = (box[0] + box[2]) / 2, cy = (box[1] + box[3]) / 2;
  final bw = (box[2] - box[0]) * k, bh = (box[3] - box[1]) * k;
  return [
    (cx - bw / 2).round().clamp(0, w - 1),
    (cy - bh / 2).round().clamp(0, h - 1),
    (cx + bw / 2).round().clamp(1, w),
    (cy + bh / 2).round().clamp(1, h),
  ];
}

/// Vẽ xem trước ở đúng kích thước ảnh (để so với ảnh xuất).
Future<ui.Image> paintPreviewToImage(EditorController c) async {
  final s = c.previewSize;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  c.paintPreview(canvas, Rect.fromLTWH(0, 0, s.width, s.height));
  final pic = recorder.endRecording();
  final img = await pic.toImage(s.width.round(), s.height.round());
  pic.dispose();
  return img;
}

Future<void> waitIdle(EditorController c) async {
  for (var i = 0; i < 600; i++) {
    if (!c.loading && !c.renderer.busy) {
      // Một nhịp nữa để chắc chắn không còn việc chờ.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      if (!c.loading && !c.renderer.busy) return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  fail('renderer không rảnh sau 12 giây');
}

/// Mặt nạ da như trong photo.frag (YCbCr × vùng da hình học), vẽ trắng trên đen.
Future<ui.Image> skinMaskImage(Uint8List rgba, int w, int h, Uint8List? region, int rw, int rh) async {
  final out = Uint8List(w * h * 4);
  double ss(double a, double b, double x) {
    final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      final r = rgba[i] / 255, g = rgba[i + 1] / 255, b = rgba[i + 2] / 255;
      final yy = 0.299 * r + 0.587 * g + 0.114 * b;
      final cb = 0.5 - 0.168736 * r - 0.331264 * g + 0.5 * b;
      final cr = 0.5 + 0.5 * r - 0.418688 * g - 0.081312 * b;
      final mcb = ss(0.27, 0.32, cb) * (1 - ss(0.50, 0.55, cb));
      final mcr = ss(0.50, 0.54, cr) * (1 - ss(0.68, 0.73, cr));
      final my = ss(0.10, 0.22, yy);
      double reg;
      if (region == null) {
        reg = 0.7;
      } else {
        final rx = (x * rw ~/ w).clamp(0, rw - 1), ry = (y * rh ~/ h).clamp(0, rh - 1);
        reg = region[(ry * rw + rx) * 4] / 255;
      }
      final v = (mcb * mcr * my * reg * 255).round();
      out[i] = v;
      out[i + 1] = v;
      out[i + 2] = v;
      out[i + 3] = 255;
    }
  }
  return imageFromRgbaBytes(out, w, h);
}
