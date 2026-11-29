#version 460 core
// Shader màu chính của Ảnh Xinh: làm mịn da, filter LUT, chỉnh màu, đường cong,
// HSL theo dải, tách tông, phai, hạt, vignette. Một lần vẽ cho cả ảnh.
//
// Thứ tự uniform float ở đây phải khớp với `PhotoUniforms` trong
// lib/render/shader_pipeline.dart (đặt theo đúng thứ tự khai báo).
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;        // kích thước ảnh (px)
uniform vec4 uA;           // exposure(EV), brightness, contrast, saturation   (−1..1)
uniform vec4 uB;           // vibrance, temperature, tint, highlights
uniform vec4 uC;           // shadows, whites, blacks, sharpen
uniform vec4 uD;           // clarity, fade, grain, vignette
uniform vec4 uE;           // dehaze, filterStrength(0..1), smooth(0..1), whiten(0..1)
uniform vec4 uF;           // splitShadowHue(deg), splitShadowAmt, splitHighHue(deg), splitHighAmt
uniform vec4 uHsl0;        // dải 0 (h,s,l) + dải 1 h
uniform vec4 uHsl1;        // dải 1 (s,l) + dải 2 (h,s)
uniform vec4 uHsl2;        // dải 2 l + dải 3 (h,s,l)
uniform vec4 uHsl3;        // dải 4 (h,s,l) + dải 5 h
uniform vec4 uHsl4;        // dải 5 (s,l) + dải 6 (h,s)
uniform vec4 uHsl5;        // dải 6 l + dải 7 (h,s,l)
uniform vec4 uFace0;       // ê-líp mặt 0: cx, cy (uv), rx, ry (uv)
uniform vec4 uFace1;
uniform vec4 uFace2;
uniform vec4 uFace3;
uniform vec4 uG;           // faceCount, grainSeed, lutEnabled, curveEnabled

uniform sampler2D uImage;  // ảnh đã tạo hình + trang điểm
uniform sampler2D uBlur;   // bản làm mờ của uImage
uniform sampler2D uCurve;  // 256×1: R,G,B đường cong từng kênh
uniform sampler2D uLut;
uniform sampler2D uMask;       // vùng da mặt (trắng = làm mịn); 1×1 trắng khi không có mặt    // 1024×32: LUT 3D 32³ của filter

out vec4 fragColor;

const float LUT_N = 32.0;

float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

vec3 rgb2hsl(vec3 c) {
  float mx = max(c.r, max(c.g, c.b));
  float mn = min(c.r, min(c.g, c.b));
  float l = (mx + mn) * 0.5;
  float d = mx - mn;
  if (d < 1e-5) return vec3(0.0, 0.0, l);
  float s = l > 0.5 ? d / (2.0 - mx - mn) : d / (mx + mn);
  float h;
  if (mx == c.r) h = (c.g - c.b) / d + (c.g < c.b ? 6.0 : 0.0);
  else if (mx == c.g) h = (c.b - c.r) / d + 2.0;
  else h = (c.r - c.g) / d + 4.0;
  return vec3(h * 60.0, s, l);
}

float hue2rgb(float p, float q, float t) {
  if (t < 0.0) t += 1.0;
  if (t > 1.0) t -= 1.0;
  if (t < 1.0 / 6.0) return p + (q - p) * 6.0 * t;
  if (t < 0.5) return q;
  if (t < 2.0 / 3.0) return p + (q - p) * (2.0 / 3.0 - t) * 6.0;
  return p;
}

vec3 hsl2rgb(vec3 hsl) {
  float h = mod(mod(hsl.x, 360.0) + 360.0, 360.0) / 360.0;
  float s = hsl.y, l = hsl.z;
  if (s <= 0.0) return vec3(l);
  float q = l < 0.5 ? l * (1.0 + s) : l + s - l * s;
  float p = 2.0 * l - q;
  return vec3(hue2rgb(p, q, h + 1.0 / 3.0), hue2rgb(p, q, h), hue2rgb(p, q, h - 1.0 / 3.0));
}

