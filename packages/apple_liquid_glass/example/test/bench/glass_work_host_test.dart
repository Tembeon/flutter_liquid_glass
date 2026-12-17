// Run with `flutter test --enable-impeller --enable-flutter-gpu`; glass is fake
// otherwise and the test skips.
//
// What each step of the app bench (lib/bench/app_bench.dart) draws on the
// Pixel 6a stand, frame by frame on the host: the passes and, by kind, the
// pixels they write and the texels they read, which the phone's GPU time
// follows. A change that makes glass cost more shows up here as a diff of
// glass_work.txt before it reaches the phone. After reading the diff:
// flutter test --enable-impeller --enable-flutter-gpu
//   --dart-define=UPDATE_GLASS_WORK=true test/bench/glass_work_host_test.dart
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:apple_liquid_glass_example/app.dart';
import 'package:apple_liquid_glass_example/bench/app_bench.dart'
    show debugAppBenchSteps, debugRunAppBenchStep;
import 'package:apple_liquid_glass_example/bench/stand/stand_home.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

const _frame = Duration(milliseconds: 16);
const _update = bool.fromEnvironment('UPDATE_GLASS_WORK');
const _table = 'test/bench/glass_work.txt';

// The frames a step that only stands still is read over.
const _still = 30;

String _row(String step, List<LiquidGlassFrameReport> frames) {
  final passes = [for (final frame in frames) frame.passes]..sort();
  final line = StringBuffer(
    '${step.padRight(25)} frames ${frames.length.toString().padLeft(3)}'
    '  passes ${passes[passes.length ~/ 2].toString().padLeft(2)}',
  );
  for (final kind in LiquidGlassPassKind.values) {
    var pixels = 0;
    var reads = 0;
    for (final frame in frames) {
      pixels += frame.work[kind]?.pixels ?? 0;
      reads += frame.work[kind]?.reads ?? 0;
    }
    if (pixels == 0) continue;
    String thousands(int sum) =>
        (sum / frames.length / 1000).round().toString();
    line.write('  ${kind.name} ${thousands(pixels)}k');
    if (reads > 0) line.write('/${thousands(reads)}k');
  }
  return '$line';
}

void main() {
  testWidgets('the bench steps draw the work that was reviewed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    tester.view.padding = const FakeViewPadding(top: 90, bottom: 63);
    addTearDown(tester.view.reset);
    debugLiquidGlassReadsCopies = true;
    addTearDown(() => debugLiquidGlassReadsCopies = false);
    await tester.pumpWidget(const GalleryApp(home: StandHome()));
    for (var i = 0; i < 60; i++) {
      await tester.pump(_frame);
    }
    var recording = false;
    final frames = <LiquidGlassFrameReport>[];
    void listen(LiquidGlassFrameReport report) {
      if (recording) frames.add(report);
    }

    LiquidGlassFrameReports.addListener(listen);
    addTearDown(() => LiquidGlassFrameReports.removeListener(listen));
    final start = tester.binding.clock.now();
    final rows = <String>[];
    for (final step in debugAppBenchSteps) {
      frames.clear();
      var rounds = 0;
      var done = false;
      Object? failure;
      StackTrace? trace;
      unawaited(
        debugRunAppBenchStep(
          step,
          open: () {
            recording = true;
            return rounds++ < 2;
          },
          elapsed: () => tester.binding.clock.now().difference(start),
        ).then(
          (_) => done = true,
          onError: (Object error, StackTrace stack) {
            failure = error;
            trace = stack;
            done = true;
          },
        ),
      );
      for (var i = 0; !done && i < 4000; i++) {
        await tester.pump(_frame);
      }
      if (failure case final error?) Error.throwWithStackTrace(error, trace!);
      expect(done, isTrue, reason: '$step ends');
      if (frames.isEmpty) {
        recording = true;
        for (var i = 0; i < _still; i++) {
          await tester.pump(_frame);
        }
      }
      recording = false;
      rows.add(
        frames.isEmpty ? '${step.padRight(25)} no glass' : _row(step, frames),
      );
    }
    final measured = '${rows.join('\n')}\n';
    final file = File(_table);
    if (_update) file.writeAsStringSync(measured);
    expect(measured, file.readAsStringSync());
  }, skip: !ui.ImageFilter.isShaderFilterSupported);
}
