#version 460 core
// Schlift's figure: a body between two shapes posed by its joints, and what
// it stands at. The oldest graphics a phone can have (OpenGL ES 2's shaders)
// takes no whole numbers and few uniforms, so every number is a float, some
// two bytes in one, and a joint is a turn and a place: 256 rows are the most
// every phone has. See figure_data.dart for what is packed where.
uniform Scene {
  mat4 view_projection;
  mat4 view;
  vec4 tones[8];   // the colours a point can be
  vec4 shape;      // the mix, and what every shape is scaled by to stand as tall
  vec4 turns[108]; // a quaternion a joint
  vec4 places[108];
} scene;

in vec3 place;
in vec3 more;     // what the other shape adds
in vec3 look;     // its normal at each end, and how deep in a crease it is
in vec4 joints;   // two joints, two joints, their two weights, two weights
in float tone;

out vec3 v_normal;
out vec3 v_place;
out vec3 v_colour;
out float v_crease;

vec2 pair(float two) {
  float high = floor(two / 256.0);
  return vec2(two - high * 256.0, high);
}

vec3 unfold(float two) {
  vec2 e = (pair(two) - 127.0) / 127.0;
  vec3 v = vec3(e, 1.0 - abs(e.x) - abs(e.y));
  float under = max(-v.z, 0.0);
  v.xy -= vec2(v.x >= 0.0 ? under : -under, v.y >= 0.0 ? under : -under);
  return normalize(v);
}

vec3 turned(vec4 q, vec3 v) {
  return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v);
}

// Each joint written out below, not looped over: some old phones' compilers
// get the loop wrong.
void hang(float joint, float weight, vec3 p, vec3 n, inout vec3 at, inout vec3 normal) {
  int j = int(joint + 0.5);
  vec4 turn = scene.turns[j];
  at += weight * (turned(turn, p) + scene.places[j].xyz);
  normal += weight * turned(turn, n);
}

void main() {
  vec3 p = place + more * scene.shape.x;
  vec3 n = mix(unfold(look.x), unfold(look.y), scene.shape.x);
  vec4 joint = vec4(pair(joints.x), pair(joints.y));
  vec4 weight = vec4(pair(joints.z), pair(joints.w)) / 255.0;
  vec3 at = vec3(0.0);
  vec3 normal = vec3(0.0);
  hang(joint.x, weight.x, p, n, at, normal);
  hang(joint.y, weight.y, p, n, at, normal);
  hang(joint.z, weight.z, p, n, at, normal);
  hang(joint.w, weight.w, p, n, at, normal);
  at *= scene.shape.y;
  v_normal = mat3(scene.view) * normal;
  v_colour = scene.tones[int(tone + 0.5)].rgb;
  v_crease = look.z;
  v_place = (scene.view * vec4(at, 1.0)).xyz;
  gl_Position = scene.view_projection * vec4(at, 1.0);
}
