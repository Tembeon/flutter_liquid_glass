import 'dart:io';
import 'dart:ui' as ui;

import 'shader_probe.dart';
import 'shared.dart';

/// A shader as an app writes one for `LiquidGlassFilterEffect.shader`, whose
/// uniforms of its own stand before and after `uRect`: what lies under it,
/// `uShift` fragments aside, plus `uTint`. [loadAppShader] loads it.
late ui.FragmentProgram appShader;

/// Loads [appShader] where this host draws shader filters: compiled here in
/// the package's own tests, and an asset of the example's app, which runs them
/// on a device.
Future<void> loadAppShader() async {
  if (skipProperGlassTests) return;
  const asset = 'shaders/shift_and_tint.frag';
  final source = File('example/$asset');
  appShader = source.existsSync()
      ? await compiledProgram(source.readAsStringSync())
      : await ui.FragmentProgram.fromAsset(asset);
}
