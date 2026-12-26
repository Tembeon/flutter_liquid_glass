// Glass on a card that turns about an axis in the screen, as one that flips or
// tilts, is drawn where the card's own content is.
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/painting/screen_place.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';

const _size = Size(300, 200);
const _boundary = Key('boundary');

Widget _card(Matrix4 turn, {required bool glass}) => Directionality(
  textDirection: TextDirection.ltr,
  child: RepaintBoundary(
    key: _boundary,
    child: ColoredBox(
      color: const Color(0xFF204080),
      child: Transform(
        alignment: Alignment.center,
        transform: turn,
        child: Center(
          child: SizedBox(
            width: 120,
            height: 80,
            child: glass
                ? const RawGlassLayer(
                    settings: GlassOptics(blur: 0),
                    child: RawGlass(
                      shape: LiquidRoundedRectangle(radius: 0),
                      child: SizedBox.expand(),
                    ),
                  )
                : const ColoredBox(color: Color(0xFFFFFFFF)),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  test('invertPlane takes the points a plane shows back to its own', () {
    final turn = Matrix4.identity()
      ..setEntry(3, 2, 0.002)
      ..translateByDouble(30, 20, 5, 1)
      ..rotateX(0.4)
      ..rotateY(0.7)
      ..rotateZ(0.2);
    final back = invertPlane(turn)!;
    for (final point in const [Offset.zero, Offset(40, 10), Offset(-7, 60)]) {
      final shown = MatrixUtils.transformPoint(turn, point);
      expect(
        MatrixUtils.transformPoint(back, shown),
        within(distance: 1e-9, from: point),
      );
    }
    expect(invertPlane(Matrix4.rotationY(1)..scaleByDouble(0, 1, 1, 1)), null);
  });

  for (final (name, turn, off) in [
    ('about its upright', Matrix4.rotationY(0.9), 1),
    ('about its level', Matrix4.rotationX(-0.7), 1),
    (
      'in perspective',
      Matrix4.identity()
        ..setEntry(3, 2, 0.001)
        ..rotateY(0.5),
      3,
    ),
  ]) {
    testWidgets('a card turned $name shows its glass where its content is', (
      tester,
    ) async {
      debugLiquidGlassReadsCopies = true;
      useView(tester, _size);
      // The columns and rows through the middle where something shows.
      Future<List<int>> edges({required bool glass}) async {
        await tester.pumpWidget(_card(turn, glass: glass));
        await tester.pump();
        final image = await boundaryImage(tester, find.byKey(_boundary));
        final page = image.rgbaAt(2, 2);
        bool shows(int x, int y) {
          final (:r, :g, :b, a: _) = image.rgbaAt(x, y);
          return (r - page.r).abs() + (g - page.g).abs() + (b - page.b).abs() >
              24;
        }

        final across = [
          for (var x = 0; x < image.width; x++)
            if (shows(x, 100)) x,
        ];
        final down = [
          for (var y = 0; y < image.height; y++)
            if (shows(150, y)) y,
        ];
        return [across.first, across.last, down.first, down.last];
      }

      final content = await edges(glass: false);
      final glass = await edges(glass: true);
      for (final (i, edge) in content.indexed) {
        expect(glass[i], closeTo(edge, off), reason: '$glass on $content');
      }
    }, skip: skipProperGlassTests);
  }

  for (final copies in [true, false]) {
    testWidgets('a card that flips draws glass in every frame, copies '
        '${copies ? 'on' : 'off'}', (tester) async {
      debugLiquidGlassReadsCopies = copies;
      useView(tester, _size);
      for (var step = 0; step <= 24; step++) {
        await tester.pumpWidget(
          _card(Matrix4.rotationY(step * pi / 24), glass: true),
        );
      }
      expect(tester.takeException(), isNull);
    }, skip: skipProperGlassTests);
  }
}
