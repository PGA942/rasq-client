// PlusEdit の組み込みの画面効果「エッジ抽出」(D-716)。明るさのソーベルで輪郭を出す。
// 1 つ目の uniform は大きさ、1 つ目のサンプラーは元の絵(ImageFilter.shader の決まり、書き出しでも同じ順に入れる)。
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uStrength;
uniform float uThreshold;
uniform float uMix;
uniform sampler2D uTexture;

out vec4 fragColor;

float lum(vec2 uv) {
  vec4 c = texture(uTexture, uv);
  return dot(c.rgb, vec3(0.2126, 0.7152, 0.0722));
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  vec2 px = 1.0 / uSize;
  float tl = lum(uv + px * vec2(-1.0, -1.0));
  float t  = lum(uv + px * vec2( 0.0, -1.0));
  float tr = lum(uv + px * vec2( 1.0, -1.0));
  float l  = lum(uv + px * vec2(-1.0,  0.0));
  float r  = lum(uv + px * vec2( 1.0,  0.0));
  float bl = lum(uv + px * vec2(-1.0,  1.0));
  float b  = lum(uv + px * vec2( 0.0,  1.0));
  float br = lum(uv + px * vec2( 1.0,  1.0));
  float gx = -tl - 2.0 * l - bl + tr + 2.0 * r + br;
  float gy = -tl - 2.0 * t - tr + bl + 2.0 * b + br;
  float e = sqrt(gx * gx + gy * gy) * uStrength;
  e = e < uThreshold ? 0.0 : clamp(e, 0.0, 1.0);
  vec4 src = texture(uTexture, uv);
  vec3 edge = vec3(e);
  fragColor = vec4(mix(edge, src.rgb, uMix) * src.a, src.a);
}
