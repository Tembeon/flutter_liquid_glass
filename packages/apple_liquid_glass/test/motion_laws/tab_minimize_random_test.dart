// A bar that minimizes under random scrolls, searches, accessories, fingers
// and behaviors, each in the middle of what went before: nothing it draws
// jumps.
import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion_laws/tab_minimize.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/walk_from.dart';

const _seeds = int.fromEnvironment('SEEDS', defaultValue: 400);

const _step = 1 / 240;

List<String> _jumps(int seed) {
  final random = math.Random(seed);
  final reduced = random.nextInt(4) == 0;
  final motion = TabBarMinimizeMotion(clock: ManualMotionClock())
    ..traits = MotionTraits(reduceMotion: reduced);
  final away = motion.scrollAway..last = 0;
  final events = <String>[];
  final jumps = <String>[];
  var t = 0.0;
  var offset = 0.0;
  var scrolls = false;
  Map<String, double> seen() => {
    'the bar': motion.morph,
    'the hint': motion.hint,
    'the search circle': motion.searchCircleMorph,
    // Where cross-fades are preferred it takes its place at once, as UIKit's.
    if (!motion.crossFades) ...{
      'the accessory along': motion.accessoryX,
      'the accessory up': motion.accessoryY,
    },
    'the accessory': motion.accessoryShown,
    'the press': motion.press,
  };
  var before = seen();
  void look() {
    final now = seen();
    for (final MapEntry(key: what, :value) in now.entries) {
      if ((value - before[what]!).abs() > 0.12) {
        jumps.add(
          'seed $seed${reduced ? ' under Reduce Motion' : ''}, '
          '${t.toStringAsFixed(3)}: $what from ${before[what]} to $value, '
          '${events.join(', ')}',
        );
      }
    }
    before = now;
  }

  for (var n = 0; n < 14; n++) {
    void say(String event) => events.add('$event at ${t.toStringAsFixed(3)}');
    switch (random.nextInt(9)) {
      case 0 when !scrolls:
        say('drag');
        away.beginDrag();
        scrolls = true;
      case 1 when scrolls:
        final glides = random.nextBool();
        say('lets go${glides ? ' in a glide' : ''}');
        motion.advance(t);
        away.endDrag(decelerates: glides);
        if (glides) away.endDeceleration();
        scrolls = false;
      case 2:
        final open = !motion.searching;
        say(open ? 'search' : 'search closes');
        motion.setSearching(t, searching: open);
      case 3:
        final minimized = random.nextBool();
        say(minimized ? 'minimize' : 'expand');
        motion.setMinimized(t, minimized: minimized);
      case 4:
        final shown = random.nextBool();
        say(shown ? 'accessory' : 'no accessory');
        motion.showAccessory(t, shown: shown, animated: true);
      case 5 when !motion.pressed:
        say('down');
        motion.pressDown(t, 20);
      case 6 when motion.pressed:
        switch (random.nextInt(3)) {
          case 0:
            say('up');
            motion.pressUp(t);
          case 1:
            say('cancel');
            motion.pressCancel(t);
          case _:
            say('along');
            motion.pressMove(t, 60);
        }
      case 7:
        final behavior = GlassTabBarMinimizeBehavior
            .values[random.nextInt(GlassTabBarMinimizeBehavior.values.length)];
        say(behavior.name);
        motion.setBehavior(t, behavior);
      case _:
        say('to the top');
        motion.advance(t);
        away.scrollToTop();
    }
    look();
    final speed = random.nextDouble() * 12 - 4;
    final steps = 1 + random.nextInt(random.nextBool() ? 12 : 120);
    for (var i = 0; i < steps; i++) {
      t += _step;
      motion.advance(t);
      if (scrolls) {
        offset = (offset + speed).clamp(0.0, 2000.0);
        away.scroll(offset, min: 0, max: 2000, tracking: true);
      }
      look();
    }
  }
  t += 6;
  motion.advance(t);
  if (motion.searchCircleMorph.round() != (motion.minimized ? 1 : 0)) {
    jumps.add('seed $seed: the search circle ends elsewhere, $events');
  }
  if (motion.morph.round() != (motion.collapsed ? 1 : 0)) {
    jumps.add('seed $seed: the bar ends elsewhere, $events');
  }
  return jumps;
}

void main() {
  test('nothing of a bar that minimizes jumps', () {
    final jumps = [
      for (var seed = walkFrom; seed < walkFrom + _seeds; seed++)
        ..._jumps(seed),
    ];
    expect(jumps, isEmpty, reason: jumps.join('\n'));
  });
}
