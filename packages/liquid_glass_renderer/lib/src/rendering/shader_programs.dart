import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:liquid_glass_renderer/src/rendering/completed_now.dart';
import 'package:liquid_glass_renderer/src/rendering/zone_loads.dart';

/// The fragment programs glass draws with, loaded once per asset key and
/// kept for the life of the process.
///
/// The engine compiles a program as it is loaded, and the GPU draws nothing
/// meanwhile that needs a pipeline of its own: a program is loaded where it is
/// first drawn with ([load]), and ahead of that only while nothing waits.
abstract final class GlassShaderPrograms {
  static final Map<String, ui.FragmentProgram> _programs = {};
  static final Set<String> _failed = {};
  static final _pending = ZoneLoads<void>();
  static final Map<String, ui.FragmentShader> _shared = {};

  /// Loads the program of [assetKey], once however often it is asked.
  ///
  /// Once the returned future completes, [cached] holds it, unless loading
  /// failed: that is reported through [FlutterError] once, and the program is
  /// not asked for again. Everywhere but on the web [cached] holds it as this
  /// returns.
  static Future<void> precacheShader(String assetKey) {
    if (_programs.containsKey(assetKey) || _failed.contains(assetKey)) {
      return Future<void>.value();
    }
    return _pending.of(assetKey, () => _load(assetKey));
  }

  static Future<void> _load(String assetKey) async {
    try {
      final loading = completedNow(
        () => ui.FragmentProgram.fromAsset(assetKey),
      );
      final program = loading is Future<ui.FragmentProgram>
          ? await loading
          : loading;
      _programs[assetKey] ??= program;
    } on Object catch (error, stackTrace) {
      if (!_failed.add(assetKey)) return;
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stackTrace),
      );
    }
  }

  /// Loads the programs of [assetKeys] (see [precacheShader]).
  static Future<void> precacheShaders(List<String> assetKeys) =>
      Future.wait(assetKeys.map(precacheShader));

  /// The program of [assetKey], once it has loaded.
  static ui.FragmentProgram? cached(String assetKey) => _programs[assetKey];

  /// The program of [assetKey], loaded now if it was not ([precacheShader]):
  /// null where loading it failed, and on the web until it has loaded.
  static ui.FragmentProgram? load(String assetKey) {
    if (_programs[assetKey] case final program?) return program;
    unawaited(precacheShader(assetKey));
    return _programs[assetKey];
  }

  /// The one shader of the program of [assetKey], shared by every draw that
  /// sets each uniform it reads, or null where the program is not there
  /// ([load]).
  static ui.FragmentShader? sharedShader(String assetKey) {
    if (_shared[assetKey] case final shader?) return shader;
    final program = load(assetKey);
    if (program == null) return null;
    return _shared[assetKey] = program.fragmentShader();
  }
}
