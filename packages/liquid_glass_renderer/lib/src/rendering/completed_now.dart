import 'dart:async';
import 'dart:collection';

/// What the future of [start] completes with, as a value where that takes
/// microtasks alone, and otherwise the future.
///
/// The engine loads a fragment program in one go, but puts it off to a
/// microtask, which the frame that first draws with the program would not see
/// run. So the microtasks that [start] leaves run here, and what it threw is
/// thrown here.
FutureOr<T> completedNow<T>(Future<T> Function() start) {
  final microtasks = Queue<void Function()>();
  var returned = false;
  FutureOr<T>? value;
  (Object, StackTrace)? failure;
  final future = runZoned(
    () {
      final started = start();
      unawaited(
        started.then<void>(
          (completed) => value = completed,
          onError: (Object error, StackTrace stackTrace) =>
              failure = (error, stackTrace),
        ),
      );
      return started;
    },
    zoneSpecification: ZoneSpecification(
      scheduleMicrotask: (self, parent, zone, microtask) => returned
          ? parent.scheduleMicrotask(zone, microtask)
          : microtasks.add(microtask),
    ),
  );
  while (microtasks.isNotEmpty) {
    microtasks.removeFirst()();
  }
  returned = true;
  if (failure case (final error, final stackTrace)?) {
    Error.throwWithStackTrace(error, stackTrace);
  }
  return value ?? future;
}
