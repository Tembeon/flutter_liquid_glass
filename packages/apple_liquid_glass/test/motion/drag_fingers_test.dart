import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _step = Duration(milliseconds: 8);

DragInteraction _drag(List<String> log, {bool global = false}) {
  String at(DragInteractionDetails d) =>
      '${d.translation.dx.round()} at ${d.position.dx.round()}';
  return DragInteraction(
    axis: Axis.horizontal,
    global: global,
    severalFingers: true,
    onStart: (d) => log.add('start ${at(d)}'),
    onUpdate: (d) => log.add('update ${at(d)}'),
    onEnd: (d) => log.add('end ${at(d)}'),
    onCancel: (_) => log.add('cancel'),
  );
}

Widget _app(List<Interaction> interactions, {Widget? child}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: InputRegion(
      interactions: interactions,
      child: SizedBox(width: 300, height: 300, child: child),
    ),
  ),
);

Future<TestGesture> _touch(WidgetTester tester, double x, int pointer) =>
    tester.startGesture(Offset(x, 100), pointer: pointer);

void main() {
  for (final global in [false, true]) {
    testWidgets('a drag of several fingers follows the middle between them, '
        'which one that lands does not move and one that lifts does'
        '${global ? ', on the screen too' : ''}', (tester) async {
      final log = <String>[];
      await tester.pumpWidget(_app([_drag(log, global: global)]));
      final first = await _touch(tester, 100, 1);
      await first.moveTo(const Offset(140, 100));
      final second = await _touch(tester, 20, 2);
      await second.moveTo(const Offset(40, 100));
      await first.up();
      await second.moveTo(const Offset(60, 100));
      await second.up();
      expect(log, [
        'start 30 at 140',
        'update 40 at 90',
        // The middle goes 50 points back, and the slop is out of the travel.
        'update 0 at 40',
        'update 10 at 60',
        'end 10 at 60',
      ]);
    });
  }

  testWidgets('fingers that rest together drag from the slop of their middle '
      'on, and one that lifts before moves nothing', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(_app([_drag(log)]));
    final first = await _touch(tester, 100, 1);
    final second = await _touch(tester, 200, 2);
    await first.moveTo(const Offset(116, 100));
    expect(log, isEmpty);
    await second.moveTo(const Offset(216, 100));
    expect(log, ['start 6 at 166']);
    await first.up();
    await second.up();
    log.clear();

    final third = await _touch(tester, 100, 3);
    final fourth = await _touch(tester, 200, 4);
    await third.up();
    await fourth.moveTo(const Offset(208, 100));
    expect(log, isEmpty);
    await fourth.moveTo(const Offset(215, 100));
    expect(log, ['start 5 at 215']);
    await fourth.up();
  });

  testWidgets('a finger that is taken away moves nothing, and the last one '
      'cancels the drag', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(_app([_drag(log)]));
    final first = await _touch(tester, 100, 1);
    await first.moveTo(const Offset(140, 100));
    final second = await _touch(tester, 20, 2);
    await first.cancel();
    expect(log, ['start 30 at 140']);
    await second.moveTo(const Offset(30, 100));
    expect(log.last, 'update 40 at 30');
    await second.cancel();
    expect(log.last, 'cancel');
    expect(log, hasLength(3));
  });

  testWidgets('a drag holds each finger that shares it, also against what lies '
      'inside the region', (tester) async {
    final log = <String>[];
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListView(
          controller: scroll,
          children: [
            InputRegion(
              interactions: [_drag(log)],
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => log.add('tap'),
                child: const SizedBox(height: 2000),
              ),
            ),
          ],
        ),
      ),
    );
    final first = await _touch(tester, 100, 1);
    await first.moveTo(const Offset(140, 100));
    log.clear();
    await tester.tapAt(const Offset(20, 100), pointer: 2);
    final second = await _touch(tester, 20, 3);
    await second.moveBy(const Offset(0, -60));
    await tester.pump(_step);
    expect(log, isNot(contains('tap')));
    expect(scroll.offset, 0);
    await second.up();
    await first.up();
  });

  testWidgets('two fingers on a trackpad drag, scroll and pinch as they do for '
      'a drag of one', (tester) async {
    final log = <String>[];
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListView(
          controller: scroll,
          children: [
            InputRegion(
              interactions: [_drag(log)],
              child: const SizedBox(height: 2000),
            ),
          ],
        ),
      ),
    );
    const at = Offset(100, 100);
    Future<void> pan(Offset by, {double scale = 1}) async {
      final pad = await tester.createGesture(kind: PointerDeviceKind.trackpad);
      await pad.panZoomStart(at);
      for (var i = 1; i <= 5; i++) {
        await pad.panZoomUpdate(
          at,
          pan: by * (i / 5),
          scale: 1 + scale * i / 5,
        );
        await tester.pump(_step);
      }
      await pad.panZoomEnd();
      await tester.pumpAndSettle();
    }

    await pan(const Offset(50, 0), scale: 0);
    expect(log.first, startsWith('start'));
    log.clear();
    await pan(const Offset(50, 0));
    expect(log, isEmpty);
    await pan(const Offset(20, -100), scale: 0);
    expect(log, isEmpty);
    expect(scroll.offset, greaterThan(50));
  });
}
