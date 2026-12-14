@Tags(['macos_pixels'])
library;

// What the widgets' heaviest motions cost the UI thread a frame, as counts:
// the worst frame's widgets rebuilt, render objects laid out and painted,
// layers in the tree and menu silhouettes fused on the UI thread, and the
// frames of each phase. test/work.txt holds them; any change, up or down,
// fails until it is written again with UPDATE_COST=1. Counts, not times, so
// they hold on any host, but they count the framework's work too: they run
// with the cost table, on the pinned Flutter only.
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/motions/menu_fusion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'kinesis/fixtures/count_table.dart';
import 'kinesis/fixtures/work_meter.dart';

final _table = CountTable(
  'test/work.txt',
  header: [
    "What the widgets' heaviest motions cost the UI thread, the worst",
    'frame of each phase: builds layouts paints layers fusions frames',
    '(fusions: menu silhouettes fused on the UI thread, no worker).',
  ],
);

WorkMeter _meter() => WorkMeter(counters: [() => MenuFusion.debugFusedHere]);

final _navigator = GlobalKey<NavigatorState>();

Widget _app(Widget home) => WidgetsApp(
  color: const Color(0xFF000000),
  navigatorKey: _navigator,
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, page) => GlassScope(child: page!),
  home: home,
);

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(402, 874) * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  tester.view.viewPadding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 600 && tester.binding.hasScheduledFrame; i++) {
    await tester.pump(WorkMeter.frame);
  }
}

