// CycleCare glass: frost, bend and light in one read of the backdrop.
//
// A blur filter costs a downsample and two more passes before the lens even
// starts. This samples the page once per tap instead, inside a single pass, on
// a golden-angle spiral weighted toward the middle. Each pixel turns the spiral
// by its own amount, so what is left of the pattern is a grain finer than the
// eye sees at a phone's density, and not a row of ghosts.

#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 u_size;     // set by the engine: size of the filter's input
uniform vec2 u_screen;   // the render target, physical px
uniform vec4 u_rect;     // the pane: x, y, width, height, physical px
uniform vec4 u_radii;    // corners: top left, top right, bottom right, bottom left
uniform float u_blur;    // reach of the frost, px
uniform float u_bevel;   // width of the bending edge, px
uniform float u_pull;    // how far the very edge looks inward, px
uniform float u_px;      // device pixel ratio
uniform vec4 u_fill;     // glass colour, straight alpha
uniform float u_edge;    // share of the fill left at the rim
uniform float u_light;   // rim light
uniform float u_shade;   // rim shade
uniform float u_taps;    // samples per pixel, at most 16
uniform vec2 u_range;    // darkest and lightest the frost lets a sample be

uniform sampler2D u_texture;

out vec4 frag_color;

float shape(vec2 p, vec2 b, vec4 r) {
  float rr = p.x > 0.0 ? (p.y > 0.0 ? r.z : r.y) : (p.y > 0.0 ? r.w : r.x);
  rr = min(rr, min(b.x, b.y));
  vec2 q = abs(p) - b + rr;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - rr;
}

vec3 page(vec2 px) {
  vec2 uv = clamp(px, vec2(0.5), u_size - 0.5) / u_size;
  // Before Flutter 3.46 OpenGL render targets are stored bottom up. Newer
  // engines define the macro and must not be flipped.
#if defined(IMPELLER_TARGET_OPENGLES) && \
    !defined(IMPELLER_OPENGLES_UNFLIPPED_DEPRECATED)
  uv.y = 1.0 - uv.y;
#endif
  vec3 c = texture(u_texture, uv).rgb;
  // Frost scatters light into what is dark. Text under the pane fades instead
  // of speckling it, and keeps its hue because every channel moves together.
  float light = dot(c, vec3(0.2126, 0.7152, 0.0722));
  return c + clamp(light, u_range.x, u_range.y) - light;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 origin = u_rect.xy;
  // A smaller input is the pane's own patch of the screen, centred on it.
  if (u_size.x < u_screen.x - 1.0 || u_size.y < u_screen.y - 1.0) {
    origin = (u_size - u_rect.zw) * 0.5;
  }
  vec2 b = u_rect.zw * 0.5;
  vec2 p = frag - origin - b;
  float d = shape(p, b, u_radii);

  float e = 0.75 * u_px;
  vec2 g = vec2(
      shape(p + vec2(e, 0.0), b, u_radii) - shape(p - vec2(e, 0.0), b, u_radii),
      shape(p + vec2(0.0, e), b, u_radii) - shape(p - vec2(0.0, e), b, u_radii));
  vec2 n = g / max(length(g), 1e-4);

  // A dome: flat in the middle, steep only at the rim.
  float t = u_bevel <= 0.0 ? 0.0 : clamp(1.0 + d / u_bevel, 0.0, 1.0);
  float dome = 1.0 - sqrt(max(1.0 - t * t, 0.0));
  vec2 centre = frag - n * dome * u_pull;

  // Less frost toward the rim, where the bend should be seen.
  float reach = u_blur * mix(1.0, 0.35, dome);
  const mat2 turn = mat2(-0.73736888, 0.67549029, -0.67549029, -0.73736888);
  // Interleaved gradient noise (Jimenez 2014): even over any 3 x 3 pixels.
  float grain = fract(52.9829189 * fract(dot(floor(frag), vec2(0.06711056, 0.00583715))));
  float first = grain * 6.2831853;
  vec2 spoke = vec2(cos(first), sin(first));
  vec3 sum = vec3(0.0);
  float total = 0.0;
  for (int i = 0; i < 16; i++) {
    if (float(i) >= u_taps) break;
    float at = (float(i) + grain) / u_taps;
    float weight = exp(-2.0 * at);
    sum += page(centre + spoke * sqrt(at) * reach) * weight;
    total += weight;
    spoke = turn * spoke;
  }
  vec3 c = sum / total;

  // Lift the colour a little: frost alone greys what it covers.
  float grey = dot(c, vec3(0.2126, 0.7152, 0.0722));
  c = clamp(mix(vec3(grey), c, 1.35), 0.0, 1.0);

  // Edge to edge, a pane has no rim: only the frost and the fill.
  if (u_bevel <= 0.0) {
    frag_color = vec4(mix(c, u_fill.rgb, u_fill.a), 1.0);
    return;
  }
  c = mix(c, u_fill.rgb, u_fill.a * mix(1.0, u_edge, smoothstep(0.35, 1.0, t)));

  // One pixel of light, strongest where the edge faces up, over a soft shade
  // that separates the pane from a page of the same colour.
  float line = 1.0 - smoothstep(0.0, 1.4 * u_px, -d);
  float soft = 1.0 - smoothstep(0.0, 3.0 * u_px, -d);
  float up = max(-n.y, 0.0);
  float down = max(n.y, 0.0);
  float lit = up * up + 0.45 * down * down + 0.14;
  c *= 1.0 - u_shade * soft * (1.0 - lit);
  c += (vec3(1.0) - c) * clamp(line * lit * u_light, 0.0, 1.0);
  frag_color = vec4(c, 1.0);
}
