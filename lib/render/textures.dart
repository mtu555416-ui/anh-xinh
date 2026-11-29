/// Tạo ảnh GPU (`ui.Image`) từ dữ liệu điểm ảnh và ngược lại.
library;

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

Future<ui.Image> imageFromRgba(Uint8List rgba, int width, int height) {
  final c = Completer<ui.Image>();
  ui.decodeImageFromPixels(rgba, width, height, ui.PixelFormat.rgba8888, c.complete);
  return c.future;
}

Future<Uint8List> rgbaFromImage(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  if (data == null) throw StateError('Không đọc được điểm ảnh.');
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

/// Giải mã file ảnh (JPEG/PNG/WebP/HEIC tuỳ nền tảng), tôn trọng EXIF, và
/// thu về [maxSide] nếu cần để tiết kiệm bộ nhớ.
Future<ui.Image> decodeImageBytes(Uint8List bytes, {int? maxSide}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final descriptor = await ui.ImageDescriptor.encoded(buffer);
  int? tw, th;
  if (maxSide != null && (descriptor.width > maxSide || descriptor.height > maxSide)) {
    if (descriptor.width >= descriptor.height) {
      tw = maxSide;
    } else {
      th = maxSide;
    }
  }
  final codec = await descriptor.instantiateCodec(targetWidth: tw, targetHeight: th);
  final frame = await codec.getNextFrame();
  codec.dispose();
  descriptor.dispose();
  buffer.dispose();
  return frame.image;
}

/// Vẽ lại ảnh ở kích thước khác (GPU).
Future<ui.Image> resizeImage(ui.Image src, int width, int height, {ui.FilterQuality quality = ui.FilterQuality.medium}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawImageRect(
    src,
    ui.Rect.fromLTWH(0, 0, src.width.toDouble(), src.height.toDouble()),
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    ui.Paint()..filterQuality = quality,
  );
  final pic = recorder.endRecording();
  final out = await pic.toImage(width, height);
  pic.dispose();
  return out;
}

/// Kích thước sau khi thu về [maxSide] (giữ tỉ lệ, cạnh chẵn).
(int, int) fitWithin(int w, int h, int maxSide) {
  if (w <= maxSide && h <= maxSide) return (w & ~1, h & ~1);
  final k = maxSide / (w > h ? w : h);
  return ((w * k).round() & ~1, (h * k).round() & ~1);
}

/// Ảnh 1×1 trắng đục (texture mặt nạ "toàn bộ").
Future<ui.Image> whiteImage() => imageFromRgba(Uint8List.fromList(const [255, 255, 255, 255]), 1, 1);
