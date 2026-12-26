import 'dart:typed_data';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';

// Run with `flutter test --enable-impeller --enable-flutter-gpu`.
//
// An island that grows out of a neighbour or shrinks into one, and the
// partner that pulses for it, change their own glass only: the islands of
// the container that take no part must not move at all. The container's
// lens follows the islands as they rest, not as they animate.

const _size = Size(400, 240);
const _dpr = 3.0;
const _origin = Offset(52, 65);

// Where the gallery's growth example puts its islands, each 14 pt from the
// one before it.
const _spots = [Offset.zero, Offset(62, 0), Offset(124, 0), Offset(124, 62)];

class _Stripes() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF3366CC),
    );
    for (var x = 0.0; x < size.width; x += 7) {
      canvas.drawRect(
        Rect.fromLTWH(x, 0, 3, size.height),
        Paint()..color = const Color(0xFFFFD040),
      );
    }
  }

  @override
  bool shouldRepaint(_Stripes oldDelegate) => false;
}

Widget _scene(CapturingView view, int islands) => View(
  view: view,
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: const MediaQueryData(size: _size, devicePixelRatio: _dpr),
      child: GlassScope(
        renderer: const LiquidGlassRenderer(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _Stripes()),
            Positioned(
              left: _origin.dx,
              top: _origin.dy,
              child: GlassContainer(
                spacing: 24,
                child: SizedBox(
                  width: 296,
                  height: 110,
                  child: Stack(
                    children: [
                      for (var id = 0; id < islands; id++)
                        Positioned(
                          key: ValueKey(id),
                          left: _spots[id].dx,
                          top: _spots[id].dy,
                          child: GlassIsland(
                            key: ValueKey(id),
                            id: id,
                            child: const SizedBox.square(dimension: 48),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);

// The part of the view the islands stand in: an image takes the time of its
// pixels.
const _part = Size(240, 190);

Future<Uint8List> _frame(WidgetTester tester, CapturingView view) async {
  await tester.pump(glassPumpStep);
  return (await view.pixels(topLeft: _part)).bytes;
}

// The most any channel of a pixel of the first island differs between [a]
// and [b].
int _firstIslandDiff(Uint8List a, Uint8List b) {
  final width = (_part.width * _dpr).toInt();
  final box = _origin & const Size.square(48);
  var most = 0;
  for (var y = (box.top * _dpr).toInt(); y < (box.bottom * _dpr).toInt(); y++) {
    for (
      var x = (box.left * _dpr).toInt();
      x < (box.right * _dpr).toInt();
      x++
    ) {
      final i = (y * width + x) * 4;
      for (var c = 0; c < 3; c++) {
        final d = (a[i + c] - b[i + c]).abs();
        if (d > most) most = d;
      }
    }
  }
  return most;
}

void main() {
  testWidgets('islands far from one that grows in or leaves stay still', (
    tester,
  ) async {
    final view = CapturingView(tester, logicalSize: _size, pixelRatio: _dpr);

    // How far the first island moves in each frame after the container
    // changes to [islands], against the frame before, once it rests.
    Future<List<int>> change(int islands) async {
      for (var i = 0; i < 90; i++) {
        await pacedFrame(tester, glassPumpStep);
      }
      final before = await _frame(tester, view);
      await tester.pumpWidget(_scene(view, islands), wrapWithView: false);
      return [
        for (var i = 0; i < 70; i++)
          _firstIslandDiff(before, await _frame(tester, view)),
      ];
    }

    await tester.pumpWidget(_scene(view, 3), wrapWithView: false);
    // A frame that differs at all differs by a level where the group's
    // looks part, as a shape shows less than the others.
    expect(await change(4), everyElement(lessThanOrEqualTo(1)));
    expect(await change(3), everyElement(lessThanOrEqualTo(1)));
  }, skip: skipWithoutCopies);
}
