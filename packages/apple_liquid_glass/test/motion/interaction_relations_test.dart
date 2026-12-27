import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/input.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/inputs.dart';

// A touch of a script: when its finger lands and lifts, and whether it
// strays off its tap on the way.
typedef _Touch = ({double down, double up, bool strays});

List<_Touch> _script(math.Random random) {
  final touches = <_Touch>[];
  var t = 0.0;
  for (var i = 0; i < 12; i++) {
    t += 0.02 + random.nextDouble() * 0.6;
    final up = t + 0.02 + random.nextDouble() * 0.1;
    touches.add((down: t, up: up, strays: random.nextInt(5) == 0));
    t = up;
  }
  return touches;
}

void main() {
  test('a double tap over a tap, use after use: two taps in time are one '
      'double, any other tap is a tap, and none is lost', () {
    const interval = 0.3;
    for (var seed = 0; seed < 200; seed++) {
      final touches = _script(math.Random(seed));

      final expected = <String>[];
      double? waits;
      for (final touch in touches) {
        final waiting = waits;
        if (waiting != null && touch.down >= waiting + interval) {
          expected.add('tap $waiting');
          waits = null;
        }
        if (waits case final first?) {
          expected.add(touch.strays ? 'tap $first' : 'double ${touch.up}');
          waits = null;
        } else if (!touch.strays) {
          waits = touch.up;
        }
      }
      if (waits != null) expected.add('tap $waits');

      final heard = <String>[];
      final session = InteractionSession([
        TapInteraction(
          count: 2,
          interval: interval,
          onTap: (t, _) => heard.add('double $t'),
        ).exclusively(TapInteraction(onTap: (t, _) => heard.add('tap $t'))),
      ]);
      for (final touch in touches) {
        session.advance(touch.down);
        session.handle(pointerDown(touch.down, regionCenter));
        if (touch.strays) {
          session.handle(
            pointerMove(
              (touch.down + touch.up) / 2,
              regionCenter + const Offset(200, 0),
            ),
          );
        }
        session.handle(pointerUp(touch.up, regionCenter));
      }
      session.advance(touches.last.up + 1);
      expect(heard, expected, reason: 'seed $seed: $touches');
      expect(session.isIdle, isTrue);
    }
  });

  test('taps here and there: a tap far from the one before it starts over, '
      'and what waited for the one before is told that it came alone', () {
    const interval = 0.3;
    const far = Offset(90, 20);
    for (var seed = 0; seed < 300; seed++) {
      final random = math.Random(seed);
      final touches = [
        for (final touch in _script(random))
          (touch: touch, at: random.nextBool() ? regionCenter : far),
      ];
      for (final counts in [
        [2, 1],
        [3, 1],
        [3, 2, 1],
      ]) {
        // A run of taps in time and place is the longest gesture it fills;
        // what is left of it is the next.
        final expected = <String>[];
        var run = <double>[];
        void close() {
          for (final count in counts) {
            while (run.length >= count) {
              expected.add('$count ${run[count - 1]}');
              run = run.sublist(count);
            }
          }
        }

        Offset? place;
        for (final (:touch, :at) in touches) {
          if (run.isNotEmpty &&
              (touch.down >= run.last + interval || at != place)) {
            close();
          }
          if (run.isEmpty) place = at;
          if (touch.strays) {
            close();
          } else {
            run.add(touch.up);
            if (run.length == counts.first) close();
          }
        }
        close();

        for (final fromTheLongest in [true, false]) {
          final heard = <String>[];
          final taps = <Interaction>[
            for (final count in counts)
              TapInteraction(
                count: count,
                interval: interval,
                onTap: (t, _) => heard.add('$count $t'),
              ),
          ];
          final session = InteractionSession([
            if (fromTheLongest)
              taps.reduce((a, b) => a.exclusively(b))
            else
              taps.reversed.reduce((b, a) => a.exclusively(b)),
          ]);
          for (final (:touch, :at) in touches) {
            session.advance(touch.down);
            session.handle(pointerDown(touch.down, at));
            if (touch.strays) {
              session.handle(
                pointerMove(
                  (touch.down + touch.up) / 2,
                  at + const Offset(200, 0),
                ),
              );
            }
            session.handle(pointerUp(touch.up, at));
          }
          session.advance(touches.last.touch.up + 1);
          final reason = 'seed $seed, taps of $counts: $touches';
          expect(heard, expected, reason: reason);
          expect(session.isIdle, isTrue, reason: reason);
        }
      }
    }
  });

  test('a tap and then a drag from the same place: the tap is told, and the '
      'drag is free for a scroll view', () {
    final heard = <String>[];
    final session = InteractionSession([
      TapInteraction(
        count: 2,
        onTap: (_, _) => heard.add('two'),
      ).exclusively(TapInteraction(onTap: (_, _) => heard.add('one'))),
    ]);
    session.handle(pointerDown(0, regionCenter));
    session.handle(pointerUp(0.05, regionCenter));
    session.handle(pointerDown(0.15, regionCenter));
    final output = session.handle(
      pointerMove(0.2, regionCenter + const Offset(0, 40)),
    );
    expect(heard, ['one']);
    expect(output.disposition, GestureDisposition.rejected);
  });

  test('a hold hands its finger on to a drag, touch after touch: the drag '
      'counts from where the finger was at the hold', () {
    final heard = <String>[];
    final session = InteractionSession([
      LongPressInteraction(
        onStart: (t) => heard.add('hold'),
        onCommit: (t) => heard.add('let go'),
        onCancel: (t) => heard.add('hold cancelled'),
      ).sequenced(
        DragInteraction(
          onStart: (details) => heard.add('drag ${details.translation.dx}'),
          onEnd: (details) => heard.add('dropped'),
          onCancel: (t) => heard.add('drag cancelled'),
        ),
      ),
    ]);
    const start = Offset(10, 20);
    var t = 0.0;
    for (final (held, cancelled) in [
      (true, false),
      (false, false),
      (true, true),
      (true, false),
    ]) {
      heard.clear();
      session.handle(pointerDown(t, start));
      session.handle(pointerMove(t + 0.1, start + const Offset(4, 0)));
      if (held) session.advance(t + 0.6);
      // Short of the hold, the travel ends it.
      final moves = held ? 0.7 : 0.3;
      session.handle(pointerMove(t + moves, start + const Offset(34, 0)));
      if (cancelled) {
        session.handle(
          PointerCancelInput(
            time: t + 0.8,
            pointer: 1,
            reason: PointerCancelReason.taken,
          ),
        );
      } else {
        session.handle(pointerUp(t + 0.8, start + const Offset(34, 0)));
      }
      expect(heard, [
        if (held) ...[
          'hold',
          // 30 points from where the hold left the finger, less the slop.
          'drag 20.0',
          if (cancelled) ...['hold cancelled', 'drag cancelled'],
          if (!cancelled) ...['let go', 'dropped'],
        ],
      ]);
      expect(session.isIdle, isTrue);
      t += 1;
    }
  });

  test('a pair is pressed and dragged while either of the two is', () {
    for (final pair in [
      (Interaction a, Interaction b) => a.exclusively(b),
      (Interaction a, Interaction b) => a.sequenced(b),
    ]) {
      for (final (pressed, dragged) in [
        (false, false),
        (true, false),
        (false, true),
        (true, true),
      ]) {
        final state = _State(pressed: pressed, dragged: dragged);
        final still = _State();
        for (final both in [pair(state, still), pair(still, state)]) {
          expect(both.pressed, pressed);
          expect(both.dragged, dragged);
        }
      }
    }
  });
}

final class _State({
  @override final bool pressed = false,
  @override final bool dragged = false,
}) extends Interaction {
  @override
  InteractionUpdate handle(InteractionInput input) => InteractionUpdate.none;
}
