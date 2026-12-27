import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion_laws/alert_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_frames.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_transition.dart';
import 'package:apple_liquid_glass/src/motion_laws/date_picker_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/full_screen_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/glass_press_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/lens_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/lens_values.dart';
import 'package:apple_liquid_glass/src/motion_laws/list_highlight.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_values.dart';
import 'package:apple_liquid_glass/src/motion_laws/navigation_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/page_control_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/popover_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/progress_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/refresh_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/scroll_indicator_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/search_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/search_tab_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_layout.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/slider_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/swipe_actions_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/switch_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/tab_circle_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/tab_minimize.dart';
import 'package:apple_liquid_glass/src/motion_laws/tab_sidebar_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/touch_glow.dart';
import 'package:apple_liquid_glass/src/motion_laws/zoom_page_motion.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_content.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_entries.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../menu/menu_stage.dart' show MenuCards;
import 'support/bar_capsules.dart';

typedef _Command = void Function(double t);

/// A motion under test: what may happen to it, how every finger leaves it,
/// and what it shows at rest beside what its state says.
typedef _Subject = ({
  Motion motion,
  Map<String, _Command> commands,
  _Command letGo,
  Map<String, (double, double)> Function() rest,
});

const _seeds = 150;

double _flag(bool value) => value ? 1 : 0;

(double, double) _presence(Presented motion, {required bool shown}) => (
  motion.presence.index.toDouble(),
  (shown ? PresenceStatus.shown : PresenceStatus.hidden).index.toDouble(),
);

// Whatever fingers, taps and code ask of a motion, in any order and in the
// middle of anything, it settles showing the state it says it is in: no
// command leaves a part behind, lifted, half way or out of place. A motion is
// [framed] when some commands of its walk come with a frame alone: one its host
// gives as it lays out, or one that looks at the motion first.
void _settlesOnItsState(
  String name,
  _Subject Function(MotionClock clock, math.Random random) make, {
  bool framed = false,
}) {
  _framesDoNotCount(name, make, framed: framed);
  test('$name settles showing its state, whatever is asked of it', () {
    for (var seed = 0; seed < _seeds; seed++) {
      final random = math.Random(seed);
      final rate = const [60.0, 90.0, 120.0][seed % 3];
      final clock = ManualMotionClock(frameRate: rate);
      final (:motion, :commands, :letGo, :rest) = make(clock, random);
      void run(double seconds) {
        for (final end = clock.now + seconds; clock.now < end - 1e-9;) {
          clock.advanceTo(math.min(end, clock.now + 1 / rate));
          motion.advance(clock.now);
        }
      }

      final log = StringBuffer('seed $seed:');
      final names = commands.keys.toList();
      for (var k = 0; k < 14; k++) {
        // In pairs: one right after another, then some of the motion between.
        run((1 + random.nextInt(k.isEven ? 6 : 40)) / 60);
        final command = names[random.nextInt(names.length)];
        log.write(' $command@${clock.now.toStringAsFixed(3)}');
        commands[command]!(clock.now);
      }
      letGo(clock.now);
      run(8);
      expect(motion.isSettled, isTrue, reason: '$log');
      rest().forEach((part, values) {
        final (shown, said) = values;
        expect(shown, closeTo(said, 0.1), reason: '$part of $log');
      });
    }
  });
}

/// The times of the frames after one time up to another, the last included.
typedef _Frames = Iterable<double> Function(
  double from,
  double to,
  math.Random random,
);

_Frames _steady(double rate) => (from, to, random) sync* {
  for (var k = (from * rate).floor() + 1; k / rate < to; k++) {
    yield k / rate;
  }
  yield to;
};

final Map<String, _Frames> _schedules = {
  'at 60 Hz': _steady(60),
  'at 60 Hz, the commands between frames': _steady(60),
  'at 90 Hz': _steady(90),
  'uneven, some twice': (from, to, random) sync* {
    var t = from;
    while (true) {
      t += switch (random.nextInt(5)) {
        0 => 0,
        1 => 0.001,
        2 => 0.25 * random.nextDouble(),
        _ => 1 / 120,
      };
      if (t >= to) break;
      yield t;
    }
    yield to;
    yield to;
  },
  'none between the commands, as in an app that was away': (from, to, _) => [
    to,
  ],
};

