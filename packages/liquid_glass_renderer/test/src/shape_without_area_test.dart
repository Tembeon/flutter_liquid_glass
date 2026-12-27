import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';
import 'submitted_scene_binding.dart';

const _shape = LiquidRoundedSuperellipse(radius: 20);
const _place = Rect.fromLTWH(120, 40, 60, 80);

Widget _laidOut(Size size) => Align(
  alignment: Alignment.topLeft,
  child: SizedBox.fromSize(
    size: size,
    child: const RawGlass(shape: _shape, child: SizedBox.expand()),
  ),
);

/// Glass that a live frame draws at [size], in a box that keeps its own.
Widget _live(Size size) => RawGlass.live(
  frame: AlwaysStoppedAnimation(
    LiquidGlassShapeFrame(shape: _shape, rect: Offset.zero & size),
  ),
  child: const SizedBox.expand(),
);

/// Glass and, unless it is null, [second] 20 points beside it, near enough to
/// fuse with it where they are [grouped].
Widget _scene(Widget? second, {required bool fake, required bool grouped}) {
  final shapes = Stack(
    children: [
      const Positioned(
        left: 20,
        top: 40,
        child: RawGlass(shape: _shape, child: SizedBox.square(dimension: 80)),
      ),
      if (second != null) Positioned.fromRect(rect: _place, child: second),
    ],
  );
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: Color(0xFF3060C0))),
        RawGlassLayer(
          fake: fake,
          settings: const GlassOptics.ios27Regular(),
          child: grouped
              ? LiquidGlassBlendGroup(blend: 40, child: shapes)
              : shapes,
        ),
      ],
    ),
  );
}

void main() {
  final binding = SubmittedSceneBinding()
    ..captureWidth = 200
    ..captureHeight = 160;

  for (final (kind, glass) in [('', _laidOut), ('live ', _live)]) {
    for (final fake in [false, true]) {
      for (final grouped in [false, true]) {
        testWidgets(
          'a ${kind}shape without an area draws nothing: '
          '${fake ? 'fake' : 'real'} grouped=$grouped',
          (tester) async {
            useView(tester, const Size(200, 160));
            Future<Uint8List> drawn(Widget? second) async {
              await tester.pumpWidget(
                _scene(second, fake: fake, grouped: grouped),
              );
              await tester.pumpAndSettle();
              return (await binding.nextFramePixels(tester)).bytes;
            }

            final alone = await drawn(null);
            for (final size in [
              Size.zero,
              Size(0, _place.height),
              Size(_place.width, 0),
            ]) {
              final shown = await drawn(glass(_place.size));
              expect(largestDifference(alone, shown), greaterThan(40));
              expect(
                largestDifference(alone, await drawn(glass(size))),
                lessThan(3),
                reason: 'a shape of $size',
              );
            }
          },
          skip: !fake && skipProperGlassTests,
        );
      }
    }
  }
}
