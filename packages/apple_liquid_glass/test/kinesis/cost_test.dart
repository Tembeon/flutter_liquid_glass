@Tags(['macos_pixels'])
library;

// What each kinesis mechanism costs the UI thread a frame, as counts: the
// worst frame's widgets rebuilt, render objects laid out (each `layout`
// call) and painted, layers in the tree, and the frames until it rests.
// test/kinesis/cost.txt holds them; any change, up or down, fails until it
// is written again with UPDATE_COST=1, so every change in what motion costs
// is a visible diff in its commit. Counts, not times: they hold on any host
// and under any load, but they count the framework's own work too, so they
// run with the cost table, on the pinned Flutter only.
import 'dart:async';
import 'dart:io';

import 'package:apple_liquid_glass/kinesis.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _snapshot = 'test/kinesis/cost.txt';
final _update = Platform.environment['UPDATE_COST'] == '1';
const _frame = Duration(milliseconds: 16);

final _measured = <String, String>{};

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('a driven chain on a spring', (tester) async {
    final padding = MotionValue<double>(0);
    final opacity = MotionValue<double>(1);
    await _measure(
      tester,
      'MotionDriven spring',
      _stage(
        MotionDriven(
          template: () => Padding(
            padding: EdgeInsets.all(padding.value),
            child: Opacity(opacity: opacity.value),
          ),
          child: const SizedBox.square(dimension: 40),
        ),
      ),
      change: () => withSpring(const Spring.response(0.3), () {
        padding.target = 10;
        opacity.target = 0.5;
      }),
    );
  });

  testWidgets('a transition on a spring', (tester) async {
    final offset = MotionValue<Offset>(Offset.zero);
    final opacity = MotionValue<double>(1);
    final scale = MotionValue<double>(1);
    await _measure(
      tester,
      'MotionTransition spring',
      _stage(
        MotionTransition(
          offset: offset,
          opacity: opacity,
          scale: scale,
          child: const SizedBox.square(dimension: 40),
        ),
      ),
      change: () => withSpring(const Spring.response(0.4), () {
        offset.target = const Offset(80, 0);
        opacity.target = 0.2;
        scale.target = 1.5;
      }),
    );
  });

  testWidgets('a layout of ten rows reordered', (tester) async {
    final rows = ValueNotifier(List.generate(10, (i) => i));
    addTearDown(rows.dispose);
    await _measure(
      tester,
      'MotionLayout reorder',
      _stage(
        ValueListenableBuilder(
          valueListenable: rows,
          builder: (context, ids, _) => MotionLayout(
            layoutBuilder: (context, children) => Column(
              mainAxisSize: MainAxisSize.min,
              children: children,
            ),
            children: [for (final id in ids) _row(id)],
          ),
        ),
      ),
      change: () => withSpring(
        Spring.smooth,
        () => rows.value = [9, ...rows.value.take(9)],
      ),
    );
  });

  testWidgets('a list of twenty rows with one inserted', (tester) async {
    final rows = ValueNotifier(List.generate(20, (i) => i));
    addTearDown(rows.dispose);
    await _measure(
      tester,
      'SliverMotionList insert',
      _stage(
        ValueListenableBuilder(
          valueListenable: rows,
          builder: (context, ids, _) => CustomScrollView(
            slivers: [
              SliverMotionList(
                ids: ids,
                itemBuilder: (context, id) => _row(id as int),
              ),
            ],
          ),
        ),
      ),
      change: () => withSpring(
        Spring.smooth,
        () => rows.value = [...rows.value.take(5), 99, ...rows.value.skip(5)],
      ),
    );
  });

  testWidgets('a matched flight', (tester) async {
    final moved = ValueNotifier(false);
    addTearDown(moved.dispose);
    await _measure(
      tester,
      'Matched flight',
      _stage(
        ValueListenableBuilder(
          valueListenable: moved,
          builder: (context, moved, _) => Stack(
            children: [
              Positioned(
                key: ValueKey(moved),
                left: moved ? 200 : 10,
                top: moved ? 300 : 20,
                child: Matched(
                  id: #card,
                  child: SizedBox.square(
                    dimension: moved ? 80 : 40,
                    child: const ColoredBox(color: Color(0xFF2060FF)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      change: () => moved.value = true,
    );
  });

  testWidgets('a content transition', (tester) async {
    final count = ValueNotifier(1);
    addTearDown(count.dispose);
    await _measure(
      tester,
      'MotionContentTransition swap',
      _stage(
        ValueListenableBuilder(
          valueListenable: count,
          builder: (context, count, _) => MotionContentTransition(
            child: Text('$count', key: ValueKey(count)),
          ),
        ),
      ),
      change: () => count.value = 2,
    );
  });

  testWidgets('a numeric text roll', (tester) async {
    final count = ValueNotifier(19);
    addTearDown(count.dispose);
    await _measure(
      tester,
      'MotionNumericText roll',
      _stage(
        ValueListenableBuilder(
          valueListenable: count,
          builder: (context, count, _) => MotionNumericText('$count'),
        ),
      ),
      change: () => count.value = 20,
    );
  });

  testWidgets('a region pressed and released', (tester) async {
    final states = WidgetStatesController();
    addTearDown(states.dispose);
    await tester.pumpWidget(
      _stage(
        InputRegion(
          statesController: states,
          interactions: [PressInteraction(onTap: (_) {})],
          child: ValueListenableBuilder(
            valueListenable: states,
            builder: (context, states, _) => SizedBox.square(
              dimension: 60,
              child: ColoredBox(
                color: states.contains(WidgetState.pressed)
                    ? const Color(0xFF000000)
                    : const Color(0xFFFFFFFF),
              ),
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    final meter = _Meter()..start();
    try {
      await meter.pump(tester);
      _measured['InputRegion rest'] = meter.take();
      final press = await tester.startGesture(
        tester.getCenter(find.byType(InputRegion)),
      );
      await meter.untilRest(tester);
      _measured['InputRegion pressed'] = meter.take();
      await press.up();
      await meter.untilRest(tester);
      _measured['InputRegion released'] = meter.take();
    } finally {
      meter.stop();
    }
  });

  testWidgets('a presentation opened', (tester) async {
    late BuildContext source;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: Builder(
          builder: (context) {
            source = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    await _settle(tester);
    final meter = _Meter()..start();
    try {
      await meter.pump(tester);
      _measured['Presentation rest'] = meter.take();
      unawaited(
        showPresentation(
          source,
          PresentationRoute<void>(
            presentation: Presentation<void, _Fade>(
              motion: (_) => _Fade(),
              builder: (context, motion) => const Center(
                child: SizedBox.square(dimension: 100),
              ),
            ),
          ),
        ),
      );
      await meter.pump(tester);
      _measured['Presentation change'] = meter.take();
      await meter.untilRest(tester);
      _measured['Presentation moving'] = meter.take();
    } finally {
      meter.stop();
    }
  });

  tearDownAll(() {
    final rows = [
      for (final MapEntry(:key, :value) in _measured.entries) '$key $value',
    ]..sort();
    final text =
        '# What each kinesis mechanism costs the UI thread, the worst frame\n'
        '# of each phase (at rest, the frame of the change, the frames after\n'
        '# it until rest): builds layouts paints layers frames.\n'
        '# Rewrite with UPDATE_COST=1 when a change in cost is meant.\n'
        '${rows.join('\n')}\n';
    final file = File(_snapshot);
    if (_update) {
      file.writeAsStringSync(text);
      return;
    }
    expect(text, file.readAsStringSync());
  });
}

/// A presentation that fades in on the snappy spring.
final class _Fade() extends PresentedProgress {
  this : super(openAnimation: Spring.snappy, restDistance: () => 1e-3);
}

Widget _stage(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(alignment: Alignment.topLeft, child: child),
);

Widget _row(int id) => SizedBox(
  key: ValueKey(id),
  width: 200,
  height: 20,
  child: Text('$id'),
);

/// Pumps [child], settles it, and measures a frame at rest, the frame of
/// [change] and the frames after it until rest.
Future<void> _measure(
  WidgetTester tester,
  String name,
  Widget child, {
  required VoidCallback change,
}) async {
  await tester.pumpWidget(child);
  await _settle(tester);
  final meter = _Meter()..start();
  try {
    await meter.pump(tester);
    _measured['$name rest'] = meter.take();
    change();
    await meter.pump(tester);
    _measured['$name change'] = meter.take();
    await meter.untilRest(tester);
    _measured['$name moving'] = meter.take();
  } finally {
    meter.stop();
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 600 && tester.binding.hasScheduledFrame; i++) {
    await tester.pump(_frame);
  }
}

/// Counts what each frame does and keeps the worst of each count.
///
/// Layouts and paints are the timeline's blocks of render objects
/// (`debugProfileLayoutsEnabled`, `debugProfilePaintsEnabled`), told apart
/// by the frame phase they start in.
final class _Meter() {
  int _builds = 0;
  final List<int> _worst = [0, 0, 0, 0];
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
    FlutterTimeline.debugReset();
    await tester.pump(_frame);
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
