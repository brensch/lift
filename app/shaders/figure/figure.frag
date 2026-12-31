#version 460 core
// The figure as if drawn: flat colours with one shadow, and ink where the
// body turns away from us and in the creases between its muscles.
precision highp float;

uniform Pen {
  vec4 ink;
} pen;

in vec3 v_normal;
in vec3 v_place;
in vec3 v_colour;
in float v_crease;

out vec4 colour;

void main() {
  vec3 n = normalize(v_normal);
  float facing = dot(n, normalize(-v_place));
  float lit = smoothstep(0.34, 0.40, dot(n, vec3(-0.497, 0.678, 0.542)));
  float drawn = smoothstep(0.19, 0.27, facing) * smoothstep(0.68, 0.77, v_crease);
  colour = vec4(mix(pen.ink.rgb, v_colour * mix(0.86, 1.0, lit), drawn), 1.0);
}
