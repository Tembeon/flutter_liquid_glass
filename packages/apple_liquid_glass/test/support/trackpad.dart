import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

/// Two fingers on a trackpad that pan with the mouse pointer at [at], a move
/// a frame.
final class TrackpadFingers._(
  final WidgetTester _tester,
  final TestGesture _gesture,

  /// Where the mouse pointer is, which a pan does not move.
  final Offset at,
) {
  Offset _pan = Offset.zero;
  Duration _time = Duration.zero;

  /// Puts the fingers down.
  static Future<TrackpadFingers> down(WidgetTester tester, Offset at) async {
    final gesture = await tester.createGesture(
      kind: PointerDeviceKind.trackpad,
    );
    await gesture.panZoomStart(at);
    return TrackpadFingers._(tester, gesture, at);
  }

  /// Pans by [by] in [steps] moves, with the fingers' distance at [scale]
  /// times what it was at the touch.
  Future<void> moveBy(Offset by, {int steps = 10, double scale = 1}) async {
    for (var i = 0; i < steps; i++) {
      _pan += by / steps.toDouble();
      _time += glassPumpStep;
      await _gesture.panZoomUpdate(
        at,
        pan: _pan,
        scale: scale,
        timeStamp: _time,
      );
      await _tester.pump(glassPumpStep);
    }
  }

  /// Lifts the fingers.
  Future<void> lift() => _gesture.panZoomEnd(timeStamp: _time);
}

/// Pans two fingers on a trackpad by [by] with the mouse pointer at [at], a
/// tenth of the way a frame, lifts them and lets the motion settle.
Future<void> trackpadPan(WidgetTester tester, Offset at, Offset by) async {
  final fingers = await TrackpadFingers.down(tester, at);
  await fingers.moveBy(by);
  await fingers.lift();
  await tester.settleMotion();
}
