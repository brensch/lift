#version 460 core
// The figure as if drawn: flat colours with one shadow, a softer one in the
// creases between muscles, and a thin line where the body turns away.
precision highp float;

in vec3 v_normal;
in vec3 v_place;
in vec3 v_colour;
in float v_crease;

out vec4 colour;

void main() {
  vec3 n = normalize(v_normal);
  float facing = dot(n, normalize(-v_place));
  float lit = smoothstep(0.34, 0.40, dot(n, vec3(-0.497, 0.678, 0.542)));
  float shade = mix(0.84, 1.0, lit) *
      mix(0.76, 1.0, smoothstep(0.66, 0.82, v_crease)) *
      mix(0.45, 1.0, smoothstep(0.07, 0.17, facing));
  colour = vec4(v_colour * shade, 1.0);
}
