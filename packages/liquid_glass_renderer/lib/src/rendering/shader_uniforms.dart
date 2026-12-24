import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/painting/view_pixels.dart';
import 'package:vector_math/vector_math_64.dart' show Matrix4;

/// The float index of the uniform [name] of [shader]'s program.
///
/// Asked of the engine once a shader: each `getUniformFloat` searches the
/// program's uniforms and leaves a slot on the shader, and the next one sweeps
/// every slot the garbage collector has not taken yet.
int uniformAt(ui.FragmentShader shader, String name) =>
    (_indices[shader] ??= {})[name] ??= shader
        .getUniformFloat(name)
        .shaderIndex;

final _indices = Expando<Map<String, int>>();

/// Writes [floats] into the uniform [name] of [shader].
void putUniform(ui.FragmentShader shader, String name, List<double> floats) =>
    putFloats(shader, uniformAt(shader, name), floats);

/// Writes [floats] into [shader] from float [at] on, and returns the float
/// after them.
int putFloats(ui.FragmentShader shader, int at, List<double> floats) {
  // A block of lanes is read unboxed.
  if (floats is Float64List) {
    for (var i = 0; i < floats.length; i++) {
      shader.setFloat(at + i, floats[i]);
    }
    return at + floats.length;
  }
  for (var i = 0; i < floats.length; i++) {
    shader.setFloat(at + i, floats[i]);
  }
  return at + floats.length;
}

/// Where the uniforms of an app's shader (`LiquidGlassShaderFilterEffect`)
/// that the engine does not set lie: `uRect` right after the engine's
/// `uSize`, the app's floats after it, and the app's images after the
/// engine's input sampler. The effect's docs state the same numbers.
abstract final class AppShaderUniforms {
  /// The float index of `uRect`.
  static const int rect = 2;

  /// The float index of the app's first float.
  static const int floats = rect + 4;

  /// The index of the sampler of the app's first image.
  static const int images = 1;
}

/// Writes the uniforms of an app's shader that are not the engine's into
/// [shader] ([AppShaderUniforms]): `uRect`, the filter's [rect] in
/// fragments, then [floats] and [images].
void putAppShaderUniforms(
  ui.FragmentShader shader,
  ui.Rect rect,
  List<double> floats,
  List<ui.Image> images,
) {
  putFloats(shader, AppShaderUniforms.rect, [
    rect.left,
    rect.top,
    rect.right,
    rect.bottom,
  ]);
  putFloats(shader, AppShaderUniforms.floats, floats);
  for (var i = 0; i < images.length; i++) {
    shader.setImageSampler(AppShaderUniforms.images + i, images[i]);
  }
}

/// Writes every lane of [lanes] from [values] into [shader], a block of whole
/// vec4s from float [at] on, and returns the float after the block.
int putLanes<L extends UniformLane>(
  ui.FragmentShader shader,
  int at,
  List<L> lanes,
  Map<L, List<double>> values,
) {
  assert(values.length == lanes.length, 'every lane of the block, once');
  var to = at;
  for (final lane in lanes) {
    final floats = values[lane]!;
    assert(floats.length == lane.width, '$lane takes ${lane.width} floats');
    to = putFloats(shader, to, floats);
  }
  // The floats that fill the last vec4 up are 0 in a shader never written.
  return at + laneBlockFloats(lanes);
}

/// The quad a shader-filled draw of [local] covers on [canvas]: [local]
/// grown to whole device pixels, or [local] where the canvas turns it.
///
/// Works around an Impeller/Metal coverage bug on macOS: a shader-filled draw
/// whose quad edge lands on a half-integer device pixel quantizes its alpha
/// ramp to whole pixels near that edge, so the analytic silhouette
/// stair-steps. The shader places the shape by `FlutterFragCoord`, so a
/// larger quad changes nothing visible. The snap is taken at paint;
/// compositor-only motion of a retained layer can move the quad back onto a
/// half pixel until the next repaint.
ui.Rect shaderQuad(ui.Rect local, ui.Canvas canvas) =>
    onWholeDevicePixels(
      local,
      Matrix4.fromFloat64List(canvas.getTransform()),
    ) ??
    local;
