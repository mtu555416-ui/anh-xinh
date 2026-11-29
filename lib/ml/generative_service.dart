/// Chỗ ghép các tính năng AI tạo sinh chạy trên máy chủ (đổi tóc, mở rộng
/// ảnh, chân dung AI, xoá vật thể lớn…).
///
/// App hiện không gọi máy chủ nào. Khi NDB có API (tự dựng hoặc thuê), viết
/// một lớp con và đăng ký trong `main.dart`; các nút tương ứng trong tab
/// "AI" sẽ tự hiện.
library;

import 'dart:typed_data';

class GenerativeCapability {
  const GenerativeCapability(this.id, this.label, this.description);
  final String id;
  final String label;
  final String description;
}

abstract class GenerativeService {
  /// Các tính năng dịch vụ này cung cấp (rỗng = ẩn mục AI máy chủ).
  List<GenerativeCapability> get capabilities;

  /// Gửi ảnh JPEG/PNG (và mặt nạ nếu tính năng cần), nhận lại ảnh PNG/JPEG.
  Future<Uint8List> run(String capabilityId, Uint8List image, {Uint8List? mask, Map<String, Object?> params = const {}});
}

/// Mặc định: không có máy chủ.
class NoGenerativeService implements GenerativeService {
  @override
  List<GenerativeCapability> get capabilities => const [];

  @override
  Future<Uint8List> run(String capabilityId, Uint8List image, {Uint8List? mask, Map<String, Object?> params = const {}}) {
    throw UnsupportedError('Chưa cấu hình máy chủ AI.');
  }
}
