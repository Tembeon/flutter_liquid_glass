import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';

/// What the glass of a stretch of a test took of the GPU, from
/// [GlassCostTester.watchGlassCost]: the most any one of its frames did.
///
/// It counts passes and reads, not time: the counts are the same on every
/// machine.
final class const GlassCost({
  /// The most passes a frame took for its glass: textures the GPU drew into
  /// before it could go on. An image that glass reads for many frames is drawn
  /// aside once, and [worstFrame] tells of it, not this.
  required final int passes,

  /// The most areas of the page a frame's glass read, one for each cluster of
  /// glass where neighbors share.
  required final int reads,

  /// The most reads of a frame that took the whole screen, which is 0 on a
  /// page whose glass can be drawn from copies.
  required final int backdropReads,

  /// The report of the frame that took the most passes, as
  /// `debugPrintLiquidGlassFrameReports` prints it.
  required final String worstFrame,
}) {
  /// Describes a stretch of frames.
  this;

  @override
  String toString() =>
      'At most $passes passes, $reads reads and $backdropReads of the whole '
      'screen in a frame. The frame with the most passes:\n$worstFrame';
}

/// Counts what the glass of a screen costs the GPU, so that a test can hold
/// it.
///
/// ```dart
/// testWidgets('the feed scrolls under one read a bar', (tester) async {
///   GlassTestWindows.iPhone.apply(tester);
///   await tester.pumpWidget(app);
///   final cost = await tester.watchGlassCost(
///     () => tester.drag(find.byType(ListView), const Offset(0, -300)),
///   );
///   expect(cost.backdropReads, 0, reason: '$cost');
///   expect(cost.passes, lessThanOrEqualTo(6), reason: '$cost');
/// });
/// ```
///
/// Pump the app with its own `GlassScope`: a `GlassTestApp` or a
/// `GlassTestScope` draws its glass flat, which costs nothing.
extension GlassCostTester on WidgetTester {
  /// Runs [action], draws the frame it asked for and returns what the glass of
  /// the frames took.
  ///
  /// Run the test with `flutter test --enable-impeller`: the passes are
  /// Impeller's. It fails without it, and where no frame drew glass that reads
  /// the page, so that a test never holds a cost it did not measure.
  Future<GlassCost> watchGlassCost(Future<void> Function() action) async {
    if (!ui.ImageFilter.isShaderFilterSupported) {
      throw TestFailure(
        'watchGlassCost counts the passes of Impeller, which this run has '
        'off. Run it with: flutter test --enable-impeller',
      );
    }
    final reports = <LiquidGlassFrameReport>[];
    final copies = debugLiquidGlassReadsCopies;
    LiquidGlassFrameReports.addListener(reports.add);
    // A device draws glass from copies of the page, a test by default does not.
    debugLiquidGlassReadsCopies = true;
    try {
      await action();
      await pump();
    } finally {
      debugLiquidGlassReadsCopies = copies;
      LiquidGlassFrameReports.removeListener(reports.add);
    }
    if (reports.every((report) => report.reads.isEmpty)) {
      throw TestFailure(
        'No frame drew glass that reads the page. GlassTestApp and '
        'GlassTestScope draw glass flat: pump the app with its own GlassScope. '
        'And only a frame that something asks for is drawn, such as one of a '
        'scroll.',
      );
    }
    int most(int Function(LiquidGlassFrameReport report) of) =>
        reports.map(of).reduce(math.max);
    final passes = most((report) => report.passes);
    return GlassCost(
      passes: passes,
      reads: most((report) => report.reads.length),
      backdropReads: most((report) => report.backdropReads),
      worstFrame: '${reports.firstWhere((report) => report.passes == passes)}',
    );
  }
}
