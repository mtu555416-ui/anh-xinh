#!/bin/bash
# Kiểm cú pháp shader với cùng cấu hình shaderc mà impellerc dùng
# (OpenGL, SPIR-V 1.0, tự gán location/binding). Cần glslc và mã nguồn Flutter.
set -e
INC=${FLUTTER_SHADER_LIB:-/opt/sdk/flutter/engine/src/flutter/impeller/compiler/shader_lib}
for f in shaders/*.frag; do
  glslc -fshader-stage=fragment -fauto-map-locations -fauto-bind-uniforms -DIMPELLER_GRAPHICS_BACKEND -I"$INC" --target-env=opengl --target-spv=spv1.0 -std=460core -o /dev/null "$f"
  echo "ok  $f"
done
