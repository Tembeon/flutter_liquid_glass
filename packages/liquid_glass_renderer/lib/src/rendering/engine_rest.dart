import 'package:flutter/scheduler.dart';
import 'package:meta/meta.dart';

/// Waits for a moment in which no frame is asked for, for work the app would
/// feel in a frame; with [patience], at most that long and to the end of the
/// frame that was asked for by then: the most time until the next.
///
/// The app has the engine to itself for a while first, so that a row of such
/// waits leaves room between what they wait for.
@internal
Future<void> engineRest({Duration? patience}) async {
  final scheduler = SchedulerBinding.instance;
  var waited = _between;
  await Future<void>.delayed(_between);
  while (scheduler.hasScheduledFrame) {
    await scheduler.endOfFrame;
    if (patience != null && waited >= patience) return;
    await Future<void>.delayed(_between);
    waited += _between;
  }
}

// Several times what one shader takes to compile.
const _between = Duration(milliseconds: 100);
