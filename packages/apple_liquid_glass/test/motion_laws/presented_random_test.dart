// What comes and goes, asked for it again and again in the middle of what went
// before, with a back gesture, a finger and a switch of Reduce Motion between:
// it ends where it was asked to last, at rest, and does as it is asked after.
import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion_laws/alert_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/date_picker_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/full_screen_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_values.dart';
import 'package:apple_liquid_glass/src/motion_laws/navigation_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/popover_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_layout.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/zoom_page_motion.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/walk_from.dart';

const _seeds = int.fromEnvironment('SEEDS', defaultValue: 300);

const _source = SourceGeometry(rect: Rect.fromLTWH(20, 100, 120, 120));

final Map<String, Presented Function(MotionClock clock)> _laws = {
  'a sliding page': (clock) => PageSlideMotion(clock: clock),
  'a page on springs of the app': (clock) => PageSlideMotion(
    openAnimation: Spring.bouncy,
    closeAnimation: Spring.smooth,
    fadesUnderReduceMotion: true,
    clock: clock,
  ),
  'a zooming page': (clock) => ZoomPageMotion(
    page: Offset.zero & const Size(402, 874),
    clock: clock,
  ),
  'a page out of its source': (clock) => ZoomPageMotion(
    page: Offset.zero & const Size(402, 874),
    clock: clock,
  )..sourceMoved(0, _source),
  'a popover': (clock) => PopoverMotion(clock: clock),
  'a menu': (clock) => MenuMotion(
    source: MenuSource(const Rect.fromLTWH(151, 300, 100, 44)),
    bounds: const Size(402, 874),
    itemCount: 4,
    clock: clock,
  ),
  'an alert': (clock) => AlertMotion(clock: clock),
  'a full screen page': (clock) => FullScreenMotion(height: 874, clock: clock),
  'a date picker': (clock) => DatePickerMotion(clock: clock),
  'a sheet out of its source': (clock) =>
      _sheet(clock)..sourceMoved(0, _source),
  'a sheet': _sheet,
};

SheetMotion _sheet(MotionClock clock) {
  const detents = [GlassSheetDetent.medium, GlassSheetDetent.large];
  return SheetMotion.presented(clock: clock)..layout(
    0,
    SheetLayout(
      size: const Size(402, 874),
      detents: detents,
      selected: detents.first,
      padding: const EdgeInsets.only(top: 62, bottom: 34),
    ),
  );
}

String? _walk(Presented Function(MotionClock clock) law, int seed) {
  final random = math.Random(seed);
  final clock = ManualMotionClock(frameRate: 60);
  final all = [law(clock)];
  MotionTraits traits() => switch (random.nextInt(3)) {
    0 => const MotionTraits(),
    1 => const MotionTraits(reduceMotion: true),
    _ => const MotionTraits(
      reduceMotion: true,
      prefersCrossFade: true,
    ),
  };
  all.last.traits = traits();
  final events = <String>[];
  var t = 0.0;
  void frames(int count) {
    for (var i = 0; i < count; i++) {
      t += 1 / 60;
      for (final motion in all) {
        motion.advance(t);
      }
    }
  }

  void start() {
    for (final page in all.whereType<PageMotion>()) {
      if (page.awaitsStart) page.start(t);
    }
  }

  // As its shell does: a page or a sheet that comes back is another one, a
  // page from where the one that still leaves has it, and the first frame
  // after it shows starts it.
  void open() {
    events.add('open at ${t.toStringAsFixed(2)}');
    final last = all.last;
    if (last is PageMotion || last is SheetMotion) {
      if (all.length > 1 || events.any((event) => event.startsWith('leave'))) {
        all.add(law(clock)..traits = last.traits);
      }
    }
    final motion = all.last..open(t);
    if ((last, motion)
        case (
          final PageSlideMotion leaving,
          final PageSlideMotion page,
        )
        when !identical(leaving, page)) {
      page.goOnFrom(leaving, t);
    }
    if (random.nextInt(4) == 0) return;
    frames(1);
    start();
  }

  void leave() {
    events.add('leave at ${t.toStringAsFixed(2)}');
    all.last.leave(t);
  }

  String? ends(PresenceStatus status) {
    start();
    frames(480);
    for (final motion in all) {
      final end = identical(motion, all.last) ? status : PresenceStatus.hidden;
      if (motion.presence != end || !motion.isSettled) {
        return 'seed $seed: ${motion.presence.name}, not ${end.name}'
            '${motion.isSettled ? '' : ', and moves'}: ${events.join(', ')}';
      }
    }
    return null;
  }

  var shown = true;
  open();
  for (var n = 0; n < 10; n++) {
    switch (random.nextInt(7)) {
      case 0 || 1:
        shown = !shown;
        shown ? open() : leave();
      case 2:
        final now = traits();
        for (final motion in all) {
          motion.traits = now;
        }
        events.add('$now at ${t.toStringAsFixed(2)}');
      case 3 when shown:
        start();
        if (all.last case final PredictiveBack back) {
          events.add('back at ${t.toStringAsFixed(2)}');
          back.backStarted(t);
          for (var i = 1; i <= 6; i++) {
            frames(1);
            back.backMoved(t, i * 0.06);
          }
          final commits = random.nextBool();
          back.backEnded(t, commits: commits, velocity: 1);
          if (commits) {
            shown = false;
            leave();
          }
        }
      case 4 when shown:
        start();
        if (all.last case final ZoomPageMotion page when page.takesDrag) {
          events.add('finger at ${t.toStringAsFixed(2)}');
          const from = Offset(200, 300);
          page.dragStart(t, from);
          for (var i = 1; i <= 6; i++) {
            frames(1);
            page.dragUpdate(t, from + Offset(0, i * 20));
          }
          final fast = random.nextBool() ? 2000.0 : 0.0;
          if (page.dragEnd(t, velocity: Offset(0, fast))) {
            shown = false;
            leave();
          } else {
            page.stay(t);
          }
        }
      case _:
        frames(random.nextInt(30));
    }
  }
  if (ends(shown ? .shown : .hidden) case final wrong?) return wrong;
  shown ? leave() : open();
  return ends(shown ? .hidden : .shown);
}

void main() {
  for (final MapEntry(key: name, value: law) in _laws.entries) {
    test('$name ends where it was asked to last', () {
      final wrong = [
        for (var seed = walkFrom; seed < walkFrom + _seeds; seed++)
          ?_walk(law, seed),
      ];
      expect(wrong.take(3), isEmpty, reason: '${wrong.length} of $_seeds');
    });
  }
}
