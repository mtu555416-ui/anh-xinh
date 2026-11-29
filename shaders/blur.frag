#version 460 core
// Làm mờ Gauss một chiều (chạy hai lần: ngang rồi dọc).
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;   // kích thước ảnh nguồn (px)
uniform vec2 uDir;    // (1,0) ngang hoặc (0,1) dọc
uniform float uStep;  // khoảng cách giữa các mẫu (px)
uniform sampler2D uImage;

out vec4 fragColor;

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  vec2 d = uDir * uStep / uSize;
  // 13 mẫu, trọng số Gauss σ≈3 (tính theo đơn vị mẫu).
  float w[7] = float[7](0.1330, 0.1259, 0.1067, 0.0810, 0.0551, 0.0335, 0.0182);
  vec3 acc = texture(uImage, uv).rgb * w[0];
  float total = w[0];
  for (int i = 1; i < 7; i++) {
    vec2 o = d * float(i);
    acc += texture(uImage, clamp(uv + o, 0.0, 1.0)).rgb * w[i];
    acc += texture(uImage, clamp(uv - o, 0.0, 1.0)).rgb * w[i];
    total += 2.0 * w[i];
  }
  fragColor = vec4(acc / total, 1.0);
}
