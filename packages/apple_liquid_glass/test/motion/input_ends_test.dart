import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/frames.dart';

/// What the app does to a region under the finger.
enum _End() {
  disabled,
  replaced,
  removed,
}

/// Every event an interaction of an app's own hears, with whether the tree was
/// being built as it came.
final class _Hears(final void Function(String event) onHeard)
    extends Interaction {
  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput():
        onHeard('down');
        return const InteractionUpdate(verdict: InteractionVerdict.claimed);
      case PointerCancelInput():
        onHeard('cancel');
      case PointerHoverInput(:final inside):
        onHeard(inside ? 'hover' : 'leave');
      default:
    }
    return InteractionUpdate.none;
  }
}

void main() {
  const box = SizedBox.square(dimension: 100);

  /// Runs [app], holds its region at its centre, and ends it as [end] says.
  /// A call of the app that comes in a build fails as its setState throws.
  Future<List<String>> held(
    WidgetTester tester,
    _End end,
    List<Interaction> Function(void Function(String) heard) interactions, {
    Future<void> Function(TestGesture finger)? moves,
    Widget Function(Widget region)? around,
  }) async {
    final heard = <String>[];
    late StateSetter setState;
    var ended = false;
    void hear(String event) {
      setState(() {});
      expect(
        SchedulerBinding.instance.schedulerPhase,
        isNot(SchedulerPhase.persistentCallbacks),
      );
      heard.add(event);
    }

    final own = interactions(hear);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: StatefulBuilder(
          builder: (context, set) {
            setState = set;
            if (ended && end == _End.removed) return const SizedBox();
            final region = Center(
              child: InputRegion(
                enabled: !ended || end != _End.disabled,
                interactions: ended && end == _End.replaced
                    ? [TapInteraction(count: 2)]
                    : own,
                child: box,
              ),
            );
            return around?.call(region) ?? region;
          },
        ),
      ),
    );
    final finger = await tester.startGesture(const Offset(400, 300));
    await moves?.call(finger);
    heard.add('|');
    setState(() => ended = true);
    await tester.pump();
    heard.add('|');
    await finger.up();
    await pumpFrames(tester, 3);
    return heard;
  }

  for (final end in _End.values) {
    testWidgets('a region ${end.name} under the finger tells an interaction '
        'of the end once, as its frame ends', (tester) async {
      expect(await held(tester, end, (hear) => [_Hears(hear)]), [
        'down',
        '|',
        'cancel',
        '|',
      ]);
    });

    testWidgets('a drag, a press and a hold whose region is ${end.name} under '
        'the finger tell the app of their end once, as the frame ends', (
      tester,
    ) async {
      final drag = await held(
        tester,
        end,
        (hear) => [
          DragInteraction(
            onStart: (_) => hear('start'),
            onEnd: (_) => hear('end'),
            onCancel: (_) => hear('cancel'),
          ),
        ],
        moves: (finger) => finger.moveBy(const Offset(40, 0)),
      );
      expect(drag, ['start', '|', 'cancel', '|']);

      final press = await held(
        tester,
        end,
        (hear) => [
          PressInteraction(
            onHighlightChanged: (_, {required highlighted}) =>
                hear(highlighted ? 'on' : 'off'),
            onTap: (_) => hear('tap'),
          ),
        ],
      );
      expect(press, ['on', '|', 'off', '|']);

      final hold = await held(
        tester,
        end,
        (hear) => [
          LongPressInteraction(
            duration: 0.1,
            onStart: (_) => hear('start'),
            onCommit: (_) => hear('commit'),
            onCancel: (_) => hear('cancel'),
          ),
        ],
        moves: (_) => pumpFrames(tester, 10),
      );
      expect(hold, ['start', '|', 'cancel', '|']);
    });
  }

  testWidgets('a zone that goes under the finger tells its interaction of the '
      'end once, as the frame ends', (tester) async {
    final heard = <String>[];
    late StateSetter setState;
    var ended = false;
    final own = [
      _Hears((event) {
        setState(() {});
        heard.add(event);
      }),
    ];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: StatefulBuilder(
          builder: (context, set) {
            setState = set;
            return InputZones<int>(
              zones: [if (!ended) InputZone(id: 0, interactions: own)],
              frameOf: (_) =>
                  const InputZoneFrame(Rect.fromLTWH(0, 0, 100, 100)),
              frames: ValueNotifier(0),
              child: box,
            );
          },
        ),
      ),
    );
    final finger = await tester.startGesture(const Offset(50, 50));
    setState(() => ended = true);
    await tester.pump();
    expect(heard, ['down', 'cancel']);
    await finger.up();
    await tester.pump();
    expect(heard, ['down', 'cancel']);
  });

  testWidgets('a region disabled under the mouse tells an interaction that it '
      'left, as the frame ends', (tester) async {
    final heard = <String>[];
    late StateSetter setState;
    var enabled = true;
    final own = [
      _Hears((event) {
        setState(() {});
        heard.add(event);
      }),
    ];
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, set) {
          setState = set;
          return Center(
            child: InputRegion(
              enabled: enabled,
              interactions: own,
              child: box,
            ),
          );
        },
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(400, 300));
    await tester.pump();
    heard.clear();
    setState(() => enabled = false);
    await tester.pump();
    expect(heard, ['leave']);
    await mouse.removePointer();
  });

  testWidgets('a callback that throws leaves the region ready for the next '
      'touch, and the others in it hear theirs', (tester) async {
    final heard = <String>[];
    final states = WidgetStatesController();
    addTearDown(states.dispose);
    await tester.pumpWidget(
      Center(
        child: InputRegion(
          statesController: states,
          interactions: [
            DragInteraction(
              onStart: (_) => heard.add('start'),
              onEnd: (_) => throw StateError('the app'),
            ),
            PressInteraction(
              role: InteractionRole.observer,
              onHighlightChanged: (_, {required highlighted}) =>
                  heard.add(highlighted ? 'on' : 'off'),
            ),
          ],
          child: box,
        ),
      ),
    );
    for (var i = 0; i < 2; i++) {
      heard.clear();
      final finger = await tester.startGesture(const Offset(400, 300));
      await finger.moveBy(const Offset(20, 0));
      await finger.up();
      expect(tester.takeException(), isStateError);
      expect(heard, ['on', 'start', 'off']);
      expect(states.value, isEmpty);
    }
  });

  testWidgets('an app that gives a region another controller as it hears of a '
      'press, and disposes of the first at once, hears no error', (
    tester,
  ) async {
    var states = WidgetStatesController();
    late StateSetter setState;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, set) {
          setState = set;
          return Center(
            child: InputRegion(
              statesController: states,
              interactions: [
                PressInteraction(
                  onHighlightChanged: (_, {required highlighted}) {
                    if (!highlighted) return;
                    final before = states;
                    setState(() => states = WidgetStatesController());
                    before.dispose();
                  },
                ),
              ],
              child: box,
            ),
          );
        },
      ),
    );
    final finger = await tester.startGesture(const Offset(400, 300));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(states.value, {WidgetState.pressed});
    await finger.up();
    expect(states.value, isEmpty);
    addTearDown(states.dispose);
  });

  testWidgets('a region that heard nothing goes while an interaction its owner '
      'keeps still waits', (tester) async {
    final kept = [TapInteraction(count: 2), PinchInteraction()];
    Widget app({required bool shows}) => Directionality(
      textDirection: TextDirection.ltr,
      child: shows
          ? InputRegion(interactions: kept, child: const SizedBox.expand())
          : const SizedBox(),
    );
    await tester.pumpWidget(app(shows: true));
    await tester.tap(find.byType(InputRegion));
    await tester.pumpWidget(app(shows: false));
    await tester.pumpWidget(app(shows: true));
    await tester.pumpWidget(app(shows: false));
    expect(tester.takeException(), isNull);
  });
}
