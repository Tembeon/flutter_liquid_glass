#version 460 core

// What lies under the filter, [uShift] fragments aside from the middle of its
// rect, plus [uTint]. The renderer's own tests compile it too
// (test/src/app_shader.dart).

precision highp float;
#include <flutter/runtime_effect.glsl>
uniform vec2 uSize;
uniform float uShift;
uniform vec4 uRect;
uniform vec4 uTint;
uniform sampler2D uInput;
out vec4 fragColor;
void main() {
    vec2 at = FlutterFragCoord().xy;
    float aside = at.x < 0.5 * (uRect.x + uRect.z) ? uShift : -uShift;
    fragColor = texture(uInput, (at + vec2(aside, 0.0)) / uSize) + uTint;
}
