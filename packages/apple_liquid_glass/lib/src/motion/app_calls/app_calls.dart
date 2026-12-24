import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Tells the app something by [call]: at once where the tree may be changed,
/// and right after the frame while it is built, laid out, painted or taken
/// down, where what the app does with it (a `setState`, a pop) would throw.
///
/// The one door from the package to an app's callbacks. Something ends out of
/// turn (its widget is removed, disabled or replaced under the finger, its
/// route goes) as it does in turn: what ends changes its own state at once,
/// then tells of it here.
///
/// * The app hears calls in the order they were told: one told while others
///   wait for the frame's end waits behind them, and one told once the tree is
///   free lets those that still wait go first. A call made by another call is
///   heard before that one returns.
/// * Each is made once.
/// * It is made whether or not the widget that tells it is still there: an app
///   that heard a start hears the end. A [call] that reads the widget's
///   context or sets its state asks whether it is mounted.
/// * One that throws is reported as `GestureRecognizer.invokeCallback` reports
///   a gesture's, and goes no further: neither what told it nor the calls
///   behind it stop.
///
/// A rebuild of the package's own that may not come in a build goes here too,
/// in line with what the app is told.
///
/// Where there is no binding, as where a law replays without a screen, there is
/// no tree to wait for.
@internal
void tellApp(VoidCallback call) {
  if (_treeIsBusy) {
    _waiting.add(call);
    if (_waiting.length > 1) return;
    // After the frame: the tree is locked, or lays out what a call may change.
    SchedulerBinding.instance.addPostFrameCallback((_) => _tellWaiting());
    return;
  }
  _tellWaiting();
  _make(call);
}

// Every view builds in the binding's one frame, so one line serves them all.
final List<VoidCallback> _waiting = [];

void _tellWaiting() {
  while (_waiting.isNotEmpty) {
    _make(_waiting.removeAt(0));
  }
}

void _make(VoidCallback call) => askApp(call, otherwise: null);

/// Asks the app something, at once: what [ask] returns, or [otherwise] where
/// it throws, which is reported as [tellApp] reports it.
///
/// For what the package cannot go on without: the answer of an app's
/// interaction, the haptic it picks.
@internal
T askApp<T>(T Function() ask, {required T otherwise}) {
  try {
    return ask();
  } on Object catch (exception, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: exception,
        stack: stack,
        library: 'apple_liquid_glass',
        context: ErrorDescription("while calling an app's callback"),
      ),
    );
    return otherwise;
  }
}

SchedulerBinding? _binding;

bool get _treeIsBusy {
  final binding = _binding ??= _bindingOrNull();
  return binding?.schedulerPhase == SchedulerPhase.persistentCallbacks;
}

// Flutter has no way to ask whether there is a binding.
SchedulerBinding? _bindingOrNull() {
  try {
    return SchedulerBinding.instance;
  } on Object {
    return null;
  }
}
