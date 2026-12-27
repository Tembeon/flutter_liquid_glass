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

/// The uniforms of an app's shader (`LiquidGlassShaderFilterEffect`) that the
/// engine does not set, by the names the shader gives them.
///
/// Each is asked of the engine once a shader, and follows its uniform through
/// a hot reload of the program.
final class AppShaderUniforms {
  /// The uniforms of [_shader], each 0 until [put] writes it.
  ///
  /// Flutter says as much of a float left unset ([ui.FragmentShader.setFloat]),
  /// but up to Flutter 3.52 it is what the memory of a new shader held.
  AppShaderUniforms(this._shader) {
    try {
      for (var at = 0; ; at++) {
        _shader.setFloat(at, 0);
      }
    } on Object {
      // The one way to learn how many there are.
    }
  }

  final ui.FragmentShader _shader;

  late final ui.UniformVec4Slot _rect = _shader.getUniformVec4('uRect');

  final _slots = <String, List<ui.UniformFloatSlot>>{};

  /// Writes `uRect`, the filter's [rect] in fragments, then [uniforms] by
  /// name, 0 into each that an earlier write named and this one does not, and
  /// [images] into the samplers after the engine's input.
  void put(
    ui.Rect rect,
    Map<String, List<double>> uniforms,
    List<ui.Image> images,
  ) {
    _rect.set(rect.left, rect.top, rect.right, rect.bottom);
    for (final MapEntry(key: name, value: floats) in uniforms.entries) {
      final slots = _slots[name] ??= _slotsOf(name);
      if (floats.length != slots.length) {
        throw ArgumentError.value(
          floats,
          name,
          'The uniform takes ${slots.length} floats, not ${floats.length}',
        );
      }
      for (var i = 0; i < floats.length; i++) {
        slots[i].set(floats[i]);
      }
    }
    for (final MapEntry(key: name, value: slots) in _slots.entries) {
      if (uniforms.containsKey(name)) continue;
      for (final slot in slots) {
        slot.set(0);
      }
    }
    for (var i = 0; i < images.length; i++) {
      _shader.setImageSampler(1 + i, images[i]);
    }
  }

  // Up to Flutter 3.52 the slots of a uniform array all move to its first
  // float in a hot reload, so the array only says how long it is.
  List<ui.UniformFloatSlot> _slotsOf(String name) => List.generate(
    _shader.getUniformFloatArray(name).length,
    (i) => _shader.getUniformFloat(name, i),
  );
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
  // No shader reads the floats that fill the last vec4 up.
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
