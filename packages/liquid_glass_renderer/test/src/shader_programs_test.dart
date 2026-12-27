@Tags(['alone'])
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/rendering/shader_programs.dart';
import 'package:liquid_glass_renderer/src/rendering/shaders.dart';

import 'shared.dart';

void main() {
  test('a program is there as it is first asked for', () {
    final key = ShaderProgram.copyLevelsRows.key;
    expect(GlassShaderPrograms.cached(key), isNull);
    final program = GlassShaderPrograms.load(key);
    expect(program, isNotNull);
    expect(GlassShaderPrograms.load(key), same(program));
  }, skip: skipProperGlassTests);

  test(
    'a program that does not load is reported once and asked for once',
    () async {
      final reported = <FlutterErrorDetails>[];
      final onError = FlutterError.onError;
      FlutterError.onError = reported.add;
      addTearDown(() => FlutterError.onError = onError);

      const key = 'shaders/not_a_program.frag';
      final first = GlassShaderPrograms.precacheShader(key);
      final second = GlassShaderPrograms.precacheShader(key);
      await Future.wait([first, second]).timeout(const Duration(seconds: 5));
      expect(GlassShaderPrograms.load(key), isNull);
      expect(reported, hasLength(1));
    },
  );
}
