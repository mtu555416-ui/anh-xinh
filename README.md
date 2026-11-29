# Ảnh Xinh

App chỉnh ảnh và làm đẹp kiểu Meitu / Xingtu (醒图), viết bằng Flutter. **Mọi xử lý chạy trên máy**: không tài khoản, không máy chủ, không gửi ảnh đi đâu.

"Ảnh Xinh" là tên tạm; đổi tên hiển thị trong `tool/prepare_android.sh` (dòng `android:label`) và `lib/main.dart`.

## Chức năng

| Nhóm | Có gì |
|---|---|
| **Một chạm** | 8 bộ làm đẹp + cái nhìn dựng sẵn (Tự nhiên, Trong trẻo, Nữ thần, Phim, Hồng Kông, Ẩm thực, Phong cảnh, Đen trắng) |
| **Filter** | 25 filter trong 10 danh mục (Tự nhiên, Phim, Hồng Kông, Nhật, Hàn, Retro, Đen trắng, Ẩm thực, Phong cảnh, Cyber); thanh cường độ; ảnh thu nhỏ của từng filter áp lên chính ảnh đang sửa |
| **Chỉnh** | Phơi sáng, độ sáng, tương phản, độ rực, sống động, nhiệt độ, sắc, vùng sáng/tối, trắng/đen, độ nét, rõ nét, khử sương, phai, hạt, tối góc; **HSL 8 dải**; **đường cong** 4 kênh; **tách tông** |
| **Làm đẹp** | Mịn da (tách tần số, chỉ trong vùng da của mặt), trắng da, **xoá mụn một chạm**, trắng răng, sáng mắt, giảm quầng thâm |
| **Tạo hình** | 16 thông số: gọn mặt, nhỏ đầu, góc hàm, gò má, cằm dài/V, trán, to mắt, khoảng mắt, đuôi mắt, thon mũi, sống mũi, dài mũi, cỡ miệng, dày môi, cười — biến dạng lưới trên GPU |
| **Trang điểm** | Son (lì/bóng/nhoè, 10 màu + tuỳ chọn), má hồng, phấn mắt, kẻ mắt, lông mày, tạo khối, bắt sáng |
| **Cắt** | Tỉ lệ 1:1, 4:5, 3:4, 9:16, 16:9, 4:3, 3:2, tự do; xoay 90°, lật, chỉnh thẳng ±45° |
| **Nền** | Tách người trên máy (ML Kit) → mờ nền, đổi màu nền, thay ảnh nền, **cắt dán PNG trong suốt**; cọ sửa vùng giữ lại |
| **Xoá vật thể** | Tô lên vật, chữ, dây điện, người lạ → lấp bằng thuật toán kim tự tháp (tốt với vùng nhỏ) |
| **Chữ** | 6 font đủ dấu tiếng Việt (Be Vietnam Pro, Anton, Playfair, Lobster, Pacifico, Dancing Script); kiểu Thường/Nền/Viền/Bóng/Neon/Đánh dấu; kéo, xoay, phóng trực tiếp trên ảnh |
| **Sticker** | 16 sticker véc-tơ đổi màu được, 32 emoji, dán ảnh/PNG từ máy (ví dụ ảnh đã tách nền) |
| **Khung** | Viền trắng/đen, Polaroid, phim 35mm, bo góc, tối mép, mốc ngày |
| **Ghép ảnh** | 2–9 ảnh, 11 bố cục, 4 tỉ lệ, khe, màu nền, kéo/phóng từng ô |
| **Chung** | Hoàn tác/làm lại 60 bước, giữ để so ảnh gốc, phóng xem chi tiết, lưu JPEG chất lượng 95 vào album "Ảnh Xinh" |

**Không có trong bản này** (Meitu/Xingtu làm trên máy chủ bằng mô hình tạo sinh): đổi kiểu tóc/màu tóc bằng AI, mở rộng ảnh, chân dung AI/avatar, đổi trang phục, mẫu (template) tải từ cộng đồng, xoá vật thể lớn có hoạ tiết phức tạp. Đã chừa chỗ ghép: `lib/ml/generative_service.dart` — viết một lớp con gọi API của NDB và đăng ký trong `main.dart`, tab **AI** sẽ tự hiện.

## Lấy file APK

Kho mã có sẵn GitHub Actions. Cách làm:

1. Tạo kho mới trên GitHub (tài khoản `mtu555416-ui`), tải toàn bộ thư mục này lên nhánh `main` (kéo-thả trên web hoặc `git push`).
2. Vào tab **Actions** → workflow **Build APK** chạy tự động (hoặc bấm **Run workflow**). Mất khoảng 10–15 phút lần đầu.
3. Khi xong, vào tab **Releases** → tải `anh-xinh-<số>.apk` trực tiếp từ điện thoại → cài (cho phép "cài từ nguồn không xác định").

APK là bản ký debug: cài và dùng bình thường, nhưng muốn đưa lên CH Play cần ký bằng keystore riêng (xem tài liệu Flutter "Build and release an Android app").

Build trên máy tính có Flutter (≥ 3.35; đã phân tích với mã nguồn 3.47.9):

```bash
flutter pub get
bash tool/prepare_android.sh      # tạo android/, đặt minSdk 24 và tên app
flutter build apk --release       # → build/app/outputs/flutter-apk/app-release.apk
```

