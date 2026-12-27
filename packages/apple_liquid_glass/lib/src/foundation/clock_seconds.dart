import 'package:flutter/foundation.dart';

/// A time an app gives, in the unit a motion's clock counts.
@internal
extension ClockSeconds on Duration {
  /// This time in seconds, fractions included.
  double get inClockSeconds => inMicroseconds / Duration.microsecondsPerSecond;
}
