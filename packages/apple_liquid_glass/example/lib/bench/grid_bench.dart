// The grid bench as its own app, driven from the Mac (tool/bench/grid.py).
//
// Prints `GLASS_BENCH_AB <cell> <arm> <n> <wall> <frames>` so the Mac can split
// the phone's counters by window, and `GRID_CELL <json>` and `GRID_RUN <json>`
// with what the app itself can see.
//
// One APK serves every run: the Mac sets the Android properties
// debug.bench.cfg to cfg3 before the launch (bench_config.dart), `key=value`
// pairs split by `;`: window (ms), pairs, settle (ms), cells (names, comma
// separated), proxy (rounds, 0 for none), samples, flat (1 holds the flat
// renderer). A is flat, B glass, unless a and b name other modes: flat, fake
// or liquid.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/bench/bench_config.dart';
import 'package:apple_liquid_glass_example/bench/grid.dart';
import 'package:apple_liquid_glass_example/settings.dart';
import 'package:flutter/widgets.dart';

String _text(String key, String fallback) => benchConfig[key] ?? fallback;

int _number(String key, int fallback) =>
    int.tryParse(benchConfig[key] ?? '') ?? fallback;

GlassRenderer _mode(String key, String fallback) =>
    GalleryRenderer.values.byName(_text(key, fallback)).renderer;

final _renderer = ValueNotifier<GlassRenderer>(const LiquidGlassRenderer());
final _stage = GridStageController();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_number('flat', 0) == 1) _renderer.value = const FlatGlassRenderer();
  if (_number('precache', 1) == 1) {
    final warmUp = _number('warm', 1) == 1;
    debugPrint('GRID_SUPPORT ${await precacheGlass(warmUp: warmUp)}');
  }
  runApp(
    GridApp(
      renderer: _renderer,
      home: GridStage(controller: _stage),
    ),
  );
  unawaited(_run());
}

Future<void> _run() async {
  final runner = GridRunner(
    stage: _stage,
    setGlass: ({required on}) =>
        _renderer.value = on ? _mode('b', 'liquid') : _mode('a', 'flat'),
  );
  try {
    runner.start();
    await Future<void>.delayed(const Duration(seconds: 4));
    final only = _text('cells', '');
    final names = only.isEmpty ? null : only.split(',').toSet();
    final started = DateTime.now();
    for (final cell in gridCells) {
      if (names != null && !names.contains(cell.name)) continue;
      final result = await runner.runCell(
        cell,
        windowMs: _number('window', 1000),
        pairs: _number('pairs', 8),
        settleMs: _number('settle', 1500),
        proxyRounds: _number('proxy', 0),
        proxySamples: _number('samples', 3),
      );
      debugPrint('GRID_CELL ${jsonEncode(result)}');
    }
    final view = WidgetsBinding.instance.platformDispatcher.implicitView!;
    debugPrint(
      'GRID_RUN ${jsonEncode({
        'window_ms': _number('window', 1000),
        'pairs': _number('pairs', 8),
        'seconds': DateTime.now().difference(started).inSeconds,
        'a': _text('a', 'flat'),
        'b': _text('b', 'liquid'),
        'errors': runner.errors,
        'os': Platform.operatingSystemVersion,
        'screen': [
          view.physicalSize.width,
          view.physicalSize.height,
          view.devicePixelRatio,
        ],
        'refresh': view.display.refreshRate,
      })}',
    );
  } on Object catch (error, stack) {
    debugPrint('GRID_FAILED $error\n$stack');
  }
  debugPrint('GLASS_BENCH done');
}
