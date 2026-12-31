#version 460 core
// Schlift's figure: a body between two shapes, posed by its joints, or what
// it stands at. Numbers come packed; see figure_data.dart.
uniform Scene {
  mat4 view_projection;
  mat4 view;
  vec4 centre;  // the body's, and what a point's step is worth
  vec4 kit_centre;
  vec4 shape;   // the mix, a mix step's worth, its height's scale, its lift
  vec4 what;    // the kit's mix step, whether this draws the kit
  vec4 tones[4]; // what a point's muscle does: nothing, a little, some, most
} scene;

uniform Pose {
  vec4 joints[354];  // three rows a joint
} pose;

in uvec3 points;
in uvec4 rest;
in uint tone;

out vec3 v_normal;
out vec3 v_place;
out vec3 v_colour;
out float v_kit;

float s16(uint v) { return float(int(v << 16u) >> 16); }
float s8(uint v, uint at) { return max(float(int(v << (24u - at)) >> 24) / 127.0, -1.0); }
float u8(uint v, uint at) { return float((v >> at) & 255u) / 255.0; }

vec3 unfold(vec2 e) {
  vec3 v = vec3(e, 1.0 - abs(e.x) - abs(e.y));
  if (v.z < 0.0) {
    v.xy = (1.0 - abs(v.yx)) * vec2(v.x >= 0.0 ? 1.0 : -1.0, v.y >= 0.0 ? 1.0 : -1.0);
  }
  return normalize(v);
}

void main() {
  vec3 a = vec3(s16(points.x), s16(points.x >> 16u), s16(points.y));
  vec3 b = vec3(s16(points.y >> 16u), s16(points.z), s16(points.z >> 16u));
  float mixed = scene.shape.x;
  vec3 place;
  vec3 normal;
  if (scene.what.y > 0.5) {
    place = a * scene.kit_centre.w + scene.kit_centre.xyz + b * scene.what.x * mixed;
    normal = vec3(0.0, 0.0, 1.0);
    v_colour = vec3(u8(rest.x, 0u), u8(rest.x, 8u), u8(rest.x, 16u));
  } else {
    vec4 at = vec4(a * scene.centre.w + scene.centre.xyz + b * scene.shape.y * mixed, 1.0);
    vec3 n = mix(unfold(vec2(s8(rest.x, 0u), s8(rest.x, 8u))),
                 unfold(vec2(s8(rest.x, 16u), s8(rest.x, 24u))), mixed);
    vec4 r0 = vec4(0.0);
    vec4 r1 = vec4(0.0);
    vec4 r2 = vec4(0.0);
    for (uint i = 0u; i < 32u; i += 8u) {
      int joint = 3 * int((rest.y >> i) & 255u);
      float w = u8(rest.z, i);
      r0 += pose.joints[joint] * w;
      r1 += pose.joints[joint + 1] * w;
      r2 += pose.joints[joint + 2] * w;
    }
    place = vec3(dot(r0, at), dot(r1, at), dot(r2, at));
    normal = vec3(dot(r0.xyz, n), dot(r1.xyz, n), dot(r2.xyz, n));
    v_colour = scene.tones[tone].rgb * u8(rest.w, 0u) * 1.25;
  }
  place = place * scene.shape.z + vec3(0.0, scene.shape.w, 0.0);
  v_kit = scene.what.y;
  v_normal = normal;
  v_place = (scene.view * vec4(place, 1.0)).xyz;
  gl_Position = scene.view_projection * vec4(place, 1.0);
}