// A motion is a function of its commands: what it shows at any time is the
// same however many frames were drawn on the way, one that comes twice and
// seconds without any among them. What a part is declared to rest at is settled
// in a frame, so it may differ by less than shows: by hundredths of a point, or
// thousandths of a share.
void _framesDoNotCount(
  String name,
  _Subject Function(MotionClock clock, math.Random random) make, {
  required bool framed,
}) => test('$name shows the same whatever frames it is drawn in', () {
  for (var seed = 0; seed < _seeds; seed++) {
    // With [between] a command comes between two frames, as a touch does: the
    // motion has not been told of its time.
    List<Map<String, double>> run(
      _Frames frames,
      StringBuffer log, {
      bool between = false,
    }) {
      final script = math.Random(seed);
      final uneven = math.Random(seed + 1);
      final clock = ManualMotionClock();
      final (:motion, :commands, :letGo, :rest) = make(
        clock,
        math.Random(seed),
      );
      final names = commands.keys.toList();
      final seen = <Map<String, double>>[];
      void look() => seen.add({
        for (final MapEntry(:key, value: (shown, _)) in rest().entries)
          key: shown,
      });
      void runTo(double end) {
        for (final t in frames(clock.now, end, uneven)) {
          clock.advanceTo(t);
          if (t < end || !between) motion.advance(t);
        }
      }

      for (var k = 0; k < 14; k++) {
        final wait = script.nextInt(8) == 0
            ? 3 * script.nextDouble()
            : 0.3 * script.nextDouble();
        runTo(clock.now + wait);
        final command = names[script.nextInt(names.length)];
        log.write(' $command@${clock.now.toStringAsFixed(3)}');
        commands[command]!(clock.now);
        motion.advance(clock.now);
        look();
      }
      letGo(clock.now);
      for (final wait in [0.1, 8]) {
        runTo(clock.now + wait);
        motion.advance(clock.now);
        look();
      }
      return seen;
    }

    final log = StringBuffer('seed $seed:');
    final expected = run(_steady(120), log);
    for (final MapEntry(key: how, value: frames) in _schedules.entries) {
      final between = how == 'at 60 Hz, the commands between frames';
      if (between && framed) continue;
      final seen = run(frames, StringBuffer(), between: between);
      for (final (i, state) in expected.indexed) {
        final at = 'after ${i + 1} commands of $log, frames $how';
        expect(seen[i].keys, state.keys, reason: at);
        state.forEach((part, value) {
          // A status turns in the frame that sees it.
          if (part == 'presence' && i < expected.length - 1) return;
          final unseen = value.abs() > 2 ? 0.05 : 0.007;
          expect(seen[i][part], closeTo(value, unseen), reason: '$part $at');
        });
      }
    }
  }
});