// Trọng số của sắc độ h với một dải tâm c, rộng w (cùng công thức với Dart).
float bandWeight(float h, float c, float w) {
  float d = abs(h - c);
  d = mod(d, 360.0);
  if (d > 180.0) d = 360.0 - d;
  return d >= w ? 0.0 : 0.5 + 0.5 * cos(3.14159265 * d / w);
}

vec3 sampleLut(vec3 c) {
  // Ô (r, g, b): x = b·32 + r, y = g. Lấy hai lát b liền kề rồi nội suy.
  float b = c.b * (LUT_N - 1.0);
  float b0 = floor(b);
  float b1 = min(b0 + 1.0, LUT_N - 1.0);
  float fb = b - b0;
  float r = c.r * (LUT_N - 1.0) + 0.5;
  float g = (c.g * (LUT_N - 1.0) + 0.5) / LUT_N;
  float x0 = (b0 * LUT_N + r) / (LUT_N * LUT_N);
  float x1 = (b1 * LUT_N + r) / (LUT_N * LUT_N);
  vec3 s0 = texture(uLut, vec2(x0, g)).rgb;
  vec3 s1 = texture(uLut, vec2(x1, g)).rgb;
  return mix(s0, s1, fb);
}

float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

// Mặt nạ da: YCbCr nằm trong vùng màu da, biên mềm.
float skinMask(vec3 c) {
  float y = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b;
  float cb = 0.5 - 0.168736 * c.r - 0.331264 * c.g + 0.5 * c.b;
  float cr = 0.5 + 0.5 * c.r - 0.418688 * c.g - 0.081312 * c.b;
  float mcb = smoothstep(0.27, 0.32, cb) * (1.0 - smoothstep(0.50, 0.55, cb));
  float mcr = smoothstep(0.50, 0.54, cr) * (1.0 - smoothstep(0.68, 0.73, cr));
  float my = smoothstep(0.10, 0.22, y);
  return mcb * mcr * my;
}

// Một ê-líp mặt: 1 trong lòng, 0 ngoài, mép mềm.
float oneFace(vec2 uv, vec4 f, float on) {
  vec2 d = (uv - f.xy) / max(f.zw, vec2(1e-4));
  return on * (1.0 - smoothstep(0.75, 1.15, length(d)));
}

float faceMask(vec2 uv) {
  float n = uG.x;
  float m = oneFace(uv, uFace0, (n > 0.5 && uFace0.z > 0.0) ? 1.0 : 0.0);
  m = max(m, oneFace(uv, uFace1, (n > 1.5 && uFace1.z > 0.0) ? 1.0 : 0.0));
  m = max(m, oneFace(uv, uFace2, (n > 2.5 && uFace2.z > 0.0) ? 1.0 : 0.0));
  m = max(m, oneFace(uv, uFace3, (n > 3.5 && uFace3.z > 0.0) ? 1.0 : 0.0));
  return m;
}

