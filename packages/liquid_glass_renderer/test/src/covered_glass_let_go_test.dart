// Run with `flutter test --enable-impeller --enable-flutter-gpu`: the glass
// reads copies, which only Impeller draws.
//
// A page under another keeps its layers, and in them all they last drew. A
// page of glass would hold its images there for as long as it is covered, and
// a deep stack of pages those of them all.
@Tags(['composer'])
library;

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/rendering.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_site.dart';

import 'shared.dart';
import 'submitted_scene_binding.dart';

const _covered = ValueKey('covered');

Widget _glass({
  LiquidGlassFallback fallback = LiquidGlassFallback.whereUnavailable,
}) => LiquidGlassTheme(
  data: LiquidGlassThemeData(
    fallback: fallback,
    standIn: LiquidGlassStandIn.fake,
  ),
  child: const LiquidGlassLayer(
    child: LiquidGlass(
      shape: LiquidRoundedSuperellipse(radius: 20),
      child: SizedBox(width: 200, height: 80),
    ),
  ),
);

Widget _page(Widget glass) => Stack(
  children: [
    Positioned.fill(child: underlayPage()),
    Positioned(left: 20, top: 40, child: glass),
  ],
);

/// [below], under [above] where given.
Widget _pages(Widget below, {Widget? above}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      Positioned.fill(
        child: Offstage(
          offstage: above != null,
          child: RepaintBoundary(key: _covered, child: below),
        ),
      ),
      if (above != null) Positioned.fill(child: above),
    ],
  ),
);

/// How many images are held while it listens.
final class _Images {
  final _held = Set<Object>.identity();

  int get held => _held.length;

  void listen() {
    void hear(ObjectEvent event) {
      if (event.object is! ui.Image) return;
      if (event is ObjectCreated) _held.add(event.object);
      if (event is ObjectDisposed) _held.remove(event.object);
    }

    FlutterMemoryAllocations.instance.addListener(hear);
    addTearDown(() => FlutterMemoryAllocations.instance.removeListener(hear));
  }
}

/// The layers of the covered page round its glass that hold what the engine
/// drew in them.
List<Layer> _drawnIn(WidgetTester tester) {
  final all = <Layer>[];
  bool visit(Layer layer) {
    var holds =
        layer is GlassSlotLayer || layer is LiquidGlassBackdropFilterLayer;
    if (layer is ContainerLayer) {
      for (var child = layer.firstChild; child != null;) {
        holds = visit(child) || holds;
        child = child.nextSibling;
      }
    }
    if (holds && layer.engineLayer != null) all.add(layer);
    return holds;
  }

  visit(
    tester.renderObject(find.byKey(_covered, skipOffstage: false)).debugLayer!,
  );
  return all;
}

void main() {
  final binding = SubmittedSceneBinding();

  for (final (what, glass, finishes) in [
    ('glass', _glass(), true),
    ('fake glass', _glass(fallback: LiquidGlassFallback.always), false),
    (
      'a frost',
      const LiquidGlassBackdropFilter(
        effect: LiquidGlassFilterEffect.frost(sigma: 12),
        child: SizedBox(width: 200, height: 80),
      ),
      false,
    ),
  ]) {
    for (final (cover, above) in [
      ('with no glass', const ColoredBox(color: Color(0xFF204060))),
      ('of glass', _page(_glass())),
    ]) {
      testWidgets(
        '$what under a page $cover holds no image, and is back as it was',
        (tester) async {
          debugLiquidGlassReadsCopies = true;
          debugGlassPolicy = PlanPolicy(
            forceSource: (_, _) => ReadForce.image,
            finishAfter: Duration.zero,
          );
          binding.captureView(
            tester,
            const Size(320, 420) * 3,
            devicePixelRatio: 3,
          );
          final images = _Images()..listen();
          final below = _page(glass);
          await tester.pumpWidget(_pages(below));
          for (var i = 0; i < 40; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          final before = await binding.nextFramePixels(tester);
          expect(images.held, greaterThan(finishes ? 1 : 0));
          expect(_drawnIn(tester), isNotEmpty);

          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(_pages(const SizedBox(), above: above));
          await tester.pump();
          final own = images.held;
          await tester.pumpWidget(_pages(below));
          await tester.pump();

          await tester.pumpWidget(_pages(below, above: above));
          await tester.pump();
          expect(images.held, own);
          expect(_drawnIn(tester), isEmpty);

          await tester.pumpWidget(_pages(below));
          final back = await binding.nextFramePixels(tester);
          expect(largestDifference(before.bytes, back.bytes), lessThan(2));
        },
        skip: !ui.ImageFilter.isShaderFilterSupported,
      );
    }
  }
}
