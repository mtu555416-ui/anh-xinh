/// Tách người khỏi nền bằng ML Kit Selfie Segmentation (trên máy).
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:google_mlkit_selfie_segmentation/google_mlkit_selfie_segmentation.dart';

import '../core/inpaint.dart';

/// Mặt nạ 8-bit (255 = người) ở kích thước [width]×[height].
class PersonMask {
  PersonMask(this.data, this.width, this.height);
  final Uint8List data;
  final int width;
  final int height;

  PersonMask resized(int w, int h) => PersonMask(resizeMask(data, width, height, w, h), w, h);
  PersonMask feathered(int radius) => PersonMask(featherMask(data, width, height, radius), width, height);
  PersonMask inverted() => PersonMask(Uint8List.fromList([for (final v in data) 255 - v]), width, height);
}

abstract class SegmentService {
  Future<PersonMask?> segment(String imagePath);
  Future<void> dispose();
}

class MlKitSegmentService implements SegmentService {
  SelfieSegmenter? _segmenter;

  SelfieSegmenter get _s => _segmenter ??= SelfieSegmenter(mode: SegmenterMode.single, enableRawSizeMask: true);

  @override
  Future<PersonMask?> segment(String imagePath) async {
    if (!await File(imagePath).exists()) return null;
    final mask = await _s.processImage(InputImage.fromFilePath(imagePath));
    if (mask == null || mask.width <= 0 || mask.height <= 0) return null;
    final out = Uint8List(mask.width * mask.height);
    final conf = mask.confidences;
    final n = out.length < conf.length ? out.length : conf.length;
    for (var i = 0; i < n; i++) {
      // Biên mềm quanh 0.5 để tóc và mép áo không bị răng cưa.
      final c = conf[i];
      final v = ((c - 0.35) / 0.3).clamp(0.0, 1.0);
      out[i] = (v * 255).round();
    }
    return PersonMask(out, mask.width, mask.height);
  }

  @override
  Future<void> dispose() async {
    await _segmenter?.close();
    _segmenter = null;
  }
}

class NoSegmentService implements SegmentService {
  @override
  Future<PersonMask?> segment(String imagePath) async => null;

  @override
  Future<void> dispose() async {}
}
