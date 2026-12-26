import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/rendering.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_render_object.dart';
import 'package:liquid_glass_renderer/src/rendering/running_under_flutter_test.dart';

import 'shared.dart';

const _view = Size(300, 200);
const _boundary = Key('boundary');

/// The layers that draw what they hold in a pass of its own.
final _passes = <String, Widget Function(Widget child)>{
  'a color filter': (child) => ColorFiltered(
    colorFilter: const ColorFilter.mode(Color(0x30FF0000), BlendMode.srcATop),
    child: child,
  ),
  'a shader mask': (child) => ShaderMask(
    shaderCallback: const LinearGradient(
      colors: [Color(0xFFFFFFFF), Color(0xFFFFFFFF)],
    ).createShader,
    child: child,
  ),
  'a clip that saves a layer': (child) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    clipBehavior: Clip.antiAliasWithSaveLayer,
    child: child,
  ),
  'an opacity': (child) => Opacity(opacity: 0.8, child: child),
  "an app's layer that fades": (child) => AppLayered(alpha: 204, child: child),
  "an app's layer that clips and fades": (child) =>
      AppLayered(radius: 8, alpha: 204, child: child),
  "an app's layer that blurs": (child) => AppLayered(blur: 1, child: child),
  'a seeded mask': (child) => SeededMasked(
    fades: [
      LiquidGlassMaskFade(
        rect: const Rect.fromLTWH(0, 0, 300, 4),
        shader: const LinearGradient(
          colors: [Color(0xFF000000), Color(0xFF000000)],
        ).createShader(const Rect.fromLTWH(0, 0, 300, 4)),
      ),
    ],
    child: child,
  ),
  // flutter_tester loses samples of a backdrop read inside another's pass,
  // other ones each time it runs. Metal does not.
  if (!runningUnderFlutterTest)
    'a frost': (child) => LiquidGlassBackdropFilter(
      effect: const LiquidGlassFilterEffect.frost(sigma: 4),
      child: child,
    ),
};

/// The layers that filter nothing, which the engine draws what they hold
/// straight through.
final _through = <String, Widget Function(Widget child)>{
  for (final MapEntry(key: name, value: filter) in droppedFilters.entries)
    name: (child) => filteredBy(filter, child),
  "an app's layer that blurs too little to draw": (child) =>
      AppLayered(blur: 1e-5, child: child),
};

void main() {
  setUp(() => debugLiquidGlassReadsCopies = false);

  // The panel's corner lies at [corner], the glass always in one place.
  Widget scene(
    Widget Function(Widget) pass,
    Offset corner, {
    required bool grounded,
    required bool clipped,
  }) {
    final panel = pass(
      Stack(
        children: [
          if (grounded)
            const Positioned.fill(
              child: ColoredBox(color: Color(0xFFF0C040)),
            ),
          glassButton(100 - corner.dx, 100 - corner.dy),
        ],
      ),
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: _boundary,
        child: Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: Color(0xFF204080))),
            Positioned.fromRect(
              rect: Rect.fromPoints(corner, const Offset(280, 180)),
              child: clipped ? ClipRect(child: panel) : panel,
            ),
          ],
        ),
      ),
    );
  }

  // The engine begins a pass at what is drawn in it: glass alone in one has
  // nothing at the corner of what clips it.
  for (final (name, pass, grounded, clipped) in [
    for (final MapEntry(key: name, value: pass) in {
      ..._passes,
      ..._through,
    }.entries)
      for (final grounded in [true, false])
        for (final clipped in [true, false]) (name, pass, grounded, clipped),
  ]) {
    testWidgets('glass ${grounded ? 'on a ground' : 'alone'} in $name '
        '${clipped ? 'in a clip ' : ''}draws where it lies', (tester) async {
      useView(tester, _view);
      registerAppLayer();
      Future<List<int>> glassUnder(Offset corner) async {
        // flutter_tester keeps what its last image drew in the targets of the
        // next, which a pass inside it reads: an image of nothing first draws
        // each as a fresh process does, whatever ran before it.
        await tester.pumpWidget(
          const RepaintBoundary(key: _boundary, child: SizedBox.expand()),
        );
        await boundaryPixels(tester, find.byKey(_boundary));
        await tester.pumpWidget(
          scene(pass, corner, grounded: grounded, clipped: clipped),
        );
        await tester.pump();
        final all = await boundaryPixels(tester, find.byKey(_boundary));
        return [
          for (var y = 95; y < 145; y++)
            ...all.sublist(4 * (y * 300 + 95), 4 * (y * 300 + 185)),
        ];
      }

      final atOrigin = await glassUnder(Offset.zero);
      expect(
        largestDifference(await glassUnder(const Offset(40, 60)), atOrigin),
        lessThanOrEqualTo(2),
      );
    }, skip: skipProperGlassTests);
  }

  testWidgets('glass in a tint that comes and goes stays where it lies', (
    tester,
  ) async {
    useView(tester, _view);
    final glass = glassButton(60, 40);
    Future<Uint8List> tinted(int alpha) async {
      await tester.pumpWidget(
        scene(
          (_) => ColorFiltered(
            colorFilter: ColorFilter.mode(
              Color.fromARGB(alpha, 255, 0, 0),
              BlendMode.srcATop,
            ),
            child: Stack(
              children: [
                const Positioned.fill(
                  child: ColoredBox(color: Color(0xFFF0C040)),
                ),
                glass,
              ],
            ),
          ),
          const Offset(40, 60),
          grounded: false,
          clipped: true,
        ),
      );
      return boundaryPixels(tester, find.byKey(_boundary));
    }

    final untinted = await tinted(0);
    final paints = glassLayerOf(tester).debugPaintCount;
    for (final alpha in [1, 0, 1]) {
      expect(
        largestDifference(await tinted(alpha), untinted),
        lessThanOrEqualTo(3),
      );
    }
    expect(glassLayerOf(tester).debugPaintCount, paints);
  }, skip: skipProperGlassTests);

  testWidgets(
    'glass in a frost that stops reading a copy moves to its pass in '
    'that frame',
    (tester) async {
      useView(tester, _view);
      debugLiquidGlassReadsCopies = true;
      Widget page({required bool filtered}) => Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: Color(0xFF204080))),
            BackdropFilter(
              enabled: filtered,
              filter: ImageFilter.blur(sigmaX: 2, sigmaY: 2),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(40, 60, 0, 0),
                child: ClipRect(
                  child: LiquidGlassBackdropFilter(
                    effect: const LiquidGlassFilterEffect.frost(sigma: 4),
                    child: Stack(
                      children: [
                        const Positioned.fill(
                          child: ColoredBox(color: Color(0x40F0C040)),
                        ),
                        glassButton(60, 40),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
      await tester.pumpWidget(page(filtered: false));
      await tester.pump();
      final glass = glassLayerOf(tester);
      expect(glass.planned, SiteReads.copy);

      await tester.pumpWidget(page(filtered: true));
      expect(glass.planned, SiteReads.backdrop);
      final first = glass.debugBackdropDraw;
      glass.markNeedsPaint();
      await tester.pump();
      expect(glass.debugBackdropDraw, first);
    },
    skip: skipProperGlassTests,
    tags: 'composer',
  );
}
