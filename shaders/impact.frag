#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

// What leaves the point of an impact (lib/core/ui/burst.dart), in the flat style of the streak fire: a shockwave whose edge is never quite even,
// a second thinner one behind it, and for the bigger moments tapered rays. Distances are in radii: the wave ends at 1.
uniform vec2 uSize;     // pixels, the impact is in the middle
uniform float uRadius;  // pixels
uniform float uInner;   // where the wave starts (the edge of what was hit), in radii
uniform float uT;       // 0 impact, 1 over
uniform float uSeed;
uniform float uPower;   // 0 subtle: one wave; 0.5 medium: rays; 1 big
uniform vec3 uColor;
uniform vec3 uHot;

out vec4 fragColor;

const float TAU = 6.2831853;

float hash(float n) { return fract(sin(n * 127.1 + uSeed * 31.7) * 43758.5453); }

// Noise around the circle, without a seam.
float around(float a, float n, float shift) {
  float x = a / TAU * n + shift;
  float i = floor(x), f = fract(x);
  f = f * f * (3.0 - 2.0 * f);
  return mix(hash(mod(i, n) + shift * 0.0), hash(mod(i + 1.0, n)), f);
}

float ring(float r, float a, float t, float reach, float thick, float px) {
  if (t <= 0.0 || t >= 1.0) return 0.0;
  float e = 1.0 - pow(1.0 - t, 3.0);
  float at = mix(uInner, reach, e) + (around(a, 9.0, 0.0) - 0.5) * 0.012 * e;
  float w = thick * pow(1.0 - t, 1.6) * (0.8 + 0.4 * around(a, 7.0, 0.0));
  return smoothstep(-px, px, w - abs(r - at));
}

void main() {
  vec2 p = (FlutterFragCoord().xy - uSize * 0.5) / uRadius;
  float r = length(p);
  float a = atan(p.y, p.x) + 3.1415927;
  float px = 0.9 / uRadius;

  float first = ring(r, a, uT, 1.0, 0.045 + 0.012 * uPower, px);
  float second = ring(r, a, (uT - 0.14) / 0.86, 0.72, 0.02 + 0.006 * uPower, px) * step(0.25, uPower);

  float rays = 0.0;
  if (uPower > 0.25) {
    float n = uPower > 0.75 ? 22.0 : 14.0;
    float cell = floor(a / TAU * n);
    float mid = (cell + 0.5 + (hash(cell + 50.0) - 0.5) * 0.5) / n * TAU;
    float len = (0.35 + 0.65 * hash(cell + 90.0)) * (0.55 + 0.45 * uPower);
    float t = clamp((uT - 0.03 * hash(cell + 20.0)) / 0.7, 0.0, 1.0);
    // The tip runs ahead of the wave, the tail catches up with it.
    float to = mix(uInner, 0.72 + 0.6 * len, 1.0 - pow(1.0 - t, 3.5));
    float from = mix(uInner, 0.70 + 0.6 * len, 1.0 - pow(1.0 - t, 1.7));
    float s = clamp((r - from) / max(to - from, 0.001), 0.0, 1.0);
    // A blade: sharp at both ends, widest near the outer one.
    float w = 0.022 * (0.6 + 0.8 * hash(cell + 7.0)) * sin(3.1415927 * pow(s, 1.6)) * (1.0 - t);
    float off = abs(sin(a - mid)) * r;
    rays = smoothstep(-px, px, w - off) * step(from, r) * step(r, to);
  }

  float shape = max(max(first, second), rays);
  vec3 c = mix(uHot, uColor, smoothstep(0.0, 0.45, uT + (r - 0.5) * 0.3));
  // The air lights up for a moment.
  float glow = exp(-r * r * 3.2) * pow(1.0 - uT, 2.5) * (0.18 + 0.34 * uPower);
  float fade = 1.0 - smoothstep(0.72, 1.0, uT);
  float al = shape * fade;
  fragColor = vec4(c * al + uColor * glow * (1.0 - al), al + glow * 0.5 * (1.0 - al));
}
