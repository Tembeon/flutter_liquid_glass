import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart'
    show debugOverrideLiquidGlassSupport;

const _view = Size(260, 120);
const _button = Rect.fromLTWH(40, 35, 180, 50);
const _finger = Offset(65, 60);
const _farSide = Offset(210, 60);
const _gap = 10.0;

const _page = Color(0xFF808080);
const _label = SizedBox(width: 20, height: 20);

enum _Kind() {
  prominent,
  clear,
  glass;

  Widget button(VoidCallback onPressed) => switch (this) {
    prominent => GlassButton.prominent(onPressed: onPressed, child: _label),
    clear => GlassButton.clear(onPressed: onPressed, child: _label),
    glass => GlassButton(onPressed: onPressed, child: _label),
  };
}

void main() {
  tearDown(() => debugOverrideLiquidGlassSupport(null));

  const shot = Key('shot');

  Future<void> show(
    WidgetTester tester,
    Widget button, {
    GlassRenderer renderer = const FlatGlassRenderer(),
    GlassTraitsOverrideData traits = const GlassTraitsOverrideData(
      reduceMotion: true,
    ),
  }) => tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: GlassScope(
        renderer: renderer,
        traits: traits,
        child: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: shot,
            child: SizedBox.fromSize(
              size: _view,
              child: ColoredBox(
                color: _page,
                child: Stack(
                  children: [
                    Positioned.fromRect(rect: _button, child: button),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  // The mean of the channels at each place.
  Future<(double, double)> read(WidgetTester tester) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(shot),
    );
    final image = boundary.toImageSync();
    final bytes = (await tester.runAsync(image.toByteData))!;
    final width = image.width;
    image.dispose();
    double at(Offset place) {
      final first = (place.dy.round() * width + place.dx.round()) * 4;
      return [for (var i = 0; i < 3; i++) bytes.getUint8(first + i)].reduce(
            (a, b) => a + b,
          ) /
          3;
    }

    return (at(_finger), at(_farSide));
  }

  // How much what is shown lights up under a finger held still and at its far
  // side.
  Future<({double near, double far})> press(WidgetTester tester) async {
    final (nearAtRest, farAtRest) = await read(tester);
    final touch = await tester.startGesture(_finger);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final (near, far) = await read(tester);
    await touch.up();
    await tester.settleMotion();
    expect(await read(tester), (nearAtRest, farAtRest));
    return (near: near - nearAtRest, far: far - farAtRest);
  }

  Future<({double near, double far})> lightOf(
    WidgetTester tester,
    _Kind kind, {
    GlassRenderer renderer = const FlatGlassRenderer(),
    GlassTraitsOverrideData traits = const GlassTraitsOverrideData(
      reduceMotion: true,
    ),
  }) async {
    await show(tester, kind.button(() {}), renderer: renderer, traits: traits);
    return await press(tester);
  }

  testWidgets('a prominent button under Reduce Motion and Reduce Transparency '
      'lights as iOS films it', (tester) async {
    final light = await lightOf(
      tester,
      _Kind.prominent,
      traits: const GlassTraitsOverrideData(
        reduceMotion: true,
        reduceTransparency: true,
      ),
    );
    expect(light.near, closeTo(17, 3));
    expect(light.far, closeTo(6, 3));
  });

  for (final kind in _Kind.values) {
    for (final brightness in Brightness.values) {
      testWidgets('a flat ${kind.name} button in ${brightness.name} lights up '
          'under a finger that Reduce Motion holds still', (tester) async {
        final light = await lightOf(
          tester,
          kind,
          traits: GlassTraitsOverrideData(
            brightness: brightness,
            reduceMotion: true,
          ),
        );
        expect(light.near, greaterThan(light.far));
        expect(light.far, greaterThan(4));
      });
    }

    testWidgets('a ${kind.name} button lights the same in either flat glass', (
      tester,
    ) async {
      debugOverrideLiquidGlassSupport(
        const LiquidGlassSupport.unavailable('For the test.'),
      );
      final flat = await lightOf(tester, kind);
      final standIn = await lightOf(
        tester,
        kind,
        renderer: const LiquidGlassRenderer(),
      );
      expect(standIn.near, closeTo(flat.near, 1));
      expect(standIn.far, closeTo(flat.far, 1));
    });
  }

  testWidgets('Reduce Highlighting Effects takes the glow of flat glass away', (
    tester,
  ) async {
    final light = await lightOf(
      tester,
      _Kind.prominent,
      traits: const GlassTraitsOverrideData(
        reduceMotion: true,
        reduceHighlighting: true,
      ),
    );
    expect(light, (near: 0, far: 0));
  });

  testWidgets('of two flat buttons that run together the pressed one alone '
      'lights up, as it does alone', (tester) async {
    Widget pair({required bool together}) {
      final buttons = Row(
        spacing: _gap,
        children: [
          for (var i = 0; i < 2; i++)
            Expanded(child: _Kind.prominent.button(() {})),
        ],
      );
      return together ? GlassGroup(spacing: 4 * _gap, child: buttons) : buttons;
    }

    await show(tester, pair(together: false));
    final apart = await press(tester);
    await show(tester, pair(together: true));
    final together = await press(tester);
    expect(apart.near, greaterThan(10));
    expect(together.near, closeTo(apart.near, 1));
    expect(together.far, 0);
  });
}
