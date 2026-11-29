#!/usr/bin/env bash
# Tạo thư mục android/ (nếu chưa có) và chỉnh các thiết lập mà plugin yêu cầu.
# Chạy tại thư mục gốc dự án, trên máy đã cài Flutter:
#   bash tool/prepare_android.sh
set -euo pipefail

if [ ! -d android ]; then
  flutter create --platforms=android --org vn.ndb --project-name anh_xinh .
fi

GRADLE_KTS=android/app/build.gradle.kts
GRADLE_GROOVY=android/app/build.gradle
if [ -f "$GRADLE_KTS" ]; then
  # minSdk 24: yêu cầu của gal; ML Kit cần 21.
  sed -i -E 's/minSdk = flutter\.minSdkVersion/minSdk = 24/' "$GRADLE_KTS"
  grep -q 'minSdk = 24' "$GRADLE_KTS" || echo "CẢNH BÁO: không đặt được minSdk trong $GRADLE_KTS"
elif [ -f "$GRADLE_GROOVY" ]; then
  sed -i -E 's/minSdkVersion flutter\.minSdkVersion/minSdkVersion 24/; s/minSdk = flutter\.minSdkVersion/minSdk = 24/' "$GRADLE_GROOVY"
fi

MANIFEST=android/app/src/main/AndroidManifest.xml
# Tên app hiển thị.
sed -i -E 's/android:label="[^"]*"/android:label="Ảnh Xinh"/' "$MANIFEST"
# Quyền ghi thư viện ảnh trên Android 9 trở xuống (gal); Android 10+ không cần.
if ! grep -q 'WRITE_EXTERNAL_STORAGE' "$MANIFEST"; then
  sed -i 's#<application#<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="29" />\n    <application#' "$MANIFEST"
fi

echo "android/ đã sẵn sàng."
