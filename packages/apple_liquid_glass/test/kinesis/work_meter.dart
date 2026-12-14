import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Counts what each frame does on the UI thread and keeps the worst of each
/// count: the widgets rebuilt, the render objects laid out (each `layout`
/// call) and painted, the layers in the tree, then what each of [counters]
/// counted, a running total read before and after the frame.
///
/// Layouts and paints are the timeline's blocks of render objects
/// (`debugProfileLayoutsEnabled`, `debugProfilePaintsEnabled`), told apart
/// by the frame phase they start in.
final class WorkMeter({
  /// Running totals of work the framework does not time, such as a
  /// motion's fusions: a frame's count is the total's growth over it.
  final List<int Function()> counters = const [],
}) {
  /// The step of each frame [pump] makes.
  static const frame = Duration(milliseconds: 16);

  int _builds = 0;
  late final List<int> _worst = List.filled(4 + counters.length, 0);
  int _frames = 0;

  void start() {
    debugOnRebuildDirtyWidget = (_, _) => _builds++;
    debugProfileLayoutsEnabled = true;
    debugProfilePaintsEnabled = true;
    FlutterTimeline.debugCollectionEnabled = true;
  }

  void stop() {
    debugOnRebuildDirtyWidget = null;
    debugProfileLayoutsEnabled = false;
    debugProfilePaintsEnabled = false;
    FlutterTimeline.debugCollectionEnabled = false;
  }

  Future<void> pump(WidgetTester tester) async {
    _builds = 0;
    final before = [for (final count in counters) count()];
    FlutterTimeline.debugReset();
    await tester.pump(frame);
    final blocks = FlutterTimeline.debugCollect().timedBlocks;
    final layout = [
      for (final block in blocks)
        if (block.name.startsWith('LAYOUT')) block,
    ];
    final paint = [
      for (final block in blocks)
        if (block.name.startsWith('PAINT')) block,
    ];
    bool within(List<TimedBlock> phases, TimedBlock block) => phases.any(
      (phase) => block.start >= phase.start && block.start <= phase.end,
    );
    final objects = blocks.where((block) => !_phase.hasMatch(block.name));
    final counts = [
      _builds,
      objects.where((block) => within(layout, block)).length,
      objects.where((block) => within(paint, block)).length,
      tester.layers.length,
      for (final (i, count) in counters.indexed) count() - before[i],
    ];
    for (var i = 0; i < counts.length; i++) {
      if (counts[i] > _worst[i]) _worst[i] = counts[i];
    }
    _frames++;
  }

  /// Pumps frames while one is asked for, at most ten seconds of them.
  Future<void> untilRest(WidgetTester tester) async {
    while (tester.binding.hasScheduledFrame && _frames < 600) {
      await pump(tester);
    }
  }

  /// The worst counts and the frames since the last take, as a row.
  String take() {
    final row = '${_worst.join(' ')} $_frames';
    _worst.fillRange(0, _worst.length, 0);
    _frames = 0;
    return row;
  }
}

/// The frame phases and semantics steps the binding times, which are not
/// render objects.
final _phase = RegExp(r'^([A-Z][A-Z _]+|Semantics\.)');
