#version 460 core
#include <flutter/runtime_effect.glsl>

// The edge of a note card: a texture that rises from the bottom and fades out
// along a soft wave, low at the start of the line and high at its end.

uniform vec2 uSize;    // card, in logical pixels
uniform float uTile;   // width of one repeat of the texture
uniform vec2 uShift;   // how far the texture has moved, in repeats
uniform float uTime;   // seconds, for twinkling; 0 keeps still
uniform vec2 uGlow;    // brightest spot, as a share of the card
uniform float uRise;   // how much of the card the texture covers
uniform vec4 uColor;
uniform sampler2D uTexture;

out vec4 fragColor;

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 q = p / uSize;
  float edge = 1.0 - uRise + 0.06 * sin((q.x * 1.25 + 0.02) * 6.2832) + 0.30 * (0.55 - smoothstep(0.1, 0.95, q.x));
  float fade = smoothstep(0.0, 0.34, q.y - edge);
  if (fade <= 0.0) {
    fragColor = vec4(0.0);
    return;
  }
  vec2 cell = p / uTile + uShift;
  float ink = texture(uTexture, fract(cell)).r;
  vec2 g = (q - uGlow) / vec2(0.42, 0.40);
  float light = 0.55 + 0.45 * exp(-dot(g, g));
  float twinkle = uTime == 0.0 ? 1.0 : 0.62 + 0.38 * sin(uTime * 1.7 + dot(floor(cell * 9.0), vec2(12.99, 78.23)));
  float a = uColor.a * ink * fade * light * twinkle;
  fragColor = vec4(uColor.rgb * a, a);
}
