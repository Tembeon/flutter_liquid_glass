import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _step = Duration(milliseconds: 8);

/// Two fingers on a trackpad, the mouse pointer at [at].
final class _Fingers(final WidgetTester tester, final Offset at) {
  late final TestGesture _gesture;
  Offset pan = Offset.zero;
  Duration _time = Duration.zero;

  Future<void> down() async {
    _gesture = await tester.createGesture(kind: PointerDeviceKind.trackpad);
    await _gesture.panZoomStart(at, timeStamp: _time);
  }

  Future<void> moveBy(Offset by, {int steps = 1, double scale = 1}) async {
    for (var i = 0; i < steps; i++) {
      pan += by / steps.toDouble();
      _time += _step;
      await _gesture.panZoomUpdate(
        at,
        pan: pan,
        scale: scale,
        timeStamp: _time,
      );
      await tester.pump(_step);
    }
  }

  Future<void> lift() => _gesture.panZoomEnd(timeStamp: _time);
}

DragInteraction _drag(
  List<String> log, {
  String name = '',
  Axis? axis = Axis.horizontal,
  bool trackpadPans = true,
  bool global = false,
  bool followsTextDirection = false,
}) {
  String at(DragInteractionDetails d) =>
      '${d.translation.dx.round()},${d.translation.dy.round()}';
  return DragInteraction(
    axis: axis,
    trackpadPans: trackpadPans,
    global: global,
    followsTextDirection: followsTextDirection,
    onStart: (d) => log.add('${name}start ${at(d)}'),
    onUpdate: (d) => log.add('${name}update ${at(d)}'),
    onEnd: (d) => log.add('${name}end ${at(d)} ${d.velocity.dx.round()}'),
    onCancel: (_) => log.add('${name}cancel'),
  );
}

Widget _app(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(alignment: Alignment.topLeft, child: child),
);

Widget _region(List<Interaction> interactions, {Widget? child}) => InputRegion(
  interactions: interactions,
  child: SizedBox(width: 300, height: 300, child: child),
);

