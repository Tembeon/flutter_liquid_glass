// The edge effect under the title row that comes back over scrolled content,
// beside iPhone Duo's column of bars, as iOS 27.3 has it: it comes in time and
// not with the finger, as strong as the row shows, and goes in one frame.
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';
import 'support/duo_column.dart';

// How high the row stands, and its foot as it stands in its place.
const _height = 58.0;
const _foot = 82.0;

// How much of an effect that began [frames] before has come in.
double _cameIn(int frames) {
  final way = 2 * math.pi / 0.36 * frames * 0.016;
  return 1 - (1 + way) * math.exp(-way);
}

final class _Row(
  final WidgetTester tester, {
  final Brightness brightness = Brightness.light,
  final TextDirection direction = TextDirection.ltr,
  final bool reduceTransparency = false,
}) {
  final _screen = GlobalKey();

  Future<void> pump() async {
    duoCover.window.apply(tester);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _screen,
        child: duoApp(
          GlassTraitsOverride(
            data: GlassTraitsOverrideData(
              brightness: brightness,
              reduceTransparency: reduceTransparency,
            ),
            child: GlassPageScaffold(
              backgroundColor: brightness == Brightness.light
                  ? const Color(0xFFFFFFFF)
                  : const Color(0xFF000000),
              navigationBar: const GlassNavigationBar(title: Text('Title')),
              child: ListView(
                children: [
                  for (var i = 0; i < 40; i++)
                    const ColoredBox(
                      color: Color(0xFF0000FF),
                      child: SizedBox(height: 60),
                    ),
                ],
              ),
            ),
          ),
          duoCover,
          direction: direction,
        ),
      ),
    );
    await tester.settleMotion();
    await tester.scrollGlassContent(find.byType(ListView), 600);
    await tester.settleMotion();
  }

  double get away =>
      _foot - 34 - tester.getCenter(find.text('Title', skipOffstage: false)).dy;

  /// How much the row shows, as far as the content has it.
  double get shown => 1 - away / _height;

  /// Puts a finger down that is ready to move the content point by point.
  Future<TestGesture> touch() async {
    final finger = await tester.startGesture(const Offset(200, 300));
    await finger.moveBy(const Offset(0, kTouchSlop + 1));
    await finger.moveBy(const Offset(0, -1));
    await tester.pump(glassPumpStep);
    return finger;
  }

  /// How far the effect reaches from the top of the window, 0 with none, and
  /// how much of the content the background covers there.
  Future<({double reach, double fade})> edge() async {
    final boundary =
        _screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await imageNextTask(tester, boundary.toImage);
    final bytes = (await tester.runAsync(image.toByteData))!;
    final width = image.width;
    image.dispose();
    (int, int) at(int y) {
      final pixel = 4 * (y * width + 200);
      return (bytes.getUint8(pixel), bytes.getUint8(pixel + 2));
    }

    final content = at(119);
    var reach = 0;
    while (reach < 119 && at(reach) != content) {
      reach++;
    }
    final (red, blue) = at(1);
    return (
      reach: reach.toDouble(),
      fade: brightness == .light ? red / 255 : 1 - blue / 255,
    );
  }
}

void main() {
  for (final brightness in Brightness.values) {
    for (final direction in TextDirection.values) {
      testWidgets('it comes in by itself under a row a finger brings back, as '
          'strong as that shows, and whole once the finger lets it go on, '
          '${brightness.name}, ${direction.name}', (tester) async {
        final row = _Row(tester, brightness: brightness, direction: direction);
        await row.pump();
        final whole = brightness == .light ? 0.5 : 0.6;
        expect((await row.edge()).reach, 0);
        final finger = await row.touch();
        var frames = 0;
        while (row.away > 30) {
          await finger.moveBy(const Offset(0, 2));
          await tester.pump(glassPumpStep);
          frames++;
          final (:reach, :fade) = await row.edge();
          expect(
            fade,
            closeTo(whole * row.shown * _cameIn(frames), 0.02),
            reason: 'frame $frames',
          );
          if (frames > 2) expect(reach, closeTo(_foot - row.away, 1));
        }
        for (var i = 0; i < 30; i++) {
          await tester.pump(glassPumpStep);
          final edge = await row.edge();
          expect(
            edge.fade,
            closeTo(whole * row.shown * _cameIn(++frames), 0.02),
            reason: 'frame $frames, with the finger still',
          );
          expect(edge.reach, closeTo(_foot - row.away, 1));
        }
        await finger.up();
        for (var i = 0; i < 40; i++) {
          await tester.pump(glassPumpStep);
          final (:reach, :fade) = await row.edge();
          expect(fade, closeTo(whole, 0.02), reason: '$i after the finger');
          expect(reach, closeTo(_foot - row.away, 1));
        }
        expect(row.away, 0);
      });
    }
  }

  testWidgets('it gets shorter and weaker under a row a finger takes away '
      'again, and is gone as the finger lets that go', (tester) async {
    final row = _Row(tester);
    await row.pump();
    final finger = await row.touch();
    await finger.moveBy(const Offset(0, 20));
    await tester.pumpMotionFrames(40);
    expect((await row.edge()).fade, closeTo(0.5 * row.shown, 0.02));
    while (row.away < 50) {
      await finger.moveBy(const Offset(0, -2));
      await tester.pump(glassPumpStep);
      final (:reach, :fade) = await row.edge();
      expect(fade, closeTo(0.5 * row.shown, 0.02));
      expect(reach, closeTo(_foot - row.away, 1));
    }
    await finger.up();
    await tester.pump(glassPumpStep);
    expect(row.away, lessThan(_height));
    expect((await row.edge()).reach, 0);
    await tester.settleMotion();
  });

  testWidgets('under Reduce Transparency the background covers the content as '
      'far as the row is', (tester) async {
    final row = _Row(tester, reduceTransparency: true);
    await row.pump();
    final finger = await row.touch();
    await finger.moveBy(const Offset(0, 20));
    await tester.pumpMotionFrames(40);
    final (:reach, :fade) = await row.edge();
    expect(row.away, greaterThan(10));
    expect(fade, 1);
    expect(reach, closeTo(_foot - row.away, 1));
    await finger.up();
    await tester.settleMotion();
  });

  testWidgets('the title sharpens as the row comes', (tester) async {
    final row = _Row(tester);
    await row.pump();
    double blur() => [
      for (final layer in tester.layers)
        if (layer is MotionTransitionLayer) layer.blur,
    ].fold(0, math.max);
    final finger = await row.touch();
    await finger.moveBy(const Offset(0, 20));
    await tester.pumpMotionFrames(40);
    expect(blur(), closeTo(4 * (1 - row.shown), 0.01));
    await finger.moveBy(const Offset(0, 60));
    await tester.pump(glassPumpStep);
    expect(row.away, 0);
    expect(blur(), 0);
    await finger.up();
    await tester.settleMotion();
  });
}
