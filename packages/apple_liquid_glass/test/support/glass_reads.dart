import 'dart:ui' as ui;

import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';

/// Whether a test of the copies glass reads skips: a flutter_tester without
/// shader image filters draws glass that reads no copies.
final bool skipWithoutCopies = !ui.ImageFilter.isShaderFilterSupported;

/// The glass reads of a test's frames, from its creation to the test's end.
final class GlassReadsProbe() {
  /// Listens to [LiquidGlassFrameReports] until the test ends.
  this {
    LiquidGlassFrameReports.addListener(_listen);
    addTearDown(() => LiquidGlassFrameReports.removeListener(_listen));
  }

  LiquidGlassFrameReport? _last;

  void _listen(LiquidGlassFrameReport report) => _last = report;

  /// Pumps [count] frames, each followed by 30 ms of real time in which the
  /// copies' raster work finishes.
  Future<void> pumpFrames(WidgetTester tester, int count) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(glassPumpStep);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
    }
  }

  /// Expects the last frame's glass to read, and none of it from the
  /// backdrop.
  void expectReadsCopies() {
    final report = _last;
    expect(report, isNotNull, reason: 'no frame reported its glass');
    expect(report!.reads, isNotEmpty);
    expect(
      report.reads.map((read) => read.source),
      everyElement(isNot(LiquidGlassReadSource.backdrop)),
    );
  }
}
