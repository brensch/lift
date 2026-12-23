#version 460 core
// A bumper plate, turned in the hand. Every pixel follows a line from our
// eye to the plate's own shape, so its edges, steps, hole, light and
// shadows all come from the one solid and move smoothly as it turns.
//
// Lengths are in plate widths. The plate lies flat round its middle, its
// axle along z; the front looks towards -z, which is towards us.
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform float uPixel;  // how wide a pixel is
uniform vec2 uTurn;    // how far round, and how far tipped
uniform vec3 uRubber;
uniform sampler2D uFront;
uniform sampler2D uBack;
uniform sampler2D uRaised;  // how far the back's letters stand off it

out vec4 colour;

const float RIM = 0.47;
const float HOLE = 0.056;
const float HALF = 0.045;
const float SLEEVE = 0.073;
const float EYE = 2.4;
const float LETTERS = 0.0045;
const vec3 LAMP = vec3(-0.50, -0.62, -0.60);

// How far a face is above its rim at [r]: a shallow ring with the middle
// level inside it, and the steel sleeve a little proud.
float relief(float r) {
  float ring = smoothstep(0.212, 0.220, r) * (1.0 - smoothstep(0.380, 0.388, r));
  float steel = 1.0 - smoothstep(SLEEVE - 0.004, SLEEVE, r);
  return 0.003 * steel - 0.0065 * ring;
}

// How far [p] is from the plate.
float plate(vec3 p) {
  float r = length(p.xy);
  float corner = r > 0.26 ? 0.016 : 0.004;
  vec2 q = vec2(max(HOLE - r, r - RIM), abs(p.z) - HALF - relief(r)) + corner;
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - corner;
}

vec3 looks(vec3 p) {
  vec2 e = vec2(0.0008, -0.0008);
  return normalize(e.xyy * plate(p + e.xyy) + e.yyx * plate(p + e.yyx) +
                   e.yxy * plate(p + e.yxy) + e.xxx * plate(p + e.xxx));
}

vec3 tipped(vec3 v, float a) {
  float c = cos(a), s = sin(a);
  return vec3(v.x, c * v.y - s * v.z, s * v.y + c * v.z);
}

vec3 rounded(vec3 v, float a) {
  float c = cos(a), s = sin(a);
  return vec3(c * v.x + s * v.z, v.y, c * v.z - s * v.x);
}

// From the room to the plate.
vec3 held(vec3 v) { return rounded(tipped(v, -uTurn.y), -uTurn.x); }

// The back is read from behind.
vec2 onBack(vec2 p) { return vec2(0.5 - p.x, 0.5 + p.y); }

// The picture on a face at [p]. Tipped away from us, a pixel covers a long
// thin piece of it, [along]: a few places on that, or small shapes shimmer.
vec4 pictured(vec2 p, vec2 along, bool behind) {
  vec4 all = vec4(0.0);
  for (int i = 0; i < 4; i++) {
    vec2 at = p + along * (float(i) - 1.5) * 0.25;
    all += behind ? texture(uBack, onBack(at)) : texture(uFront, at + 0.5);
  }
  return all * 0.25;
}

float raised(vec2 p) { return texture(uRaised, onBack(p)).r; }

// How much of the lamp reaches [p]: less the closer the way to it passes
// the plate, so a shadow has a soft edge and never starts or stops.
float reached(vec3 p, vec3 lamp) {
  float open = 1.0, t = 0.003;
  for (int i = 0; i < 18; i++) {
    float d = plate(p + lamp * t);
    open = min(open, 0.5 + 9.0 * d / t);
    t += clamp(d, 0.0025, 0.03);
  }
  open = clamp(open, 0.0, 1.0);
  return open * open * (3.0 - 2.0 * open);
}

// How far a line at [p] going [ray] meets nothing over the flat rings of a
// face: to where it comes down on the ring under it, or to that ring's end.
// Nearly edge on, the plate is a hair away all along that, and steps only
// as long as that would never get there.
float along(vec3 p, vec3 ray) {
  float r = length(p.xy);
  float ends = min(min(abs(r - (SLEEVE - 0.002)) - 0.002, abs(r - 0.216) - 0.004),
                   min(abs(r - 0.384) - 0.004, min(RIM - 0.016 - r, r - HOLE - 0.004)));
  float over = abs(p.z) - HALF - relief(r);
  if (ends <= 0.0 || over <= 0.0) {
    return 0.0;
  }
  float falls = -ray.z * sign(p.z);
  return falls * ends > over ? over / falls : ends;
}

vec3 linear(vec3 c) { return pow(c, vec3(2.2)); }

