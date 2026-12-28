// The fields of a layer's paths, and the quadrants of its squircles whose left
// corners differ from their right ones, lie side by side in one texture, which
// holds them as they come, change and go: whatever it went through, a frame
// draws as glass that begins with it.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

import 'path_outlines.dart';
import 'shared.dart';

const _view = Size(320, 260);
const _outlines = <LiquidShape>[
  LiquidPathShape(bubblePath),
  LiquidRoundedSuperellipse.only(topLeft: 24, bottomRight: 6),
  LiquidPathShape(starPath),
  LiquidRoundedSuperellipse.only(topRight: 40, bottomLeft: 12, bottomRight: 3),
  LiquidPathShape(ringPath),
];

/// A shape of the layer: which outline, and where.
typedef _Body = ({int id, int outline, Rect rect});

Widget _page(List<_Body> bodies, {required Key key}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      const Positioned.fill(
        child: GridPaper(
          interval: 40,
          child: ColoredBox(color: Color(0xFF3060C0)),
        ),
      ),
      LiquidGlassLayer(
        key: key,
        settings: const LiquidGlassSettings.ios27Regular(castsShadow: false),
        child: Stack(
          children: [
            for (final body in bodies)
              Positioned.fromRect(
                key: ValueKey(body.id),
                rect: body.rect,
                child: LiquidGlass(
                  shape: _outlines[body.outline],
                  child: const SizedBox.expand(),
                ),
              ),
          ],
        ),
      ),
    ],
  ),
);

/// The bodies of [frames] frames: one comes, goes, turns into another outline,
/// takes another size or moves in each.
List<List<_Body>> _story(int seed, {required int frames}) {
  final random = math.Random(seed);
  Rect rect() => Rect.fromLTWH(
    (random.nextInt(200) + 5).toDouble(),
    (random.nextInt(150) + 5).toDouble(),
    // A control's sizes, which all wear one look.
    (random.nextInt(35) + 30).toDouble(),
    (random.nextInt(35) + 30).toDouble(),
  );
  var next = 0;
  _Body body() =>
      (id: next++, outline: random.nextInt(_outlines.length), rect: rect());
  var now = [for (var i = 0; i < 3; i++) body()];
  return [
    for (var frame = 0; frame < frames; frame++)
      now = [
        ...switch (random.nextInt(5)) {
          0 when now.length < 7 => [...now, body()],
          1 when now.length > 1 => [
            ...now,
          ]..removeAt(random.nextInt(now.length)),
          2 => [
            (
              id: now.first.id,
              outline: (now.first.outline + 1) % _outlines.length,
              rect: now.first.rect,
            ),
            ...now.skip(1),
          ],
          3 => [
            ...now.take(now.length - 1),
            (id: now.last.id, outline: now.last.outline, rect: rect()),
          ],
          _ => [
            for (final body in now)
              (
                id: body.id,
                outline: body.outline,
                rect: body.rect.shift(const Offset(3, 1)),
              ),
          ],
        },
      ],
  ];
}

void main() {
  for (var seed = 0; seed < 4; seed++) {
    testWidgets('shapes that come, change and go draw each frame as glass that '
        'begins with it (seed $seed)', (tester) async {
      useView(tester, _view);
      final story = _story(seed, frames: 24);
      final seen = [
        for (final bodies in story)
          await pumpViewImage(
            tester,
            _page(bodies, key: const ValueKey('goes on')),
          ),
      ];
      for (final (frame, bodies) in story.indexed) {
        await tester.pumpWidget(const SizedBox());
        final fresh = await pumpViewImage(
          tester,
          _page(bodies, key: ValueKey(frame)),
        );
        final was = seen[frame];
        var most = 0;
        for (var y = 0; y < fresh.height; y++) {
          for (var x = 0; x < fresh.width; x++) {
            final (a, b) = (fresh.rgbaAt(x, y), was.rgbaAt(x, y));
            most = [
              most,
              (a.r - b.r).abs(),
              (a.g - b.g).abs(),
              (a.b - b.b).abs(),
            ].reduce(math.max);
          }
        }
        expect(most, lessThanOrEqualTo(3), reason: 'frame $frame');
      }
    });
  }
}
