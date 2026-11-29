/// Chụp ảnh giao diện từng màn hình ở cỡ điện thoại (390×844 @3x) ra
/// `test/output/ui/` để xem bố cục, font, màu sắc thật.
library;

import 'package:anh_xinh/ml/face_service.dart';
import 'package:anh_xinh/ml/generative_service.dart';
import 'package:anh_xinh/ml/image_io.dart';
import 'package:anh_xinh/ml/segment_service.dart';
import 'package:anh_xinh/render/shader_pipeline.dart';
import 'package:anh_xinh/ui/background_screen.dart';
import 'package:anh_xinh/ui/collage_screen.dart';
import 'package:anh_xinh/ui/crop_screen.dart';
import 'package:anh_xinh/ui/editor_controller.dart';
import 'package:anh_xinh/ui/editor_screen.dart';
import 'package:anh_xinh/ui/home_screen.dart';
import 'package:anh_xinh/ui/mask_screen.dart';
import 'package:anh_xinh/ui/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'render_test.dart' show FixtureFaceService, waitIdle;
import 'support.dart';

const _rootKey = Key('shot-root');

Widget _app(Widget home) => RepaintBoundary(
  key: _rootKey,
  child: MaterialApp(debugShowCheckedModeBanner: false, theme: appTheme(), home: home),
);

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pump(const Duration(milliseconds: 400));
  final boundary = find.byKey(_rootKey).evaluate().single.renderObject! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final img = await boundary.toImage(pixelRatio: 3);
    await savePng(img, 'ui/$name');
    img.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await loadTestFonts();
  });

  testWidgets('trang chủ', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app(HomeScreen(faceService: NoFaceService(), segmentService: NoSegmentService(), generative: NoGenerativeService())));
    await _shot(tester, '00_home');
  });

  testWidgets('editor các tab', (tester) async {
    _phone(tester);
    final fx = listFixtures().firstWhere((f) => f.name == 'portrait_b');
    late EditorController c;
    await tester.runAsync(() async {
      final shaders = await StudioShaders.load();
      c = EditorController(
        shaders: shaders,
        faceService: FixtureFaceService()..faces = fx.faces,
        segmentService: NoSegmentService(),
        maxPreviewSide: 1440,
      );
      await c.loadBytes(fx.bytes);
      await waitIdle(c);
    });
    final tabs = {
      'quick': EditorTab.quick,
      'filter': EditorTab.filter,
      'adjust': EditorTab.adjust,
      'beauty': EditorTab.beauty,
      'reshape': EditorTab.reshape,
      'makeup': EditorTab.makeup,
      'text': EditorTab.text,
      'sticker': EditorTab.sticker,
      'frame': EditorTab.frame,
    };
    var i = 10;
    for (final e in tabs.entries) {
      if (e.value == EditorTab.beauty) c.recipe.beauty.smooth = 60;
      if (e.value == EditorTab.text) c.addText('Xin chào');
      await tester.pumpWidget(_app(EditorScreen(key: ValueKey(e.key), controller: c, initialTab: e.value)));
      await tester.runAsync(() => waitIdle(c));
      await tester.pump();
      await _shot(tester, '${i++}_editor_${e.key}');
    }
    await tester.pumpWidget(_app(CropScreen(controller: c)));
    await _shot(tester, '30_crop');
    await tester.pumpWidget(_app(BackgroundScreen(controller: c)));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await _shot(tester, '31_background');
    await tester.pumpWidget(
      _app(MaskScreen(image: c.base!.preview, title: 'Xoá vật thể', hint: 'Tô lên vật thể, chữ, dây điện hoặc người lạ cần xoá.')),
    );
    await _shot(tester, '32_mask');
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  }, timeout: const Timeout(Duration(minutes: 10)));

  testWidgets('ghép ảnh', (tester) async {
    _phone(tester);
    final fxs = listFixtures();
    final photos = [for (final f in fxs) PickedPhoto('${f.name}.jpg', f.bytes)];
    await tester.runAsync(() async {
      await tester.pumpWidget(_app(CollageScreen(photos: photos)));
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pump();
    await _shot(tester, '40_collage');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