vec4 seenAt(vec2 at) {
  vec3 eye = held(vec3(0.0, 0.0, -EYE));
  vec3 ray = normalize(held(vec3(at, EYE)));

  // Start where the line comes within reach of it.
  float near = -dot(eye, ray);
  vec3 closest = eye + ray * near;
  float reach = 0.485 * 0.485 - dot(closest, closest);
  if (reach < 0.0) {
    return vec4(0.0);
  }
  float t = near - sqrt(reach), end = near + sqrt(reach);
  float least = 1.0, seen = t;
  for (int i = 0; i < 72; i++) {
    vec3 at = eye + ray * t;
    float d = plate(at);
    if (d < least) {
      least = d;
      seen = t;
    }
    if (d < 0.0002 || t > end) break;
    t += max(d * 0.92, along(at, ray));
  }
  // Still on its way over a face, it is skimming it: that is what it sees.
  if (t <= end && length((eye + ray * t).xy) < RIM - 0.016) {
    least = 0.0;
    seen = t;
  }
  // A pixel the edge only partly covers is partly clear.
  float covered = clamp(1.0 - (least - 0.0002) / uPixel, 0.0, 1.0);
  if (covered <= 0.0) {
    return vec4(0.0);
  }

  vec3 p = eye + ray * seen;
  vec3 n = looks(p);
  float r = length(p.xy);
  // What is on a face goes down its steps, but not round its rim.
  float flatly = mix(smoothstep(0.25, 0.6, abs(n.z)),
                     smoothstep(0.70, 0.92, abs(n.z)),
                     smoothstep(0.448, 0.456, r));
  float back = step(0.0, p.z) * flatly;
  float steel = 1.0 - smoothstep(SLEEVE - 0.001, SLEEVE + 0.001, r);
  vec3 lamp = normalize(held(LAMP));
  float letters = 0.0;

  // The letters lean its surface over at their edges, and shade beside them.
  if (back > 0.0) {
    float e = 0.0016;
    vec2 slope = vec2(raised(p.xy + vec2(e, 0.0)) - raised(p.xy - vec2(e, 0.0)),
                      raised(p.xy + vec2(0.0, e)) - raised(p.xy - vec2(0.0, e)));
    n = normalize(n - vec3(slope * LETTERS / (2.0 * e), 0.0) * back);
    float here = raised(p.xy);
    vec2 across = lamp.xy / max(lamp.z, 0.35);
    for (int i = 1; i <= 5; i++) {
      float up = float(i) / 5.0;
      float over = raised(p.xy + across * LETTERS * up) - here - up * 0.8;
      letters = max(letters, over);
    }
    letters = smoothstep(0.0, 0.5, letters) * smoothstep(0.0, 0.35, lamp.z) * back;
  }

  vec2 along = ray.xy / max(abs(ray.z), 0.12) * uPixel;
  vec4 drawn = pictured(p.xy, along, p.z >= 0.0) * flatly;
  vec3 paint = linear(drawn.rgb + uRubber * (1.0 - drawn.a));
  vec3 metal = linear(vec3(0.80, 0.82, 0.85));

  float lit = dot(n, lamp);
  float shadow = reached(p + n * 0.0015, lamp) * (1.0 - 0.75 * letters);
  // Creases are out of reach of the light from all round, too.
  float tucked = clamp(0.35 + 0.65 * plate(p + n * 0.010) / 0.010, 0.0, 1.0);
  vec3 up = held(vec3(0.0, -1.0, 0.0));
  float sky = (0.50 + 0.12 * dot(n, up)) * tucked;
  float key = 0.80 * max(lit, 0.0) * shadow;

  // Rubber: dull, with a broad sheen. One is the light on a face square to
  // us, so a picture facing us has its own colours.
  vec3 halfway = normalize(lamp - ray);
  float shine = max(dot(n, halfway), 0.0);
  float square = 0.50 + 0.80 * 0.60;
  vec3 rubber = paint * (sky + key) / square +
                vec3(0.05) * pow(shine, 14.0) * shadow;

  // Steel shows the room: dark below, bright above, and the lamp.
  vec3 mirrored = reflect(ray, n);
  float room = 0.35 + 0.55 * smoothstep(-0.6, 0.8, dot(mirrored, up));
  vec3 bright = metal * (room * tucked + 0.35 * max(lit, 0.0) * shadow) +
                vec3(0.7) * pow(shine, 50.0) * shadow;

  vec3 all = pow(clamp(mix(rubber, bright, steel), 0.0, 1.0), vec3(1.0 / 2.2));
  // A grain too fine to see, or slow shades show as bands.
  float grain = fract(sin(dot(FlutterFragCoord().xy, vec2(12.9898, 78.233))) * 43758.5453);
  all = clamp(all + (grain - 0.5) / 255.0, 0.0, 1.0);
  return vec4(all, 1.0) * covered;
}

void main() { colour = seenAt(FlutterFragCoord().xy / uSize - 0.5); }
