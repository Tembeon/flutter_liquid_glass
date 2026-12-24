import 'dart:ui' as ui;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'conformance/harness.dart';
import 'conformance/registry.dart';
import 'support/device_time.dart';

/// A second window of the app.
class _OtherView(WidgetTester tester) extends TestFlutterView {
  this
    : super(
        view: tester.view,
        platformDispatcher: tester.platformDispatcher,
        display: tester.view.display,
      );

  @override
  int get viewId => 100;

  @override
  void render(ui.Scene scene, {Size? size}) {}

  @override
  void updateSemantics(ui.SemanticsUpdate update) {}
}

const _frame = Duration(milliseconds: 8);

const _leaving = [
  AppLifecycleState.inactive,
  AppLifecycleState.hidden,
  AppLifecycleState.paused,
];

/// Lets [time] pass, drawing the frames something asks for, as a device does;
/// the frames drawn.
Future<int> _run(WidgetTester tester, Duration time) async {
  var drawn = 0;
  for (var t = Duration.zero; t < time; t += _frame) {
    await tester.binding.delayed(_frame);
    if (!tester.binding.hasScheduledFrame) continue;
    drawn++;
    await tester.pump();
  }
  return drawn;
}

Offset _target(WidgetTester tester, Entry entry) => tester.getCenter(
  entry.kind == Kind.overlay
      ? find.text(openerLabel)
      : (entry.part ?? subject).first,
);

void main() {
  final entries = [
    for (final entry in registry)
      if (!entry.id.startsWith('reference.')) entry,
  ];

  for (final entry in entries) {
    // It turns on its own, and shows another spoke in every frame.
    if (entry.id == 'GlassActivityIndicator') continue;
    testWidgets('${entry.id} ends where it would have when the app goes away '
        'under a finger for 8 hours', (tester) async {
      final now = pinDeviceTime(tester);
      Future<Uint8List> play({required bool away}) async {
        MotionClock.debugReset();
        await pumpEntry(tester, entry);
        final finger = TestPointer(away ? 2 : 1);
        final at = _target(tester, entry);
        tester.binding.handlePointerEvent(finger.down(at, timeStamp: now()));
        await _run(tester, const Duration(milliseconds: 200));
        if (away) {
          _leaving.forEach(tester.binding.handleAppLifecycleStateChanged);
        }
        tester.binding.handlePointerEvent(finger.cancel(timeStamp: now()));
        if (away) {
          await tester.binding.delayed(const Duration(hours: 8));
          [
            ..._leaving.reversed.skip(1),
            AppLifecycleState.resumed,
          ].forEach(tester.binding.handleAppLifecycleStateChanged);
        }
        await _run(tester, const Duration(seconds: 3));
        expect(MotionClock.instance.isIdle, isTrue);
        expect(await _run(tester, const Duration(seconds: 1)), 0);
        final shown = await screenshot(tester);
        await drainEntry(tester);
        return shown;
      }

      final stayed = await play(away: false);
      expect(differs(await play(away: true), stayed), isFalse);
    });
  }

  for (final entry in entries) {
    testWidgets('${entry.id} leaves nothing behind when its window closes '
        'under a finger or on its way open', (tester) async {
      final now = pinDeviceTime(tester);
      final routes = GestureBinding.instance.pointerRouter;
      phone.apply(tester);
      for (final lifts in [false, true]) {
        MotionClock.debugReset();
        final before = routes.debugGlobalRouteCount;
        Future<void> windows({required bool both}) => tester.pumpWidget(
          ViewCollection(
            views: [
              View(view: tester.view, child: const SizedBox.expand()),
              if (both)
                View(view: _OtherView(tester), child: app(entry, Probe())),
            ],
          ),
          wrapWithView: false,
        );
        await windows(both: true);
        await _run(tester, const Duration(milliseconds: 600));
        final finger = TestPointer(lifts ? 4 : 3);
        void send(PointerEvent event) =>
            tester.binding.handlePointerEvent(event.copyWith(viewId: 100));
        send(finger.down(_target(tester, entry), timeStamp: now()));
        await _run(tester, const Duration(milliseconds: 80));
        if (lifts) {
          send(finger.up(timeStamp: now()));
          await _run(tester, const Duration(milliseconds: 100));
        }
        await windows(both: false);
        if (!lifts) send(finger.up(timeStamp: now()));
        await _run(tester, const Duration(milliseconds: 100));
        expect(MotionClock.instance.isIdle, isTrue);
        expect(await _run(tester, const Duration(seconds: 1)), 0);
        expect(routes.debugGlobalRouteCount, before);
      }
    });
  }
}
