// An app starts with the programs its first glass draws with: the engine
// compiles each it loads, and the first frame waits for all of them.
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/rendering/final_shader_variant.dart';
import 'package:liquid_glass_renderer/src/rendering/full_glass.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/shader_programs.dart';

import 'shared.dart';

Set<String> _loaded() => {
  for (final program in FullGlass.programs)
    if (GlassShaderPrograms.cached(program) != null) program,
};

Widget _scene() => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      const Positioned.fill(child: ColoredBox(color: Color(0xFF3A6EA5))),
      glassButton(110, 80),
    ],
  ),
);

void main() {
  // First: a program that loaded stays loaded.
  testWidgets('the first glass loads the programs it draws with and no '
      'other', (tester) async {
    expect(_loaded(), hasLength(1), reason: 'loading full glass asks for one');
    await tester.pumpWidget(_scene());
    await tester.pump();
    final drawn = FinalShaderVariant
        .all[glassLayerOf(tester).debugBackdropDraw.variant]
        .assetKey;
    expect(
      _loaded().where(FinalShaderVariant.assetKeys.contains),
      {drawn},
    );
    expect(_loaded().length, lessThan(FullGlass.programs.length ~/ 3));
  }, skip: skipProperGlassTests);

  testWidgets('the others load one at a time while no frame is asked for', (
    tester,
  ) async {
    await tester.pumpWidget(_scene());
    unawaited(FullGlass.loadOthersAtRest());
    var loaded = _loaded().length;

    for (var frame = 0; frame < 5; frame++) {
      tester.binding.scheduleFrame();
      await tester.pump(const Duration(milliseconds: 100));
      expect(_loaded(), hasLength(loaded), reason: 'the page moves');
    }
    while (loaded < FullGlass.programs.length) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(_loaded(), hasLength(++loaded));
    }
  }, skip: skipProperGlassTests);
}
