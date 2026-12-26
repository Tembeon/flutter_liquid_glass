#version 460 core
// Positions are the layer's, up to thousands of logical pixels: at 16 bits a
// node would land a pixel off.
precision highp float;

#include <flutter/runtime_effect.glsl>

uniform vec2 uNodes;
#include "fake_glass_lanes.glsl"
#include "shader_constants.glsl"
uniform vec4 uGrid;
uniform sampler2D uField;

layout(location = 0) out vec4 fragColor;

#include "fake_glass_lighting.glsl"

void main() {
  vec2 node = (FlutterFragCoord().xy - uGrid.xy) / uGrid.z;
  vec4 texel = texture(uField, (node + 0.5) / uNodes);
  // The alpha runs from 128 levels, where this draw has no share of the
  // glass, to 255, where it has all of it: the other channels, which it
  // multiplies, keep their precision.
  float share = (texel.a * 255.0 - 128.0) / 127.0;
  texel.rgb /= texel.a;
  float distance = mix(-kFakeFieldInside, kFakeFieldOutside, texel.r);
  vec2 normal = normalize(texel.gb * 2.0 - 1.0 + vec2(0.00001));
  float coveredByLayerClip = 1.0;
  // A field's normal turns smoothly across its middle, and a field has no
  // one shorter side: no wall across darkens it.
  float noWallAcross = 1.0e4;
  fragColor =
      fakeGlassLit(distance, normal, coveredByLayerClip, noWallAcross) * share;
}
