/// Mở ảnh từ thư viện/máy ảnh, mã hoá JPEG và lưu vào thư viện ảnh.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../render/textures.dart';

class PickedPhoto {
  PickedPhoto(this.path, this.bytes);
  final String path;
  final Uint8List bytes;
}

class ImageIO {
  static final ImagePicker _picker = ImagePicker();

  /// Mở hộp chọn. Trả `null` nếu huỷ.
  static Future<PickedPhoto?> pick({bool camera = false}) async {
    final x = await _picker.pickImage(source: camera ? ImageSource.camera : ImageSource.gallery, requestFullMetadata: false);
    if (x == null) return null;
    return PickedPhoto(x.path, await x.readAsBytes());
  }

  static Future<List<PickedPhoto>> pickMany({int limit = 9}) async {
    final xs = await _picker.pickMultiImage(limit: limit, requestFullMetadata: false);
    final out = <PickedPhoto>[];
    for (final x in xs) {
      out.add(PickedPhoto(x.path, await x.readAsBytes()));
    }
    return out;
  }

  /// Ghi một `ui.Image` ra file (JPEG hoặc PNG) trong thư mục tạm; trả đường dẫn.
  /// ML Kit đọc file này để nhận diện mặt và tách nền trên đúng ảnh đã cắt/xoay.
  static Future<String> writeTemp(ui.Image image, {String name = 'work', bool png = false, int quality = 92}) async {
    final rgba = await rgbaFromImage(image);
    final bytes = await compute(_encode, _EncodeJob(rgba, image.width, image.height, png, quality));
    final dir = await _tempDir();
    final file = File('${dir.path}/xitu-$name-${DateTime.now().millisecondsSinceEpoch}.${png ? 'png' : 'jpg'}');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  /// path_provider là plugin; khi không có (chạy thử trên máy tính, `flutter test`)
  /// dùng thư mục tạm của hệ thống.
  static Future<Directory> _tempDir() async {
    try {
      return await getTemporaryDirectory();
    } catch (_) {
      return Directory.systemTemp;
    }
  }

  static Future<Uint8List> encode(ui.Image image, {bool png = false, int quality = 95}) async {
    final rgba = await rgbaFromImage(image);
    return compute(_encode, _EncodeJob(rgba, image.width, image.height, png, quality));
  }

  /// Lưu vào thư viện ảnh của máy (album "Ảnh Xinh").
  static Future<void> saveToGallery(Uint8List bytes, {bool png = false}) async {
    if (!await Gal.hasPermission()) {
      final ok = await Gal.requestPermission();
      if (!ok) throw const GalleryPermissionDenied();
    }
    await Gal.putImageBytes(bytes, album: 'XiTu', name: 'xitu-${DateTime.now().millisecondsSinceEpoch}');
  }
}

class GalleryPermissionDenied implements Exception {
  const GalleryPermissionDenied();
  @override
  String toString() => 'Chưa được phép lưu vào thư viện ảnh.';
}

class _EncodeJob {
  const _EncodeJob(this.rgba, this.width, this.height, this.png, this.quality);
  final Uint8List rgba;
  final int width;
  final int height;
  final bool png;
  final int quality;
}

Uint8List _encode(_EncodeJob j) {
  final image = img.Image.fromBytes(width: j.width, height: j.height, bytes: j.rgba.buffer, numChannels: 4);
  if (j.png) return img.encodePng(image, level: 4);
  // JPEG không có alpha: bỏ kênh alpha để tránh nền đen ở ảnh trong suốt.
  final rgb = image.convert(numChannels: 3);
  return img.encodeJpg(rgb, quality: j.quality);
}