iOS: `flutter create --platforms=ios .` rồi mở `ios/Runner.xcworkspace`; đặt nền tảng tối thiểu iOS 15.5 (ML Kit) trong Podfile; thêm `NSPhotoLibraryUsageDescription`, `NSCameraUsageDescription`, `NSPhotoLibraryAddUsageDescription` vào `Info.plist`.

## Cách hoạt động

```
ảnh gốc ──► Giai đoạn A: tạo hình (lưới GPU) + sửa cục bộ + trang điểm ──► ảnh A
                                                                          │
            bản mờ của A (1/3 độ phân giải, Gauss hai chiều) ◄────────────┘
                                                                          │
ảnh A + bản mờ + LUT filter + bảng đường cong ──► shader màu (1 lần vẽ) ──► lớp phủ chữ/sticker/khung
```

- Giai đoạn A và bản mờ chỉ tính lại khi tham số làm đẹp/trang điểm đổi. Mọi thanh trượt màu chỉ đổi uniform của shader, nên kéo là thấy ngay.
- Xem trước dùng ảnh ≤ 1440 px; lưu dùng ảnh đầy đủ (≤ 4096 px cạnh dài) qua **cùng mã**, nên kết quả giống xem trước.
- Filter định nghĩa bằng tham số (`lib/core/filters.dart`), nướng thành LUT 32³ trong vài chục ms. Thêm filter mới = thêm một mục trong danh sách.
- Khuôn mặt: ML Kit trả 15 đường viền → `FaceGeometry` (thuần Dart) → tạo hình và trang điểm làm trên lớp này, không phụ thuộc ML Kit. Tối đa 4 mặt.
- Cắt, xoá vật thể, thay nền "nướng" vào ảnh nền (tạo phiên bản mới, có hoàn tác); các chỉnh khác không phá huỷ.

### Cấu trúc

```
lib/core/      công thức, filter→LUT, đường cong, hình học mặt, warp, inpaint, lớp phủ, bố cục ghép  (thuần Dart)
lib/render/    shader pipeline, giai đoạn A, bộ vẽ ảnh, bộ vẽ lớp phủ, texture
lib/ml/        ML Kit (mặt, tách nền), chọn/lưu ảnh, chỗ ghép AI máy chủ
lib/ui/        trang chủ, editor + 9 bảng, cắt, mặt nạ (xoá/sửa nền), nền, ghép ảnh
shaders/       photo.frag (màu + da), blur.frag
tool/          check_core.dart, check_shaders.sh, prepare_android.sh
```

## Đã kiểm và chưa kiểm

**Đã kiểm trong môi trường viết code** (Dart 3.13.7, mã nguồn Flutter 3.47.9 và các plugin đúng phiên bản):

- `flutter_lints` đầy đủ trên toàn bộ `lib/` và `tool/`: không lỗi, không cảnh báo.
- `dart run tool/check_core.dart`: 47/47 phép kiểm lõi — JSON khứ hồi, đường cong đơn điệu, LUT (gốc giữ màu, đen trắng R=G=B), hình học mặt, chiều biến dạng của gọn mặt/to mắt/thon mũi, giới hạn đỉnh lưới, xoá vật thể lấp đúng màu, mặt nạ mềm, bố cục ghép phủ kín.
- Hai shader biên dịch qua glslc với đúng cấu hình `impellerc` dùng (OpenGL, SPIR-V 1.0, tự gán location/binding).

**Chưa kiểm** — môi trường không có Flutter engine, không chạy được trên thiết bị:

- Toàn bộ giao diện và cử chỉ trên điện thoại thật. Lần build đầu rất có thể cần chỉnh.
- Shader chạy thật trên Impeller (Android Vulkan/GLES, iOS Metal): cú pháp đã đúng, nhưng hành vi lấy mẫu texture và tốc độ cần xem trên máy.
- Chất lượng làm đẹp/trang điểm trên ảnh thật — các hệ số (bán kính, cường độ) trong `warp.dart` và `face_stage.dart` được đặt theo kinh nghiệm, cần tinh chỉnh sau khi nhìn kết quả.
- Độ chính xác đường viền ML Kit với ảnh nghiêng, nhiều mặt, mặt nhỏ.
- Bộ nhớ với ảnh 12 MP trên máy yếu: đã giới hạn 4096 px và tối đa 4 phiên bản ảnh nền.

## Giới hạn hiện tại

- Chữ không tự xuống dòng; ngắt dòng bằng Enter.
- Tạo hình áp cùng mức cho mọi mặt trong ảnh (chưa chọn từng mặt).
- Mặt nghiêng mạnh (> 30°) làm trang điểm lệch vì các vùng phấn mắt/má hồng vẽ theo ê-líp thẳng.
- Xoá vật thể chỉ tốt với vùng nhỏ hoặc nền đơn giản.
- Chưa có lưu dự án để sửa tiếp sau khi đóng app (công thức có JSON sẵn, chỉ thiếu màn hình).
- Camera: dùng máy ảnh hệ thống, chưa có xem trước làm đẹp trực tiếp (phần này thuộc app beauty camera).

## Giấy phép thành phần

Font Be Vietnam Pro, Anton, Playfair Display, Lobster, Pacifico, Dancing Script: SIL Open Font License (file OFL kèm trong `assets/fonts/`). ML Kit: điều khoản Google ML Kit. Các gói Flutter: BSD/MIT theo từng gói.
