#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;
// A candle flame. Drawn with ordinary blending; no samples.
uniform vec2 u_size;      // 90 x 130 px, wick tip at (.5, .80)
uniform float u_lean;     // sideways bend at the tip, px
uniform float u_tall;     // height, px
uniform float u_life;     // 0 out .. 1 burning
uniform float u_time;     // the scene's own slowing clock
uniform float u_gust;     // 0 calm .. 1 disturbed
out vec4 frag_color;
void main() {
  vec2 p = FlutterFragCoord().xy - u_size * vec2(0.5, 0.80);
  float t = -p.y / u_tall + 0.10;                 // 0 below the wick .. 1 at the tip
  float bend = t * t;
  float wave = sin(t * 5.2 - u_time * 6.1) * 0.55 + sin(t * 9.0 - u_time * 9.7) * 0.25;
  float x = p.x - u_lean * bend - wave * bend * (0.55 + 3.0 * u_gust);
  float k = clamp(t, 0.0, 1.0);
  // Half width: round foot, long shoulders, a tip that closes softly.
  float w = u_tall * 0.225 * sqrt(k) * (1.0 - k) * (1.62 + 0.55 * k) * 1.30 + 0.001;
  float e = abs(x) / w;
  float px = 1.4 / w;
  float body = smoothstep(1.0 + px, 0.70 - px, e) * smoothstep(0.0, 0.06, t) * smoothstep(1.03, 0.90, t);
  float core = smoothstep(0.92, 0.0, e);
  // Unburnt vapour round the wick is dark and see-through, the foot burns blue.
  float cold = smoothstep(0.34, 0.10, t);
  float hollow = smoothstep(0.40, 0.14, t) * smoothstep(0.62, 0.0, e);
  vec3 edge = vec3(0.98, 0.46, 0.10);
  vec3 mid = vec3(1.0, 0.76, 0.32);
  vec3 hot = vec3(1.0, 0.955, 0.80);
  vec3 c = mix(edge, mid, smoothstep(0.0, 0.45, core));
  c = mix(c, hot, smoothstep(0.25, 0.80, core) * smoothstep(0.12, 0.42, t) * smoothstep(1.02, 0.62, t));
  c = mix(c, vec3(0.86, 0.40, 0.14), hollow * 0.55);
  c = mix(c, vec3(0.26, 0.36, 0.86), cold * cold * 0.75 * smoothstep(0.35, 0.9, e));
  float a = body * mix(0.97, 0.60, max(hollow, cold * 0.7)) * u_life;
  frag_color = vec4(c, 1.0) * a;
}
