// Shapes of a blend group that run together are one body, and no shadow of
// theirs lies on it, in full glass as in fake glass.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_layer.dart';

import 'shared.dart';

const _scene = Key('scene');
const _view = Size(300, 220);
const _shadow = LiquidGlassShadow(color: Color(0x80000000), spreadRadius: 6);

typedef _Island = ({Rect rect, double visibility});

// Two islands of 100 x 60, [gap] apart.
List<_Island> _pair(
  double gap, {
  double visibility = 1,
  double? other,
  Offset at = Offset.zero,
}) => [
  (
    rect: const Rect.fromLTWH(30, 80, 100, 60).shift(at),
    visibility: visibility,
  ),
  (
    rect: Rect.fromLTWH(130 + gap, 80, 100, 60).shift(at),
    visibility: other ?? visibility,
  ),
];

Future<RgbaImage> _draw(
  WidgetTester tester,
  List<_Island> islands, {
  required bool fake,
  List<LiquidGlassShadow> shadows = const [_shadow],
  LiquidShape shape = const LiquidRoundedSuperellipse(radius: 30),
  int frames = 4,
}) async {
  useView(tester, _view * 2, pixelRatio: 2);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: _scene,
        child: ColoredBox(
          color: const Color(0xFFFF8040),
          child: LiquidGlassTheme(
            data: LiquidGlassThemeData(
              brightness: Brightness.light,
              fallback: fake
                  ? LiquidGlassFallback.always
                  : LiquidGlassFallback.whereUnavailable,
            ),
            child: LiquidGlassLayer(
              settings: LiquidGlassSettings.custom(
                colorModel: const LiquidGlassColorModel.direct(),
                blur: 0,
                shadows: shadows,
              ),
              child: LiquidGlassBlendGroup(
                blend: 40,
                child: Stack(
                  children: [
                    for (final (:rect, :visibility) in islands)
                      Positioned.fromRect(
                        rect: rect,
                        child: LiquidGlassVisibility(
                          visibility: visibility,
                          child: LiquidGlass(
                            shape: shape,
                            child: SizedBox.fromSize(size: rect.size),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  for (var i = 1; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  return boundaryImage(tester, find.byKey(_scene), pixelRatio: 2);
}

int _red(RgbaImage image, double x, double y) =>
    image.rgbaAt((x * 2).floor(), (y * 2).floor()).r;

void main() {
  for (final fake in [false, true]) {
    final glass = fake ? 'fake glass' : 'full glass';

    testWidgets('$glass: no shadow of one island lies on the glass between '
        'two', (tester) async {
      final bare = await _draw(tester, _pair(4), fake: fake, shadows: const []);
      final cast = await _draw(tester, _pair(4), fake: fake);
      for (final y in [94.0, 102.0, 110.0, 118.0, 126.0]) {
        expect(
          _red(cast, 132, y),
          closeTo(_red(bare, 132, y), 1),
          reason: 'the neck at $y',
        );
      }
      expect(_red(cast, 80, 144), lessThan(_red(bare, 80, 144) - 60));
    });

    testWidgets('$glass: a neck half there leaves half of the shadows under '
        'it', (tester) async {
      final bare = await _draw(tester, _pair(4), fake: fake, shadows: const []);
      final cast = await _draw(tester, _pair(4, visibility: 0.5), fake: fake);
      final whole = _red(bare, 80, 110);
      final body = _red(cast, 80, 110);
      expect(body, lessThan(whole - 20));
      // Both islands cast theirs between the two.
      expect(
        whole - _red(cast, 132, 110),
        lessThanOrEqualTo(2 * (whole - body)),
      );
    });

    testWidgets('$glass: each side of a neck takes as much out as its island '
        'shows', (tester) async {
      final bare = await _draw(
        tester,
        _pair(4, other: 0.3),
        fake: fake,
        shadows: const [],
      );
      final cast = await _draw(tester, _pair(4, other: 0.3), fake: fake);
      expect(_red(cast, 131, 110), closeTo(_red(bare, 131, 110), 1));
      expect(_red(cast, 137, 110), lessThan(_red(bare, 137, 110) - 20));
    });

    testWidgets('$glass: islands that meet and move on keep their shadows '
        'off the neck in every frame', (tester) async {
      for (final (gap, at) in [
        (40.0, Offset.zero),
        (12.0, Offset.zero),
        (8.0, Offset.zero),
        (4.0, Offset.zero),
        (4.0, const Offset(7, 5)),
        (4.0, const Offset(-9, 12)),
      ]) {
        final islands = _pair(gap, at: at);
        final cast = await _draw(tester, islands, fake: fake, frames: 1);
        final neck = Offset(130 + gap / 2, 110) + at;
        if (gap > 30) {
          expect(_red(cast, neck.dx - gap / 2 + 3, neck.dy), lessThan(200));
          continue;
        }
        expect(
          _red(cast, neck.dx, neck.dy),
          greaterThan(240),
          reason: 'a gap of $gap, moved by $at',
        );
      }
    });
  }

  // Finding where shapes run together samples them anew in every frame that
  // moves one against another.
  testWidgets('glass that covers its shadows looks for no neck', (
    tester,
  ) async {
    RenderLiquidGlassLayer layer() => tester.allRenderObjects
        .whereType<RenderLiquidGlassLayer>()
        .toSet()
        .single;

    await _draw(tester, _pair(4), fake: false);
    expect(layer().shadowsUnderGlass, isFalse);
    expect(layer().debugShadowJoins, hasLength(1));

    debugLiquidGlassReadsCopies = true;
    final cast = await _draw(tester, _pair(6), fake: false);
    expect(layer().shadowsUnderGlass, isTrue);
    expect(layer().debugShadowJoins, isEmpty);
    expect(_red(cast, 133, 110), greaterThan(240));
  }, tags: 'composer');
}
