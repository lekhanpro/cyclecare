#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;
// Steam over a cup: thin sheets that rise, lean, and roll up where a finger passed. 3 samples.
uniform vec2 u_size;      // 150 x 230 px, the drink at the bottom middle
uniform float u_time;
uniform float u_amount;
uniform float u_lean;     // px at the top
uniform float u_mouth;    // half width of the cup, px
uniform vec4 u_eddy0;     // x, y px from the mouth (y up), turn in radians, radius px
uniform vec4 u_eddy1;
uniform vec4 u_push;      // the finger itself: x, y, sideways push px, radius px
uniform vec3 u_tint;
uniform sampler2D u_noise;
out vec4 frag_color;
// A 128 px tile in a 130 px picture: Flutter clamps samplers, so the border repeats the far edge.
vec4 noise(vec2 p) { return texture(u_noise, (fract(p) * 128.0 + 1.0) / 130.0); }

vec2 roll(vec2 p, vec4 e) {
  vec2 d = p - e.xy;
  float a = e.z * exp(-dot(d, d) / (e.w * e.w));
  float c = cos(a), s = sin(a);
  return e.xy + vec2(c * d.x - s * d.y, s * d.x + c * d.y);
}
void main() {
  vec2 f = FlutterFragCoord().xy;
  vec2 p = vec2(f.x - u_size.x * 0.5, u_size.y - f.y);
  float h0 = p.y / u_size.y;
  p = roll(roll(p, u_eddy0), u_eddy1);
  vec2 d = p - u_push.xy;
  p.x -= u_push.z * exp(-dot(d, d) / (u_push.w * u_push.w));
  float h = clamp(p.y / u_size.y, 0.0, 1.0);
  p.x -= u_lean * h * h;
  // It speeds up as it leaves the cup, so sheets stretch.
  float up = p.y * (1.0 - 0.30 * h);
  float slow = noise(vec2(p.x * 0.0021 + 0.13, up * 0.0032 - u_time * 0.085)).r - 0.5;
  float x = p.x + slow * 86.0 * h;
  float fine = noise(vec2(x * 0.0066 + slow * 0.30, up * 0.0027 - u_time * 0.135)).g;
  float veil = noise(vec2(x * 0.0034 + 0.5, up * 0.0021 - u_time * 0.105)).b;
  float wide = u_mouth * (0.74 - 0.30 * h + 0.62 * h * h);
  float env = exp(-x * x / (wide * wide));
  // The bright line of a sheet seen edge on, over the soft body of it.
  float sheet = 1.0 - smoothstep(0.0, 0.17 + 0.20 * h, abs(fine - 0.5));
  float body = smoothstep(0.34, 0.74, veil);
  float a = env * ((0.46 - 0.20 * h) * sheet * sheet * (0.30 + body) + 0.62 * body);
  a *= smoothstep(0.0, 0.13, h0) * (1.0 - smoothstep(0.36, 1.0, h0));
  a = clamp(a * u_amount, 0.0, 0.75);
  frag_color = vec4(u_tint, 1.0) * a;
}
