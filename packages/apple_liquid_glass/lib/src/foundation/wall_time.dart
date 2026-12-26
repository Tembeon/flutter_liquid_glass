import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The time of day, and the moments it may have moved apart from the app's
/// frames: [onResumed] runs whenever the app comes back.
///
/// Frames, timers and motion count a clock that may stand still while the
/// device sleeps, as Android's does, and that knows nothing of a time or a time
/// zone set by hand.
///
/// In a test it starts at the machine's time and moves with the test's clock.
@internal
final class WallTime({required final VoidCallback onResumed})
    with WidgetsBindingObserver {
  /// Tells [onResumed] from now until [dispose].
  this {
    WidgetsBinding.instance.addObserver(this);
  }

  final DateTime _start = DateTime.now();
  final DateTime _sampled = _sample();

  // The system's time, or the test's clock in a test.
  static DateTime _sample() => WidgetsBinding.instance.samplingClock.now();

  /// The time now.
  DateTime get now => _start.add(_sample().difference(_sampled));

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) onResumed();
  }

  /// Ends the calls of [onResumed].
  void dispose() => WidgetsBinding.instance.removeObserver(this);
}
