// Shapes of a blend group that run together are one body: it casts one shadow,
// by the outline they form, and none lies on it, in full glass as in fake
// glass.

import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_shadow.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_joins.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_layer.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';

import 'shared.dart';

const _scene = Key('scene');
const _view = Size(300, 220);
const _shadow = LiquidGlassShadow(color: Color(0x80000000), spreadRadius: 6);

// Drawn as it is without a blur, it leaves 127 of the ground's red.
const _drop = LiquidGlassShadow(
  color: Color(0x80000000),
  offset: Offset(0, 10),
);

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

class _Clipped extends StatelessWidget {
  const _Clipped({required this.clip, required this.rect, required this.child});

  final Rect? clip;
  final Rect rect;
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (clip) {
    final clip? => ClipRect(
      child: Stack(
        children: [
          Positioned.fromRect(rect: rect.shift(-clip.topLeft), child: child),
        ],
      ),
    ),
    null => child,
  };
}

Future<RgbaImage> _draw(
  WidgetTester tester,
  List<_Island> islands, {
  required bool fake,
  List<LiquidGlassShadow> shadows = const [_shadow],
  List<ShapeShadow>? otherShadows,
  Rect? clip,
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
              standIn: LiquidGlassStandIn.fake,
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
                    for (final (place, (:rect, :visibility)) in islands.indexed)
                      Positioned.fromRect(
                        rect: place == 0 ? rect : clip ?? rect,
                        child: _Clipped(
                          clip: place == 0 ? null : clip,
                          rect: rect,
                          child: LiquidGlassVisibility(
                            visibility: visibility,
                            child: RawGlass(
                              shape: shape,
                              shadows: place == 0 ? null : otherShadows,
                              child: SizedBox.fromSize(size: rect.size),
                            ),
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
  return await boundaryImage(tester, find.byKey(_scene), pixelRatio: 2);
}

int _red(RgbaImage image, double x, double y) =>
    image.rgbaAt((x * 2).floor(), (y * 2).floor()).r;

// How far down the shadow under the glass reaches at [x], and its darkest red
// past the rim of the glass, six rows of pixels where the edge leans, which is
// darker.
({double reach, int darkest}) _under(RgbaImage image, double x) {
  final reds = [
    for (var y = 112.0; y < 200; y += 0.5)
      if (_red(image, x, y) case final red when red < 200) red,
  ];
  return (
    reach: reds.length / 2,
    darkest: reds.skip(6).fold(255, min),
  );
}

// Under all of two islands [gap] apart the shadow is as dark and as deep as
// under the straight edge of one.
void _expectOneShadow(RgbaImage image, double gap) {
  for (var x = 62.0; x <= 198 + gap; x += 4) {
    final (:reach, :darkest) = _under(image, x);
    expect(darkest, closeTo(127, 4), reason: 'a gap of $gap, at $x');
    // The neck leans, and what lies straight under it is deeper by that.
    expect(reach, inInclusiveRange(9, 14), reason: 'a gap of $gap, at $x');
  }
}

void main() {
  for (final fake in [false, true]) {
    final glass = fake ? 'fake glass' : 'full glass';

    testWidgets('$glass: islands that come out of one another cast one shadow '
        'in every frame', (tester) async {
      for (final gap in [-95.0, -75.0, -30.0, -8.0, 0.0, 4.0, 12.0]) {
        final cast = await _draw(
          tester,
          _pair(gap),
          fake: fake,
          shadows: const [_drop],
          frames: 1,
        );
        _expectOneShadow(cast, gap);
      }
    });

    testWidgets('$glass: an island that fades in on another adds no shadow to '
        'its', (tester) async {
      for (final gap in [-75.0, -30.0, 4.0]) {
        final cast = await _draw(
          tester,
          _pair(gap, other: 0.5),
          fake: fake,
          shadows: const [_drop],
        );
        for (var x = 62.0; x <= 198 + gap; x += 4) {
          expect(
            _under(cast, x).darkest,
            greaterThan(104),
            reason: 'a gap of $gap, at $x',
          );
        }
        expect(_under(cast, 70).darkest, closeTo(127, 4));
        expect(_under(cast, 190 + gap).darkest, closeTo(191, 8));
      }
    });

    testWidgets('$glass: the shadow shows through islands that fade together '
        'as through one', (tester) async {
      final cast = await _draw(
        tester,
        _pair(-30, visibility: 0.5),
        fake: fake,
        shadows: const [_drop],
      );
      final one = _red(cast, 80, 110);
      for (var x = 60.0; x <= 170; x += 5) {
        expect(_red(cast, x, 110), closeTo(one, 3), reason: 'at $x');
      }
    });

    testWidgets('$glass: a shadow that grows does so around the neck too', (
      tester,
    ) async {
      final cast = await _draw(tester, _pair(16), fake: fake);
      for (var x = 62.0; x <= 210; x += 4) {
        final (:reach, :darkest) = _under(cast, x);
        expect(darkest, closeTo(127, 8), reason: 'at $x');
        expect(reach, inInclusiveRange(6, 13), reason: 'at $x');
      }
    });

    testWidgets('$glass: each part of a body casts the shadow of its shape', (
      tester,
    ) async {
      for (final gap in [12.0, -30.0]) {
        final cast = await _draw(
          tester,
          _pair(gap),
          fake: fake,
          shadows: const [_drop],
          otherShadows: const [
            ShapeShadow(color: Color(0x40000000), offset: Offset(0, 10)),
          ],
        );
        for (var x = 62.0; x <= 198 + gap; x += 4) {
          expect(
            _under(cast, x).darkest,
            greaterThan(104),
            reason: 'a gap of $gap, at $x',
          );
        }
        expect(_under(cast, 70).darkest, closeTo(127, 4));
        expect(_under(cast, 190 + gap).darkest, closeTo(191, 8));
      }
    });

    testWidgets('$glass: a clip around one island cuts its shadow and no '
        'other', (tester) async {
      final cast = await _draw(
        tester,
        _pair(4),
        fake: fake,
        shadows: const [_drop],
        clip: const Rect.fromLTRB(134, 0, 300, 144),
      );
      expect(_under(cast, 80).reach, closeTo(10, 1));
      expect(_under(cast, 190).reach, closeTo(4, 1));
      expect(_under(cast, 190).darkest, closeTo(127, 4));
    });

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

    testWidgets('$glass: an island far from one that fades in stays as it '
        'was', (tester) async {
      const far = Rect.fromLTWH(30, 40, 48, 48);
      List<_Island> row(double visibility) => [
        (rect: far, visibility: 1),
        (rect: far.shift(const Offset(62, 0)), visibility: 1),
        (rect: far.shift(const Offset(124, 0)), visibility: 1),
        (rect: far.shift(const Offset(124, 62)), visibility: visibility),
      ];
      Future<RgbaImage> draw(double visibility) => _draw(
        tester,
        row(visibility),
        fake: fake,
        shadows: const [_drop],
        shape: const LiquidRoundedSuperellipse(radius: 24),
      );
      final there = await draw(1);
      final fading = await draw(0.5);
      // The edge of a shadow this dark that moves by a pixel changes it by
      // 128 levels.
      for (var y = far.top - 4; y < far.bottom + 14; y += 0.5) {
        for (var x = far.left - 4; x < far.right; x += 0.5) {
          expect(
            _red(fading, x, y),
            closeTo(_red(there, x, y), 64),
            reason: 'at $x, $y',
          );
        }
      }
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
  testWidgets('only shapes that run together are looked at for a neck', (
    tester,
  ) async {
    RenderLiquidGlassLayer layer() => tester.allRenderObjects
        .whereType<RenderLiquidGlassLayer>()
        .toSet()
        .single;

    await _draw(tester, _pair(4), fake: false);
    expect(layer().debugShadowJoins, hasLength(1));
    await _draw(tester, _pair(60), fake: false);
    expect(layer().debugShadowJoins, isEmpty);
  });

  testWidgets('a frame that moves its shapes looks for their necks once', (
    tester,
  ) async {
    await _draw(tester, _pair(12), fake: false);
    for (final gap in [10.0, 8.0, 6.0]) {
      GlassJoins.debugSampled = 0;
      await _draw(tester, _pair(gap), fake: false, frames: 1);
      expect(GlassJoins.debugSampled, 1, reason: 'a gap of $gap');
    }
    GlassJoins.debugSampled = 0;
    await _draw(tester, _pair(6, at: const Offset(9, 4)), fake: false);
    expect(GlassJoins.debugSampled, 0, reason: 'moved as one');
  });

  testWidgets('glass that covers its shadows casts one of all it is', (
    tester,
  ) async {
    debugLiquidGlassReadsCopies = true;
    for (final gap in [12.0, 6.0, -30.0, -75.0]) {
      final cast = await _draw(
        tester,
        _pair(gap),
        fake: false,
        shadows: const [_drop],
      );
      expect(
        tester.allRenderObjects
            .whereType<RenderLiquidGlassLayer>()
            .first
            .shadowsUnderGlass,
        isTrue,
      );
      expect(_red(cast, 130 + gap / 2, 110), greaterThan(240));
      _expectOneShadow(cast, gap);
    }
  }, tags: 'composer');
}
