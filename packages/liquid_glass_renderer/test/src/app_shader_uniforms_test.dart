import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/rendering/shader_uniforms.dart';

import 'shader_probe.dart';
import 'shared.dart';

// Draws a pixel a uniform float: uRect, then uOne and uFour.
const _source = '''
#version 460 core
precision highp float;
#include <flutter/runtime_effect.glsl>
uniform vec2 uSize;
uniform vec4 uFour;
uniform float uOne;
uniform vec4 uRect;
out vec4 fragColor;
void main() {
    int at = int(FlutterFragCoord().x);
    float value = at < 4 ? uRect[at] : at < 5 ? uOne : uFour[at - 5];
    fragColor = vec4(vec3(value), 1.0);
}
''';

void main() {
  late ui.FragmentProgram program;
  late ui.FragmentShader shader;
  late AppShaderUniforms uniforms;

  setUpAll(() async {
    if (!skipProperGlassTests) program = await compiledProgram(_source);
  });

  setUp(() {
    if (skipProperGlassTests) return;
    shader = program.fragmentShader();
    uniforms = AppShaderUniforms(shader);
    addTearDown(shader.dispose);
  });

  Future<List<double>> held() async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      const ui.Rect.fromLTWH(0, 0, 9, 1),
      ui.Paint()..shader = shader,
    );
    final picture = recorder.endRecording();
    addTearDown(picture.dispose);
    final image = await picture.toImage(9, 1);
    addTearDown(image.dispose);
    final bytes = (await image.toByteData())!;
    return [for (var at = 0; at < 9; at++) bytes.getUint8(at * 4) / 255];
  }

  const rect = ui.Rect.fromLTRB(0, .2, .4, .6);

  test('go to the uniforms of their names, whatever order the shader declares '
      'them in', () async {
    uniforms.put(rect, {
      'uOne': [.8],
      'uFour': [1, .8, .6, .4],
    }, const []);
    expect(
      await held(),
      pairwiseCompare<double, double>(
        [0, .2, .4, .6, .8, 1, .8, .6, .4],
        (expected, actual) => (expected - actual).abs() < .003,
        'within half a level of',
      ),
    );
  }, skip: skipProperGlassTests);

  test('are 0 where no effect ever named them', () async {
    // What a shader that is gone wrote stays in the memory the next one takes.
    for (var i = 0; i < 64; i++) {
      final gone = program.fragmentShader();
      for (var at = 0; at < 11; at++) {
        gone.setFloat(at, 1);
      }
      gone.dispose();
    }
    final fresh = program.fragmentShader();
    addTearDown(fresh.dispose);
    shader = fresh;
    AppShaderUniforms(fresh).put(rect, const {}, const []);
    expect((await held()).sublist(4), [0, 0, 0, 0, 0]);
  }, skip: skipProperGlassTests);

  test('are 0 once an effect leaves them out', () async {
    uniforms
      ..put(rect, {
        'uOne': [1],
        'uFour': [1, 1, 1, 1],
      }, const [])
      ..put(rect, {
        'uOne': [1],
      }, const []);
    expect((await held()).sublist(4), [1, 0, 0, 0, 0]);
  }, skip: skipProperGlassTests);

  test('are named where the shader declares none, or one of another size', () {
    expect(
      () => uniforms.put(rect, {
        'uTwo': [1, 1],
      }, const []),
      throwsA(
        isArgumentError.having((error) => '$error', 'text', contains('uTwo')),
      ),
    );
    for (final floats in [
      [1.0, 1.0, 1.0],
      [1.0, 1.0, 1.0, 1.0, 1.0],
    ]) {
      expect(
        () => uniforms.put(rect, {'uFour': floats}, const []),
        throwsA(
          isArgumentError.having(
            (error) => '$error',
            'text',
            allOf(contains('uFour'), contains('takes 4 floats')),
          ),
        ),
      );
    }
  }, skip: skipProperGlassTests);
}
