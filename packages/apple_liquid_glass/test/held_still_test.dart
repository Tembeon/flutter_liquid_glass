// A page or a sheet that a finger holds still shows the same picture until the
// finger moves: nothing asks for a frame, and the next move is seen at once.

import 'dart:async' show unawaited;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/device_time.dart';

const _step = Duration(milliseconds: 16);
const _held = Key('held');

const Widget _content = ColoredBox(
  key: _held,
  color: Color(0xFFFFFFFF),
  child: Center(child: Text('Player')),
);

/// The frames asked for while [seconds] pass.
Future<int> _frames(WidgetTester tester, {int seconds = 1}) async {
  var frames = 0;
  for (var t = Duration.zero; t < Duration(seconds: seconds); t += _step) {
    await tester.binding.delayed(_step);
    if (!tester.binding.hasScheduledFrame) continue;
    frames++;
    await tester.pump();
  }
  return frames;
}

GlassPageRoute<void> _page(MotionSource? source) =>
    GlassPageRoute<void>(source: source, builder: (_) => _content);

void main() {
  final cases =
      <
        String,
        (
          Future<Object?> Function(NavigatorState navigator, MotionSource)?,
          Offset Function(WidgetTester tester),
          Offset,
        )
      >{
        'a page pulled half open': (
          null,
          (tester) => tester.getCenter(find.text('mini')),
          const Offset(0, -20),
        ),
        'a page dragged towards its source': (
          (navigator, source) => navigator.push<void>(_page(source)),
          (tester) => tester.getCenter(find.text('Player')),
          const Offset(0, 12),
        ),
        'a page swiped half back': (
          (navigator, _) => navigator.push<void>(_page(null)),
          (tester) => const Offset(2, 400),
          const Offset(12, 0),
        ),
        'a sheet dragged down': (
          (navigator, _) => showGlassSheet<void>(
            context: navigator.context,
            builder: (_) => _content,
          ),
          (tester) => tester.getCenter(find.text('Player')),
          const Offset(0, 6),
        ),
      };
  for (final MapEntry(key: name, value: (open, from, by)) in cases.entries) {
    testWidgets('$name asks for no frame while the finger rests, and goes on '
        'with it', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final now = pinDeviceTime(tester);
      final navigator = GlobalKey<NavigatorState>();
      final source = MotionSource();
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: navigator,
          home: Align(
            alignment: Alignment.bottomCenter,
            child: GlassZoomSource(
              source: source,
              pullToOpen: AxisDirection.up,
              openRoute: () => _page(source),
              child: const SizedBox(
                width: 300,
                height: 56,
                child: Text('mini'),
              ),
            ),
          ),
        ),
      );
      if (open != null) {
        unawaited(open(navigator.currentState!, source));
        await tester.settleMotion();
      }
      final finger = await tester.createGesture();
      await finger.down(from(tester), timeStamp: now());
      Future<void> drag(int frames) async {
        for (var i = 0; i < frames; i++) {
          await finger.moveBy(by, timeStamp: now());
          await tester.pump(_step);
        }
      }

      Rect rect() => tester.getRect(find.byKey(_held));
      await drag(12);
      await _frames(tester, seconds: 3);
      final held = rect();
      expect(held, isNot(Offset.zero & const Size(402, 874)));
      expect(await _frames(tester), 0);
      expect(rect(), held);

      await drag(1);
      expect(rect(), isNot(held));
      await drag(2);
      await finger.up(timeStamp: now());
      await tester.settleMotion();
      expect(await _frames(tester), 0);
    });
  }
}
