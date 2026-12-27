// The changes of a bar's items on random bars, each come in the middle of the
// ones before it: nothing the bar draws jumps, whatever the items, their
// capsules and the moments they change at.
//
// BarTransition.toolbarPop is left out, whose items show at once as iOS's do.
import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_frames.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_transition.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bar_capsules.dart';

const _seeds = int.fromEnvironment('SEEDS', defaultValue: 400);
const _from = int.fromEnvironment('FROM');

// And those past them that found what was wrong once: an item that went with a
// part of its fade left.
const _found = [1667, 2721, 8576, 8625, 10461, 16537];

final _walked = [for (var i = 0; i < _seeds; i++) _from + i, ..._found];

const _step = 1 / 240;

// The most an item may change within a step: what the springs of a change
// give it at their fastest, and half as much again.
const _presence = 0.12;
const _distance = 16.0;

/// Up to two capsules of [segment] from its side inwards, 12 apart, of one or
/// two of [names] each.
List<GlassBarCapsuleLayout> _side(
  math.Random random,
  String segment,
  List<String> names,
) {
  final free = [...names]..shuffle(random);
  final out = <GlassBarCapsuleLayout>[];
  var at = 16.0;
  final count = random.nextInt(3);
  for (var place = 0; place < count && free.isNotEmpty; place++) {
    final items = [
      for (var i = 0; i < 1 + random.nextInt(2) && free.isNotEmpty; i++)
        free.removeLast(),
    ];
    final width = 48.0 * items.length;
    final start = segment == leading ? at : 402 - at - width;
    final anonymous = random.nextBool();
    out.add(
      capsule(
        anonymous ? (segment, place) : items.first,
        segment,
        start + width / 2,
        width,
        24,
        items,
        h: 48,
        anonymous: anonymous,
      ),
    );
    at += width + 12;
  }
  return out;
}

