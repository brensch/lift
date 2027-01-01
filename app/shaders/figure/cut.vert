#version 460 core
// One triangle over the whole picture.
in vec2 corner;

out vec2 v_at;

void main() {
  v_at = vec2(0.5 + 0.5 * corner.x, 0.5 - 0.5 * corner.y);
  gl_Position = vec4(corner, 0.0, 1.0);
}