void main() {
  testWidgets('a pan drags from past the slop and lets go at the speed of '
      'its last moves, wherever the region lies and however it is drawn', (
    tester,
  ) async {
    final log = <String>[];
    await tester.pumpWidget(
      _app(
        Padding(
          padding: const EdgeInsets.only(left: 100, top: 50),
          child: Transform.scale(
            scale: 0.5,
            alignment: Alignment.topLeft,
            child: _region([_drag(log)]),
          ),
        ),
      ),
    );
    final fingers = _Fingers(tester, const Offset(150, 100));
    await fingers.down();
    await fingers.moveBy(const Offset(20, 0), steps: 5);
    await fingers.lift();
    // 40 points in the region, less the slop of 10, at 8 a step of 8 ms.
    expect(log, [
      'start 6,0',
      'update 14,0',
      'update 22,0',
      'update 30,0',
      'end 30,0 1000',
    ]);
  });

  testWidgets('a pan follows the reading direction where the drag does', (
    tester,
  ) async {
    final log = <String>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: Align(
          alignment: Alignment.topLeft,
          child: _region([_drag(log, followsTextDirection: true)]),
        ),
      ),
    );
    final fingers = _Fingers(tester, const Offset(150, 100));
    await fingers.down();
    await fingers.moveBy(const Offset(-20, 0));
    await fingers.lift();
    expect(log, ['start 10,0', 'end 10,0 2500']);
  });

  testWidgets('a pan presses, taps, holds and follows nothing, and a drag '
      'that takes none leaves it alone', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _app(
        _region([
          PressInteraction(onTap: (_) => log.add('press')),
          TapInteraction(onTap: (_, _) => log.add('tap')),
          LongPressInteraction(onStart: (_) => log.add('hold')),
          _drag(log, trackpadPans: false),
        ]),
      ),
    );
    final fingers = _Fingers(tester, const Offset(150, 100));
    await fingers.down();
    await tester.pump(const Duration(seconds: 1));
    await fingers.lift();
    final more = _Fingers(tester, const Offset(150, 100));
    await more.down();
    await more.moveBy(const Offset(60, 0), steps: 6);
    await more.lift();
    expect(log, isEmpty);
  });

  testWidgets('fingers that rest on the trackpad as it clicks leave the click '
      'to the region; one during a drag they began is not heard', (
    tester,
  ) async {
    final log = <String>[];
    await tester.pumpWidget(
      _app(
        _region([
          _drag(log),
          PressInteraction(onTap: (_) => log.add('press')),
          SecondaryClickInteraction(onClick: (_, _) => log.add('click')),
        ]),
      ),
    );
    const at = Offset(150, 100);
    for (final (buttons, heard) in [
      (kPrimaryButton, 'press'),
      (kSecondaryButton, 'click'),
    ]) {
      final fingers = _Fingers(tester, at);
      await fingers.down();
      await fingers.moveBy(const Offset(1, 1));
      await tester.tapAt(
        at,
        buttons: buttons,
        kind: PointerDeviceKind.mouse,
      );
      await fingers.moveBy(const Offset(40, 0), steps: 4);
      await fingers.lift();
      expect(log, [heard]);
      log.clear();
    }

    final fingers = _Fingers(tester, at);
    await fingers.down();
    await fingers.moveBy(const Offset(20, 0));
    await tester.tapAt(at, kind: PointerDeviceKind.mouse);
    await fingers.lift();
    expect(log, ['start 10,0', startsWith('end 10,0')]);
  });

  testWidgets('a pan keeps to the axis it begins along: a list scrolls at '
      'once under a drag across it, which never takes the pan after', (
    tester,
  ) async {
    final log = <String>[];
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      _app(
        SizedBox(
          width: 300,
          height: 300,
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
      ),
    );
    final fingers = _Fingers(tester, const Offset(150, 100));
    await fingers.down();
    await fingers.moveBy(const Offset(1, -4));
    await fingers.moveBy(const Offset(0, -5));
    expect(scroll.offset, 5);
    await fingers.moveBy(const Offset(200, -5), steps: 5);
    expect(scroll.offset, 10);
    await fingers.lift();
    expect(log, isEmpty);

    final across = _Fingers(tester, const Offset(150, 100));
    await tester.pumpAndSettle();
    final from = scroll.offset;
    await across.down();
    await across.moveBy(const Offset(12, 2));
    await across.moveBy(const Offset(0, -100), steps: 4);
    expect(log.first, 'start 2,0');
    expect(scroll.offset, from, reason: 'the drag holds the pan');
    await across.lift();
    expect(log.last, startsWith('end 2,0'));
  });

  testWidgets('a scroll view inside a drag along its axis takes the pan at '
      'once; where it has nothing to scroll the drag does', (tester) async {
    for (final (rows, scrolled, drags) in [(40, 6.0, false), (2, 0.0, true)]) {
      final log = <String>[];
      final scroll = ScrollController();
      await tester.pumpWidget(
        _app(
          _region(
            [_drag(log, axis: Axis.vertical)],
            child: ListView(
              key: ValueKey(rows),
              primary: false,
              physics: const ClampingScrollPhysics(),
              controller: scroll,
              children: [
                for (var i = 0; i < rows; i++) const SizedBox(height: 50),
              ],
            ),
          ),
        ),
      );
      final fingers = _Fingers(tester, const Offset(150, 100));
      await fingers.down();
      await fingers.moveBy(const Offset(0, -6), steps: 3);
      expect(scroll.offset, scrolled, reason: '$rows rows');
      await fingers.moveBy(const Offset(0, -20), steps: 4);
      await fingers.lift();
      expect(log.isNotEmpty, drags, reason: '$rows rows');
      await tester.pumpWidget(const SizedBox());
      scroll.dispose();
    }
  });

  testWidgets('a list that takes no pointer, inside a detector of its own, '
      'leaves the pan to the drag around it', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _app(
        _region(
          [_drag(log, axis: Axis.vertical)],
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            child: IgnorePointer(
              child: ListView(
                children: [
                  for (var i = 0; i < 40; i++) const SizedBox(height: 50),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final fingers = _Fingers(tester, const Offset(150, 100));
    await fingers.down();
    await fingers.moveBy(const Offset(0, -40), steps: 4);
    await fingers.lift();
    expect(log.first, startsWith('start'));
  });

  testWidgets('a pinch drags nothing, whatever it pans; one that comes '
      'after the drag has begun does not stop it', (tester) async {
    final log = <String>[];
    var scale = 1.0;
    await tester.pumpWidget(
      _app(
        GestureDetector(
          onScaleUpdate: (details) => scale = details.scale,
          child: _region([_drag(log, axis: null)]),
        ),
      ),
    );
    final pinch = _Fingers(tester, const Offset(150, 100));
    await pinch.down();
    await pinch.moveBy(const Offset(2, 1), scale: 1.03);
    await pinch.moveBy(const Offset(2, 1), scale: 1.1);
    await pinch.moveBy(const Offset(40, 0), scale: 1.4, steps: 4);
    await pinch.lift();
    expect(log, isEmpty);
    expect(scale, isNot(1.0), reason: 'the pinch is the detector around');

    final pan = _Fingers(tester, const Offset(150, 100));
    await pan.down();
    await pan.moveBy(const Offset(20, 0));
    await pan.moveBy(const Offset(10, 0), scale: 1.4);
    await pan.lift();
    expect(log, ['start 10,0', 'update 20,0', startsWith('end 20,0')]);
  });

  testWidgets('alone in the arena a pinch still drags nothing', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(_app(_region([_drag(log)])));
    final pinch = _Fingers(tester, const Offset(150, 100));
    await pinch.down();
    await pinch.moveBy(const Offset(4, 0), scale: 0.9);
    await pinch.moveBy(const Offset(40, 0), scale: 0.7, steps: 4);
    await pinch.lift();
    expect(log, isEmpty);
    final pan = _Fingers(tester, const Offset(150, 100));
    await pan.down();
    await pan.moveBy(const Offset(20, 0));
    await pan.lift();
    expect(log, isNotEmpty, reason: 'the next pan is a drag');
  });

  testWidgets('a region disabled or gone under a pan cancels its drag', (
    tester,
  ) async {
    final log = <String>[];
    final drag = [_drag(log)];
    Widget app({required bool enabled}) => _app(
      InputRegion(
        interactions: drag,
        enabled: enabled,
        child: const SizedBox(width: 300, height: 300),
      ),
    );
    await tester.pumpWidget(app(enabled: true));
    final fingers = _Fingers(tester, const Offset(150, 100));
    await fingers.down();
    await fingers.moveBy(const Offset(20, 0));
    await tester.pumpWidget(app(enabled: false));
    expect(log, ['start 10,0', 'cancel']);
    await fingers.moveBy(const Offset(20, 0));
    await fingers.lift();
    expect(log, hasLength(2));

    await tester.pumpWidget(app(enabled: true));
    final again = _Fingers(tester, const Offset(150, 100));
    await again.down();
    await again.moveBy(const Offset(20, 0));
    await tester.pumpWidget(const SizedBox());
    expect(log.last, 'cancel');
    await again.moveBy(const Offset(20, 0));
    await again.lift();
    expect(log, hasLength(4));
  });

  testWidgets('under random pans, pinches and interruptions every started '
      'drag ends once and the arena is left clean', (tester) async {
    for (var seed = 0; seed < 60; seed++) {
      final random = math.Random(seed);
      final log = <String>[];
      final outer = [_drag(log, name: 'o', axis: null)];
      final inner = [_drag(log, name: 'i')];
      var enabled = true;
      Widget app() => _app(
        _region(
          outer,
          child: ListView(
            children: [
              for (var i = 0; i < 4; i++)
                InputRegion(
                  interactions: i == 1 ? inner : const [],
                  enabled: enabled,
                  child: const SizedBox(height: 150),
                ),
            ],
          ),
        ),
      );
      await tester.pumpWidget(app());
      for (var g = 0; g < 4; g++) {
        final fingers = _Fingers(
          tester,
          Offset(20 + random.nextDouble() * 260, random.nextDouble() * 280),
        );
        await fingers.down();
        final moves = random.nextInt(8);
        for (var i = 0; i < moves; i++) {
          await fingers.moveBy(
            Offset(
              random.nextDouble() * 40 - 20,
              random.nextDouble() * 40 - 20,
            ),
            scale: random.nextInt(8) == 0 ? 1.2 : 1,
          );
          if (random.nextInt(10) == 0) {
            enabled = !enabled;
            await tester.pumpWidget(app());
          }
        }
        await fingers.lift();
        enabled = true;
        await tester.pumpWidget(app());
        for (final name in ['o', 'i']) {
          final mine = log.where((l) => l.startsWith(name)).toList();
          final starts = mine.where((l) => l.contains('start')).length;
          final ends = mine
              .where((l) => l.contains('end') || l.contains('cancel'))
              .length;
          expect(ends, starts, reason: 'seed $seed: $log');
        }
      }
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
    }
  });
}
