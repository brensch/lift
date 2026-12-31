#version 460 core
// Schlift's figure: a body between two shapes posed by its joints, and what
// it holds and stands at. The oldest graphics a phone can have (OpenGL ES 2's shaders)
// takes no whole numbers and few uniforms, so every number is a float, some
// two bytes in one, and a joint is a turn and a place: 256 rows are the most
// every phone has. See figure_data.dart for what is packed where.
uniform Scene {
  mat4 view_projection;
  vec4 tones[6];   // a muscle doing nothing, one doing the most, and the kit's
  vec4 shape;      // the mix, and what every shape is scaled by to stand as tall
  vec4 turns[116]; // a quaternion a joint
  vec4 places[116];
} scene;

in vec3 place;
in vec3 more;     // what the other shape adds
in vec4 joints;   // two joints, two joints, their two weights, two weights
in float kind;    // its piece, and its tone: 0 to 31, or the kit's from 32

out vec4 v_piece;

vec2 pair(float two) {
  float high = floor(two / 256.0);
  return vec2(two - high * 256.0, high);
}

vec3 turned(vec4 q, vec3 v) {
  return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v);
}

// Each joint written out below, not looped over: some old phones' compilers
// get the loop wrong.
vec3 hung(float joint, float weight, vec3 p) {
  int j = int(joint + 0.5);
  return weight * (turned(scene.turns[j], p) + scene.places[j].xyz);
}

void main() {
  vec3 p = place + more * scene.shape.x;
  vec4 joint = vec4(pair(joints.x), pair(joints.y));
  vec4 weight = vec4(pair(joints.z), pair(joints.w)) / 255.0;
  vec3 at = hung(joint.x, weight.x, p) + hung(joint.y, weight.y, p) +
      hung(joint.z, weight.z, p) + hung(joint.w, weight.w, p);
  vec2 what = pair(kind);
  vec3 tone = what.y < 31.5
      ? mix(scene.tones[0].rgb, scene.tones[1].rgb, what.y / 31.0)
      : scene.tones[int(what.y - 29.5)].rgb;
  v_piece = vec4(tone, what.x / 255.0);
  gl_Position = scene.view_projection * vec4(at * scene.shape.y, 1.0);
}
