#version 460 core
// Second pass: cuts the pieces apart. The more of a pixel's surroundings are
// of another piece, the more of what is behind the figure shows, which makes
// the gaps between muscles and smooths every edge at once.
precision highp float;

uniform Cut {
  vec4 reach; // how far around to look, across and down the picture
} cut;

uniform sampler2D pieces;

in vec2 v_at;

out vec4 colour;

float apart(vec2 at, float piece) {
  return step(0.002, abs(texture(pieces, at).a - piece));
}

void main() {
  vec4 piece = texture(pieces, v_at);
  float other = 0.0;
  other += apart(v_at + cut.reach.xy * vec2(1.000, 0.000), piece.a);
  other += apart(v_at + cut.reach.xy * vec2(0.707, 0.707), piece.a);
  other += apart(v_at + cut.reach.xy * vec2(0.000, 1.000), piece.a);
  other += apart(v_at + cut.reach.xy * vec2(-0.707, 0.707), piece.a);
  other += apart(v_at + cut.reach.xy * vec2(-1.000, 0.000), piece.a);
  other += apart(v_at + cut.reach.xy * vec2(-0.707, -0.707), piece.a);
  other += apart(v_at + cut.reach.xy * vec2(-0.000, -1.000), piece.a);
  other += apart(v_at + cut.reach.xy * vec2(0.707, -0.707), piece.a);
  other += apart(v_at + cut.reach.xy * vec2(0.508, 0.210), piece.a);
  other += apart(v_at + cut.reach.xy * vec2(0.210, 0.508), piece.a);
  other += apart(v_at + cut.reach.xy * vec2(-0.210, 0.508), piece.a);
  other += apart(v_at + cut.reach.xy * vec2(-0.508, 0.210), piece.a);
  other += apart(v_at + cut.reach.xy * vec2(-0.508, -0.210), piece.a);
  other += apart(v_at + cut.reach.xy * vec2(-0.210, -0.508), piece.a);
  other += apart(v_at + cut.reach.xy * vec2(0.210, -0.508), piece.a);
  other += apart(v_at + cut.reach.xy * vec2(0.508, -0.210), piece.a);
  float solid = step(0.002, piece.a) * (1.0 - smoothstep(0.0, 0.5, other / 16.0));
  colour = vec4(piece.rgb * solid, solid);
}
