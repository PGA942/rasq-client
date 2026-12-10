// PlusEdit の組み込みの画面効果「ノイズ」(D-716)。粒の大きさごとに乱数を足す。時刻で動く。
// 1 つ目の uniform は大きさ、1 つ目のサンプラーは元の絵(ImageFilter.shader の決まり)。
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uAmount;
uniform float uGrain;
uniform float uMono;
uniform float uTime;
uniform sampler2D uTexture;

out vec4 fragColor;

float hash(vec2 p) {
  return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv = frag / uSize;
  vec4 src = texture(uTexture, uv);
  vec2 cell = floor(frag / max(uGrain, 1.0)) + vec2(uTime * 61.0, uTime * 17.0);
  float n = hash(cell) - 0.5;
  vec3 noise = uMono > 0.5 ? vec3(n) : vec3(n, hash(cell + 7.3) - 0.5, hash(cell + 13.1) - 0.5);
  fragColor = vec4(clamp(src.rgb + noise * uAmount * src.a, 0.0, 1.0), src.a);
}
