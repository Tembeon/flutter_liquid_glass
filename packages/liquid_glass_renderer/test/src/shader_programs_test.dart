@Tags(['alone'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/rendering/consolidated_fake_glass_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/shader_programs.dart';
import 'package:liquid_glass_renderer/src/rendering/shaders.dart';
import 'package:liquid_glass_renderer/src/widgets/consolidated_fake_glass_layer.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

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
    'a program that does not load is reported once and not asked for again '
    'at once',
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

  testWidgets('fake glass whose program did not load draws with it once '
      'another try has loaded it', (tester) async {
    final key = ShaderProgram.fakeGlassSurface.key;
    final fromAsset = GlassShaderPrograms.debugFromAsset;
    addTearDown(() => GlassShaderPrograms.debugFromAsset = fromAsset);
    var tries = 0;
    GlassShaderPrograms.debugFromAsset = (asked) {
      if (asked == key && ++tries < 3) throw Exception('no network');
      return fromAsset(asked);
    };
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RawGlassLayer(
            settings: GlassOptics.ios27Regular(),
            fake: true,
            child: RawGlass(
              shape: LiquidRoundedSuperellipse(radius: 20),
              child: SizedBox.square(dimension: 60),
            ),
          ),
        ),
      ),
    );
    expect('${tester.takeException()}', contains('no network'));
    final layer = tester.renderObject<RenderConsolidatedFakeGlassLayer>(
      find.byType(ConsolidatedFakeGlassLayer),
    );
    await tester.pump(const Duration(seconds: 4));
    expect(tries, 1);
    await tester.pump(const Duration(seconds: 2));
    expect(tries, 2);
    expect(layer.debugSurfaceShader, isNull);
    await tester.pump(const Duration(seconds: 10));
    await tester.pump();
    expect(tries, 3);
    expect(layer.debugSurfaceShader, isNotNull);
  });
}
