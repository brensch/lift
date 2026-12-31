#version 460 core
// First pass: each pixel's flat colour, and in place of how solid it is,
// which piece it is of (none is 0). See cut.frag.
precision highp float;

in vec4 v_piece;

out vec4 colour;

void main() {
  colour = v_piece;
}
