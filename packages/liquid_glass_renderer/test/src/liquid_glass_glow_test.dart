import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/painting/raw_shape_frame.dart';
import 'package:liquid_glass_renderer/src/rendering/drawn_values.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_layer.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';
import 'package:material_ui/material_ui.dart';

import 'shared.dart';

const _key = ValueKey('glow');
const _view = Size(260, 180);
const _glass = Rect.fromLTWH(30, 40, 200, 100);
final _spot = _glass.topLeft + _glow.center;
const _gray = Color(0xFF808080);
const _shape = LiquidRoundedSuperellipse(radius: 20);

const _glow = LiquidGlassGlow(
  center: Offset(50, 50),
  sigma: 20,
  gain: 0.5,
  wash: 0.1,
);

RawShapeFrame _frame(LiquidGlassGlow? glow, {double visibility = 1}) =>
    RawShapeFrame(shape: _shape, glow: glow, visibility: visibility);

Widget _scene(
  List<(Rect, ValueListenable<RawShapeFrame>)> glass, {
  bool fake = false,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(
    child: RepaintBoundary(
      key: _key,
      child: SizedBox.fromSize(
        size: _view,
        child: ColoredBox(
          color: _gray,
          child: RawGlassLayer(
            settings: const GlassOptics.ios27Regular(),
            fake: fake,
            // A paint over a solid color: no backdrop filter, so every
            // render of the process draws.
            backdrop: const LiquidGlassBackdrop.solid(_gray),
            child: Stack(
              children: [
                for (final (rect, frame) in glass)
                  Positioned.fromRect(
                    rect: rect,
                    child: RawGlass.live(
                      frame: frame,
                      child: const SizedBox.expand(),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  ),
);

Future<Uint8List> _render(
  WidgetTester tester,
  List<(Rect, ValueListenable<RawShapeFrame>)> glass, {
  bool fake = false,
}) async {
  tester.view
    ..physicalSize = _view
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_scene(glass, fake: fake));
  await tester.pump();
  return boundaryPixels(tester, find.byKey(_key));
}

(double, double, double) _at(Uint8List rgba, Offset p) {
  final i = (p.dy.toInt() * _view.width.toInt() + p.dx.toInt()) * 4;
  return (rgba[i] / 255, rgba[i + 1] / 255, rgba[i + 2] / 255);
}

void _expectClose(
  (double, double, double) actual,
  (double, double, double) expected,
  String reason,
) {
  expect(actual.$1, closeTo(expected.$1, 3 / 255), reason: '$reason red');
  expect(actual.$2, closeTo(expected.$2, 3 / 255), reason: '$reason green');
  expect(actual.$3, closeTo(expected.$3, 3 / 255), reason: '$reason blue');
}

void main() {
  testWidgets('a glow lights the glass as its CPU reference does', (
    tester,
  ) async {
    final plain = await _render(tester, [
      (_glass, ValueNotifier(_frame(null))),
    ]);
    final lit = await _render(tester, [(_glass, ValueNotifier(_frame(_glow)))]);

    for (final p in [
      _spot,
      const Offset(100, 100),
      const Offset(200, 90),
      const Offset(60, 120),
    ]) {
      _expectClose(
        _at(lit, p),
        _shade(_glow, _spot, p + const Offset(0.5, 0.5), _at(plain, p)),
        '$p',
      );
    }
    expect(
      _at(lit, _spot).$1,
      greaterThan(_at(lit, const Offset(200, 90)).$1),
      reason: 'the spot is brighter than the wash alone',
    );
    for (final p in const [Offset(10, 10), Offset(245, 90), Offset(130, 160)]) {
      expect(_at(lit, p), _at(plain, p), reason: '$p is outside the glass');
    }
  }, skip: skipProperGlassTests);

  testWidgets('a glow moves with its shape', (tester) async {
    final frame = ValueNotifier(_frame(_glow));
    addTearDown(frame.dispose);
    final before = await _render(tester, [(_glass, frame)]);
    const shift = Offset(10, 6);
    await tester.pumpWidget(_scene([(_glass.shift(shift), frame)]));
    await tester.pump();
    final after = await boundaryPixels(tester, find.byKey(_key));

    for (final p in [_spot, const Offset(100, 100), const Offset(60, 120)]) {
      _expectClose(_at(after, p + shift), _at(before, p), '$p');
    }
  }, skip: skipProperGlassTests);

  testWidgets('a glow lights only its own shape', (tester) async {
    const left = Rect.fromLTWH(20, 40, 100, 100);
    const right = Rect.fromLTWH(140, 40, 100, 100);
    final plain = await _render(tester, [
      (left, ValueNotifier(_frame(null))),
      (right, ValueNotifier(_frame(null))),
    ]);
    final lit = await _render(tester, [
      (left, ValueNotifier(_frame(_glow))),
      (right, ValueNotifier(_frame(null))),
    ]);

    expect(
      _at(lit, const Offset(70, 90)).$1,
      greaterThan(_at(plain, const Offset(70, 90)).$1),
    );
    for (final p in const [Offset(150, 50), Offset(190, 90)]) {
      expect(_at(lit, p), _at(plain, p), reason: '$p is on the other shape');
    }
  }, skip: skipProperGlassTests);

  testWidgets('fake glass lights its shape', (tester) async {
    final plain = await _render(tester, [
      (_glass, ValueNotifier(_frame(null))),
    ], fake: true);
    final lit = await _render(tester, [
      (_glass, ValueNotifier(_frame(_glow))),
    ], fake: true);

    expect(
      _at(lit, _spot).$1,
      greaterThan(_at(lit, const Offset(200, 90)).$1),
    );
    expect(
      _at(lit, const Offset(200, 90)).$1,
      greaterThan(_at(plain, const Offset(200, 90)).$1),
    );
    for (final p in const [Offset(10, 10), Offset(245, 90)]) {
      expect(_at(lit, p), _at(plain, p), reason: '$p is outside the glass');
    }
  });

  test('a glow without a wash or a spot draws nothing', () {
    expect(
      DrawnGlow.of(const LiquidGlassGlow(gain: 1)),
      isNull,
    );
    expect(DrawnGlow.of(const LiquidGlassGlow(sigma: 12)), isNull);
    expect(DrawnGlow.of(const LiquidGlassGlow()), isNull);
    expect(DrawnGlow.of(const LiquidGlassGlow(wash: 0.1)), isNotNull);
    expect(DrawnGlow.of(const LiquidGlassGlow(sigma: 12, gain: 1)), isNotNull);
    expect(DrawnGlow.of(null), isNull);
  });

  testWidgets('a glow that moves reaches the retained glass without a '
      'repaint', (tester) async {
    final frame = ValueNotifier(_frame(_glow));
    addTearDown(frame.dispose);
    // Over the backdrop, where the glass draws through a filter.
    tester.view
      ..physicalSize = _view
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: _key,
          child: ColoredBox(
            color: _gray,
            child: RawGlassLayer(
              settings: const GlassOptics.ios27Regular(),
              child: Stack(
                children: [
                  Positioned.fromRect(
                    rect: _glass,
                    child: RawGlass.live(
                      frame: frame,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final before = await boundaryPixels(tester, find.byKey(_key));
    final layer = tester.allRenderObjects
        .whereType<RenderLiquidGlassLayer>()
        .toSet()
        .single;
    final shape = tester.allRenderObjects.whereType<RenderLiquidGlass>().single;
    expect(layer.link.lit, [shape]);

    const moved = LiquidGlassGlow(
      center: Offset(150, 50),
      sigma: 20,
      gain: 0.5,
      wash: 0.1,
    );
    frame.value = _frame(moved);
    expect(layer.debugNeedsPaint, isFalse);
    expect(shape.debugNeedsPaint, isFalse);
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump();
    final after = await boundaryPixels(tester, find.byKey(_key));
    final spot = _glass.topLeft + moved.center;
    expect(_at(after, spot).$1, greaterThan(_at(before, spot).$1));
    expect(_at(after, _spot).$1, lessThan(_at(before, _spot).$1));

    frame.value = _frame(null);
    expect(layer.debugNeedsPaint, isFalse);
    await tester.pump();
    expect(layer.link.lit, isEmpty);
    final unlit = await boundaryPixels(tester, find.byKey(_key));
    expect(_at(unlit, spot).$1, lessThan(_at(after, spot).$1));
  }, skip: skipProperGlassTests);

  testWidgets('two shapes of a layer each keep their glow', (tester) async {
    const left = Rect.fromLTWH(20, 40, 100, 100);
    const right = Rect.fromLTWH(140, 40, 100, 100);
    final plain = await _render(tester, [
      (left, ValueNotifier(_frame(null))),
      (right, ValueNotifier(_frame(null))),
    ]);
    final lit = await _render(tester, [
      (left, ValueNotifier(_frame(_glow))),
      (right, ValueNotifier(_frame(_glow))),
    ]);

    for (final glass in [left, right]) {
      final spot = glass.topLeft + _glow.center;
      _expectClose(
        _at(lit, spot),
        _shade(_glow, spot, spot + const Offset(0.5, 0.5), _at(plain, spot)),
        '$glass',
      );
    }
  }, skip: skipProperGlassTests);

  testWidgets('a shape glows beside a shape that shows less', (tester) async {
    const left = Rect.fromLTWH(20, 40, 100, 100);
    const right = Rect.fromLTWH(140, 40, 100, 100);
    final plain = await _render(tester, [
      (left, ValueNotifier(_frame(null))),
      (right, ValueNotifier(_frame(null, visibility: 0.5))),
    ]);
    final lit = await _render(tester, [
      (left, ValueNotifier(_frame(_glow))),
      (right, ValueNotifier(_frame(null, visibility: 0.5))),
    ]);
    final layer = tester.allRenderObjects
        .whereType<RenderLiquidGlassLayer>()
        .toSet()
        .single;
    expect(layer.debugUsesShapeAppearances, isTrue);

    final spot = left.topLeft + _glow.center;
    _expectClose(
      _at(lit, spot),
      _shade(_glow, spot, spot + const Offset(0.5, 0.5), _at(plain, spot)),
      'the lit shape',
    );
    for (final p in const [Offset(150, 50), Offset(190, 90)]) {
      expect(_at(lit, p), _at(plain, p), reason: '$p is on the other shape');
    }
  }, skip: skipProperGlassTests);
}

/// The color [glow], its spot at [spot] in the view, gives the glass color
/// [rgb] at [point]: the wash adds to every channel, the spot multiplies them
/// by `1 + gain exp(-r^2 / (2 sigma^2))`, and white clamps them.
(double, double, double) _shade(
  LiquidGlassGlow glow,
  Offset spot,
  Offset point,
  (double, double, double) rgb,
) {
  final r = point - spot;
  final factor =
      1 +
      glow.gain * math.exp(-r.distanceSquared / (2 * glow.sigma * glow.sigma));
  double channel(double c) => math.min((c + glow.wash) * factor, 1);
  return (channel(rgb.$1), channel(rgb.$2), channel(rgb.$3));
}
