// The moving lens of a tab bar or a segmented control.
//
// It is drawn over the finished control, so what it reads is the page, the
// glass bar, its lit edge and its icons together. Everything seen through it is
// live: a photo scrolling under the bar bends in the lens as it passes.
//
// The optics follow Apple's own footage and measurements of iOS 26 recordings:
// the middle magnifies evenly, the flat top and bottom look outward and pull
// the bar's edge in, the round ends stretch what is under them around the curve,
// and colour splits only where the light bends.
//
// The model is adapted from react-native-liquid-tabs, MIT, (c) 2026 Pranav.
// See THIRD_PARTY_NOTICES.md.

#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 u_size;     // set by the engine: size of the filter's input
uniform vec2 u_screen;   // the render target, physical px
uniform vec4 u_area;     // the filtered patch: x, y, width, height, physical px
uniform vec2 u_half;     // half the lens, px
uniform vec2 u_bar;      // half the height of the control, and its middle's offset
                         // from the lens's middle, px
uniform float u_px;      // device pixel ratio
uniform float u_lift;    // 0 lying in the bar, 1 lifted out of it
uniform float u_flat;    // 0..1, squashed by speed
uniform float u_motion;  // 0..1, how fast it is going
uniform float u_magnify;
uniform float u_bend;    // how far the rim looks past itself, px
uniform float u_split;   // how far red and blue part at the rim, px
uniform vec4 u_ink;      // what the icons turn into, and how strongly
uniform float u_dark;    // 1 in the dark appearance
uniform float u_shadow;

uniform sampler2D u_texture;

out vec4 frag_color;

float capsule(vec2 p, vec2 b) {
  float r = min(b.x, b.y);
  vec2 q = abs(p) - b + r;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

vec3 texel(vec2 px) {
  vec2 uv = clamp(px, vec2(0.5), u_size - 0.5) / u_size;
  // As in glass_lens.frag: OpenGL targets were stored bottom up before
  // Flutter 3.46.
#if defined(IMPELLER_TARGET_OPENGLES) && \
    !defined(IMPELLER_OPENGLES_UNFLIPPED_DEPRECATED)
  uv.y = 1.0 - uv.y;
#endif
  return texture(u_texture, uv).rgb;
}

// The engine hands the page over unfiltered. Magnified like that, letters come
// out in steps, so the four nearest pixels are blended here.
vec3 page(vec2 px) {
  vec2 at = px - 0.5;
  vec2 low = floor(at);
  vec2 f = at - low;
  low += 0.5;
  return mix(
      mix(texel(low), texel(low + vec2(1.0, 0.0)), f.x),
      mix(texel(low + vec2(0.0, 1.0)), texel(low + vec2(1.0, 1.0)), f.x),
      f.y);
}

// Whatever is as dark as an icon takes the accent, or as light as one in the
// dark appearance. No second copy of the icons is needed.
vec3 inked(vec3 c, out float ink) {
  float light = dot(c, vec3(0.2126, 0.7152, 0.0722));
  ink = mix(smoothstep(0.30, 0.72, 1.0 - light),
            smoothstep(0.45, 0.85, light), u_dark) * u_ink.a;
  return mix(c, u_ink.rgb, ink);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 origin = u_area.xy;
  if (u_size.x < u_screen.x - 1.0 || u_size.y < u_screen.y - 1.0) {
    origin = (u_size - u_area.zw) * 0.5;
  }
  vec2 c = origin + u_area.zw * 0.5;
  vec2 p = frag - c;
  float d = capsule(p, u_half);
  float up = clamp(u_lift * 2.5, 0.0, 1.0);

  // A tight shadow just under the lens. None above it.
  if (d > 1.0) {
    float under = capsule(p - vec2(0.0, 4.0 * u_px), u_half);
    float reach = 9.0 * u_px;
    float s = 1.0 - clamp(under / reach, 0.0, 1.0);
    frag_color = vec4(0.0, 0.0, 0.0, u_shadow * s * s * u_lift);
    return;
  }

  float e = 0.75 * u_px;
  vec2 g = vec2(
      capsule(p + vec2(e, 0.0), u_half) - capsule(p - vec2(e, 0.0), u_half),
      capsule(p + vec2(0.0, e), u_half) - capsule(p - vec2(0.0, e), u_half));
  vec2 n = g / max(length(g), 1e-4);

  float band = u_half.y * 0.54;
  float edge = 1.0 - clamp(-d / band, 0.0, 1.0);
  float bend = edge * edge;

  // One smooth map, so nothing it draws is torn or drawn twice: the flat top and
  // bottom look outward, and turn through nothing into the round ends, which
  // look inward and stretch what passes under them.
  float end = smoothstep(0.25, 0.95, abs(n.x));
  float outward = u_bend + u_motion * 4.0 * u_px;
  float shift = bend * mix(outward, -band * 0.40, end) * u_lift;
  vec2 src = p / (1.0 + u_magnify * u_lift) + n * shift;

  // Squashed by speed, the top and bottom see only the bar.
  float inside = u_bar.x - 1.5 * u_px;
  src.y = mix(src.y, clamp(src.y, u_bar.y - inside, u_bar.y + inside), u_flat);

  // Five reads across the spectrum: three leave a comb of separate colours.
  vec2 split = n * (u_split + u_motion * 1.2 * u_px) * (1.0 + 0.6 * end) *
      bend * u_lift;
  vec3 s0 = page(c + src + split);
  vec3 s1 = page(c + src + split * 0.5);
  vec3 s2 = page(c + src);
  vec3 s3 = page(c + src - split * 0.5);
  vec3 s4 = page(c + src - split);
  vec3 seen = vec3(
      0.55 * s0.r + 0.45 * s1.r,
      0.25 * s1.g + 0.50 * s2.g + 0.25 * s3.g,
      0.45 * s3.b + 0.55 * s4.b);

  // The very rim also mirrors what lies deeper in: the reflection that runs
  // round a drop of water.
  float mirror = smoothstep(0.62, 1.0, edge) * 0.34 * u_lift;
  seen = mix(seen, page(c + p - n * band * (0.55 + 0.9 * edge)), mirror);

  float ink;
  vec3 glass = inked(seen, ink);
  glass += (1.0 - glass) * mix(0.10, 0.05, u_dark) * (1.0 - ink);

  // Light falls from above: a bright line on top, a fainter one below, and a
  // thin dark contour at the sides, where a rim that is lit all round would
  // read as a drawn border.
  float line = 1.0 - smoothstep(0.0, 1.4 * u_px, abs(d + 0.7 * u_px));
  float lit = pow(max(-n.y, 0.0), 1.5) + 0.7 * pow(max(n.y, 0.0), 1.5);
  float glow = smoothstep(-5.0 * u_px, 0.0, d);
  float side = abs(n.x);
  glass *= 1.0 - line * side * mix(0.20, 0.30, u_dark);
  glass *= 1.0 - glow * (1.0 - lit) * mix(0.07, 0.10, u_dark);
  float shine = line * lit * mix(0.95, 0.55, u_dark) + glow * lit * 0.12;
  glass += (1.0 - glass) * clamp(shine, 0.0, 1.0);

  // Opaque early in the rise, so the unbent icons never show through as a
  // second copy.
  float a = (1.0 - smoothstep(-0.75 * u_px, 0.75 * u_px, d)) * up;
  frag_color = vec4(clamp(glass, 0.0, 1.0) * a, a);
}
