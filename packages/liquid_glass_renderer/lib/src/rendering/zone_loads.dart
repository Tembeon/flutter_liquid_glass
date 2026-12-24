import 'dart:async';

import 'package:liquid_glass_renderer/src/rendering/running_under_flutter_test.dart';

/// What is being loaded, by key, once for all who wait for it.
///
/// It loads in the root zone, whichever zone asks first. A widget test runs in
/// a zone of its own, which moves only as the test pumps and stands still once
/// the test is over: there a load in the root zone ends no pump, and one in
/// the test's zone holds up whoever else waits for it. So under `flutter test`
/// each zone loads for itself, and what is loaded is kept from the first that
/// ends.
final class ZoneLoads<T> {
  final Map<(Zone, String), Future<T>> _pending = {};

  /// The load of [key] that runs, or [load] started.
  ///
  /// [load] ends with no error: one never leaves the zone it was thrown in.
  Future<T> of(String key, Future<T> Function() load) {
    final zone = runningUnderFlutterTest ? Zone.current : Zone.root;
    final id = (zone, key);
    return _pending[id] ??= zone.run(() async {
      try {
        return await load();
      } finally {
        unawaited(_pending.remove(id));
      }
    });
  }
}
