#version 460 core
#include <flutter/runtime_effect.glsl>

// Slow bands of light, like gold leaf catching a lamp.
uniform vec2 uSize;
uniform float uTime;
uniform vec3 uBase;
uniform vec3 uGlow;

out vec4 fragColor;

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  float t = uTime * 6.2831853;
  float a = sin(uv.x * 3.1 + t + sin(uv.y * 4.0 - t) * 1.3);
  float b = sin((uv.x + uv.y) * 2.3 - t + a);
  float band = pow(max(0.0, 0.5 * a + 0.5 * b), 3.0);
  float fade = 1.0 - smoothstep(0.0, 1.0, uv.y);
  fragColor = vec4(mix(uBase, uGlow, band * fade * 0.38), 1.0);
}
