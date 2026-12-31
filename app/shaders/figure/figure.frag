#version 460 core
// The figure's surface: its one colour, or a worked muscle's orange, under
// one soft light, a little darker where it turns away from us.
precision highp float;

in vec3 v_normal;
in vec3 v_place;
in vec3 v_colour;

out vec4 colour;

void main() {
  vec3 n = normalize(v_normal);
  float lit = smoothstep(-0.35, 0.75, dot(n, vec3(-0.497, 0.678, 0.542)));
  float facing = smoothstep(0.0, 0.45, dot(n, normalize(-v_place)));
  colour = vec4(v_colour * mix(0.70, 1.0, lit) * mix(0.79, 1.0, facing), 1.0);
}
