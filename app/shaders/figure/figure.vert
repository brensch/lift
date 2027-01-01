#version 460 core
// Schlift's figure: a body between two shapes posed by its joints, and what
// it holds and stands at. The oldest graphics a phone can have (OpenGL ES 2's shaders)
// takes no whole numbers and few uniforms, so every number is a float, some
// two bytes in one, and a joint is a turn and a place: 256 rows are the most
// every phone has. See figure_data.dart for what is packed where.
uniform Scene {
  mat4 view_projection;
  vec4 tones[6];   // a muscle doing nothing, one doing the most, and the kit's.
                   // Last in the first two: which piece is the head, when an
                   // emoji is there in its place, and how far off that is
  vec4 shape;      // the mix, what every shape is scaled by to stand as tall, how
                   // far the backside is pushed out, and how high it is
  vec4 turns[116]; // a quaternion a joint
  vec4 places[116];
} scene;

in vec3 place;
in vec3 more;     // what the other shape adds
in vec4 joints;   // two joints, two joints, their two weights, two weights
in float kind;    // its piece, and its tone: 0 to 31, or the kit's from 32; 64
                  // more for a muscle that is striped

out vec4 v_piece;
out vec4 v_far; // how far off it is, in two parts, how far the emoji is, and
                // whether it is striped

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

// The body with more or less of a backside: FigurePose.pushed does the same.
vec3 pushed(vec3 p) {
  vec3 from = vec3(abs(p.x) - 0.07, p.y - scene.shape.w, p.z - 0.06);
  float much = exp(-from.x * from.x / 0.0056 - from.y * from.y / 0.0072) *
      (1.0 - smoothstep(0.0, 0.07, p.z));
  vec3 way = vec3(sign(p.x) * max(from.x, 0.0), 0.6 * from.y, from.z);
  return p + scene.shape.z * much * way / max(length(way), 0.001);
}

void main() {
  vec3 p = place + more * scene.shape.x;
  vec2 what = pair(kind);
  float striped = step(63.5, what.y);
  what.y -= 64.0 * striped;
  // Not what it holds.
  p = mix(pushed(p), p, step(31.5, what.y));
  vec4 joint = vec4(pair(joints.x), pair(joints.y));
  vec4 weight = vec4(pair(joints.z), pair(joints.w)) / 255.0;
  vec3 at = hung(joint.x, weight.x, p) + hung(joint.y, weight.y, p) +
      hung(joint.z, weight.z, p) + hung(joint.w, weight.w, p);
  vec3 tone = what.y < 31.5
      ? mix(scene.tones[0].rgb, scene.tones[1].rgb, what.y / 31.0)
      : scene.tones[int(what.y - 29.5)].rgb;
  v_piece = vec4(tone, what.x / 255.0);
  vec4 seen = scene.view_projection * vec4(at * scene.shape.y, 1.0);
  v_far = vec4(seen.zw, scene.tones[1].w, striped);
  // A head with an emoji in its place is nowhere on the picture.
  gl_Position = mix(vec4(2.0, 2.0, 0.5, 1.0), seen,
                    step(0.5, abs(what.x - scene.tones[0].w)));
}
