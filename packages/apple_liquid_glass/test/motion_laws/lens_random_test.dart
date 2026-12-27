// A lens under random fingers, selections and layouts, each in the middle of
// what went before: it never jumps but where its control does, and stays up
// while a finger holds it.
import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion_laws/lens_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/lens_tuning.dart';
import 'package:apple_liquid_glass/src/motion_laws/lens_values.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/walk_from.dart';

const _seeds = int.fromEnvironment('SEEDS', defaultValue: 300);

const _step = 1 / 240;

List<String> _jumps(int seed) {
  final random = math.Random(seed);
  final tuning = random.nextBool() ? LensTuning.segmented : LensTuning.tabBar;
  // Under Reduce Motion a lens that does not travel is in its place at once.
  final reduced =
      random.nextInt(4) == 0 &&
      !tuning.travelSpring.resolve(reduceMotion: true).isImmediate;
  final count = 2 + random.nextInt(4);
  var at = 0.0;
  var width = 60 + random.nextDouble() * 60;
  var pitch = width - (random.nextBool() ? 0 : 8);
  List<LensSlot> slots() => [
    for (var i = 0; i < count; i++)
      LensSlot(center: at + width / 2 + pitch * i, width: width),
  ];
  final lens = LensMotionInternal.create(
    tuning: tuning,
    clock: ManualMotionClock(),
    slots: slots(),
    selected: random.nextInt(count),
    height: 40,
  )..traits = MotionTraits(reduceMotion: reduced);
  final events = <String>[];
  final jumps = <String>[];
  var t = 0.0;
  var finger = false;
  var x = 0.0;
  // Since when a finger has held the lens.
  double? held;
  (double, double, double) seen() => (lens.center, lens.size.width, lens.lift);
  var before = seen();
  // [low] to [high]: how far the slots themselves have just moved.
  void look({double low = 0, double high = 0, double wider = 0}) {
    final now = seen();
    void jump(String how) => jumps.add(
      'seed $seed${reduced ? ' under Reduce Motion' : ''}, '
      '${t.toStringAsFixed(3)}: $how, ${events.join(', ')}',
    );
    final moved = now.$1 - before.$1;
    // A travel over every slot is at its fastest some 30 of them a second.
    final room = 4 + count * pitch * 0.12;
    if (moved < low - room || moved > high + room) jump('moved $moved');
    if ((now.$2 - before.$2 - wider).abs() > 4) {
      jump('width ${before.$2} to ${now.$2}');
    }
    if ((now.$3 - before.$3).abs() > 0.2) {
      jump('lift ${before.$3} to ${now.$3}');
    }
    if (held case final since? when !reduced && t - since > 0.4) {
      if (now.$3 < 0.9) jump('lift ${now.$3} under a finger');
    }
    before = now;
  }

  for (var n = 0; n < 12; n++) {
    var low = 0.0;
    var high = 0.0;
    var wider = 0.0;
    void say(String event) => events.add('$event at ${t.toStringAsFixed(3)}');
    switch (random.nextInt(6)) {
      case 0 when !finger:
        x = at + random.nextDouble() * pitch * count;
        say('down ${x.toStringAsFixed(0)}');
        if (tuning.selectsOnPointerDown || lens.slotAt(x) == lens.selected) {
          held = t;
        }
        lens.pointerDown(t, x);
        finger = true;
      case 1 when finger:
        say('up');
        lens.pointerUp(t, x);
        finger = false;
        held = null;
      case 2 when finger:
        say('cancel');
        lens.pointerCancel(t);
        finger = false;
        held = null;
      case 3 when !finger:
        final index = random.nextInt(count);
        say('select $index');
        lens.select(t, index);
      case 4 when !finger:
        // The bar moves in its box, or its tabs take another width.
        final was = slots();
        at += random.nextInt(3) == 0 ? 0 : random.nextDouble() * 80 - 40;
        final change = random.nextBool() ? 0.0 : random.nextDouble() * 20 - 10;
        width += change;
        pitch += change;
        final to = slots();
        final animated = random.nextInt(3) == 0;
        say(
          'slots to ${to.first.center} by $pitch${animated ? ' animated' : ''}',
        );
        lens.reslot(
          t,
          to,
          lens.selected,
          animation: animated ? Spring.smooth : null,
        );
        if (!animated) {
          wider = change;
          final moves = [
            for (var i = 0; i < count; i++) to[i].center - was[i].center,
          ];
          low = moves.reduce(math.min);
          high = moves.reduce(math.max);
        }
      case _:
    }
    look(low: low, high: high, wider: wider);
    final steps = 1 + random.nextInt(random.nextBool() ? 12 : 90);
    for (var i = 0; i < steps; i++) {
      t += _step;
      if (finger && random.nextBool()) {
        x += random.nextDouble() * 12 - 6;
        lens.pointerMove(t, x);
      }
      lens.advance(t);
      look();
    }
  }
  return jumps;
}

void main() {
  test('a lens never jumps but where its control does, and stays up under a '
      'finger', () {
    final jumps = [
      for (var seed = walkFrom; seed < walkFrom + _seeds; seed++)
        ..._jumps(seed),
    ];
    expect(jumps, isEmpty, reason: jumps.join('\n'));
  });
}
