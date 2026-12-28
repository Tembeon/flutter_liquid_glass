@Tags(['composer'])
library;

import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/held_clips.dart';

import 'recording_scene.dart';

// A rounded clip fills its whole area on the GPU however little it cuts, so
// what follows a backdrop read lies in the clips above it a second time only
// while that read may have lost them (`HeldClipsLayer`).

const _view = Size(320, 240);

const _card = Directionality(
  textDirection: TextDirection.ltr,
  child: ColoredBox(
    color: Color(0xFFF0E0C0),
    child: Center(
      child: SizedBox(
        width: 200,
        height: 120,
        child: ClipRRect(
          borderRadius: BorderRadius.all(Radius.circular(30)),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: Color(0xFF4060F0)),
              Center(
                child: SizedBox(
                  width: 80,
                  height: 40,
                  child: LiquidGlassBackdropFilter(
                    effect: LiquidGlassFilterEffect.frost(sigma: 8),
                    child: ColoredBox(color: Color(0x40FFFFFF)),
                  ),
                ),
              ),
              RepaintBoundary(child: ColoredBox(color: Color(0x8000A000))),
            ],
          ),
        ),
      ),
    ),
  ),
);

void main() {
  final binding = RecordingBinding();

  testWidgets(
    'what follows a read lies in its clips again only while that reads its '
    'backdrop',
    (tester) async {
      await tester.runAsync(precacheLiquidGlass);
      tester.view
        ..physicalSize = _view
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(() => debugLiquidGlassReadsCopies = false);

      Future<int> clips({required bool reads}) async {
        debugLiquidGlassReadsCopies = !reads;
        binding.scenes.clear();
        await tester.pumpWidget(_card);
        tester.binding.scheduleFrame();
        await tester.pump();
        final scene = binding.scenes.last;
        expect(scene.all(#pushBackdropFilter), hasLength(reads ? 1 : 0));
        return scene.all(#pushClipRRect).length;
      }

      Iterable<HeldClipsLayer> held() =>
          tester.layers.whereType<HeldClipsLayer>();

      final copying = await clips(reads: false);
      expect(held(), isEmpty);
      await tester.pumpWidget(const SizedBox());

      final reading = await clips(reads: true);
      expect(held(), hasLength(1));
      // The card's own, around the read and around what follows it.
      expect(reading, 3);

      // Nothing paints again as the filter turns to a copy, and back.
      expect(await clips(reads: false), copying);
      expect(held(), hasLength(1));
      expect(await clips(reads: true), reading);
    },
    skip: !ui.ImageFilter.isShaderFilterSupported,
  );
}