/// The jumps of one bar whose items change six times over under
/// [transitions], and what does not rest in its place in the end; without
/// [steps] the latter alone.
List<String> _jumps(
  int seed,
  Map<String, BarTransition> transitions, {
  bool steps = true,
}) {
  final random = math.Random(seed);
  // Of its own, so that a seed keeps the bars it had.
  final turns = math.Random(seed + 1);
  final reduced = random.nextInt(3) == 0;
  final motion = BarItemMotion()..traits = MotionTraits(reduceMotion: reduced);
  List<GlassBarCapsuleLayout> bar() => [
    ..._side(random, leading, const ['back', 'edit', 'menu']),
    ..._side(random, trailing, const ['add', 'done', 'more', 'share']),
  ];
  String said(List<GlassBarCapsuleLayout> bar) =>
      '${[
        for (final c in bar) '${c.id}${[for (final i in c.items) i.id]}',
      ]}';
  Set<Object> itemsOf(List<GlassBarCapsuleLayout> bar) => {
    for (final capsule in bar)
      for (final item in capsule.items) item.id,
  };
  Map<Object, BarItemFrame> drawn() => {
    for (final frame in motion.items)
      if (frame.presence > 0) frame.id: frame,
  };

  final jumps = <String>[];
  final first = bar();
  final changes = ['from ${said(first)}'];
  motion.setLayout(0, first);
  var t = 0.0;
  var before = drawn();
  // How much of what each item shows now has come in, of those that turn into
  // what another page shows in them.
  final shares = <Object, double>{};
  void look() {
    void jump(Object id, String how) => jumps.add(
      'seed $seed${reduced ? ' under Reduce Motion' : ''}, $id at '
      '${t.toStringAsFixed(3)}: $how, ${changes.join(', ')}',
    );
    if (!steps) return;
    final now = drawn();
    for (final id in {...before.keys, ...now.keys}) {
      final was = before[id];
      final frame = now[id];
      final from = was?.presence ?? 0;
      final to = frame?.presence ?? 0;
      if ((to - from).abs() > _presence) jump(id, 'shown $from to $to');
      if (was == null || frame == null || math.min(from, to) < 0.05) continue;
      final by = (frame.center - was.center).distance;
      if (by > _distance) jump(id, 'moved by $by');
      final share = motion.turnOf(id) ?? 1;
      final had = shares[id] ?? 1;
      if ((share - had).abs() * math.min(from, to) > _presence) {
        jump(id, 'turned from $had to $share');
      }
      shares[id] = share;
    }
    before = now;
  }

  var last = first;
  for (var n = 0; n < 6; n++) {
    final name = transitions.keys.elementAt(
      random.nextInt(transitions.length),
    );
    final was = last;
    final next = last = bar();
    changes.add('$name at ${t.toStringAsFixed(3)} to ${said(next)}');
    motion.setLayout(t, next, transition: transitions[name]);
    look();
    for (final id in itemsOf(was).intersection(itemsOf(next))) {
      if (turns.nextBool()) continue;
      motion.turn(t, id);
      shares[id] = 0;
    }
    // Mostly a few frames, now and then to the end.
    final steps = random.nextInt(4) == 0
        ? 240
        : 1 + random.nextInt(random.nextBool() ? 12 : 90);
    for (var i = 0; i < steps; i++) {
      t += _step;
      motion.advance(t);
      look();
    }
  }
  t += 5;
  motion.advance(t);
  if (!motion.isSettled) jumps.add('seed $seed never rests');
  final rests = drawn();
  final places = {
    for (final capsule in last)
      for (final item in capsule.items) item.id: item.rect.center,
  };
  for (final id in {...rests.keys, ...places.keys}) {
    final frame = rests[id];
    final place = places[id];
    if (frame == null || place == null) {
      jumps.add(
        'seed $seed: $id is ${frame == null ? 'gone' : 'left'}, '
        '${changes.last}',
      );
    } else if ((frame.center - place).distance > 0.1 ||
        frame.presence < 0.99 ||
        (frame.scale - 1).abs() > 0.01 ||
        frame.blur > 0.1) {
      jumps.add(
        'seed $seed, $id rests at ${frame.center} for $place, shown '
        '${frame.presence}, scaled ${frame.scale}, blurred ${frame.blur}, '
        '${changes.join(', ')}',
      );
    }
  }
  return jumps;
}

void main() {
  for (final (name, transitions) in [
    (
      'as a page changes its items and pages come and go',
      {
        'standard': BarTransition.standard,
        'navigation': BarTransition.navigation,
      },
    ),
    (
      'with searches and zooms among the changes',
      {
        'standard': BarTransition.standard,
        'navigation': BarTransition.navigation,
        'zoom': BarTransition.zoom,
        'search': BarTransition.search,
      },
    ),
    ('as pages cross-fade', {'crossFade': BarTransition.crossFade}),
    (
      'with cross-fades among the changes',
      {
        'standard': BarTransition.standard,
        'navigation': BarTransition.navigation,
        'zoom': BarTransition.zoom,
        'search': BarTransition.search,
        'crossFade': BarTransition.crossFade,
      },
    ),
  ]) {
    test(
      'no item of a bar jumps however soon the next change comes, $name',
      () {
        final jumps = [
          for (final seed in _walked) ..._jumps(seed, transitions),
        ];
        expect(jumps, isEmpty, reason: jumps.join('\n'));
      },
    );
  }

  test('every item of a bar comes to rest in its place, whatever changes '
      'came before', () {
    final lost = [
      for (final seed in _walked)
        ..._jumps(seed, const {
          'standard': BarTransition.standard,
          'navigation': BarTransition.navigation,
          'zoom': BarTransition.zoom,
          'search': BarTransition.search,
          'crossFade': BarTransition.crossFade,
          'toolbarPop': BarTransition.toolbarPop,
        }, steps: false),
    ];
    expect(lost, isEmpty, reason: lost.join('\n'));
  });
}
