import 'dart:ui' as ui;

import 'shader_probe.dart';
import 'shared.dart';

/// A shader as an app writes one for `LiquidGlassFilterEffect.shader`, whose
/// uniforms of its own stand before and after `uRect`: what lies under it,
/// `uShift` fragments aside, plus `uTint`. [loadAppShader] loads it.
late final ui.FragmentProgram appShader;

/// Loads [appShader] where this host draws shader filters.
Future<void> loadAppShader() async {
  if (skipProperGlassTests) return;
  appShader = await compiledProgram('''
#version 460 core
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
''');
}
