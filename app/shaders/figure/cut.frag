#version 460 core
// Second pass: a line wherever two pieces meet, or the figure ends. Where the
// model's muscles meet is ragged, so a line isn't drawn there but where the
// two pieces a pixel's surroundings are most of come to the same share of
// them: that is a smooth curve, and how far apart the shares are says how far
// off the line is, so the line is as wide everywhere. A splinter thinner than
// the surroundings is never most of them, and goes.
precision highp float;

uniform Cut {
  vec4 around; // how far a pixel's surroundings go across and down, and in
               // pixels, and half the line's width in pixels
  vec4 line;   // its colour, and how many pixels across from stripe to stripe
  vec4 middle; // to the middle of one of the first pass's pixels, and how much
               // of the picture fades out at each side
  vec4 head;   // the middle of the emoji in the picture, and half its size
  vec4 whose;  // whether there is one, and the colour between the stripes
} cut;

uniform sampler2D pieces;
uniform sampler2D face;

in vec2 v_at;

out vec4 colour;

// Whether what is there is nearer than the emoji, by its blue, or striped, by
// its green.
float odd(float part) {
  return mod(floor(part * 255.0 + 0.5), 2.0);
}

// Keeps the first three pieces found that aren't this pixel's own. A place
// not taken is -1. Worked out without an if: with them, a phone took over half
// a second to make this ready, and its first figure waited.
void meet(vec2 at, inout vec4 ids, inout vec3 b, inout vec3 c, inout vec3 d,
          inout float nearer) {
  vec4 there = texture(pieces, at);
  nearer += odd(there.b);
  vec4 known = vec4(1.0) - step(vec4(0.002), abs(vec4(there.a) - ids));
  float fresh = 1.0 - min(dot(known, vec4(1.0)), 1.0);
  vec4 free = step(ids, vec4(-0.5));
  float two = fresh * free.y;
  float three = fresh * free.z * (1.0 - free.y);
  float four = fresh * free.w * (1.0 - free.z);
  ids = mix(ids, vec4(there.a), vec4(0.0, two, three, four));
  b = mix(b, there.rgb, two);
  c = mix(c, there.rgb, three);
  d = mix(d, there.rgb, four);
}

vec4 those(vec2 at, vec4 ids) {
  return vec4(1.0) - step(vec4(0.002), abs(vec4(texture(pieces, at).a) - ids));
}

void main() {
  vec2 at = v_at + cut.middle.xy;
  vec2 r = cut.around.xy;
  vec4 here = texture(pieces, at);
  vec4 ids = vec4(here.a, -1.0, -1.0, -1.0);
  vec3 b = vec3(0.0);
  vec3 c = vec3(0.0);
  vec3 d = vec3(0.0);
  float nearer = odd(here.b);
  // Round it in two rings.
  vec2 way = vec2(0.3536, 0.3536);
  for (int i = 0; i < 4; i++) {
    meet(at + r * way, ids, b, c, d, nearer);
    way = vec2(-way.y, way.x);
  }
  way = vec2(0.97, 0.0);
  for (int i = 0; i < 8; i++) {
    meet(at + r * way, ids, b, c, d, nearer);
    way = 0.70710678 * vec2(way.x - way.y, way.x + way.y);
  }
  vec4 most = here;
  float drawn = 0.0;
  // Most of the picture is one piece, or nothing, all around.
  if (ids.y >= 0.0) {
    vec4 share = vec4(0.0);
    // Evenly over the surroundings, a sunflower's seeds, those further out
    // counting for less: they add up to one.
    way = vec2(1.0, 0.0);
    for (int i = 0; i < 44; i++) {
      float far = (float(i) + 0.5) / 44.0;
      share += (1.0 - far) / 22.0 * those(at + r * sqrt(far) * way, ids);
      way = vec2(-0.73736888 * way.x - 0.67549029 * way.y,
                 0.67549029 * way.x - 0.73736888 * way.y);
    }
    float first = share.x;
    float second = 0.0;
    if (share.y > first) {
      second = first;
      first = share.y;
      most = vec4(b, ids.y);
    } else {
      second = share.y;
    }
    if (share.z > first) {
      second = first;
      first = share.z;
      most = vec4(c, ids.z);
    } else {
      second = max(second, share.z);
    }
    if (share.w > first) {
      second = first;
      first = share.w;
      most = vec4(d, ids.w);
    } else {
      second = max(second, share.w);
    }
    float off = 0.5 * (first - second) * cut.around.z / 0.849;
    drawn = clamp(cut.around.w + 0.5 - off, 0.0, 1.0);
  }
  // The stripes are flat on the picture too, so they are as wide everywhere.
  vec2 spot_at = v_at * cut.around.z / cut.around.xy;
  float along = abs(fract((spot_at.x + spot_at.y) / cut.line.w) - 0.5);
  float between = clamp(0.5 + (along - 0.31) * cut.line.w * 0.7071, 0.0, 1.0);
  most.rgb = mix(most.rgb, cut.whose.yzw, 0.78 * between * odd(most.g));
  // The emoji is flat on the picture, so it looks out of it from every side,
  // and is over all but what is nearer.
  vec2 on = 0.5 + 0.5 * (v_at - cut.head.xy) / cut.head.zw;
  // All of it that a pixel covers, a small head's being much of it.
  vec2 pixel = 2.0 * cut.middle.xy / cut.head.zw;
  vec4 worn = vec4(0.0);
  for (int i = 0; i < 16; i++) {
    vec2 spot = vec2(mod(float(i), 4.0), floor(float(i) / 4.0)) / 4.0 - 0.375;
    worn += texture(face, on + spot * pixel) / 16.0;
  }
  vec2 within = step(vec2(0.0), on) * step(on, vec2(1.0));
  worn *= cut.whose.x * within.x * within.y *
      (1.0 - smoothstep(0.0, 0.35, nearer / 13.0));
  float solid = step(0.002, most.a);
  vec2 inside = min(v_at, vec2(1.0) - v_at) / cut.middle.z;
  float shown = smoothstep(0.0, 1.0, min(inside.x, inside.y));
  vec4 figure = mix(vec4(most.rgb * solid, solid), vec4(cut.line.rgb, 1.0), drawn);
  colour = shown * (worn + figure * (1.0 - worn.a));
}
