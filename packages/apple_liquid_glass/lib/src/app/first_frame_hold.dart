import 'dart:async';

import 'package:flutter/widgets.dart';

/// Keeps the app's launch screen up until a future completes, or until
/// [release].
///
/// Once a frame of the app has shown it holds nothing.
final class FirstFrameHold(Future<void> until) {
  /// Holds the first frame until [until] completes, with an error or without.
  this {
    WidgetsBinding.instance.deferFirstFrame();
    unawaited(until.whenComplete(release));
  }

  bool _released = false;

  /// Lets the first frame show, now or when the last hold lets go.
  void release() {
    if (_released) return;
    _released = true;
    WidgetsBinding.instance.allowFirstFrame();
  }
}
