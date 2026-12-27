// Glass that lies on the page: every card, button and chip.
//
// It never reads the screen. The only thing behind a card is the app's own
// wallpaper, which is already an image, so the pane looks that up where it lies
// on the page and bends it at the edge. One pass, no layer, however many cards
// there are.
//
// The light stands still above the page. As a card scrolls past, the highlight
// travels round its rim.

#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 u_at;       // top left of the pane in the canvas
uniform vec2 u_size;
uniform vec4 u_radii;    // top left, top right, bottom right, bottom left
uniform vec2 u_on;       // top left of the pane on the page
uniform vec2 u_stretch;  // page units for one unit of the pane (a press grows it)
uniform vec2 u_page;     // size of the page
uniform float u_px;      // device pixels in one unit
uniform float u_bevel;
uniform float u_pull;
uniform vec4 u_top;      // glass colour at the top edge, straight alpha
uniform vec4 u_fill;     // and from the middle down
uniform float u_rim;     // strength of the lit rim
uniform float u_dark;

uniform sampler2D u_sharp;  // the wallpaper
uniform sampler2D u_soft;   // the same, frosted

out vec4 frag_color;

float shape(vec2 p, vec2 b, vec4 r) {
  float rr = p.x > 0.0 ? (p.y > 0.0 ? r.z : r.y) : (p.y > 0.0 ? r.w : r.x);
  rr = min(rr, min(b.x, b.y));
  vec2 q = abs(p) - b + rr;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - rr;
}

void main() {
  vec2 b = u_size * 0.5;
  vec2 p = FlutterFragCoord().xy - u_at - b;
  float d = shape(p, b, u_radii);
  float cover = clamp(0.5 - d * u_px, 0.0, 1.0);
  if (cover <= 0.0) {
    frag_color = vec4(0.0);
    return;
  }
  vec2 here = u_on + (p + b) * u_stretch;
  vec3 soft = texture(u_soft, clamp(here / u_page, 0.002, 0.998)).rgb;
  float down = clamp((p.y + b.y) / min(u_size.y * 0.6, 150.0), 0.0, 1.0);
  vec4 fill = mix(u_top, u_fill, down);

  if (-d > u_bevel) {
    frag_color = vec4(mix(soft, fill.rgb, fill.a), 1.0);
    return;
  }

  vec2 g = vec2(
      shape(p + vec2(0.7, 0.0), b, u_radii) - shape(p - vec2(0.7, 0.0), b, u_radii),
      shape(p + vec2(0.0, 0.7), b, u_radii) - shape(p - vec2(0.0, 0.7), b, u_radii));
  vec2 n = g / max(length(g), 1e-4);

  // Flat in the middle, a dome at the edge, as in glass_lens.frag.
  float t = clamp(1.0 + d / u_bevel, 0.0, 1.0);
  float dome = 1.0 - sqrt(max(1.0 - t * t, 0.0));
  vec2 look = here - n * dome * u_pull;
  vec2 part = n * dome * 5.0;
  vec3 bent = vec3(
      texture(u_sharp, clamp((look + part) / u_page, 0.002, 0.998)).r,
      texture(u_sharp, clamp(look / u_page, 0.002, 0.998)).g,
      texture(u_sharp, clamp((look - part) / u_page, 0.002, 0.998)).b);
  vec3 c = mix(soft, bent, smoothstep(0.0, 0.5, t));
  // The glass is thinner toward its rim, so the bend is seen there. A solid
  // button keeps its colour to the edge.
  float thin = mix(0.42, 0.94, smoothstep(0.88, 0.98, fill.a));
  c = mix(c, fill.rgb, fill.a * mix(1.0, thin, smoothstep(0.25, 1.0, t)));

  // A lamp above and to the left of the page, and its faint return.
  vec2 lamp = normalize(vec2(u_page.x * 0.22, -u_page.y * 0.16) - here);
  float face = dot(n, lamp);
  float lit = pow(max(face, 0.0), 1.6) + 0.34 * pow(max(-face, 0.0), 2.2) + 0.10;
  float line = 1.0 - smoothstep(0.0, 1.5, -d);
  float glow = 1.0 - smoothstep(0.0, u_bevel * 0.55, -d);
  c *= 1.0 - (1.0 - lit) * line * mix(0.10, 0.24, u_dark);
  c += (vec3(1.0) - c) *
      clamp((line * 0.95 + glow * 0.16) * lit * u_rim, 0.0, 1.0);
  frag_color = vec4(clamp(c, 0.0, 1.0) * cover, cover);
}
