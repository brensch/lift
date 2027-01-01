#version 460 core
// First pass: each pixel's flat colour, and in place of how solid it is,
// which piece it is of (none is 0). Its blue is odd where it is nearer than
// the emoji, which it then hides, and its green where it is striped. See
// cut.frag.
precision highp float;

in vec4 v_piece;
in vec4 v_far;

out vec4 colour;

void main() {
  float nearer = step(v_far.x, v_far.z * v_far.y);
  float blue = 2.0 * floor(v_piece.b * 127.5) + nearer;
  float green = 2.0 * floor(v_piece.g * 127.5) + step(0.5, v_far.w);
  colour = vec4(v_piece.r, green / 255.0, blue / 255.0, v_piece.a);
}
