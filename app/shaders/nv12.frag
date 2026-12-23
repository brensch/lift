#version 460 core
// A square picture as a video encoder takes it (NV12: BT.709, limited
// range): how bright each pixel is, a byte each, then the blue and red of
// each two by two. Four of those bytes go in each pixel drawn here, so what
// is drawn is a quarter as wide as the picture and half as tall again.
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform float uSide;  // of the picture, in pixels
uniform sampler2D uPicture;

out vec4 bytes;

vec3 at(float x, float y) { return texture(uPicture, vec2(x, y) / uSide).rgb; }

float bright(vec3 c) { return 16.0 + dot(c, vec3(46.559, 156.629, 15.812)); }

vec2 tint(vec3 c) {
  return 128.0 + vec2(dot(c, vec3(-25.664, -86.336, 112.0)),
                      dot(c, vec3(112.0, -101.730, -10.270)));
}

void main() {
  vec2 p = floor(FlutterFragCoord().xy);
  float x = p.x * 4.0;
  if (p.y < uSide) {
    float y = p.y + 0.5;
    bytes = vec4(bright(at(x + 0.5, y)), bright(at(x + 1.5, y)),
                 bright(at(x + 2.5, y)), bright(at(x + 3.5, y)));
  } else {
    // Read where four pixels meet, which is all four mixed.
    float y = (p.y - uSide) * 2.0 + 1.0;
    bytes = vec4(tint(at(x + 1.0, y)), tint(at(x + 3.0, y)));
  }
  bytes /= 255.0;
}
