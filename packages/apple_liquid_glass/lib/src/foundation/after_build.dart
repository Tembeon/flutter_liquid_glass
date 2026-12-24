import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Runs [callback] now, or after the frame while the framework builds or
/// finalizes the tree: a callback may rebuild ancestors, and a touch ended by
/// a widget's own update or dispose reports in those phases.
///
/// A callback that sets a state checks that it is still mounted. What it
/// throws is reported now as after the frame, so a control that tells its app
/// of a change goes on with what follows.
void runAfterBuild(VoidCallback callback) {
  final binding = SchedulerBinding.instance;
  if (binding.schedulerPhase != SchedulerPhase.persistentCallbacks) {
    try {
      callback();
    } on Object catch (exception, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: exception,
          stack: stack,
          library: 'apple_liquid_glass',
          context: ErrorDescription('while telling a change'),
        ),
      );
    }
    return;
  }
  // After the frame: a callback may rebuild ancestors, which the build and
  // finalize phases it arrives in do not allow.
  binding.addPostFrameCallback((_) => callback());
}
