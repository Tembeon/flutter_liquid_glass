import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// An app that keeps what it hears, rebuilds on all of it, and takes the
/// control away when told to.
class _App(final WidgetTester tester) {
  final List<String> heard = [];
  late StateSetter _setState;
  bool _gone = false;

  /// What the app does with a call: it sets its state, which throws in a build.
  void hear(String event) {
    expect(
      SchedulerBinding.instance.schedulerPhase,
      isNot(SchedulerPhase.persistentCallbacks),
    );
    _setState(() => heard.add(event));
  }

  Future<void> show(Widget Function() control) => tester.pumpWidget(
    GlassTestApp(
      home: StatefulBuilder(
        builder: (context, setState) {
          _setState = setState;
          return Center(
            child: _gone ? const SizedBox() : control(),
          );
        },
      ),
    ),
  );

  /// Takes the control away: what it still says comes in the frame it goes in.
  Future<void> remove() async {
    _setState(() => _gone = true);
    await tester.pump();
  }
}

void main() {
  String shown(double value) => value.toStringAsFixed(2);

  Future<_App> slider(WidgetTester tester) async {
    final app = _App(tester);
    var value = 0.5;
    await app.show(
      () => SizedBox(
        width: 300,
        child: GlassSlider(
          value: value,
          onChanged: (to) {
            value = to;
            app.hear('changed');
          },
          onChangeStart: (value) => app.hear('start ${shown(value)}'),
          onChangeEnd: (value) => app.hear('end ${shown(value)}'),
        ),
      ),
    );
    return app;
  }

  testWidgets('a slider removed under a finger that never moved it ends its '
      'change where it stood', (tester) async {
    final app = await slider(tester);
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(GlassSlider)),
    );
    await tester.pumpMotionFrames(12);
    await app.remove();
    expect(app.heard, ['start 0.50', 'end 0.50']);
    await finger.up();
    await tester.settleMotion();
    expect(app.heard, hasLength(2));
  });

  testWidgets('a slider removed under the finger that drags it ends its change '
      'with the value it said last', (tester) async {
    final app = await slider(tester);
    double? last;
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(GlassSlider)),
    );
    await tester.pumpMotionFrames(12);
    for (var i = 0; i < 6; i++) {
      await finger.moveBy(const Offset(10, 0));
      await tester.pumpMotionFrames(1);
    }
    last = tester.widget<GlassSlider>(find.byType(GlassSlider)).value;
    expect(last, greaterThan(0.6));
    await app.remove();
    expect(app.heard.where((event) => event != 'changed'), [
      'start 0.50',
      'end ${shown(last)}',
    ]);
    await finger.up();
    await tester.settleMotion();
    expect(app.heard.last, 'end ${shown(last)}');
  });

  testWidgets('a slider removed as it glides ends its change', (tester) async {
    final app = await slider(tester);
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(GlassSlider)),
    );
    await tester.pumpMotionFrames(12);
    for (var i = 0; i < 4; i++) {
      await finger.moveBy(const Offset(15, 0));
      await tester.pumpMotionFrames(1);
    }
    await finger.up();
    await tester.pumpMotionFrames(1);
    expect(app.heard.where((event) => event.startsWith('end')), isEmpty);
    await app.remove();
    await tester.settleMotion();
    expect(
      app.heard.where((event) => event.startsWith('end')),
      hasLength(1),
    );
  });

  testWidgets('a stepper removed under the finger ends its change once', (
    tester,
  ) async {
    final app = _App(tester);
    await app.show(
      () => GlassStepper(
        value: 5,
        max: 10,
        onChanged: (_) => app.hear('changed'),
        onChangeStart: (value) => app.hear('start $value'),
        onChangeEnd: (value) => app.hear('end $value'),
      ),
    );
    final finger = await tester.startGesture(
      tester.getTopLeft(find.byType(GlassStepper)) + const Offset(10, 10),
    );
    await tester.pumpMotionFrames(2);
    await app.remove();
    expect(app.heard, ['start 5.0', 'end 5.0']);
    await finger.up();
    await tester.settleMotion();
    expect(app.heard, hasLength(2));
  });

  testWidgets('a wheel removed in a turn whose rows the app heard says the row '
      'it came to, and one that came to no other says nothing', (tester) async {
    for (final turned in [true, false]) {
      final app = _App(tester);
      await app.show(
        () => SizedBox(
          width: 200,
          height: 216,
          child: RawGlassWheel(
            itemCount: 12,
            looping: true,
            value: 4,
            onRowChanged: (row, laps) => app.hear('row $row'),
            onChanged: (row) => app.hear('changed $row'),
            rowBuilder: (context, row) => Center(child: Text('$row')),
          ),
        ),
      );
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(RawGlassWheel)),
      );
      await tester.pump(glassPumpStep);
      for (var i = 0; turned && i < 8; i++) {
        await finger.moveBy(const Offset(0, -10));
        await tester.pump(glassPumpStep);
      }
      final row = app.heard.lastOrNull;
      expect(row, turned ? isNotNull : isNull);
      await app.remove();
      expect(app.heard.skip(turned ? app.heard.length - 1 : 0), [
        if (turned) row!.replaceFirst('row', 'changed'),
      ]);
      final count = app.heard.length;
      await finger.up();
      await tester.settleMotion();
      expect(app.heard, hasLength(count));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets("an alert's onDismissed runs where the action's onPressed "
      'throws', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassTestApp(navigatorKey: navigator, home: const SizedBox.expand()),
    );
    var dismissed = 0;
    unawaited(
      showGlassAlert(
        context: navigator.currentState!.overlay!.context,
        title: const Text('Title'),
        onDismissed: () => dismissed++,
        actions: [
          GlassAlertAction(
            value: true,
            child: const Text('OK'),
            onPressed: () => throw StateError('the app'),
          ),
        ],
      ),
    );
    await tester.settleMotion();
    await tester.tap(find.text('OK'));
    await tester.settleMotion();
    expect(tester.takeException(), isStateError);
    expect(dismissed, 1);
  });

  testWidgets('an app whose onChanged throws has its control back on its own '
      'value, ready for the next touch', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassSwitch(
            value: false,
            onChanged: (_) {
              calls++;
              throw StateError('the app');
            },
          ),
        ),
      ),
    );
    for (var i = 1; i <= 2; i++) {
      await tester.tap(find.byType(GlassSwitch));
      await tester.settleMotion();
      expect(tester.takeException(), isStateError);
      expect(calls, i);
    }
  });

  testWidgets("a value the app gives a wheel moves the app's scroll controller "
      'where what listens to it may set its state', (tester) async {
    final controller = FixedExtentScrollController(initialItem: 2);
    addTearDown(controller.dispose);
    final app = _App(tester);
    var value = 2;
    await app.show(
      () => SizedBox(
        width: 200,
        height: 216,
        child: RawGlassWheel(
          itemCount: 12,
          looping: true,
          value: value,
          scrollController: controller,
          onChanged: (_) {},
          rowBuilder: (context, row) => Center(child: Text('$row')),
        ),
      ),
    );
    controller.addListener(() => app.hear('at ${controller.selectedItem}'));
    app._setState(() => value = 5);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(app.heard, ['at 5']);
  });
}
