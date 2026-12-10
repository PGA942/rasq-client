#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform vec4 uRegion;
uniform vec2 uRed;
uniform vec2 uGreen;
uniform vec2 uBlue;
uniform float uIsFilter;
uniform sampler2D uTexture;
out vec4 fragColor;

vec4 sampleSource(vec2 point) {
  vec2 uv = point / uSize;
#ifdef IMPELLER_TARGET_OPENGLES
  if (uIsFilter > 0.5) uv.y = 1.0 - uv.y;
#endif
  return texture(uTexture, uv);
}

vec4 sampleChannel(vec2 point, vec2 shift, vec4 region) {
  float side = min(region.z, region.w);
  vec2 lo = region.xy + vec2(0.5);
  vec2 hi = max(lo, region.xy + region.zw - vec2(0.5));
  return sampleSource(clamp(point - shift * side, lo, hi));
}

void main() {
  vec2 point = FlutterFragCoord().xy;
  vec4 region = uRegion * uSize.xyxy;
  vec2 local = point - region.xy;
  if (any(lessThan(local, vec2(0))) || any(greaterThanEqual(local, region.zw))) {
    fragColor = sampleSource(point);
    return;
  }
  vec4 red = sampleChannel(point, uRed, region);
  vec4 green = sampleChannel(point, uGreen, region);
  vec4 blue = sampleChannel(point, uBlue, region);
  fragColor = vec4(red.r, green.g, blue.b, max(red.a, max(green.a, blue.a)));
}
