import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion_laws/date_picker_motion.dart';
import 'package:flutter_test/flutter_test.dart';

const double _width = 320;

class _Calendar() {
  this {
    motion.onTurn = (direction) {
      month += direction;
      return true;
    };
  }

  final ManualMotionClock clock = ManualMotionClock();
  late final DatePickerCalendarMotion motion = DatePickerCalendarMotion(
    clock: clock,
  );
  int month = 0;

  double get now => clock.now;

  void run(double seconds) {
    for (final end = now + seconds; now < end;) {
      clock.advanceTo(now + 1 / 120);
      motion.advance(now);
      expect(motion.page, inInclusiveRange(-0.1, 1.1));
    }
  }
}

// A calendar's month turns by its arrows and under a finger, at once.
void main() {
  test('turns asked for wait while a finger drags the grid, and run once its '
      'page is in place', () {
    for (final (velocity, dragged) in [(0.0, 0), (900.0, 1)]) {
      final calendar = _Calendar();
      final motion = calendar.motion
        ..turnPage(0, 1)
        ..turnPage(0, 1)
        ..turnPage(0, 1);
      expect(calendar.month, 1);
      calendar.run(0.1);
      for (var i = 1; i <= 40; i++) {
        motion.dragPage(calendar.now, 2.0 * i, width: _width);
        calendar.run(1 / 120);
      }
      expect(calendar.month, 2, reason: "the finger's month alone turned in");
      expect(motion.page, closeTo(80 / _width, 1e-9));
      motion.releasePage(calendar.now, velocity, width: _width);
      calendar.run(3);
      expect(calendar.month, 3 + dragged);
      expect(motion.page, 1);
    }
  });

  test('an arrow tapped under a dragging finger turns after it lets go', () {
    final calendar = _Calendar();
    calendar.motion
      ..dragPage(0, -100, width: _width)
      ..turnPage(0, -1);
    calendar.run(1);
    expect(calendar.month, -1);
    calendar.motion.releasePage(calendar.now, 0, width: _width);
    calendar.run(3);
    expect(calendar.month, -1, reason: 'the drag turned back, the tap turned');
    expect(calendar.motion.page, 1);
  });

  // Scrolls by each of [steps], [apart] seconds from one to the next.
  void scroll(_Calendar calendar, Iterable<double> steps, {double? apart}) {
    for (final step in steps) {
      calendar.motion.scrollPages(calendar.now, step, width: _width);
      calendar.run(apart ?? 1 / 60);
    }
  }

  test('steps of a wheel close to each other are one scroll: the month nearest '
      'to where they add up to, the next one at least', () {
    for (final (steps, months) in [
      ([120.0], 1),
      ([for (var i = 0; i < 10; i++) 5.0], 1),
      ([for (var i = 0; i < 30; i++) 15.0], 1),
      ([for (var i = 0; i < 40; i++) 15.0], 2),
      ([for (var i = 0; i < 40; i++) -15.0], -2),
      ([1.0, 2.0, 1.0], 0),
    ]) {
      final calendar = _Calendar();
      scroll(calendar, steps);
      calendar.run(2);
      expect(calendar.month, months, reason: '$steps');
      expect(calendar.motion.page, 1);
    }
  });

  test('a scroll after a pause, and one back, turn a month of their own', () {
    final calendar = _Calendar();
    scroll(calendar, [40, 40], apart: 0.2);
    calendar.run(2);
    expect(calendar.month, 2);
    scroll(calendar, [40, 40, -40, -40]);
    calendar.run(2);
    expect(calendar.month, 2);
  });

  test('in any order of taps and drags it comes to rest on a whole page, '
      'turned once for each tap and each page let through', () {
    for (var seed = 0; seed < 150; seed++) {
      final random = math.Random(seed);
      final calendar = _Calendar();
      final motion = calendar.motion;
      var taps = 0;
      var pages = 0;
      var swiped = false;
      for (var k = 0; k < 12; k++) {
        if (random.nextBool()) {
          final direction = random.nextBool() ? 1 : -1;
          taps += direction;
          motion.turnPage(calendar.now, direction);
        } else {
          // A drag that catches a swiped page goes on from there, no page of
          // its own (date_picker_replay_test).
          if (swiped) calendar.run(1);
          swiped = true;
          final way = random.nextBool() ? 1.0 : -1.0;
          final reach = random.nextDouble() * 1.1 * _width;
          for (var i = 1; i <= 5; i++) {
            motion.dragPage(calendar.now, way * reach * i / 5, width: _width);
            calendar.run(1 / 120);
            if (random.nextInt(8) == 0) {
              taps++;
              motion.turnPage(calendar.now, 1);
            }
          }
          // Let go with a flick on, a flick back or at rest.
          final flick = random.nextInt(3) - 1;
          motion.releasePage(calendar.now, way * flick * 600, width: _width);
          final turns = flick == 0 ? reach > _width / 2 : flick > 0;
          if (turns) pages += way.toInt();
        }
        calendar.run(random.nextDouble() * 0.5);
      }
      calendar.run(10);
      expect(motion.page, 1, reason: 'seed $seed');
      expect(motion.pageDragged, isFalse, reason: 'seed $seed');
      expect(calendar.month, taps + pages, reason: 'seed $seed');
    }
  });

  test('a page a finger holds or lets go back tells the month it goes back '
      'to', () {
    for (final way in [1, -1]) {
      final calendar = _Calendar();
      final motion = calendar.motion;
      int settled() => calendar.month + motion.turnsBack;

      motion.turnPage(0, way);
      expect((calendar.month, settled()), (way, way));
      calendar.run(1);

      motion.dragPage(calendar.now, way * 60, width: _width);
      expect((calendar.month, settled()), (2 * way, way));
      motion.releasePage(calendar.now, 0, width: _width);
      calendar.run(0.1);
      expect((calendar.month, settled()), (2 * way, way));
      calendar.run(3);
      expect((calendar.month, settled()), (way, way));

      motion
        ..dragPage(calendar.now, way * 60, width: _width)
        ..releasePage(calendar.now, way * 900, width: _width);
      expect((calendar.month, settled()), (2 * way, 2 * way));
    }
  });
}
