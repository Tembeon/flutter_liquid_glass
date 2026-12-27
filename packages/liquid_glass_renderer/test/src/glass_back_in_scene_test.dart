// Run with `flutter test --enable-impeller --enable-flutter-gpu`: glass over a
// copy is drawn by a runtime effect, which only Impeller draws.
//
// Glass whose page is covered, scaled to nothing or kept without being painted
// leaves its view's scene and comes back as it was, with no paint of its own.
@Tags(['composer'])
library;

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/shader_filter.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';
import 'submitted_scene_binding.dart';

const _shape = RawGlass(
  shape: LiquidRoundedSuperellipse(radius: 14),
  child: SizedBox.expand(),
);

const _pair = Row(
  spacing: 8,
  children: [
    Expanded(child: _shape),
    Expanded(child: _shape),
  ],
);

Widget _glass(Widget child, {bool fake = false}) => RawGlassLayer(
  settings: const GlassOptics.ios27Regular(),
  fake: fake,
  child: child,
);

final _kinds = <String, Widget>{
  'glass': _glass(_shape),
  'glass that blends': _glass(const LiquidGlassBlendGroup(child: _pair)),
  'glass that shares a read': Column(
    spacing: 12,
    children: [
      Expanded(child: _glass(_shape)),
      Expanded(child: _glass(_shape)),
    ],
  ),
  'fake glass': _glass(_shape, fake: true),
  'a frost': const LiquidGlassBackdropFilter(
    effect: LiquidGlassFilterEffect.frost(sigma: 5),
    child: SizedBox.expand(),
  ),
};

final _hides = <String, Widget Function(Widget child, {required bool hidden})>{
  'an Offstage': (child, {required hidden}) =>
      Offstage(offstage: hidden, child: child),
  'a scale of zero': (child, {required hidden}) =>
      Transform.scale(scale: hidden ? 0 : 1, child: child),
  'nothing that paints it': (child, {required hidden}) =>
      Visibility.maintain(visible: !hidden, child: child),
};

void main() {
  final binding = SubmittedSceneBinding();

  for (final MapEntry(key: kind, value: glass) in _kinds.entries) {
    for (final MapEntry(key: name, value: hide) in _hides.entries) {
      testWidgets('$kind at rest that $name took out of a scene shows once it '
          'is back, and holds no image meanwhile', (tester) async {
        debugLiquidGlassReadsCopies = true;
        binding.captureView(
          tester,
          const Size(400, 300),
          devicePixelRatio: 2,
        );
        expect(transparentPixel.debugDisposed, isFalse);
        final images = <ui.Image>{};
        void count(ObjectEvent event) {
          if (event.object case final ui.Image image) {
            event is ObjectCreated ? images.add(image) : images.remove(image);
          }
        }

        FlutterMemoryAllocations.instance.addListener(count);
        addTearDown(
          () => FlutterMemoryAllocations.instance.removeListener(count),
        );

        // The view's layer holds no picture, which would be another each time.
        Widget page({required bool hidden}) => Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(child: underlayPage()),
              Center(
                child: SizedBox(
                  width: 120,
                  height: 100,
                  child: hide(
                    RepaintBoundary(child: glass),
                    hidden: hidden,
                  ),
                ),
              ),
            ],
          ),
        );

        await tester.pumpWidget(page(hidden: true));
        final without = await binding.nextFrameBytes(tester);
        await tester.pumpWidget(page(hidden: false));
        for (var i = 0; i < 40; i++) {
          tester.binding.scheduleFrame();
          await tester.pump(const Duration(milliseconds: 16));
        }
        final before = await binding.nextFrameBytes(tester);
        expect(largestDifference(without, before), greaterThan(40));
        expect(images, isNotEmpty, reason: 'glass at rest reads an image');

        await tester.pumpWidget(page(hidden: true));
        final back = await binding.bytesOf(
          tester,
          () => tester.pumpWidget(page(hidden: false)),
        );
        expect(largestDifference(before, back), lessThan(3));

        await tester.pumpWidget(page(hidden: true));
        expect(images, isEmpty);
        expect(FlutterGpuGeometryRenderer.debugActiveAtlasCount, 0);
      }, skip: skipProperGlassTests);
    }
  }
}
