import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/composer_install.dart';
import 'package:liquid_glass_renderer/src/composer/rig_fill.dart';
import 'package:liquid_glass_renderer/src/rendering/backdrop_filter_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/backdrop_rig.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_layer.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';

void main() {
  group('glass reading its backdrop directly', () {
    setUp(() {
      debugLiquidGlassReadsCopies = false;
    });

    Widget glass() => const RawGlassLayer(
      child: RawGlass(
        shape: LiquidOval(),
        child: SizedBox.square(dimension: 80),
      ),
    );

    BackdropKey? keyOf(WidgetTester tester) =>
        glassLayerOf(tester).debugBackdropFilterLayer!.backdropKey;

    testWidgets('shares the backdrop of the nearest BackdropGroup', (
      tester,
    ) async {
      final first = BackdropKey();
      await tester.pumpWidget(
        CupertinoApp(
          home: BackdropGroup(backdropKey: first, child: glass()),
        ),
      );
      await tester.pumpAndSettle();
      expect(keyOf(tester), same(first));

      final second = BackdropKey();
      await tester.pumpWidget(
        CupertinoApp(
          home: BackdropGroup(backdropKey: second, child: glass()),
        ),
      );
      await tester.pump();
      expect(keyOf(tester), same(second));
    });

    testWidgets('reads a backdrop of its own outside a BackdropGroup', (
      tester,
    ) async {
      await tester.pumpWidget(
        CupertinoApp(home: Column(children: [glass(), glass()])),
      );
      await tester.pumpAndSettle();
      final keys = tester.allRenderObjects
          .whereType<RenderLiquidGlassLayer>()
          .map((glass) => glass.debugBackdropFilterLayer!.backdropKey)
          .toList();
      expect(keys, everyElement(isNotNull));
      expect(keys.first, isNot(same(keys.last)));
    });
  });

  group('a LiquidGlassBackdropFilter reading its backdrop directly', () {
    setUp(() {
      debugLiquidGlassReadsCopies = false;
    });

    final effect = LiquidGlassFilterEffect.image(
      ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4),
      reach: 12,
    );

    Future<List<BackdropKey?>> keysOf(
      WidgetTester tester,
      Widget Function() filter, {
      BackdropKey? group,
    }) async {
      final filters = Column(
        children: [
          SizedBox.square(dimension: 80, child: filter()),
          SizedBox.square(dimension: 80, child: filter()),
        ],
      );
      await tester.pumpWidget(
        CupertinoApp(
          home: group == null
              ? filters
              : BackdropGroup(backdropKey: group, child: filters),
        ),
      );
      await tester.pumpAndSettle();
      return [
        for (final layer
            in tester.layers.whereType<LiquidGlassBackdropFilterLayer>())
          layer.backdropKey,
      ];
    }

    testWidgets('made with grouped shares the backdrop of the nearest '
        'BackdropGroup', (tester) async {
      final group = BackdropKey();
      final keys = await keysOf(
        tester,
        () => LiquidGlassBackdropFilter.grouped(
          effect: effect,
          child: const SizedBox.expand(),
        ),
        group: group,
      );
      expect(keys, [same(group), same(group)]);
    });

    testWidgets('given a backdropGroupKey shares that backdrop', (
      tester,
    ) async {
      final key = BackdropKey();
      final keys = await keysOf(
        tester,
        () => LiquidGlassBackdropFilter(
          effect: effect,
          backdropGroupKey: key,
          child: const SizedBox.expand(),
        ),
      );
      expect(keys, [same(key), same(key)]);
    });

    testWidgets('reads a backdrop of its own otherwise, under a '
        'BackdropGroup too', (tester) async {
      final keys = await keysOf(
        tester,
        () => LiquidGlassBackdropFilter(
          effect: effect,
          child: const SizedBox.expand(),
        ),
        group: BackdropKey(),
      );
      expect(keys, [isNull, isNull]);
    });

    testWidgets('fades in a BackdropGroup as it does alone', (tester) async {
      debugUninstallGlassComposer();
      addTearDown(installLiquidGlassComposer);
      const effect = LiquidGlassFilterEffect.frost(sigma: 8);
      final view = CapturingView(
        tester,
        physicalSize: const Size(240, 120),
        devicePixelRatio: 1,
      );

      Future<Uint8List> drawn({
        required double opacity,
        required bool grouped,
      }) async {
        Widget filter() => grouped
            ? const LiquidGlassBackdropFilter.grouped(
                effect: effect,
                child: SizedBox.expand(),
              )
            : const LiquidGlassBackdropFilter(
                effect: effect,
                child: SizedBox.expand(),
              );
        await tester.pumpWidget(
          wrapWithView: false,
          View(
            view: view,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Stack(
                children: [
                  const Positioned.fill(
                    child: ColoredBox(color: Color(0xFF6090C0)),
                  ),
                  for (var left = 0.0; left < 240; left += 40)
                    Positioned(
                      left: left,
                      top: 0,
                      bottom: 0,
                      width: 20,
                      child: const ColoredBox(color: Color(0xFF000000)),
                    ),
                  Positioned.fill(
                    child: BackdropGroup(
                      child: Stack(
                        children: [
                          Positioned(
                            left: 20,
                            top: 20,
                            width: 80,
                            height: 80,
                            child: Opacity(opacity: opacity, child: filter()),
                          ),
                          Positioned(
                            left: 140,
                            top: 20,
                            width: 80,
                            height: 80,
                            child: filter(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        return view.bytes(tester);
      }

      for (final opacity in [1.0, 0.75, 0.25, 1.0]) {
        final alone = await drawn(opacity: opacity, grouped: false);
        final grouped = await drawn(opacity: opacity, grouped: true);
        var worst = 0;
        for (final (i, byte) in grouped.indexed) {
          worst = math.max(worst, (byte - alone[i]).abs());
        }
        expect(worst, lessThanOrEqualTo(2), reason: 'at opacity $opacity');
      }
    });
  });

  test("a planned read keeps the backdrop the plan gave it", () {
    final rig = BackdropRig();
    final filter = ui.ImageFilter.blur(sigmaX: 1, sigmaY: 1);
    final planned = BackdropKey();
    rig.bindFilter(filter);
    RigFill(rig).showBackdrop(planned, work: const {});
    rig.bindFilter(filter);
    expect(rig.filterLayer!.backdropKey, same(planned));

    final group = BackdropKey();
    rig
      ..bindFilter(filter)
      ..shareBackdrop(group);
    expect(rig.filterLayer!.backdropKey, same(group));
  });
}