// Cộng dồn một dải HSL: w = trọng số, hsl = (dh, ds, dl) của dải.
// (Không dùng mảng: backend OpenGL ES của Impeller không hỗ trợ khởi tạo mảng.)
void band(float h, float c, float wdt, vec3 hsl, inout vec4 acc) {
  float w = bandWeight(h, c, wdt);
  acc += vec4(w * hsl, w);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  vec3 c = texture(uImage, uv).rgb;
  vec3 blurred = texture(uBlur, uv).rgb;

  float exposure = uA.x, brightness = uA.y, contrast = uA.z, saturation = uA.w;
  float vibrance = uB.x, temperature = uB.y, tint = uB.z, highlights = uB.w;
  float shadows = uC.x, whites = uC.y, blacks = uC.z, sharpen = uC.w;
  float clarity = uD.x, fade = uD.y, grain = uD.z, vignette = uD.w;
  float dehaze = uE.x, filterStrength = uE.y, smoothAmt = uE.z, whiten = uE.w;

  // ---- Làm đẹp da (trước mọi chỉnh màu để màu da không lệch).
  if (smoothAmt > 0.0 || whiten > 0.0) {
    float skin = skinMask(c);
    // Có mặt: vùng da theo hình học (đã khoét mắt/mày/môi/lỗ mũi) × màu da.
    // Không mặt: chỉ màu da, mức nhẹ.
    float region = uG.x >= 0.5 ? texture(uMask, uv).r : 0.7;
    float mask = skin * region;
    if (smoothAmt > 0.0) {
      // Tách tần số có giữ mép: chỉ ép chi tiết biên độ nhỏ (lỗ chân lông,
      // vết), giữ nguyên mép mạnh (mí mắt, viền môi, bóng mũi).
      vec3 detail = c - blurred;
      float amp = abs(dot(detail, vec3(0.299, 0.587, 0.114)));
      float edge = smoothstep(0.055, 0.17, amp);
      float strength = smoothAmt * mask * (1.0 - edge);
      // Giữ lại 12% chi tiết ở mức tối đa để da không thành nhựa.
      c = mix(c, blurred + detail * 0.08, strength);
      // Mịn 100%: thêm chút sáng mềm (glow) ở vùng da.
      c = mix(c, blurred, 0.12 * strength);
    }
    if (whiten > 0.0) {
      float w = whiten * mask * 0.45;
      vec3 lifted = 1.0 - (1.0 - c) * (1.0 - c * 0.6);
      c = mix(c, lifted, w);
      // Hơi hồng cho khoẻ: bớt vàng, thêm chút đỏ/xanh.
      c.r += w * 0.02;
      c.b += w * 0.05;
    }
  }

  // ---- Độ nét: unsharp 3×3.
  if (sharpen > 0.0) {
    vec2 px = 1.0 / uSize;
    vec3 n = texture(uImage, uv + vec2(0.0, -px.y)).rgb
           + texture(uImage, uv + vec2(0.0, px.y)).rgb
           + texture(uImage, uv + vec2(-px.x, 0.0)).rgb
           + texture(uImage, uv + vec2(px.x, 0.0)).rgb;
    vec3 local = (c * 4.0 + n) / 8.0;
    c = c + (c - local) * sharpen * 2.5;
  }
  // Rõ nét (clarity): tương phản cục bộ dùng bản mờ. Âm = mềm.
  if (clarity != 0.0) {
    float lc = luma(c), lb = luma(blurred);
    float diff = lc - lb;
    c += diff * clarity * 1.2;
  }

  // ---- Filter LUT (nền của cái nhìn), rồi các chỉnh tay chồng lên.
  if (uG.z > 0.5 && filterStrength > 0.0) {
    vec3 lc = sampleLut(clamp(c, 0.0, 1.0));
    c = mix(c, lc, filterStrength);
  }

  // ---- Khử mờ sương: hạ điểm đen theo độ tối, tăng rực nhẹ.
  if (dehaze != 0.0) {
    float k = dehaze * 0.3;
    c = clamp((c - k * 0.5) / (1.0 - k * 0.5), 0.0, 1.0);
    float l = luma(c);
    c = mix(vec3(l), c, 1.0 + dehaze * 0.25);
  }

  // ---- Phơi sáng, độ sáng.
  c *= exp2(exposure * 2.0);
  c += brightness * 0.25;
  c = clamp(c, 0.0, 1.0);

  // ---- Vùng sáng/tối/trắng/đen theo độ sáng.
  {
    float l = luma(c);
    // Vùng tối: nâng mạnh nhất ở tối-vừa (không kéo đen tuyền thành xám);
    // vùng sáng: hạ mạnh nhất ở sáng-vừa, không chạm điểm trắng.
    float sw = smoothstep(0.0, 0.10, l) * (1.0 - smoothstep(0.10, 0.55, l));
    float hw = smoothstep(0.45, 0.80, l) * (1.0 - 0.5 * smoothstep(0.80, 1.0, l));
    float wh = smoothstep(0.5, 1.0, l);
    float sh = 1.0 - smoothstep(0.0, 0.5, l);
    c += highlights * 0.32 * hw;
    c += shadows * 0.32 * sw;
    c += whites * 0.25 * wh * wh;
    c += blacks * 0.25 * sh * sh;
    c = clamp(c, 0.0, 1.0);
  }

  // ---- Tương phản (quanh 0.5).
  c = (c - 0.5) * (1.0 + contrast * 0.9) + 0.5;
  c = clamp(c, 0.0, 1.0);

  // ---- Nhiệt độ, sắc.
  c.r += temperature * 0.12;
  c.b -= temperature * 0.12;
  c.g -= tint * 0.1;
  c.r += tint * 0.04;
  c.b += tint * 0.04;
  c = clamp(c, 0.0, 1.0);

  // ---- Đường cong.
  if (uG.w > 0.5) {
    c = vec3(texture(uCurve, vec2(c.r, 0.5)).r,
             texture(uCurve, vec2(c.g, 0.5)).g,
             texture(uCurve, vec2(c.b, 0.5)).b);
  }

  // ---- HSL theo dải, độ rực, sống động.
  {
    vec3 hsl = rgb2hsl(c);
    float h = hsl.x, s = hsl.y, l = hsl.z;
    vec4 acc = vec4(0.0);
    band(h, 0.0, 30.0, vec3(uHsl0.x, uHsl0.y, uHsl0.z), acc);
    band(h, 30.0, 30.0, vec3(uHsl0.w, uHsl1.x, uHsl1.y), acc);
    band(h, 60.0, 45.0, vec3(uHsl1.z, uHsl1.w, uHsl2.x), acc);
    band(h, 120.0, 45.0, vec3(uHsl2.y, uHsl2.z, uHsl2.w), acc);
    band(h, 180.0, 45.0, vec3(uHsl3.x, uHsl3.y, uHsl3.z), acc);
    band(h, 240.0, 45.0, vec3(uHsl3.w, uHsl4.x, uHsl4.y), acc);
    band(h, 285.0, 45.0, vec3(uHsl4.z, uHsl4.w, uHsl5.x), acc);
    band(h, 330.0, 45.0, vec3(uHsl5.y, uHsl5.z, uHsl5.w), acc);
    if (acc.w > 0.0) {
      vec3 d = acc.xyz / acc.w;
      float strength = smoothstep(0.0, 0.25, s);   // xám không có sắc độ để đổi
      h += d.x * 45.0 * strength;
      s = clamp(s * (1.0 + d.y), 0.0, 1.0);
      l = clamp(l + d.z * 0.3 * strength, 0.0, 1.0);
    }
    s = clamp(s * (1.0 + saturation), 0.0, 1.0);
    s = clamp(s + vibrance * (1.0 - s) * s * 2.0, 0.0, 1.0);
    c = hsl2rgb(vec3(h, s, l));
  }

  // ---- Tách tông.
  if (uF.y != 0.0 || uF.w != 0.0) {
    float l = luma(c);
    vec3 sc = hsl2rgb(vec3(uF.x, 1.0, 0.5));
    vec3 hc = hsl2rgb(vec3(uF.z, 1.0, 0.5));
    c += (sc - 0.5) * uF.y * 0.4 * (1.0 - l) * (1.0 - l);
    c += (hc - 0.5) * uF.w * 0.4 * l * l;
    c = clamp(c, 0.0, 1.0);
  }

  // ---- Phai màu.
  c = c * (1.0 - fade * 0.6) + fade * 0.12;

  // ---- Hạt phim.
  if (grain > 0.0) {
    vec2 p = FlutterFragCoord().xy + vec2(uG.y * 17.0, uG.y * 31.0);
    float n = hash12(floor(p)) - 0.5;
    float l = luma(c);
    c += n * grain * 0.25 * (1.0 - l * 0.6);
  }

  // ---- Vignette: dương tối mép, âm sáng mép.
  if (vignette != 0.0) {
    vec2 d = (uv - 0.5) * vec2(1.0, uSize.y / uSize.x) * 2.0;
    float r = length(d) / 1.2;
    float v = smoothstep(0.35, 1.25, r);
    if (vignette > 0.0) c *= 1.0 - v * vignette * 0.85;
    else c += v * (-vignette) * 0.6;
  }

  fragColor = vec4(clamp(c, 0.0, 1.0), 1.0);
}
