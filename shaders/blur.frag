#version 460 core
// Làm mờ Gauss một chiều (chạy hai lần: ngang rồi dọc).
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;   // kích thước ảnh nguồn (px)
uniform vec2 uDir;    // (1,0) ngang hoặc (0,1) dọc
uniform float uStep;  // khoảng cách giữa các mẫu (px)
uniform sampler2D uImage;

out vec4 fragColor;

// Trọng số Gauss σ≈3 theo đơn vị mẫu (không dùng mảng: SkSL/GLES không hỗ trợ).
void tap(vec2 uv, vec2 o, float w, inout vec3 acc, inout float total) {
  acc += texture(uImage, clamp(uv + o, 0.0, 1.0)).rgb * w;
  acc += texture(uImage, clamp(uv - o, 0.0, 1.0)).rgb * w;
  total += 2.0 * w;
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  vec2 d = uDir * uStep / uSize;
  vec3 acc = texture(uImage, uv).rgb * 0.1330;
  float total = 0.1330;
  tap(uv, d * 1.0, 0.1259, acc, total);
  tap(uv, d * 2.0, 0.1067, acc, total);
  tap(uv, d * 3.0, 0.0810, acc, total);
  tap(uv, d * 4.0, 0.0551, acc, total);
  tap(uv, d * 5.0, 0.0335, acc, total);
  tap(uv, d * 6.0, 0.0182, acc, total);
  fragColor = vec4(acc / total, 1.0);
}
