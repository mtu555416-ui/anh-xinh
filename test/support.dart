/// Dùng chung cho các test: fixture, ghi PNG, so ảnh, nạp font.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:anh_xinh/core/face.dart';
import 'package:flutter/services.dart';

final Directory outputDir = Directory('test/output');

class Fixture {
  Fixture(this.name, this.bytes, this.width, this.height, this.faces);
  final String name;
  final Uint8List bytes;
  final int width;
  final int height;
  final List<FaceGeometry> faces;
}

/// Các ảnh `test/fixtures/*.jpg` có file `.faces.json` đi kèm.
List<Fixture> listFixtures() {
  final dir = Directory('test/fixtures');
  final out = <Fixture>[];
  final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.jpg')).toList()..sort((a, b) => a.path.compareTo(b.path));
  for (final f in files) {
    final name = f.uri.pathSegments.last.replaceAll('.jpg', '');
    final jf = File('${dir.path}/$name.faces.json');
    if (!jf.existsSync()) continue;
    final j = jsonDecode(jf.readAsStringSync()) as Map<String, dynamic>;
    final faces = [for (final x in j['faces'] as List) FaceGeometry.fromJson(x as Map<String, dynamic>)];
    out.add(Fixture(name, f.readAsBytesSync(), j['width'] as int, j['height'] as int, faces));
  }
  return out;
}

Future<void> savePng(ui.Image image, String relPath) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  final f = File('${outputDir.path}/$relPath.png');
  await f.create(recursive: true);
  await f.writeAsBytes(data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
}

Future<Uint8List> rgba(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  return data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

Future<ui.Image> imageFromRgbaBytes(Uint8List rgba, int w, int h) async {
  final buf = await ui.ImmutableBuffer.fromUint8List(rgba);
  final desc = ui.ImageDescriptor.raw(buf, width: w, height: h, pixelFormat: ui.PixelFormat.rgba8888);
  final codec = await desc.instantiateCodec();
  final frame = await codec.getNextFrame();
  codec.dispose();
  desc.dispose();
  buf.dispose();
  return frame.image;
}

/// Như [meanAbsDiff] nhưng chỉ trong hộp [box] = [l, t, r, b] (null = cả ảnh).
double meanAbsDiffIn(Uint8List a, Uint8List b, int width, List<int>? box) {
  if (box == null) return meanAbsDiff(a, b);
  var sum = 0;
  var n = 0;
  for (var y = box[1]; y < box[3]; y++) {
    for (var x = box[0]; x < box[2]; x++) {
      final i = (y * width + x) * 4;
      sum += (a[i] - b[i]).abs() + (a[i + 1] - b[i + 1]).abs() + (a[i + 2] - b[i + 2]).abs();
      n += 3;
    }
  }
  return n == 0 ? 0 : sum / n;
}

/// Độ lệch tuyệt đối trung bình trên các kênh RGB (0..255).
double meanAbsDiff(Uint8List a, Uint8List b) {
  if (a.length != b.length) return 255;
  var sum = 0;
  var n = 0;
  for (var i = 0; i < a.length; i += 4) {
    sum += (a[i] - b[i]).abs() + (a[i + 1] - b[i + 1]).abs() + (a[i + 2] - b[i + 2]).abs();
    n += 3;
  }
  return n == 0 ? 0 : sum / n;
}

bool _fontsLoaded = false;

/// Nạp font trong assets và MaterialIcons để ảnh chụp giao diện có chữ/icon
/// thật (mặc định `flutter test` chỉ có font Ahem).
Future<void> loadTestFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final fam in manifest) {
    final m = fam as Map<String, dynamic>;
    final loader = FontLoader(m['family'] as String);
    for (final font in m['fonts'] as List) {
      final asset = (font as Map<String, dynamic>)['asset'] as String;
      loader.addFont(rootBundle.load(asset));
    }
    await loader.load();
  }
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons.existsSync()) {
      final loader = FontLoader('MaterialIcons');
      loader.addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
      await loader.load();
    }
  }
}
