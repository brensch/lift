#version 460 core
// The figure's surface: a soft studio light all round, one lamp by the camera.
precision highp float;

uniform Light {
  mat4 to_world;
  vec4 round_a;  // the studio's light by direction, nine numbers
  vec4 round_b;
  vec4 round_c;
} light;

in vec3 v_normal;
in vec3 v_place;
in vec3 v_colour;
in float v_kit;

out vec4 colour;

vec3 film(vec3 x) {
  x /= 0.6;
  x = mat3(0.59719, 0.076, 0.0284, 0.35458, 0.90834, 0.13383, 0.04823, 0.01566, 0.83777) * x;
  x = (x * (x + 0.0245786) - 0.000090537) / (x * (0.983729 * x + 0.4329510) + 0.238081);
  return clamp(mat3(1.60475, -0.10208, -0.00327, -0.53108, 1.10813, -0.07276, -0.07367, -0.00605, 1.07602) * x, 0.0, 1.0);
}

void main() {
  mat3 to_world = mat3(light.to_world);
  vec3 eye = normalize(-v_place);
  vec3 n = normalize(v_normal);
  if (v_kit > 0.5) {
    vec3 flat_side = normalize(cross(dFdx(v_place), dFdy(v_place)));
    n = to_world * (dot(flat_side, eye) < 0.0 ? -flat_side : flat_side);
  }
  vec3 e = normalize(n * to_world);
  float around = light.round_a.x + light.round_a.y * n.x + light.round_a.z * n.y + light.round_a.w * n.z +
      light.round_b.x * n.x * n.y + light.round_b.y * n.y * n.z + light.round_b.z * n.x * n.z +
      light.round_b.w * (n.x * n.x - n.y * n.y) + light.round_c.x * (3.0 * n.z * n.z - 1.0);
  around = max(around, 0.05) * 0.605;
  vec3 lamp = normalize(vec3(-2.0, 2.5, 5.0));
  vec3 h = normalize(lamp + eye);
  float nl = max(dot(e, lamp), 0.0);
  float nh = max(dot(e, h), 0.0);
  float nv = max(dot(e, eye), 0.05);
  float a2 = 0.522;
  float t = nh * nh * (a2 - 1.0) + 1.0;
  float d = a2 / (3.14159 * t * t);
  float g = 0.5 / (nl * sqrt(nv * nv * (1.0 - a2) + a2) + nv * sqrt(nl * nl * (1.0 - a2) + a2) + 0.0001);
  vec3 c = film(v_colour * (around + 0.573 * nl) + 0.04 * (1.8 * nl * d * g + 0.7 * around));
  colour = vec4(mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c)), 1.0);
}
