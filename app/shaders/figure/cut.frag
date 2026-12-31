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
  vec4 line;   // its colour
  vec4 middle; // to the middle of one of the first pass's pixels, and how much
               // of the picture fades out at each side
} cut;

uniform sampler2D pieces;

in vec2 v_at;

out vec4 colour;

float same(float one, float other) {
  return 1.0 - step(0.002, abs(one - other));
}

// Keeps the first three pieces found that aren't this pixel's own. A place
// not taken is -1.
void meet(vec2 at, inout vec4 ids, inout vec3 b, inout vec3 c, inout vec3 d) {
  vec4 there = texture(pieces, at);
  if (same(there.a, ids.x) + same(there.a, ids.y) + same(there.a, ids.z) +
          same(there.a, ids.w) > 0.5) {
  } else if (ids.y < 0.0) {
    ids.y = there.a;
    b = there.rgb;
  } else if (ids.z < 0.0) {
    ids.z = there.a;
    c = there.rgb;
  } else if (ids.w < 0.0) {
    ids.w = there.a;
    d = there.rgb;
  }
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
  meet(at + r * vec2(0.3536, 0.3536), ids, b, c, d);
  meet(at + r * vec2(-0.3536, 0.3536), ids, b, c, d);
  meet(at + r * vec2(-0.3536, -0.3536), ids, b, c, d);
  meet(at + r * vec2(0.3536, -0.3536), ids, b, c, d);
  meet(at + r * vec2(0.9700, 0.0000), ids, b, c, d);
  meet(at + r * vec2(0.6859, 0.6859), ids, b, c, d);
  meet(at + r * vec2(0.0000, 0.9700), ids, b, c, d);
  meet(at + r * vec2(-0.6859, 0.6859), ids, b, c, d);
  meet(at + r * vec2(-0.9700, 0.0000), ids, b, c, d);
  meet(at + r * vec2(-0.6859, -0.6859), ids, b, c, d);
  meet(at + r * vec2(-0.0000, -0.9700), ids, b, c, d);
  meet(at + r * vec2(0.6859, -0.6859), ids, b, c, d);
  vec4 most = here;
  float drawn = 0.0;
  // Most of the picture is one piece, or nothing, all around.
  if (ids.y >= 0.0) {
    vec4 share = vec4(0.0);
    share += 0.0449 * those(at + r * vec2(0.1066, 0.0000), ids);
    share += 0.0439 * those(at + r * vec2(-0.1361, 0.1247), ids);
    share += 0.0429 * those(at + r * vec2(0.0208, -0.2375), ids);
    share += 0.0418 * those(at + r * vec2(0.1716, 0.2238), ids);
    share += 0.0408 * those(at + r * vec2(-0.3149, -0.0557), ids);
    share += 0.0398 * those(at + r * vec2(0.2983, -0.1898), ids);
    share += 0.0387 * those(at + r * vec2(-0.0998, 0.3712), ids);
    share += 0.0377 * those(at + r * vec2(-0.1903, -0.3664), ids);
    share += 0.0367 * those(at + r * vec2(0.4129, 0.1508), ids);
    share += 0.0356 * those(at + r * vec2(-0.4295, 0.1773), ids);
    share += 0.0346 * those(at + r * vec2(0.2070, -0.4425), ids);
    share += 0.0336 * those(at + r * vec2(0.1530, 0.4878), ids);
    share += 0.0325 * those(at + r * vec2(-0.4612, -0.2672), ids);
    share += 0.0315 * those(at + r * vec2(0.5410, -0.1189), ids);
    share += 0.0305 * those(at + r * vec2(-0.3302, 0.4696), ids);
    share += 0.0294 * those(at + r * vec2(-0.0763, -0.5886), ids);
    share += 0.0284 * those(at + r * vec2(0.4683, 0.3946), ids);
    share += 0.0274 * those(at + r * vec2(-0.6301, 0.0261), ids);
    share += 0.0263 * those(at + r * vec2(0.4596, -0.4574), ids);
    share += 0.0253 * those(at + r * vec2(-0.0307, 0.6650), ids);
    share += 0.0243 * those(at + r * vec2(-0.4373, -0.5241), ids);
    share += 0.0232 * those(at + r * vec2(0.6928, 0.0932), ids);
    share += 0.0222 * those(at + r * vec2(-0.5870, 0.4084), ids);
    share += 0.0212 * those(at + r * vec2(0.1604, -0.7130), ids);
    share += 0.0201 * those(at + r * vec2(0.3710, 0.6474), ids);
    share += 0.0191 * those(at + r * vec2(-0.7253, -0.2314), ids);
    share += 0.0181 * those(at + r * vec2(0.7045, -0.3255), ids);
    share += 0.0170 * those(at + r * vec2(-0.3052, 0.7293), ids);
    share += 0.0160 * those(at + r * vec2(-0.2724, -0.7573), ids);
    share += 0.0150 * those(at + r * vec2(0.7248, 0.3809), ids);
    share += 0.0139 * those(at + r * vec2(-0.8051, 0.2122), ids);
    share += 0.0129 * those(at + r * vec2(0.4576, -0.7117), ids);
    share += 0.0119 * those(at + r * vec2(0.1456, 0.8470), ids);
    share += 0.0108 * those(at + r * vec2(-0.6899, -0.5343), ids);
    share += 0.0098 * those(at + r * vec2(0.8825, -0.0731), ids);
    share += 0.0088 * those(at + r * vec2(-0.6100, 0.6594), ids);
    share += 0.0077 * those(at + r * vec2(0.0044, -0.9108), ids);
    share += 0.0067 * those(at + r * vec2(0.6203, 0.6838), ids);
    share += 0.0057 * those(at + r * vec2(-0.9314, -0.0863), ids);
    share += 0.0046 * those(at + r * vec2(0.7547, -0.5728), ids);
    share += 0.0036 * those(at + r * vec2(-0.1717, 0.9439), ids);
    share += 0.0026 * those(at + r * vec2(-0.5173, -0.8220), ids);
    share += 0.0015 * those(at + r * vec2(0.9479, 0.2598), ids);
    share += 0.0005 * those(at + r * vec2(-0.8846, 0.4540), ids);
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
  float solid = step(0.002, most.a);
  vec2 inside = min(v_at, vec2(1.0) - v_at) / cut.middle.z;
  float shown = smoothstep(0.0, 1.0, min(inside.x, inside.y));
  colour = shown * mix(vec4(most.rgb * solid, solid), vec4(cut.line.rgb, 1.0), drawn);
}
