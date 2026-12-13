// CycleCare Liquid Glass lens.
//
// Used as `ImageFilter.shader` inside a BackdropFilter that sits *above* an
// ordinary blur BackdropFilter, so its input is the page with the frosted
// patch already in it. It adds what blur alone cannot:
//
//   * edge lensing — within a bevel band along the inside of a rounded
//     rectangle the sample point is pulled inward along the surface normal,
//     so what lies behind the rim is magnified and bent, the way the edge of a
//     thick pane of glass bends light;
//   * dispersion — red and blue are displaced slightly more and less than
//     green inside that band, a faint prismatic fringe;
//   * a specular rim — light from the top-left catches the bevel facing it,
//     with a dimmer return on the opposite edge.
//
// Coordinate space. The first uniform (u_size) is set by the engine to the
// size of the filter input. Depending on the backend that input is either the
// whole render target (u_size == u_screen) or a snapshot of the clip region
// with the shape centred in it. Both are handled: the shape's origin is taken
// from u_rect in the first case and centred in the second. Any fragment that
// still falls outside the shape is passed through unchanged, so a mismatch
// degrades to the plain frosted glass underneath, never to a broken image.

#include <flutter/runtime_effect.glsl>

uniform vec2 u_size;        // input texture size (set by the engine)
uniform vec2 u_screen;      // render target size in physical pixels
uniform vec4 u_rect;        // shape rect in physical pixels: x, y, w, h
uniform float u_radius;     // corner radius in physical pixels
uniform float u_bevel;      // width of the lensing band in physical pixels
uniform float u_strength;   // displacement at the very edge, physical pixels
uniform float u_dispersion; // 0..1 prismatic spread inside the band
uniform float u_specular;   // 0..1 rim highlight strength

uniform sampler2D u_texture;

out vec4 frag_color;

float roundedBox(vec2 p, vec2 halfSize, float r) {
  vec2 q = abs(p) - halfSize + r;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

vec4 sampleAt(vec2 px) {
  vec2 uv = clamp(px / u_size, vec2(0.0), vec2(1.0));
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  return texture(u_texture, uv);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;

  vec2 origin = u_rect.xy;
  if (u_size.x < u_screen.x - 1.0 || u_size.y < u_screen.y - 1.0) {
    origin = (u_size - u_rect.zw) * 0.5;
  }
  vec2 halfSize = u_rect.zw * 0.5;
  vec2 p = frag - (origin + halfSize);
  float r = min(u_radius, min(halfSize.x, halfSize.y));
  float d = roundedBox(p, halfSize, r);

  if (u_rect.z <= 0.0 || u_rect.w <= 0.0 || d > 0.0) {
    frag_color = sampleAt(frag);
    return;
  }

  // Outward surface normal from the distance field's gradient.
  float e = 1.0;
  vec2 grad = vec2(
    roundedBox(p + vec2(e, 0.0), halfSize, r) -
        roundedBox(p - vec2(e, 0.0), halfSize, r),
    roundedBox(p + vec2(0.0, e), halfSize, r) -
        roundedBox(p - vec2(0.0, e), halfSize, r));
  vec2 n = grad / max(length(grad), 1e-4);

  // 1 at the rim, 0 once past the bevel band; a smooth, convex profile.
  float band = max(u_bevel, 1.0);
  float h = clamp(1.0 + d / band, 0.0, 1.0);
  float bend = h * h * (3.0 - 2.0 * h);

  vec2 offset = -n * bend * u_strength;
  vec4 color;
  if (u_dispersion > 0.0) {
    float k = u_dispersion * bend;
    vec4 g = sampleAt(frag + offset);
    color = vec4(
      sampleAt(frag + offset * (1.0 + k)).r,
      g.g,
      sampleAt(frag + offset * (1.0 - k)).b,
      g.a);
  } else {
    color = sampleAt(frag + offset);
  }

  // Specular: the bevel facing the light (top-left) glows; the far bevel
  // returns a little of it. Confined to the outer half of the band.
  vec2 light = normalize(vec2(-0.55, -0.83));
  float rim = smoothstep(band * 0.6, 0.0, -d);
  float lit = pow(max(dot(n, light), 0.0), 2.0);
  float back = pow(max(dot(n, -light), 0.0), 3.0) * 0.35;
  float glow = rim * (lit + back) * u_specular;
  // Premultiplied: adding white scaled by alpha keeps the colour valid.
  color.rgb = min(color.rgb + vec3(glow) * color.a, vec3(color.a));

  frag_color = color;
}
