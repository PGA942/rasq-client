#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform vec4 uRegion;
uniform float uStrength;
uniform float uRadius;
uniform float uSoftness;
uniform float uIsFilter;
uniform sampler2D uTexture;
out vec4 fragColor;

void main() {
  vec2 point = FlutterFragCoord().xy;
  vec2 uv = point / uSize;
#ifdef IMPELLER_TARGET_OPENGLES
  if (uIsFilter > 0.5) uv.y = 1.0 - uv.y;
#endif
  vec4 source = texture(uTexture, uv);
  vec4 region = uRegion * uSize.xyxy;
  vec2 local = (point - region.xy) / max(region.zw, vec2(0.001));
  if (any(lessThan(local, vec2(0))) || any(greaterThanEqual(local, vec2(1)))) {
    fragColor = source;
    return;
  }
  float distanceFromCenter = length(local * 2.0 - 1.0) * 0.70710678;
  float vignette = smoothstep(uRadius, uRadius + max(0.001, uSoftness), distanceFromCenter);
  fragColor = vec4(source.rgb * (1.0 - uStrength * vignette), source.a);
}
