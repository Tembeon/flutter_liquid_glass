import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:liquid_glass_renderer/src/rendering/shader_uniforms.dart';

const _shaders = 'lib/assets/shaders';

// The engine's shader compiler lies beside the tester that runs this.
final _engine = File(Platform.resolvedExecutable).parent;

/// What the GLSL [expression], a vec3, comes to for each of [inputs], in the
/// 32-bit floats of a fragment shader of this host's GPU.
///
/// The expression sees the code of [source], which includes files of
/// lib/assets/shaders as the package's shaders do, and `arg(n)`, the vec3 n
/// of its input: every input gives as many whole vec3s of floats. So a test
/// holds a formula Dart and a shader both spell to one answer, on the shader's
/// own source.
///
/// [uniforms] fills uniforms the source declares, by their names: every one
/// the expression reads, as those left out hold whatever was there. The
/// source's own [samplers] are bound to an image it must not read.
///
/// Three floats a texel: an image's alpha scales its other channels on the
/// way in and out.
Future<List<Float32List>> probeShader(
  String expression, {
  required String source,
  required List<List<double>> inputs,
  Map<String, List<double>> uniforms = const {},
  int samplers = 0,
}) async {
  final rows = inputs.first.length ~/ 3;
  final code =
      '''
#version 460 core
precision highp float;
#include <flutter/runtime_effect.glsl>
uniform vec2 uProbeSize;
uniform sampler2D uProbeInputs;
out vec4 fragColor;
vec3 arg(int row) {
    return texture(
        uProbeInputs,
        vec2(FlutterFragCoord().x, float(row) + 0.5) / uProbeSize
    ).rgb;
}
$source
void main() {
    fragColor = vec4($expression, 1.0);
}
''';
  final program = _programs[code] ??= await compiledProgram(code);
  final texels = Float32List(inputs.length * rows * 4)
    ..fillRange(0, inputs.length * rows * 4, 1);
  for (final (column, input) in inputs.indexed) {
    assert(input.length == rows * 3, 'every input gives as many vec3s');
    for (final (i, value) in input.indexed) {
      texels[(i ~/ 3 * inputs.length + column) * 4 + i % 3] = value;
    }
  }
  final given = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    texels.buffer.asUint8List(),
    inputs.length,
    rows,
    ui.PixelFormat.rgbaFloat32,
    given.complete,
    targetFormat: ui.TargetPixelFormat.rgbaFloat32,
  );
  final image = await given.future;
  final shader = program.fragmentShader()..setImageSampler(0, image);
  shader
      .getUniformVec2('uProbeSize')
      .set(inputs.length.toDouble(), rows.toDouble());
  for (var i = 1; i <= samplers; i++) {
    shader.setImageSampler(i, image);
  }
  for (final MapEntry(key: name, value: floats) in uniforms.entries) {
    putUniform(shader, name, floats);
  }
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    ui.Rect.fromLTWH(0, 0, inputs.length.toDouble(), 1),
    ui.Paint()
      ..shader = shader
      ..blendMode = ui.BlendMode.src,
  );
  final picture = recorder.endRecording();
  final drawn = picture.toImageSync(
    inputs.length,
    1,
    targetFormat: ui.TargetPixelFormat.rgbaFloat32,
  );
  final bytes = (await drawn.toByteData(
    format: ui.ImageByteFormat.rawExtendedRgba128,
  ))!;
  for (final held in [picture, drawn, image, shader]) {
    switch (held) {
      case final ui.Picture picture:
        picture.dispose();
      case final ui.Image image:
        image.dispose();
      case final ui.FragmentShader shader:
        shader.dispose();
    }
  }
  final floats = bytes.buffer.asFloat32List(bytes.offsetInBytes);
  return [
    for (var i = 0; i < inputs.length; i++) floats.sublist(i * 4, i * 4 + 3),
  ];
}

