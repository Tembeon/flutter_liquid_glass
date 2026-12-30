import 'dart:async';

import 'package:flutter/foundation.dart';

/// Keeps something that failed out of use for a while, and then on trial for as
/// long: what fails on trial is kept out for twice the time, up to [longest],
/// and what stands it starts over from [first].
@internal
final class Backoff {
  /// Nothing has failed yet; [onRetry] runs as a wait is over.
  Backoff({this.onRetry});

  /// Runs as what failed may be used again.
  final VoidCallback? onRetry;

  /// How long the first failure keeps it out of use.
  static const Duration first = Duration(seconds: 5);

  /// The longest a failure keeps it out of use.
  static const Duration longest = Duration(minutes: 10);

  Duration _wait = first;
  Timer? _timer;

  /// Whether it is out of use.
  bool get isOut => _isOut;
  bool _isOut = false;

  /// Whether it is in use again and has yet to stand its trial.
  bool get isOnTrial => failedLately && !_isOut;

  /// Whether it is out of use or on trial.
  bool get failedLately => _timer != null;

  /// It failed: out of use from here on.
  void fail() {
    final doubled = _wait * 2;
    _wait = switch (isOnTrial) {
      false => first,
      true when doubled < longest => doubled,
      true => longest,
    };
    _timer?.cancel();
    _isOut = true;
    _timer = Timer(_wait, () {
      _isOut = false;
      _timer = Timer(_wait, () => _timer = null);
      onRetry?.call();
    });
  }

  /// Forgets that it failed.
  void reset() {
    _timer?.cancel();
    _timer = null;
    _isOut = false;
  }
}
