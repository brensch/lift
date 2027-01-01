#version 460 core
// First pass: each pixel's flat colour, and in place of how solid it is,
// which piece it is of (none is 0). Its blue is odd where it is nearer than
// the emoji, which it then hides. See cut.frag.
precision highp float;

in vec4 v_piece;
in vec3 v_far;

out vec4 colour;

void main() {
  float nearer = step(v_far.x, v_far.z * v_far.y);
  float blue = 2.0 * floor(v_piece.b * 127.5) + nearer;
  colour = vec4(v_piece.rg, blue / 255.0, v_piece.a);
}
