// Islands of one container closer than its spacing run together: glass draws
// the neck between them, real, fake and flat alike.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';

const _scene = Key('scene');
const _height = 60.0;
const _pixelRatio = 2.0;

// Tinted, so that glass tells from the page.
const Glass _blue = Glass.regular(tint: Color(0xFF007AFF));

Widget _islands(
  GlassRenderer renderer, {
  required double gap,
  required double? spacing,
  TextDirection direction = TextDirection.ltr,
}) => RepaintBoundary(
  key: _scene,
  child: GlassTestApp(
    renderer: renderer,
    textDirection: direction,
    home: ColoredBox(
      color: const Color(0xFFFFFFFF),
      child: Center(
        child: GlassContainer(
          spacing: spacing,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const GlassIsland(
                key: Key('first'),
                id: 'first',
                glass: _blue,
                child: SizedBox(width: 80, height: _height),
              ),
              SizedBox(width: gap),
              const GlassIsland(
                key: Key('last'),
                id: 'last',
                glass: _blue,
                child: SizedBox(width: 120, height: _height),
              ),
            ],
          ),
        ),
      ),
    ),
  ),
);

// How tall the glass stands halfway between the islands, in logical pixels.
Future<double> _neck(WidgetTester tester) async {
  await tester.settleMotion();
  await pacedFrame(tester);
  final first = tester.getRect(find.byKey(const Key('first')));
  final last = tester.getRect(find.byKey(const Key('last')));
  final [left, right] = first.left < last.left ? [first, last] : [last, first];
  final pixels = await boundaryPixels(
    tester,
    find.byKey(_scene),
    pixelRatio: _pixelRatio,
  );
  var tall = 0;
  for (var y = left.top; y < left.bottom; y += 1 / _pixelRatio) {
    final pixel = pixels.at(Offset((left.right + right.left) / 2, y));
    if (pixel.b - pixel.r > 90) tall++;
  }
  return tall / _pixelRatio;
}

void main() {
  setUpAll(precacheGlass);

  for (final (name, renderer) in <(String, GlassRenderer)>[
    ('real', const LiquidGlassRenderer()),
    ('fake', const FakeGlassRenderer()),
    ('flat', const FlatGlassRenderer()),
  ]) {
    testWidgets('$name glass draws a neck between islands closer than the '
        'spacing', (tester) async {
      tester.view
        ..devicePixelRatio = _pixelRatio
        ..physicalSize = const Size(400, 200) * _pixelRatio;
      addTearDown(tester.view.reset);
      for (final direction in TextDirection.values) {
        for (final (gap, spacing, tall) in [
          (4.0, 40.0, 39.0),
          (8.0, 40.0, 34.0),
          (40.0, 40.0, 0.0),
          (8.0, null, 0.0),
        ]) {
          await tester.pumpWidget(
            _islands(
              renderer,
              gap: gap,
              spacing: spacing,
              direction: direction,
            ),
          );
          expect(
            await _neck(tester),
            closeTo(tall, 1),
            reason: 'gap $gap, spacing $spacing, $direction',
          );
          await tester.pumpWidget(const SizedBox());
        }
      }
    }, skip: name == 'real' && skipWithoutCopies);
  }
}
