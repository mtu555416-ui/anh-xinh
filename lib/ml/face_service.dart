/// Nhận diện khuôn mặt bằng ML Kit (chạy trên máy, không cần mạng).
library;

import 'dart:io';

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../core/face.dart';

abstract class FaceService {
  /// Trả các khuôn mặt theo toạ độ điểm ảnh của file ảnh (đã xoay đúng EXIF
  /// như lúc giải mã).
  Future<List<FaceGeometry>> detect(String imagePath);
  Future<void> dispose();
}

class MlKitFaceService implements FaceService {
  FaceDetector? _detector;

  FaceDetector get _d => _detector ??= FaceDetector(
    options: FaceDetectorOptions(
      enableContours: true,
      enableLandmarks: false,
      enableClassification: false,
      performanceMode: FaceDetectorMode.accurate,
      minFaceSize: 0.08,
    ),
  );

  static const Map<FaceContourType, Contour> _map = {
    FaceContourType.face: Contour.face,
    FaceContourType.leftEyebrowTop: Contour.leftEyebrowTop,
    FaceContourType.leftEyebrowBottom: Contour.leftEyebrowBottom,
    FaceContourType.rightEyebrowTop: Contour.rightEyebrowTop,
    FaceContourType.rightEyebrowBottom: Contour.rightEyebrowBottom,
    FaceContourType.leftEye: Contour.leftEye,
    FaceContourType.rightEye: Contour.rightEye,
    FaceContourType.upperLipTop: Contour.upperLipTop,
    FaceContourType.upperLipBottom: Contour.upperLipBottom,
    FaceContourType.lowerLipTop: Contour.lowerLipTop,
    FaceContourType.lowerLipBottom: Contour.lowerLipBottom,
    FaceContourType.noseBridge: Contour.noseBridge,
    FaceContourType.noseBottom: Contour.noseBottom,
    FaceContourType.leftCheek: Contour.leftCheek,
    FaceContourType.rightCheek: Contour.rightCheek,
  };

  @override
  Future<List<FaceGeometry>> detect(String imagePath) async {
    if (!await File(imagePath).exists()) return const [];
    final faces = await _d.processImage(InputImage.fromFilePath(imagePath));
    final out = <FaceGeometry>[];
    for (final f in faces) {
      final contours = <Contour, List<Pt>>{};
      f.contours.forEach((type, contour) {
        final c = _map[type];
        if (c == null || contour == null) return;
        contours[c] = [for (final p in contour.points) Pt(p.x.toDouble(), p.y.toDouble())];
      });
      if (!contours.containsKey(Contour.face)) continue;
      final b = f.boundingBox;
      out.add(FaceGeometry(contours: contours, box: [b.left, b.top, b.right, b.bottom], rollDegrees: f.headEulerAngleZ ?? 0));
    }
    // Mặt lớn nhất trước: các bảng chỉnh "mặt chính" dùng phần tử đầu.
    out.sort((a, b) => (b.faceWidth * b.faceHeight).compareTo(a.faceWidth * a.faceHeight));
    return out.take(4).toList();
  }

  @override
  Future<void> dispose() async {
    await _detector?.close();
    _detector = null;
  }
}

/// Dùng khi không có ML Kit (ví dụ chạy thử trên máy tính): không có mặt nào.
class NoFaceService implements FaceService {
  @override
  Future<List<FaceGeometry>> detect(String imagePath) async => const [];

  @override
  Future<void> dispose() async {}
}