void main() {
  setUp(() {
    MotionClock.debugReset();
    MenuFusion.debugPrefetch = false;
  });
  tearDown(() => MenuFusion.debugPrefetch = null);

  testWidgets('a menu of five rows opened from its button, the fusion on '
      'the UI thread', (tester) async {
    _phone(tester);
    final controller = GlassMenuController();
    await tester.pumpWidget(
      _app(
        Align(
          alignment: const Alignment(0, -0.6),
          child: GlassMenuAnchor(
            controller: controller,
            menuChildren: [
              for (final title in ['Copy', 'Paste', 'Rename', 'Move', 'Share'])
                GlassMenuItem(title: title, onPressed: () {}),
            ],
            builder: (context, controller, child) => GlassButton(
              onPressed: controller.open,
              child: const Text('More'),
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    final meter = _meter()..start();
    try {
      await meter.pump(tester);
      _table['GlassMenuAnchor open rest'] = meter.take();
      controller.open();
      await meter.pump(tester);
      _table['GlassMenuAnchor open change'] = meter.take();
      await meter.untilRest(tester);
      _table['GlassMenuAnchor open moving'] = meter.take();
    } finally {
      meter.stop();
    }
  });

  testWidgets('a sheet of thirty rows dragged up from medium and let go', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(_app(const SizedBox.expand()));
    unawaited(
      showGlassSheet<void>(
        _navigator.currentContext!,
        detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
        builder: (context) => ListView(
          children: [
            for (var i = 0; i < 30; i++)
              SizedBox(height: 44, child: Text('Row $i')),
          ],
        ),
      ),
    );
    await _settle(tester);
    final grabber = tester.getRect(find.bySemanticsLabel('Sheet grabber'));
    final meter = _meter()..start();
    try {
      await meter.pump(tester);
      _table['showGlassSheet drag rest'] = meter.take();
      var time = Duration.zero;
      final finger = await tester.createGesture();
      await finger.down(grabber.center, timeStamp: time);
      for (var i = 0; i < 30; i++) {
        time += WorkMeter.frame;
        await finger.moveBy(const Offset(0, -8), timeStamp: time);
        await meter.pump(tester);
      }
      _table['showGlassSheet drag dragging'] = meter.take();
      await finger.up(timeStamp: time);
      await meter.untilRest(tester);
      _table['showGlassSheet drag settle'] = meter.take();
    } finally {
      meter.stop();
    }
  });

  testWidgets('a sheet of thirty rows zoomed out of a card and back', (
    tester,
  ) async {
    _phone(tester);
    final link = MotionSource();
    await tester.pumpWidget(
      _app(
        Center(
          child: GlassZoomSource(
            source: link,
            borderRadius: 16,
            child: const SizedBox(
              width: 160,
              height: 100,
              child: ColoredBox(color: Color(0xFF3478F6)),
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    final meter = _meter()..start();
    try {
      unawaited(
        showGlassSheet<void>(
          _navigator.currentContext!,
          source: link,
          detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
          builder: (context) => ListView(
            children: [
              for (var i = 0; i < 30; i++)
                SizedBox(height: 44, child: Text('Row $i')),
            ],
          ),
        ),
      );
      await meter.untilRest(tester);
      _table['showGlassSheet zoom open'] = meter.take();
      final grabber = tester.getRect(find.bySemanticsLabel('Sheet grabber'));
      var time = Duration.zero;
      final finger = await tester.createGesture();
      await finger.down(grabber.center, timeStamp: time);
      for (var i = 0; i < 12; i++) {
        time += WorkMeter.frame;
        await finger.moveBy(const Offset(0, 8), timeStamp: time);
        await meter.pump(tester);
      }
      _table['showGlassSheet zoom scrub'] = meter.take();
      for (var i = 0; i < 8; i++) {
        time += WorkMeter.frame;
        await finger.moveBy(Offset.zero, timeStamp: time);
        await meter.pump(tester);
      }
      await finger.up(timeStamp: time);
      await meter.untilRest(tester);
      _table['showGlassSheet zoom scrub return'] = meter.take();
      expect(find.text('Row 0'), findsOneWidget);
      _navigator.currentState!.pop();
      await meter.untilRest(tester);
      _table['showGlassSheet zoom close'] = meter.take();
    } finally {
      meter.stop();
    }
  });

  testWidgets("a sheet of thirty rows grown out of a glass button's glass "
      'and back into it', (tester) async {
    _phone(tester);
    final link = MotionSource();
    await tester.pumpWidget(
      _app(
        Align(
          alignment: const Alignment(0.8, 0.9),
          child: SizedBox.square(
            dimension: 44,
            child: GlassZoomSource(
              source: link,
              child: GlassButton(
                onPressed: () {},
                child: const SizedBox.square(dimension: 20),
              ),
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    final meter = _meter()..start();
    try {
      unawaited(
        showGlassSheet<void>(
          _navigator.currentContext!,
          source: link,
          detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
          builder: (context) => ListView(
            children: [
              for (var i = 0; i < 30; i++)
                SizedBox(height: 44, child: Text('Row $i')),
            ],
          ),
        ),
      );
      await meter.untilRest(tester);
      _table['showGlassSheet liquid open'] = meter.take();
      expect(find.text('Row 0'), findsOneWidget);
      _navigator.currentState!.pop();
      await meter.untilRest(tester);
      _table['showGlassSheet liquid close'] = meter.take();
    } finally {
      meter.stop();
    }
  });

  testWidgets('a full-screen list of thirty rows zoomed out of a card, '
      'shrunk under a finger and back', (tester) async {
    _phone(tester);
    final link = MotionSource();
    await tester.pumpWidget(
      _app(
        Center(
          child: GlassZoomSource(
            source: link,
            borderRadius: 16,
            child: const SizedBox(
              width: 160,
              height: 100,
              child: ColoredBox(color: Color(0xFF3478F6)),
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    final meter = _meter()..start();
    try {
      unawaited(
        showGlassFullScreen<void>(
          _navigator.currentContext!,
          source: link,
          builder: (context) => ListView(
            children: [
              for (var i = 0; i < 30; i++)
                SizedBox(height: 44, child: Text('Row $i')),
            ],
          ),
        ),
      );
      await meter.untilRest(tester);
      _table['showGlassFullScreen zoom open'] = meter.take();
      var time = Duration.zero;
      final finger = await tester.createGesture();
      await finger.down(const Offset(201, 437), timeStamp: time);
      for (var i = 0; i < 12; i++) {
        time += WorkMeter.frame;
        await finger.moveBy(const Offset(0, 8), timeStamp: time);
        await meter.pump(tester);
      }
      _table['showGlassFullScreen zoom drag'] = meter.take();
      for (var i = 0; i < 8; i++) {
        time += WorkMeter.frame;
        await finger.moveBy(Offset.zero, timeStamp: time);
        await meter.pump(tester);
      }
      await finger.up(timeStamp: time);
      await meter.untilRest(tester);
      _table['showGlassFullScreen zoom drag return'] = meter.take();
      expect(find.text('Row 0'), findsOneWidget);
      _navigator.currentState!.pop();
      await meter.untilRest(tester);
      _table['showGlassFullScreen zoom close'] = meter.take();
    } finally {
      meter.stop();
    }
  });

  tearDownAll(_table.check);
}