/// The code of the package's fragment program [name], without its version,
/// its output and its main: its functions, for a [probeShader] source.
String functionsOf(String name) {
  final code = File('$_shaders/$name').readAsStringSync();
  return code
      .substring(0, code.indexOf('void main()'))
      .replaceFirst('#version 460 core', '')
      .replaceFirst(RegExp(r'.*\bout vec4 fragColor;'), '');
}

/// A [probeShader] source whose `realShape(p)` is what gpu/sdf.glsl gives the
/// point p of the one shape its uniforms hold: the distance, then the optical
/// normal. `uShapeData` takes a row of `ShapeSet.shapes`, `uRseData` one of its
/// superellipses and one of its lower ones.
const realShapeSource = '''
#define MAX_SHAPES 1
#define GEOMETRY_UNIFORMS_GLSL
#define SHAPE_ALONE
#include "shader_constants.glsl"
uniform vec4 uShapeData[SHAPE_ROW_VEC4S];
uniform vec4 uRseData[2 * SQUIRCLE_ROW_VEC4S];
vec4 uShapeBounds[1];
#include "gpu/sdf.glsl"
vec3 realShape(vec2 p) {
    SceneSample shape = getShapeSampleFromArray(0, p, false);
    return vec3(shape.distance, shape.opticalNormal);
}
''';

/// A [probeShader] source whose `realScene(p)` is what gpu/sdf.glsl gives the
/// point p of the [shapes] shapes its uniforms hold: the distance, then the
/// optical normal. `uShapeData`, `uRseData` and `uShapeBounds` take
/// `ShapeSet.shapes`, its superellipses then its lower ones, and its boxes;
/// `uShapeLens` zeros where no normal leans and no shape is cut.
String realSceneSource(int shapes) =>
    '''
#define MAX_SHAPES $shapes
#define GEOMETRY_UNIFORMS_GLSL
#include "shader_constants.glsl"
uniform vec4 uShapeData[MAX_SHAPES * SHAPE_ROW_VEC4S];
uniform vec4 uRseData[MAX_SHAPES * 2 * SQUIRCLE_ROW_VEC4S];
uniform vec4 uShapeBounds[MAX_SHAPES];
uniform vec4 uShapeLens[MAX_SHAPES];
vec4 uShapeCuts[MAX_SHAPES];
vec4 uShapeCutCorners[MAX_SHAPES];
#include "gpu/sdf.glsl"
vec3 realScene(vec2 p) {
    SceneSample scene = sceneSample(p, 0, MAX_SHAPES);
    return vec3(scene.distance, scene.opticalNormal);
}
''';

final _programs = <String, ui.FragmentProgram>{};
var _probes = 0;

/// The fragment program of [source], compiled as the build compiles an asset.
Future<ui.FragmentProgram> compiledProgram(String source) async {
  // The engine loads a program from its assets alone.
  final assets = Platform.environment['UNIT_TEST_ASSETS']!;
  final name = 'shader_probe_${pid}_${_probes++}';
  final built = File('$assets/$name.iplr');
  final work = Directory.systemTemp.createTempSync(name);
  try {
    final input = File('${work.path}/$name.frag')..writeAsStringSync(source);
    final result = Process.runSync('${_engine.path}/impellerc', [
      '--runtime-stage-metal',
      '--runtime-stage-vulkan',
      '--iplr',
      '--input=${input.path}',
      '--input-type=frag',
      '--sl=${built.path}',
      '--spirv=${work.path}/$name.spirv',
      '--include=${_engine.path}/shader_lib',
      '--include=$_shaders',
      '--include=$_shaders/gpu',
    ]);
    if (result.exitCode != 0) {
      throw StateError('${result.stderr}\n$source');
    }
    return await ui.FragmentProgram.fromAsset('$name.iplr');
  } finally {
    work.deleteSync(recursive: true);
    if (built.existsSync()) built.deleteSync();
  }
}
