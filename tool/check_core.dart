// Kiểm tra phần lõi thuần Dart (không cần Flutter):
//   dart run tool/check_core.dart
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:anh_xinh/core/collage.dart';
import 'package:anh_xinh/core/curves.dart';
import 'package:anh_xinh/core/face.dart';
import 'package:anh_xinh/core/filters.dart';
import 'package:anh_xinh/core/inpaint.dart';
import 'package:anh_xinh/core/overlays.dart';
import 'package:anh_xinh/core/recipe.dart';
import 'package:anh_xinh/core/warp.dart';

int _pass = 0, _fail = 0;
void check(String name, bool ok, [Object? detail]) {
  if (ok) {
    _pass++;
    stdout.writeln('  ok   $name');
  } else {
    _fail++;
    stdout.writeln('  SAI  $name${detail == null ? '' : '  → $detail'}');
  }
}

bool near(double a, double b, [double eps = 1e-6]) => (a - b).abs() <= eps;

void main() {
  stdout.writeln('Công thức');
  final r = EditRecipe();
  check('công thức mới là đồng nhất', r.adjust.isIdentity && r.beauty.isIdentity && r.makeup.isIdentity && r.filter.isIdentity);
  r.adjust.contrast = 20;
  r.adjust.hsl[3] = -30;
  r.adjust.curves[0] = const [CurvePoint(0, 0), CurvePoint(0.4, 0.5), CurvePoint(1, 1)];
  r.beauty.eyeSize = 40;
  r.makeup.lipAmount = 60;
  r.filter.id = 'hk90';
  final j1 = jsonEncode(r.toJson());
  final j2 = jsonEncode(EditRecipe.fromJson((jsonDecode(j1) as Map).cast<String, dynamic>()).toJson());
  check('JSON khứ hồi', j1 == j2);
  check('không đồng nhất sau khi sửa', !r.adjust.isIdentity && r.beauty.needsWarp && !r.makeup.isIdentity);

  stdout.writeln('Đường cong');
  final id = MonotoneCurve(const [CurvePoint(0, 0), CurvePoint(1, 1)]);
  check('đường thẳng giữ nguyên', near(id.evaluate(0.3), 0.3) && near(id.evaluate(0.77), 0.77));
  final s = MonotoneCurve(const [CurvePoint(0, 0), CurvePoint(0.25, 0.15), CurvePoint(0.75, 0.85), CurvePoint(1, 1)]);
  check('S-curve qua đúng các điểm', near(s.evaluate(0.25), 0.15, 1e-9) && near(s.evaluate(0.75), 0.85, 1e-9));
  var mono = true;
  var prev = -1.0;
  for (var i = 0; i <= 200; i++) {
    final v = s.evaluate(i / 200);
    if (v < prev - 1e-9) mono = false;
    prev = v;
  }
  check('S-curve đơn điệu (không gợn sóng)', mono);
  final flat = MonotoneCurve(const [CurvePoint(0, 0.5), CurvePoint(0.5, 0.5), CurvePoint(1, 1)]);
  check('đoạn phẳng không vượt quá (đạo hàm 0)', near(flat.evaluate(0.25), 0.5, 1e-9));
  final tex = buildCurveTexture(r.adjust.curves);
  check('bảng 256×4', tex.length == 1024 && tex[0] == 0 && tex[255 * 4] == 255);
  check('điểm 0.4→0.5 trong bảng', (tex[102 * 4 + 3] - 128).abs() <= 1, tex[102 * 4 + 3]);
  final (ins, idx) = curveInsert(const [CurvePoint(0, 0), CurvePoint(1, 1)], 0.5);
  check('chèn điểm giữ thứ tự', ins.length == 3 && idx == 1 && near(ins[1].y, 0.5));

  stdout.writeln('Filter');
  check('${kFilters.length} filter, id duy nhất', kFilters.map((f) => f.id).toSet().length == kFilters.length);
  check('mọi danh mục có filter', kFilterCategories.every((c) => kFilters.any((f) => f.category == c)));
  final sw = Stopwatch()..start();
  final lutNone = bakeFilterLut(filterById('none'));
  final lutHk = bakeFilterLut(filterById('hk90'));
  final lutBw = bakeFilterLut(filterById('bw'));
  sw.stop();
  stdout.writeln('       nướng 3 LUT: ${sw.elapsedMilliseconds} ms');
  check('LUT đúng cỡ 1024×32', lutNone.length == kLutTextureWidth * kLutTextureHeight * 4);
  final none = sampleLut(lutNone, 200, 100, 50);
  check('LUT "Gốc" giữ màu', (none[0] - 200).abs() <= 5 && (none[1] - 100).abs() <= 5 && (none[2] - 50).abs() <= 5, none);
  final bw = sampleLut(lutBw, 200, 100, 50);
  check('LUT trắng đen: R=G=B', bw[0] == bw[1] && bw[1] == bw[2], bw);
  final hk = sampleLut(lutHk, 128, 128, 128);
  check('LUT Hồng Kông đổi màu xám trung tính', !(hk[0] == 128 && hk[1] == 128 && hk[2] == 128), hk);
  var allInRange = true;
  for (var i = 0; i < lutHk.length; i += 4) {
    if (lutHk[i + 3] != 255) allInRange = false;
  }
  check('alpha LUT luôn 255', allInRange);
  final hsl = rgbToHsl(0.8, 0.2, 0.2);
  final back = hslToRgb(hsl[0], hsl[1], hsl[2]);
  check('HSL khứ hồi', near(back[0], 0.8, 1e-6) && near(back[1], 0.2, 1e-6) && near(back[2], 0.2, 1e-6));
  final w = hueBandWeights(0);
  check('đỏ (0°) chủ yếu thuộc dải đỏ', w[0] > 0.7 && w[7] < 0.3, w);
  check('trọng số dải tổng = 1', near(hueBandWeights(200).reduce((a, b) => a + b), 1, 1e-9));

  stdout.writeln('Khuôn mặt');
  final face = FaceGeometry.synthetic(cx: 500, cy: 600, width: 360);
  check('hai mắt sắp theo x', face.leftEye.x < face.rightEye.x);
  check('cằm dưới mắt, trán trên mắt', face.chin.y > face.eyeMid.y && face.foreheadTop.y < face.eyeMid.y);
  final edges = face.ovalEdgesAt(600);
  check('mép mặt tại tâm ≈ ±180', edges != null && near(edges.$1, 320, 2) && near(edges.$2, 680, 2), edges);
  check('ngoài mặt → null', face.ovalEdgesAt(5) == null);
  final fj = FaceGeometry.fromJson((jsonDecode(jsonEncode(face.toJson())) as Map).cast<String, dynamic>());
  check('FaceGeometry JSON khứ hồi', near(fj.chin.y, face.chin.y) && fj.contours.length == face.contours.length);
  final scaled = face.transformed(0.5, dx: 10);
  check('transformed co 0.5', near(scaled.leftEye.x, face.leftEye.x * 0.5 + 10));
  check('đa giác môi có điểm', face.upperLipPolygon().length == 20 && face.mouthInnerPolygon().length == 18);

  stdout.writeln('Warp');
  check('falloff 0→1, 1→0, giữa trong (0,1)', falloff(0) == 1 && falloff(1) == 0 && falloff(0.5) > 0 && falloff(0.5) < 1);
  final empty = WarpField.fromBeauty(Beauty(), [face]);
  check('làm đẹp đồng nhất → không phép đẩy', empty.isEmpty);
  final slim = WarpField.fromBeauty(Beauty()..faceSlim = 100, [face]);
  final jawL = Pt(edges!.$1, face.mouthCenter.y);
  final jawR = Pt(edges.$2, face.mouthCenter.y);
  final mappedL = slim.map(jawL), mappedR = slim.map(jawR);
  check('gọn mặt: mép trái dịch vào phải, mép phải dịch vào trái', mappedL.x > jawL.x && mappedR.x < jawR.x, [mappedL, mappedR]);
  check('gọn mặt: tâm mặt không đổi', near(slim.map(face.faceCenter).x, face.faceCenter.x, 0.5));
  check('gọn mặt: vùng trán không đổi', near(slim.map(face.foreheadTop).x, face.foreheadTop.x, 1e-6));
  final eye = WarpField.fromBeauty(Beauty()..eyeSize = 100, [face]);
  final eyeEdge = Pt(face.leftEye.x + face.eyeWidth * 0.4, face.leftEye.y);
  check('to mắt: điểm cạnh mắt đi ra xa tâm', eye.map(eyeEdge).x > eyeEdge.x);
  check('to mắt: tâm mắt đứng yên', near(eye.map(face.leftEye).x, face.leftEye.x, 1e-9));
  final nose = WarpField.fromBeauty(Beauty()..noseWidth = 100, [face]);
  final noseSide = Pt(face.noseTip.x + 30, face.noseTip.y);
  check('thon mũi: cạnh mũi dịch vào trong', nose.map(noseSide).x < noseSide.x);
  final mesh = WarpMesh.build(slim, 1000, 1200, cellPx: 25);
  check(
    'lưới ${mesh.cols}×${mesh.rows}, chỉ số tam giác đúng',
    mesh.indices.length == mesh.cols * mesh.rows * 6 && mesh.positions.length == (mesh.cols + 1) * (mesh.rows + 1) * 2,
  );
  var edgeFixed = true;
  for (var c = 0; c <= mesh.cols; c++) {
    if (mesh.positions[c * 2 + 1] != 0) edgeFixed = false;
  }
  check('mép lưới không dịch', edgeFixed);
  var maxIdx = 0;
  for (final v in mesh.indices) {
    if (v > maxIdx) maxIdx = v;
  }
  check('chỉ số trong phạm vi đỉnh', maxIdx == (mesh.cols + 1) * (mesh.rows + 1) - 1);
  final big = WarpMesh.build(slim, 4000, 6000, cellPx: 4000 / 48);
  check('ảnh lớn vẫn dưới giới hạn 65535 đỉnh', (big.cols + 1) * (big.rows + 1) < 65535, (big.cols + 1) * (big.rows + 1));

  stdout.writeln('Xoá vật thể');
  const w0 = 64, h0 = 64;
  final rgba = Uint8List(w0 * h0 * 4);
  final rnd = math.Random(1);
  for (var y = 0; y < h0; y++) {
    for (var x = 0; x < w0; x++) {
      final i = (y * w0 + x) * 4;
      final base = 120 + ((x + y) % 7) * 4 + rnd.nextInt(6);
      rgba[i] = base;
      rgba[i + 1] = base - 20;
      rgba[i + 2] = base - 40;
      rgba[i + 3] = 255;
    }
  }
  final mask = Uint8List(w0 * h0);
  paintMaskDot(mask, w0, h0, 32, 32, 8);
  // Vết bẩn đen trong vùng mặt nạ.
  for (var y = 26; y < 38; y++) {
    for (var x = 26; x < 38; x++) {
      final i = (y * w0 + x) * 4;
      rgba[i] = 0;
      rgba[i + 1] = 0;
      rgba[i + 2] = 0;
    }
  }
  final swI = Stopwatch()..start();
  final healed = inpaintRgba(rgba, mask, w0, h0);
  swI.stop();
  final c = (32 * w0 + 32) * 4;
  check(
    'điểm giữa vết bẩn được lấp về màu xung quanh (${swI.elapsedMilliseconds} ms)',
    healed[c] > 100 && (healed[c] - healed[c + 1] - 20).abs() < 12,
    [healed[c], healed[c + 1], healed[c + 2]],
  );
  check('ngoài mặt nạ không đổi', healed[0] == rgba[0] && healed[(10 * w0 + 10) * 4] == rgba[(10 * w0 + 10) * 4]);
  final fm = featherMask(mask, w0, h0, 3);
  check(
    'làm mềm biên: tâm 255, ngoài xa 0, mép ở giữa',
    fm[32 * w0 + 32] == 255 && fm[0] == 0 && fm[32 * w0 + 40] > 0 && fm[32 * w0 + 40] < 255,
    fm[32 * w0 + 40],
  );
  final rm = resizeMask(mask, w0, h0, 32, 32);
  check('thu mặt nạ 64→32 giữ tâm', rm.length == 1024 && rm[16 * 32 + 16] == 255 && rm[0] == 0);

  stdout.writeln('Lớp phủ và ghép ảnh');
  final t = TextOverlay(id: 'T1', text: 'Xin chào', style: TextStylePreset.neon, cx: 0.3);
  final st = StickerOverlay(id: 'S1', stickerId: 'emoji:😍', sizePx: 300);
  final ov = [t, st].map((o) => jsonEncode(o.toJson())).toList();
  final back2 = ov.map((s) => OverlayItem.fromJson((jsonDecode(s) as Map).cast<String, dynamic>())).toList();
  check(
    'lớp phủ JSON khứ hồi',
    back2[0] is TextOverlay &&
        (back2[0] as TextOverlay).style == TextStylePreset.neon &&
        (back2[1] as StickerOverlay).isEmoji &&
        (back2[1] as StickerOverlay).emoji == '😍',
  );
  check(
    'bố cục ghép: mọi ô nằm trong khung',
    kCollageLayouts.every(
      (l) => l.cells.every((c) => c.left >= 0 && c.top >= 0 && c.left + c.width <= 1.0001 && c.top + c.height <= 1.0001),
    ),
  );
  check('bố cục 3 ô có 4 mẫu', layoutsFor(3).length == 4, layoutsFor(3).length);
  check(
    'mỗi mẫu phủ kín khung (tổng diện tích = 1)',
    kCollageLayouts.every((l) => near(l.cells.fold(0.0, (a, c) => a + c.width * c.height), 1, 0.01)),
  );

  stdout.writeln('\n$_pass đạt, $_fail sai');
  if (_fail > 0) exitCode = 1;
}