void main() {
  _settlesOnItsState('a switch', (clock, random) {
    final motion = SwitchMotion(value: false, clock: clock);
    double x() => random.nextDouble() * 100 - 30;
    return (
      motion: motion,
      commands: {
        'down': (t) => motion.pointerDown(t, 10),
        'move': (t) => motion.pointerMove(t, x()),
        'up': (t) => motion.pointerUp(t, x()),
        'cancel': motion.pointerCancel,
        'set': (t) => motion.setValue(t, value: random.nextBool()),
      },
      letGo: motion.pointerCancel,
      rest: () => {
        'thumb': (motion.thumb, motion.value ? motion.travel : 0),
        'color': (motion.color, _flag(motion.value)),
        'lift': (motion.lens.progress(motion.now), 0),
        'stretch': (motion.lens.scaleX(motion.now), 1),
      },
    );
  });

  for (final (name, make) in [
    ("a tab bar's lens", LensMotion.tabBar),
    ("a segmented control's lens", LensMotion.segmented),
  ]) {
    _settlesOnItsState(name, (clock, random) {
      List<LensSlot> slots(int count) => [
        for (var i = 0; i < count; i++)
          LensSlot(center: 40.0 + 80 * i, width: 76.0 + i),
      ];
      final motion = make(
        slots: slots(4),
        selected: 1,
        height: 54,
        clock: clock,
      );
      double x() => random.nextDouble() * 400 - 40;
      int index() => random.nextInt(motion.slots.length);
      return (
        motion: motion,
        commands: {
          'down': (t) => motion.pointerDown(t, x()),
          'move': (t) => motion.pointerMove(t, x()),
          'up': (t) => motion.pointerUp(t, x()),
          'cancel': motion.pointerCancel,
          'select': (t) => motion.select(t, index()),
          'take': (t) => motion.select(t, index(), notify: false),
          'place': (t) => motion.place(t, index()),
          'slots': (t) => motion.slots = slots(2 + random.nextInt(4)),
          'reslot': (t) => motion.reslot(
            t,
            slots(2 + random.nextInt(4)),
            random.nextInt(2),
            animation: random.nextBool() ? Spring.smooth : null,
            shift: random.nextDouble() * 20,
          ),
        },
        letGo: motion.pointerCancel,
        rest: () {
          final slot = motion.slots[motion.selected];
          return {
            'center': (motion.center, slot.center),
            'width': (motion.size.width, slot.width),
            'lift': (motion.lift, 0),
            'stretch': (motion.scaleX, 1),
          };
        },
      );
    }, framed: true);
  }

  test("a touch a tab bar loses before its lens lifts lifts nothing", () {
    final clock = ManualMotionClock();
    final motion =
        LensMotion.tabBar(
            slots: const [
              LensSlot(center: 40, width: 76),
              LensSlot(center: 120, width: 76),
            ],
            selected: 0,
            height: 54,
            clock: clock,
          )
          ..pointerDown(0, 120)
          ..pointerCancel(0.02);
    for (var t = 0.03; t < 1; t += 1 / 60) {
      clock.advanceTo(t);
      motion.advance(t);
      expect(motion.lift, 0);
    }
    expect(motion.center, closeTo(120, 0.1));
  });

  _settlesOnItsState('a page control', (clock, random) {
    final motion = PageControlMotion(count: 12, page: 3, clock: clock);
    double x() => random.nextDouble() * 300 - 60;
    return (
      motion: motion,
      commands: {
        'down': (t) => motion.pointerDown(t, x()),
        'move': (t) => motion.pointerMove(t, x()),
        'up': (t) => motion.pointerUp(t, x()),
        'cancel': motion.pointerCancel,
        'page': (t) => motion.setPage(t, random.nextInt(14)),
        'count': (t) => motion.count = random.nextInt(14),
        'progress': (t) => motion.showsProgress = random.nextBool(),
      },
      letGo: motion.pointerCancel,
      rest: () {
        final wide = motion.showsProgress
            ? PageControlTuning.progressWidthFor(motion.indicatorSize)
            : motion.indicatorSize;
        final center = motion.center(motion.page);
        return {
          for (var i = 0; i < 14; i++)
            'indicator $i': (
              motion.width(i),
              i >= motion.count
                  ? 0
                  : i == motion.page
                  ? wide
                  : motion.indicatorSize,
            ),
          'platter': (motion.platter, 0),
          'page': (
            motion.page.toDouble(),
            motion.count == 0
                ? 0
                : motion.page.clamp(0, motion.count - 1).toDouble(),
          ),
          'the page in sight': (
            center,
            center.clamp(0.0, motion.contentWidth),
          ),
        };
      },
    );
  }, framed: true);

  _settlesOnItsState("a tab bar's search", (clock, random) {
    final motion = SearchTabMotion(open: false, clock: clock);
    return (
      motion: motion,
      commands: {
        'turn': (t) => motion.turn(t, open: random.nextBool()),
        'focus': (t) => motion.focused(t, keyboard: random.nextInt(2) * 300),
        'unfocus': motion.unfocused,
        'keyboard': motion.keyboardRose,
      },
      letGo: (t) {},
      rest: () => {
        'morph': (motion.morph, _flag(motion.isOpen)),
        'activation': (_flag(motion.activated), _flag(motion.isOpen)),
        'focus': (
          motion.focus.progress,
          _flag(motion.focus.isFocused && !motion.focus.waitsForKeyboard),
        ),
      },
    );
  });

  _settlesOnItsState('a minimizing tab bar', (clock, random) {
    final motion = TabBarMinimizeMotion(clock: clock);
    final away = motion.scrollAway;
    return (
      motion: motion,
      commands: {
        'minimize': (t) => motion.setMinimized(t, minimized: random.nextBool()),
        'search': (t) => motion.setSearching(t, searching: random.nextBool()),
        'behavior': (t) => motion.setBehavior(
          t,
          GlassTabBarMinimizeBehavior.values[random.nextInt(
            GlassTabBarMinimizeBehavior.values.length,
          )],
        ),
        'press': (t) => motion.pressDown(t, 5),
        'move': (t) => motion.pressMove(t, random.nextDouble() * 12),
        'lift': motion.pressUp,
        'drag': (t) => away
          ..last = 0
          ..beginDrag()
          ..scroll(
            random.nextDouble() * 80,
            min: 0,
            max: 900,
            tracking: true,
          ),
        'drop': (t) => away.endDrag(decelerates: false),
      },
      letGo: (t) {
        motion.pressCancel(t);
        away.endDrag(decelerates: false);
      },
      rest: () => {
        'morph': (motion.morph, _flag(motion.collapsed)),
        'hint': (motion.hint, 1),
        'accessory along': (motion.accessoryX, _flag(motion.minimized)),
        'accessory up': (motion.accessoryY, _flag(motion.minimized)),
        'press': (motion.press, 0),
      },
    );
  }, framed: true);

  _settlesOnItsState('pressed glass', (clock, random) {
    final motion = GlassPressMotion(size: const Size(100, 44), clock: clock);
    Offset at() => Offset(
      random.nextDouble() * 200 - 50,
      random.nextDouble() * 100 - 30,
    );
    return (
      motion: motion,
      commands: {
        'down': (t) => motion.pointerDown(t, at()),
        'move': (t) => motion.pointerMove(t, at()),
        'up': (t) => motion.pointerUp(t, at()),
        'cancel': motion.pointerCancel,
        'size': (t) => motion.size = Size(60 + random.nextDouble() * 100, 44),
      },
      letGo: motion.pointerCancel,
      rest: () => {
        'scale': (motion.scale, 1),
        'stretch': (motion.values.scaleX, 1),
        'drift': (motion.values.driftX.abs() + motion.values.driftY.abs(), 0),
      },
    );
  }, framed: true);

  _settlesOnItsState("a list row's highlight", (clock, random) {
    final motion = ListRowHighlightMotion(clock: clock);
    var selected = false;
    return (
      motion: motion,
      commands: {
        'press': (t) => motion.press(t, contact: t),
        'fade': motion.fadeOut,
        'clear': motion.clear,
        'select': (t) =>
            motion.setSelected(t, selected: selected = random.nextBool()),
      },
      letGo: motion.fadeOut,
      rest: () => {'opacity': (motion.opacity, _flag(selected))},
    );
  });

  _settlesOnItsState('a sheet', (clock, random) {
    SheetLayout layout(double lowest) {
      final detent = GlassSheetDetent.height(lowest);
      return SheetLayout(
        size: const Size(402, 800),
        detents: [
          detent,
          const GlassSheetDetent.height(400),
          GlassSheetDetent.large,
        ],
        selected: detent,
      );
    }

    final motion = SheetMotion.presented(dismissible: false, clock: clock)
      ..layout(0, layout(200))
      ..open(0);
    double y() => 500 + (random.nextDouble() - 0.5) * 700;
    return (
      motion: motion,
      commands: {
        'drag': (t) {
          if (motion.isDragging) return;
          motion
            ..press(t)
            ..dragStart(t, 500);
        },
        'move': (t) => motion.dragUpdate(t, y()),
        'release': (t) => motion.dragEnd(t, (random.nextDouble() - 0.5) * 4000),
        'cancel': motion.dragCancel,
        'animate': (t) => motion.animateTo(t, random.nextInt(3)),
        'pick': (t) => motion.pick(t, random.nextInt(3)),
        'tap': motion.tapDragHandle,
        'resize': (t) => motion.layout(t, layout(150.0 + random.nextInt(100))),
      },
      letGo: motion.dragCancel,
      rest: () {
        final docked = motion.index == 2;
        return {
          'height': (motion.height, motion.heights[motion.index]),
          'offset': (motion.offset, 0),
          'swell and stretch': (motion.stretch, 1),
          'dock': (motion.dock, _flag(docked)),
          'fill': (motion.fill, _flag(docked)),
          'width': (
            motion.visibleRect(874).width,
            docked ? 402 : 402 - 2 * SheetMotion.floatingInset,
          ),
        };
      },
    );
  });

  test('a date picker opened twice and closed at once is closed', () {
    final clock = ManualMotionClock();
    final motion = DatePickerMotion(clock: clock)
      ..open(0)
      ..open(0.02)
      ..close(0.04)
      ..advance(3);
    expect(motion.progress, closeTo(0, 1e-3));
    expect(motion.presence, PresenceStatus.hidden);
  });

  _settlesOnItsState("a date picker's overlay", (clock, random) {
    final motion = DatePickerMotion(clock: clock);
    return (
      motion: motion,
      commands: {
        'open': motion.open,
        'close': motion.close,
        'leave': motion.leave,
        'switch': (t) => motion.switchPicker(t, back: random.nextBool()),
      },
      letGo: (t) {},
      rest: () => {
        'progress': (motion.progress, _flag(motion.isOpen)),
        'swap': (motion.swap, 1),
        'switching': (_flag(motion.switching), 0),
        'presence': _presence(motion, shown: motion.isOpen),
      },
    );
  });

  _settlesOnItsState('a sliding page', (clock, random) {
    final motion = PageSlideMotion(clock: clock);
    return (
      motion: motion,
      commands: {
        'push': (t) {
          if (motion.presence != PresenceStatus.hidden) return;
          motion.open(t);
          if (random.nextBool()) motion.start(t);
        },
        'start': motion.start,
        'pop': (t) {
          if (motion.isShown) motion.leave(t);
        },
        'take': (t) {
          if (motion.takesSwipe) motion.hold(t);
        },
        'drag': (t) => motion.drag(t, random.nextDouble()),
        'let go': (t) {
          final pops = random.nextBool();
          motion.release(t, pops: pops, velocity: random.nextDouble() * 4);
          if (pops && motion.isShown) motion.leave(t);
        },
      },
      letGo: (t) => motion
        ..release(t, pops: false, velocity: 0)
        ..start(t),
      rest: () => {
        'progress': (motion.progress, _flag(motion.isShown)),
        'presence': _presence(motion, shown: motion.isShown),
      },
    );
  }, framed: true);

  _settlesOnItsState('a zooming page', (clock, random) {
    const source = Rect.fromLTWH(20, 200, 170, 120);
    final motion =
        ZoomPageMotion(page: Offset.zero & const Size(402, 874), clock: clock)
          ..sourceMoved(0, const SourceGeometry(rect: source))
          ..open(0)
          ..start(0);
    void lift(double t) {
      if (motion.isDragging && motion.dragEnd(t)) motion.leave(t);
    }

    return (
      motion: motion,
      commands: {
        'push': (t) {
          if (motion.presence != PresenceStatus.hidden) return;
          motion.open(t);
          if (random.nextBool()) motion.start(t);
        },
        'start': motion.start,
        'pop': (t) {
          if (motion.isShown) motion.leave(t);
        },
        'take': (t) {
          if (motion.takesDrag) motion.dragStart(t, const Offset(200, 300));
        },
        'drag': (t) => motion.dragUpdate(
          t,
          Offset(
            200 + random.nextDouble() * 100,
            300 + random.nextDouble() * 300,
          ),
        ),
        'let go': lift,
        'turn the screen': (t) =>
            motion.resize(t, Size(402, 800.0 + random.nextInt(80))),
        'move the source': (t) => motion.sourceMoved(
          t,
          SourceGeometry(rect: source.translate(0, 50 * random.nextDouble())),
        ),
      },
      letGo: (t) {
        lift(t);
        motion.start(t);
      },
      rest: () => {
        'progress': (motion.progress, _flag(motion.isShown)),
        'the page below': (motion.recede, _flag(motion.isShown)),
        'presence': _presence(motion, shown: motion.isShown),
      },
    );
  }, framed: true);

  test('a zooming page popped before its push began leaves as the push ends, '
      'also where no frame is drawn on the way', () {
    ZoomPageMotion popped() =>
        ZoomPageMotion(
            page: Offset.zero & const Size(402, 874),
            clock: ManualMotionClock(),
          )
          ..sourceMoved(
            0,
            const SourceGeometry(rect: Rect.fromLTWH(20, 200, 170, 120)),
          )
          ..open(0)
          ..leave(0.01)
          ..start(0.02);
    final drawn = popped();
    var gone = 0.02;
    while (drawn.presence != PresenceStatus.hidden) {
      drawn.advance(gone += 1 / 120);
    }
    expect(gone, inInclusiveRange(1, 3));
    final away = popped()..advance(gone + 0.1);
    expect(away.presence, PresenceStatus.hidden);
    expect(away.progress, closeTo(0, 1e-3));
  });

  _settlesOnItsState('a menu with submenus', (clock, random) {
    final source = Rect.fromCenter(
      center: const Offset(201, 150),
      width: 48,
      height: 48,
    );
    final content = MenuContent(onChanged: ({required animate}) {})
      ..entries = [
        for (var i = 0; i < 2; i++)
          GlassSubmenu(
            title: 'More $i',
            children: [
              for (var k = 0; k < 4; k++) GlassMenuItem(title: 'Row $i.$k'),
            ],
          ),
        for (var i = 0; i < 4; i++) GlassMenuItem(title: 'Row $i'),
      ];
    final motion = MenuMotion(
      source: MenuSource(source),
      layout: content.root,
      bounds: const Size(402, 874),
      padding: const EdgeInsets.only(top: 62, bottom: 34),
      clock: clock,
    )..cardsFrom(content);
    Offset at() => Offset(
      100 + random.nextDouble() * 200,
      100 + random.nextDouble() * 400,
    );
    return (
      motion: motion,
      commands: {
        'open': motion.open,
        'close': motion.close,
        'leave': motion.leave,
        'tap': motion.openAfterTap,
        'hold': (t) => motion.holdOpen(t, source.center),
        'down': (t) => motion.pointerDown(t, at()),
        'move': (t) => motion.pointerMove(t, at()),
        'up': motion.pointerUp,
        'cancel': motion.pointerCancel,
        'highlight': (t) => motion.highlight(t, random.nextInt(6)),
        'select': (t) => motion.select(t, random.nextInt(6)),
        'open a submenu': (t) => motion.openCard(t, random.nextInt(2)),
        'back': motion.back,
        'lift beside it': motion.closeAfterRelease,
      },
      letGo: motion.pointerCancel,
      rest: () {
        final shown = motion.isPresented;
        return {
          'progress': (motion.progress, _flag(shown)),
          'pending': (_flag(motion.isOpenPending), 0),
          'presence': _presence(motion, shown: shown),
        };
      },
    );
  });

  for (final (name, spec) in [
    ("a toolbar's items", BarTransition.standard),
    ("a navigation bar's items", BarTransition.navigation),
  ]) {
    _settlesOnItsState(name, (clock, random) {
      var layout = _bar(random);
      final motion = BarItemMotion(spec: spec, clock: clock)
        ..setLayout(0, layout);
      void change(double t) => motion.setLayout(t, layout = _bar(random));
      return (
        motion: motion,
        commands: {
          'change': change,
          'change again': change,
          'drift': (t) => motion.setDrift(t, _bar(random), random.nextDouble()),
          'end drift': motion.endDrift,
        },
        letGo: motion.endDrift,
        rest: () => {
          'capsules': (
            motion.capsules.length.toDouble(),
            layout.length.toDouble(),
          ),
          for (final capsule in layout) ...{
            for (final frame in [?motion.capsuleFrame(capsule.id)]) ...{
              '${capsule.id} left': (frame.rect.left, capsule.rect.left),
              '${capsule.id} width': (frame.rect.width, capsule.rect.width),
              '${capsule.id} opacity': (frame.opacity, 1),
            },
            for (final item in capsule.items)
              for (final frame in [motion.itemFrame(item.id)!]) ...{
                '${item.id} center': (frame.center.dx, item.rect.center.dx),
                '${item.id} presence': (frame.presence, 1),
                '${item.id} scale': (frame.scale, 1),
                '${item.id} blur': (frame.blur, 0),
              },
          },
        },
      );
    });
  }

  for (final (name, ticks, snaps) in [
    ('a slider', 0, true),
    ('a stepped slider', 5, true),
    ('a slider whose ticks only catch', 6, false),
  ]) {
    _settlesOnItsState(name, (clock, random) {
      final motion = SliderMotion(
        width: 300,
        value: 0.4,
        ticks: ticks,
        snapsToTicks: snaps,
        clock: clock,
      );
      var held = false;
      double x() => random.nextDouble() * 420 - 60;
      return (
        motion: motion,
        commands: {
          'take': (t) {
            if (held) return;
            held = true;
            motion.pointerDown(t, motion.thumbCenter);
          },
          'move': (t) => motion.pointerMove(t, x()),
          'up': (t) {
            held = false;
            motion.pointerUp(t, x());
          },
          'cancel': (t) {
            held = false;
            motion.pointerCancel(t, revert: random.nextBool());
          },
          'set': (t) => motion.setValue(
            t,
            random.nextDouble(),
            animated: random.nextBool(),
          ),
          'width': (t) => motion.width = 200.0 + random.nextInt(200),
        },
        letGo: motion.pointerCancel,
        rest: () => {
          'position': (motion.position, motion.value),
          'reported': (motion.reportedValue, motion.value),
          'thumb': (
            motion.thumbCenter,
            motion.metrics.thumbCenterAt(motion.width, motion.value),
          ),
          'stretch': (motion.stretch, 0),
          'lift': (motion.lens.progress(motion.now), 0),
          'flex': (motion.lens.scaleX(motion.now), 1),
        },
      );
    }, framed: true);
  }

  _settlesOnItsState('a progress view', (clock, random) {
    final motion = ProgressMotion(progress: 0.3, clock: clock);
    var said = 0.3;
    double next() => random.nextInt(3) == 0 ? 0 : random.nextDouble();
    return (
      motion: motion,
      commands: {
        'animate': (t) => motion.set(said = next(), animated: true),
        'set': (t) => motion.set(said = next(), animated: false),
        'run': (t) =>
            motion.run(t, next(), said = next(), 3 * random.nextDouble()),
      },
      letGo: (t) {},
      rest: () => {
        'fraction': (motion.fraction, said),
        'opacity': (motion.opacity, _flag(said > 0)),
      },
    );
  });

  _settlesOnItsState('a refresh control', (clock, random) {
    final motion = RefreshMotion(clock: clock);
    final full = RefreshMotion.fullPullFor(874);
    var pull = 0.0;
    return (
      motion: motion,
      commands: {
        'pull': (t) {
          if (!motion.refreshing) pull = random.nextDouble() * 200;
          motion.pull(pull, full: full);
        },
        'trigger': motion.trigger,
        'end': motion.end,
        'reset': (t) {
          pull = 0;
          motion.reset();
        },
      },
      letGo: motion.end,
      rest: () => {
        'opacity': (
          motion.opacity,
          motion.refreshing ? 1 : RefreshMotion.revealOf(pull, full: full),
        ),
        'turns': (motion.rotation, motion.rotation),
      },
    );
  });

  _settlesOnItsState('a scroll indicator', (clock, random) {
    final motion = ScrollIndicatorMotion(clock: clock);
    var shown = false;
    return (
      motion: motion,
      commands: {
        'show': (t) {
          shown = true;
          motion.show(t, animated: random.nextBool());
        },
        'hide': (t) {
          shown = false;
          motion.hide(t, animated: random.nextBool());
        },
        'flash': (t) {
          shown = false;
          motion.flash(t);
        },
        'expand': (t) => motion.setExpanded(
          t,
          expanded: random.nextBool(),
          animated: random.nextBool(),
        ),
      },
      letGo: (t) {},
      rest: () => {
        'opacity': (motion.opacity, _flag(shown)),
        'expansion': (motion.expansion, _flag(motion.isExpanded)),
      },
    );
  });

  _settlesOnItsState('a search field', (clock, random) {
    final motion = SearchMotion(clock: clock);
    return (
      motion: motion,
      commands: {
        'focus': motion.focus,
        'unfocus': motion.unfocus,
        'focus after the keyboard': motion.focusAfterKeyboard,
        'keyboard': (t) => motion.keyboardRose(t, lag: 0.015),
        'snap': (t) => motion.snap(t, focused: random.nextBool()),
      },
      letGo: (t) {},
      rest: () => {
        'progress': (motion.progress, _flag(motion.isFocused)),
        'turned': (_flag(motion.isTurnedToFocus), _flag(motion.isFocused)),
        'waiting': (_flag(motion.waitsForKeyboard), 0),
      },
    );
  });

  _settlesOnItsState('a sidebar', (clock, random) {
    final motion = TabSidebarMotion(side: 320, clock: clock);
    var out = false;
    var beside = false;
    var side = 320.0;
    return (
      motion: motion,
      commands: {
        'morph': (t) => motion.morph(t, toSidebar: out = random.nextBool()),
        'jump': (t) => motion.jump(t, toSidebar: out = random.nextBool()),
        'make room': (t) =>
            motion.makeRoom(t, beside: beside = random.nextBool()),
        'jump room': (t) =>
            motion.jumpRoom(t, beside: beside = random.nextBool()),
        'fold': (t) => motion.fold(t, to: side = random.nextInt(2) * 320),
        'jump side': (t) =>
            motion.jumpSide(t, to: side = random.nextInt(2) * 320),
      },
      letGo: (t) {},
      rest: () => {
        'across': (motion.across, _flag(out)),
        'down': (motion.down, _flag(out)),
        'room': (motion.room, _flag(beside)),
        'side': (motion.side, side),
      },
    );
  });

  _settlesOnItsState('the circle beside a tab bar', (clock, random) {
    final motion = TabCircleMotion(shown: true, clock: clock);
    var shown = true;
    return (
      motion: motion,
      commands: {
        'show': (t) =>
            motion.show(t, shown: shown = random.nextBool(), away: 31),
      },
      letGo: (t) {},
      rest: () => {
        'shown': (motion.shown, _flag(shown)),
        'slide': (motion.slide, shown ? 0 : 31),
        'gone': (_flag(motion.isGone), _flag(!shown)),
      },
    );
  });

  for (final (name, make)
      in <(String, PresentedProgress Function(MotionClock))>[
        ('an alert', (clock) => AlertMotion(clock: clock)),
        ('a popover', (clock) => PopoverMotion(clock: clock)),
        (
          'a full screen page',
          (clock) => FullScreenMotion(height: 874, clock: clock),
        ),
      ]) {
    _settlesOnItsState(name, (clock, random) {
      final motion = make(clock);
      var shown = false;
      var swiping = false;
      return (
        motion: motion,
        commands: {
          'open': (t) {
            if (swiping) return;
            shown = true;
            motion.open(t);
          },
          'leave': (t) {
            if (swiping || !shown) return;
            shown = false;
            motion.leave(t);
          },
          'swipe back': (t) {
            if (swiping || !shown) return;
            swiping = true;
            motion.backStarted(t);
          },
          'swipe': (t) {
            if (swiping) motion.backMoved(t, random.nextDouble());
          },
          'let go': (t) {
            if (!swiping) return;
            swiping = false;
            final commits = random.nextBool();
            motion.backEnded(
              t,
              commits: commits,
              velocity: random.nextDouble() * 4 - 1,
            );
            if (!commits) return;
            shown = false;
            motion.leave(t);
          },
        },
        letGo: (t) {
          if (swiping) motion.backEnded(t, commits: false, velocity: 0);
        },
        rest: () => {
          'progress': (motion.progress, _flag(shown)),
          'presence': _presence(motion, shown: shown),
        },
      );
    });
  }

  _settlesOnItsState("a swiped row's actions", (clock, random) {
    final motion = SwipeActionsMotion(clock: clock);
    var held = false;
    void layOut(double t) => motion.layOut(
      t,
      width: 340.0 + random.nextInt(3) * 40,
      trailing: [for (var i = 0; i < 1 + random.nextInt(3); i++) 70],
      leading: [for (var i = 0; i < random.nextInt(2); i++) 80],
    );
    motion
      ..trailingDestructive = true
      ..layOut(0, width: 370, trailing: const [70, 70], leading: const [80]);
    void release(double t) {
      if (!held) return;
      held = false;
      motion.release(
        t,
        random.nextDouble() * 2000 - 1000,
        canPerform: random.nextBool(),
      );
    }

    return (
      motion: motion,
      commands: {
        'take': (t) {
          if (held) return;
          held = true;
          motion.grab(t);
        },
        'drag': (t) {
          if (held) motion.drag(t, random.nextDouble() * 700 - 450);
        },
        'release': release,
        'open': (t) {
          if (!held) motion.open(t);
        },
        'close': (t) {
          if (!held) motion.moveTo(t, 0);
        },
        'lay out': layOut,
      },
      letGo: release,
      rest: () => {
        'offset': (motion.offset, motion.offsetValue.target),
        'held': (_flag(motion.held), _flag(held)),
        'swiped': (_flag(motion.swiped), _flag(motion.offsetValue.target != 0)),
        for (final (i, button) in motion.strip.buttons.indexed)
          'button $i': (button.width, button.width),
      },
    );
  });

  _settlesOnItsState("a tab bar's glow", (clock, random) {
    final glow = TouchGlowMotion.tabBar();
    return (
      motion: glow,
      commands: {
        'down': (t) => glow.pointerDown(
          t,
          Offset(random.nextDouble() * 274, 31),
        ),
        'move': (t) => glow.pointerMove(
          t,
          Offset(random.nextDouble() * 274, 31),
        ),
        'up': glow.pointerUp,
      },
      letGo: glow.pointerUp,
      rest: () => {
        'wash': (glow.washOpacity(glow.now), 0),
        'spot': (glow.spotOpacity(glow.now), 0),
        'glow': (_flag(glow.glow != null), 0),
      },
    );
  });
}

// A bar of up to two capsules a side holding some of twelve items.
List<GlassBarCapsuleLayout> _bar(math.Random random) {
  final capsules = <GlassBarCapsuleLayout>[];
  final used = <String>{};
  var x = 16.0;
  for (final segment in [leading, trailing]) {
    for (var i = 0; i < random.nextInt(3); i++) {
      final items = [
        for (var k = 0; k < 1 + random.nextInt(3); k++)
          'item ${random.nextInt(12)}',
      ].where(used.add).toList();
      if (items.isEmpty) continue;
      final width = 44.0 * items.length + random.nextInt(30);
      capsules.add(
        capsule(
          '$segment ${random.nextInt(3)}$i',
          segment,
          x + width / 2,
          width,
          84,
          items,
          anonymous: random.nextInt(3) == 0,
        ),
      );
      x += width + 12;
    }
    x += 60;
  }
  return capsules;
}
