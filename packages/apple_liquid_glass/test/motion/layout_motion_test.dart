import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _spring = Spring.response(0.3);

final class _Planner(
  final LayoutPlan Function(Object id, LayoutEntry entry) plans,
) extends LayoutPlanner {
  final List<LayoutChange> changes = [];

  @override
  Map<Object, LayoutPlan> plan(LayoutChange change) {
    changes.add(change);
    return {
      for (final MapEntry(:key, :value) in change.entries.entries)
        key: plans(key, value),
    };
  }
}

LayoutMotion _laidOut(Map<Object, Rect> rects, {LayoutPlanner? planner}) {
  final motion = LayoutMotion(
    planner: planner ?? const LayoutPlanner.flip(),
  );
  motion.layout(0, rects);
  return motion;
}

Rect _at(LayoutMotion motion, double t, Object id) {
  motion.advance(t);
  return motion.item(id).rect;
}

const _a = Rect.fromLTWH(0, 0, 10, 10);
const _b = Rect.fromLTWH(0, 20, 10, 10);
const _far = Rect.fromLTWH(100, 0, 10, 10);
const _farther = Rect.fromLTWH(200, 0, 10, 10);

void main() {
  test('the first layout puts every item in place', () {
    final motion = _laidOut({'a': _a, 'b': _b});
    expect(motion.item('a').rect, _a);
    expect(motion.item('b').pose.opacity, 1);
    expect(motion.isSettled, isTrue);
  });

  group('a planner that has items appear', () {
    const enter = MotionPose(offset: Offset(0, 30), opacity: 0);
    const planner = LayoutPlanner.flip(
      insert: enter,
      stagger: 0.1,
      appears: true,
    );

    test('brings the first layout in one after another, without an '
        'animation around it', () {
      final motion = _laidOut({'a': _a, 'b': _b}, planner: planner);
      expect(motion.item('a').pose, enter);
      expect(motion.item('b').pose, enter);
      motion.advance(0.08);
      expect(motion.item('a').pose.opacity, greaterThan(0));
      expect(motion.item('b').pose, enter);
      motion.advance(0.2);
      expect(motion.item('b').pose.opacity, greaterThan(0));
      motion.advance(3);
      expect(motion.isSettled, isTrue);
      expect(motion.item('b').pose.opacity, closeTo(1, 0.001));
    });

    test('brings in what arrives in an empty layout, and nothing else on its '
        'own', () {
      final motion = _laidOut({}, planner: planner)..layout(1, {'a': _a});
      expect(motion.item('a').pose, enter);
      motion
        ..advance(3)
        ..layout(3, {'a': _a, 'b': _b});
      expect(motion.item('b').pose, MotionPose.identity);
    });

    test('puts the items in place without animation', () {
      final motion = LayoutMotion(planner: planner)
        ..layout(0, {'a': _a}, animation: Spring.immediate);
      expect(motion.item('a').pose, MotionPose.identity);
      expect(motion.isSettled, isTrue);
    });

    test('leaves the pose at its opacity under Reduce Motion', () {
      final motion = LayoutMotion(planner: planner)
        ..traits = const MotionTraits(reduceMotion: true)
        ..layout(0, {'a': _a});
      expect(motion.item('a').pose, const MotionPose(opacity: 0));
    });
  });

  test('a stagger holds back what enters and nothing else, and many items '
      'share the longest wait', () {
    const planner = LayoutPlanner.flip(stagger: 0.1);
    double delayOf(Object id, Map<Object, LayoutEntry> entries) => planner
        .plan(LayoutChange(time: 0, entries: entries, animation: _spring))[id]!
        .delay;
    const entries = <Object, LayoutEntry>{
      'stays': LayoutStaying(from: _a, to: _b, shown: _a),
      'first': LayoutEntering(to: _a),
      'leaves': LayoutLeaving(from: _a, shown: _a),
      'second': LayoutEntering(to: _b),
    };
    expect(
      [for (final id in entries.keys) delayOf(id, entries)],
      [0, 0, 0, 0.1],
    );
    final many = <Object, LayoutEntry>{
      for (var i = 0; i < 101; i++) i: const LayoutEntering(to: _a),
    };
    expect(delayOf(100, many), closeTo(0.6, 1e-9));
  });

  group('an id it never laid out', () {
    late List<FlutterErrorDetails> reported;
    late FlutterExceptionHandler? handler;
    setUp(() {
      reported = [];
      handler = FlutterError.onError;
      FlutterError.onError = reported.add;
    });
    tearDown(() => FlutterError.onError = handler);

    test('is reported at the next layout, with the key it meant', () {
      final motion = _laidOut({const ValueKey('a'): _a});
      expect(motion.laidOut('a'), isNull);
      motion.layout(0.1, {const ValueKey('a'): _a});
      expect(reported, hasLength(1));
      final message = reported.single.exception.toString();
      expect(message, contains('never laid out'));
      expect(message, contains("[<'a'>]"));
    });

    test('is not reported when the next layout brings it', () {
      final motion = _laidOut({'a': _a});
      expect(motion.item('b').rect, Rect.zero);
      motion.layout(0.1, {'a': _a, 'b': _b});
      expect(reported, isEmpty);
    });

    test('is not reported once it has left', () {
      final motion = _laidOut({'a': _a, 'b': _b});
      motion.layout(0.1, {'a': _a});
      expect(motion.laidOut('b'), isNull);
      motion.layout(0.2, {'a': _a});
      expect(reported, isEmpty);
    });
  });

  group('a selection that asks a layout', () {
    late ManualMotionClock clock;
    late LayoutMotion motion;
    setUp(() {
      clock = ManualMotionClock();
      motion = LayoutMotion(clock: clock)..layout(0, {'a': _a});
    });

    // The answers of [ask] that a selection of its own tells a renderer.
    List<T> heardOf<T>(T Function() ask) {
      final selection = MotionSelection(ask, clock: clock);
      final heard = <T>[];
      selection.addRenderListener(() => heard.add(selection.value));
      return heard;
    }

    test('hears where an item belongs as soon as a layout moves it, while the '
        'item is still drawn where it was', () {
      final item = motion.select((motion) => motion.item('a').rect);
      final heard = heardOf(
        () => item.value.topLeft - motion.laidOut('a')!.topLeft,
      );
      motion.layout(0, {'a': _far}, animation: _spring);
      clock.advanceTo(0);
      expect(heard, [_a.topLeft - _far.topLeft]);
    });

    test('hears an item it asked about before there was one', () {
      final there = heardOf(() => motion.contains('b'));
      final drawn = heardOf(() => motion.item('b').rect);
      final presence = heardOf(() => motion.presence('b'));
      final ids = heardOf(() => motion.ids.length);
      motion.layout(0, {'a': _a, 'b': _b});
      clock.advanceTo(0);
      expect(
        [there, drawn, presence, ids],
        [
          [true],
          [_b],
          [1.0],
          [2],
        ],
      );
    });

    test('hears an item leave, held and at rest', () {
      final leaving = heardOf(() => motion.isLeaving('a'));
      final held = heardOf(() => motion.isHeld('a'));
      motion.holdItem(0, 'a', _far);
      clock.advanceTo(0.01);
      motion
        ..releaseItem(0.01, 'a')
        ..layout(0.01, {}, animation: _spring);
      clock.advanceTo(0.02);
      expect(
        [leaving, held],
        [
          [true],
          [true, false],
        ],
      );
    });
  });

  test('a change pairs each item with where it was drawn', () {
    final planner = _Planner((_, _) => const LayoutPlan(animation: _spring));
    final motion = _laidOut({'a': _a}, planner: planner);
    motion.layout(0, {'a': _far}, animation: _spring);
    final drawn = _at(motion, 0.1, 'a');
    motion.layout(0.1, {'a': _farther}, animation: _spring);
    final entry = planner.changes.last.entries['a']! as LayoutStaying;
    expect(entry.from, _far);
    expect(entry.to, _farther);
    expect(entry.shown, drawn);
    expect(drawn.left, inExclusiveRange(0, 100));
  });

  test('an entering item starts at its origin', () {
    const origin = Rect.fromLTWH(50, 50, 2, 2);
    final motion = _laidOut(
      {'a': _a},
      planner: _Planner(
        (_, _) => const LayoutPlan(animation: _spring, origin: origin),
      ),
    );
    motion.layout(0, {'a': _a, 'b': _b});
    expect(motion.item('b').rect, origin);
    expect(_at(motion, 0.05, 'b'), isNot(origin));
    expect(_at(motion, 5, 'b'), _b);
  });

  test('an item that stays goes along to its origin at once and moves to its '
      'new place from there', () {
    const along = Offset(0, 30);
    LayoutMotion moved({required bool taken}) {
      final motion = _laidOut(
        {'a': _a},
        planner: _Planner(
          (_, entry) => LayoutPlan(
            animation: _spring,
            origin: switch (entry) {
              LayoutStaying(:final from, :final to) when taken && to != _far =>
                from.shift(along),
              _ => null,
            },
          ),
        ),
      );
      motion.layout(0, {'a': _far}, animation: _spring);
      final to = taken ? _farther.shift(along) : _farther;
      motion.layout(0.05, {'a': to}, animation: _spring);
      return motion;
    }

    final (still, taken) = (moved(taken: false), moved(taken: true));
    expect(taken.item('a').rect.left, inExclusiveRange(0, 100));
    for (final t in [0.05, 0.1, 0.2, 5.0]) {
      expect(
        _at(taken, t, 'a'),
        rectMoreOrLessEquals(_at(still, t, 'a').shift(along), epsilon: 1e-6),
      );
    }
  });

  test('a leaving item goes to its destination, then is dropped', () {
    const destination = Rect.fromLTWH(0, 0, 2, 2);
    final motion = _laidOut(
      {'a': _a, 'b': _b},
      planner: _Planner(
        (_, entry) => LayoutPlan(
          animation: _spring,
          destination: entry is LayoutLeaving ? destination : null,
        ),
      ),
    );
    motion.layout(0, {'a': _a}, animation: _spring);
    expect(motion.isLeaving('b'), isTrue);
    final halfway = _at(motion, 0.1, 'b');
    expect(halfway.top, inExclusiveRange(0, 20));
    expect(motion.bounds, _a);
    motion.advance(5);
    expect(motion.contains('b'), isFalse);
    expect(motion.isSettled, isTrue);
  });

  test("an entering or leaving item wears its plan's mask until it rests, "
      'and none after a jump', () {
    const mask = Rect.fromLTWH(0, 20, 10, 10);
    final motion = _laidOut(
      {'a': _a},
      planner: _Planner(
        (_, entry) => entry is LayoutStaying
            ? const LayoutPlan(animation: _spring)
            : LayoutPlan(
                animation: _spring,
                origin: _b.translate(0, -10),
                destination: entry is LayoutLeaving ? _a : null,
                mask: mask,
              ),
      ),
    );
    motion.layout(0, {'a': _a, 'b': _b}, animation: _spring);
    expect(motion.item('b').mask, mask);
    expect(motion.item('a').mask, isNull);
    motion.advance(5);
    expect(motion.item('b').mask, isNull);
    motion.layout(5, {'a': _a}, animation: _spring);
    expect(motion.item('b').mask, mask);
    motion.layout(5.01, {'a': _a, 'b': _b}, animation: Spring.immediate);
    expect(motion.item('b').mask, isNull);
  });

  test('a mask goes along with the item it names until both rest, and stays '
      'gone as that item moves again', () {
    const down = Offset(0, 40);
    const mask = Rect.fromLTWH(0, 10, 10, 10);
    final under = _a.translate(0, 10);
    LayoutPlan plan(Object id, LayoutEntry entry) => switch (entry) {
      LayoutEntering() => LayoutPlan(
        animation: _spring,
        origin: under.shift(down),
        mask: mask.shift(down),
        maskAlong: 'a',
      ),
      _ => const LayoutPlan(animation: _spring),
    };
    for (final first in [true, false]) {
      final motion = _laidOut({'a': _a}, planner: _Planner(plan));
      final rects = {'a': _a.shift(down), 'b': under.shift(down)};
      motion.layout(
        0,
        first ? rects : Map.fromEntries(rects.entries.toList().reversed),
        animation: _spring,
      );
      expect(motion.item('b').rect, under.shift(down));
      expect(motion.item('b').mask, mask);
      motion.advance(0.1);
      final on = motion.item('a').rect.topLeft - _a.topLeft;
      expect(on.dy, inExclusiveRange(0, 40));
      expect(motion.item('b').mask, mask.shift(on));

      motion.layout(0.1, {
        'a': _a,
        'b': under,
      }, animation: _spring);
      expect(motion.item('b').mask?.top, moreOrLessEquals(10 + on.dy));
      motion.advance(5);
      expect(motion.item('b').mask, isNull);
      motion.layout(5, rects, animation: _spring);
      expect(motion.item('b').mask, isNull);
      motion.advance(5.1);
      expect(motion.item('b').mask, isNull);
    }
  });

  test('a mask along an item that is not there stays in its place', () {
    const mask = Rect.fromLTWH(0, 20, 10, 10);
    final motion = _laidOut(
      {'a': _a},
      planner: _Planner(
        (_, entry) => LayoutPlan(
          animation: _spring,
          origin: entry is LayoutEntering ? _a : null,
          mask: mask,
          maskAlong: 'none',
        ),
      ),
    );
    motion
      ..layout(0, {'a': _a, 'b': _b}, animation: _spring)
      ..advance(0.05);
    expect(motion.item('b').mask, mask);
  });

  test('a leaving item without a spring goes at once', () {
    final motion = _laidOut({'a': _a, 'b': _b});
    motion.layout(0, {'a': _a});
    expect(motion.contains('b'), isFalse);
  });

  test('an item brought back while it leaves enters from where it is', () {
    final motion = _laidOut({'a': _a, 'b': _b});
    motion.layout(0, {'a': _a}, animation: _spring);
    motion.advance(0.1);
    final fading = motion.item('b').pose.opacity;
    motion.layout(0.1, {'a': _a, 'b': _b}, animation: _spring);
    expect(motion.isLeaving('b'), isFalse);
    expect(motion.item('b').pose.opacity, closeTo(fading, 1e-9));
    motion.advance(5);
    expect(motion.item('b').pose.opacity, 1);
  });

  test('each axis moves on its own spring', () {
    const wide = Rect.fromLTWH(0, 0, 110, 10);
    final motion = _laidOut(
      {'a': _a},
      planner: _Planner(
        (_, _) => const LayoutPlan(
          animation: _spring,
          rectAnimation: RectAnimation(
            center: Spring.response(0.1),
            width: Spring.response(1),
          ),
        ),
      ),
    );
    motion.layout(0, {'a': wide});
    final rect = _at(motion, 0.3, 'a');
    expect(rect.center.dx, closeTo(wide.center.dx, 1));
    expect(rect.width, lessThan(80));
  });

  test('a relayout with no animation while an item runs a curve moves its '
      'course by the change, keeping its timing', () {
    const curve = TimingCurve(duration: 0.5);
    const shift = Offset(10, 0);
    final motion = _laidOut({'a': _a});
    final twin = _laidOut({'a': _a});
    motion.layout(0, {'a': _far}, animation: curve);
    twin.layout(0, {'a': _far}, animation: curve);
    _at(motion, 0.2, 'a');
    motion.layout(0.2, {'a': _far.shift(shift)});
    for (final t in [0.2, 0.3, 0.45]) {
      final carried = _at(twin, t, 'a').shift(shift);
      expect(_at(motion, t, 'a').left, moreOrLessEquals(carried.left));
    }
    expect(_at(motion, 0.5, 'a'), _far.shift(shift));
  });

  test('a timing curve moves the rect and the presence in place of the '
      'springs, as a UIView animation of a duration moves layers', () {
    const curve = TimingCurve(duration: 0.25);
    final motion = _laidOut(
      {'a': _a, 'b': _b},
      planner: _Planner(
        (_, _) => const LayoutPlan(
          animation: curve,
          absent: MotionPose(opacity: 0),
        ),
      ),
    );
    motion.layout(0, {'a': _far, 'c': _farther}, animation: _spring);
    expect(_at(motion, 0.125, 'a').left, closeTo(50, 0.5));
    expect(motion.item('c').pose.opacity, closeTo(0.5, 0.01));
    expect(motion.item('b').pose.opacity, closeTo(0.5, 0.01));
    expect(_at(motion, 0.25, 'a'), _far);
    motion.advance(0.26);
    expect(motion.contains('b'), isFalse);
  });

  test('a delay keeps the item on its course before it moves', () {
    final motion = _laidOut(
      {'a': _a},
      planner: _Planner(
        (_, _) => const LayoutPlan(animation: _spring, delay: 0.2),
      ),
    );
    motion.layout(0, {'a': _far});
    expect(_at(motion, 0.15, 'a'), _a);
    expect(_at(motion, 0.3, 'a').left, greaterThan(0));
  });

  test('placeItem without snap springs home from the placed rect', () {
    final motion = _laidOut({'a': _a});
    final drawn = Rect.lerp(_a, _far, 0.5)!;
    motion.placeItem(0, 'a', drawn);
    expect(motion.item('a').rect, drawn);
    expect(_at(motion, 0.1, 'a').left, inExclusiveRange(0, drawn.left));
    expect(_at(motion, 5, 'a'), _a);
  });

  test('placeItem with snap rests at the placed rect for the next layout', () {
    final motion = _laidOut({'a': _a});
    final drawn = Rect.lerp(_a, _far, 0.5)!;
    motion.placeItem(0, 'a', drawn, snap: true);
    expect(motion.item('a').rect, drawn);
    expect(motion.isSettled, isTrue);
    motion.layout(0, {'a': _far}, animation: _spring);
    expect(_at(motion, 0.05, 'a').left, inExclusiveRange(drawn.left, 100));
  });

  test('an item placed with snap goes home in a layout that has it where it '
      'was, with the others in place or not', () {
    for (final other in [_b, _farther]) {
      final motion = _laidOut({'a': _a, 'b': _b});
      motion.placeItem(0, 'a', _far, snap: true);
      motion.layout(0, {'a': _a, 'b': other}, animation: _spring);
      expect(_at(motion, 0.05, 'a').left, inExclusiveRange(0, _far.left));
      expect(_at(motion, 5, 'a'), _a);
      // Once: the next one like it changes nothing.
      expect(motion.layout(5, {'a': _a, 'b': other}), isNull);
    }
  });

  test('a held item stays where it is held through layouts that move where '
      'it belongs, and a release springs it there', () {
    final motion = _laidOut({'a': _a, 'b': _b});
    final held = Rect.lerp(_a, _far, 0.5)!;
    motion.holdItem(0, 'a', held);
    expect(motion.isHeld('a'), isTrue);
    expect(motion.item('a').rect, held);
    motion.layout(0.1, {'a': _b, 'b': _a}, animation: _spring);
    expect(_at(motion, 0.2, 'a'), held);
    expect(_at(motion, 0.2, 'b').top, inExclusiveRange(0, 20));
    motion.holdItem(0.3, 'a', _farther);
    expect(motion.item('a').rect, _farther);
    motion.releaseItem(0.3, 'a', animation: _spring);
    expect(motion.isHeld('a'), isFalse);
    expect(_at(motion, 0.35, 'a').left, inExclusiveRange(0, 200));
    expect(_at(motion, 5, 'a'), _b);
  });

  test('a release without a spring puts the item where it belongs', () {
    final motion = _laidOut({'a': _a});
    motion.holdItem(0, 'a', _far);
    motion.layout(0, {'a': _b}, animation: _spring);
    motion.releaseItem(0, 'a');
    expect(motion.item('a').rect, _b);
    expect(motion.isSettled, isTrue);
  });

  test('without a spring an item at rest jumps', () {
    final motion = _laidOut({'a': _a});
    motion.layout(0, {'a': _far});
    expect(motion.item('a').rect, _far);
  });

  test('without a spring an item in flight is carried along', () {
    final motion = _laidOut({'a': _a});
    motion.layout(0, {'a': _far}, animation: _spring);
    final drawn = _at(motion, 0.1, 'a');
    const shifted = Rect.fromLTWH(100, 30, 10, 10);
    motion.layout(0.1, {'a': shifted});
    expect(motion.item('a').rect, drawn.shift(const Offset(0, 30)));
    expect(_at(motion, 5, 'a'), shifted);
  });

  test('a shifted item moves on its whole course, the others stay', () {
    LayoutMotion moving() {
      final motion = _laidOut({'a': _a, 'b': _b});
      motion.layout(0, {'a': _far, 'b': _b}, animation: _spring);
      return motion;
    }

    final motion = moving();
    final twin = moving();
    const offset = Offset(0, 30);
    final drawn = _at(motion, 0.1, 'a');
    motion.shiftItem(0.1, 'a', offset);
    expect(motion.item('a').rect, drawn.shift(offset));
    expect(_at(motion, 0.2, 'a'), _at(twin, 0.2, 'a').shift(offset));
    expect(_at(motion, 5, 'a'), _far.shift(offset));
    expect(_at(motion, 5, 'b'), _b);
  });

  test('a shifted item that left goes on leaving from there', () {
    LayoutMotion leaving() =>
        _laidOut({'a': _a, 'b': _b})..layout(0, {'b': _b}, animation: _spring);

    final motion = leaving();
    final twin = leaving();
    const offset = Offset(40, 0);
    final drawn = _at(motion, 0.1, 'a');
    _at(twin, 0.1, 'a');
    motion.shiftItem(0.1, 'a', offset);
    expect(motion.item('a').rect, drawn.shift(offset));
    expect(_at(motion, 0.2, 'a'), _at(twin, 0.2, 'a').shift(offset));
    expect(motion.isLeaving('a'), isTrue);
  });

  test('an item given another box goes on to it, as far from it as it was', () {
    LayoutMotion moving(Rect to) =>
        _laidOut({'a': _a})..layout(0, {'a': to}, animation: _spring);

    final motion = moving(_far);
    final twin = moving(_far);
    final wider = Rect.fromLTRB(
      _far.left - 10,
      _far.top,
      _far.right + 30,
      _far.bottom,
    );
    Rect along(Rect rect) =>
        Rect.fromLTRB(rect.left - 10, rect.top, rect.right + 30, rect.bottom);
    final drawn = _at(motion, 0.1, 'a');
    motion.refitItem(0.1, 'a', wider);
    expect(motion.laidOut('a'), wider);
    expect(motion.item('a').rect, rectMoreOrLessEquals(along(drawn)));
    for (final t in [0.2, 0.3, 5.0]) {
      expect(
        _at(motion, t, 'a'),
        rectMoreOrLessEquals(along(_at(twin, t, 'a'))),
      );
    }
    motion.refitItem(5, 'a', _a);
    expect(motion.item('a').rect, rectMoreOrLessEquals(_a));
  });

  test('an item that grows and is given a smaller box, by its host or by a '
      'layout without an animation, goes on from the size it has', () {
    const wide = Rect.fromLTWH(0, 0, 600, 10);
    const narrow = Rect.fromLTWH(0, 0, 300, 10);
    final drawn = _at(
      _laidOut({'a': _a})..layout(0, {'a': wide}, animation: _spring),
      0.05,
      'a',
    );
    expect(drawn.width, inExclusiveRange(20, 300));
    for (final (name, change) in <(String, void Function(LayoutMotion))>[
      ('host', (motion) => motion.refitItem(0.05, 'a', narrow)),
      ('layout', (motion) => motion.layout(0.05, {'a': narrow})),
    ]) {
      final motion = _laidOut({'a': _a})
        ..layout(0, {'a': wide}, animation: _spring);
      _at(motion, 0.05, 'a');
      change(motion);
      var before = drawn.width;
      for (var t = 0.05; t < 0.3; t += 0.01) {
        final now = _at(motion, t, 'a');
        expect(now.width, greaterThan(before - 1e-6), reason: '$name at $t');
        expect(now.left, closeTo(0, 1e-6), reason: '$name at $t');
        before = now.width;
      }
      expect(_at(motion, 5, 'a'), narrow, reason: name);
    }
  });

  test('without a spring an item carried along rests within its plan', () {
    final probe = MotionRect(_a, animation: const RectAnimation.all(_spring))
      ..retarget(0, _far);
    var t = 0.0;
    while (!probe.restsAt(t, MotionRest.length)) {
      t += 1 / 120;
    }
    expect(probe.restsAt(t, 0.01), isFalse);
    Spring? planned = _spring;
    final motion = _laidOut(
      {'a': _a},
      planner: _Planner(
        (_, _) => LayoutPlan(animation: planned, restDistance: () => 0.01),
      ),
    );
    motion.layout(0, {'a': _far}, animation: _spring);
    final drawn = _at(motion, t, 'a');
    const shifted = Rect.fromLTWH(100, 30, 10, 10);
    planned = null;
    motion.layout(t, {'a': shifted});
    expect(motion.item('a').rect, drawn.shift(const Offset(0, 30)));
    expect(motion.item('a').rect, isNot(shifted));
  });

  test('with arrived, an entering item not in it is put in place at once '
      'and one in it follows its plan', () {
    final motion = _laidOut({'a': _a});
    motion.layout(
      0,
      {'a': _a, 'b': _b, 'c': _far},
      animation: _spring,
      arrived: {'c'},
    );
    expect(motion.item('b').pose.opacity, 1);
    expect(motion.item('c').pose.opacity, 0);
  });

  test('a jump puts every item in place whatever the springs', () {
    final motion = _laidOut(
      {'a': _a, 'b': _b},
      planner: const LayoutPlanner.flip(animation: _spring),
    );
    motion.layout(0, {'a': _far}, animation: Spring.immediate);
    expect(motion.item('a').rect, _far);
    expect(motion.contains('b'), isFalse);
    expect(motion.isSettled, isTrue);
  });

  test('the absent pose follows the presence', () {
    final motion = _laidOut(
      {'a': _a},
      planner: const LayoutPlanner.flip(insert: MotionPose(scale: 0.5)),
    );
    motion.layout(0, {'a': _a, 'b': _b}, animation: _spring);
    expect(motion.item('b').pose.scale, 0.5);
    motion.advance(5);
    expect(motion.item('b').pose.scale, 1);
  });

  test('a change lists every item, an unchanged one keeping its course', () {
    final planner = _Planner((_, _) => const LayoutPlan(animation: _spring));
    final motion = _laidOut({'a': _a, 'b': _b}, planner: planner);
    motion.layout(0, {'a': _far, 'b': _b});
    final drawn = _at(motion, 0.1, 'a');
    motion.layout(0.1, {'a': _far, 'b': _farther}, animation: _spring);
    final entry = planner.changes.last.entries['a']! as LayoutStaying;
    expect(entry.from, entry.to);
    expect(entry.shown, drawn);
    expect(_at(motion, 0.2, 'a').left, greaterThan(drawn.left));
    expect(motion.layout(0.2, {'a': _far, 'b': _farther}), isNull);
  });

  test('a leaving item goes once its rect rests within its plan', () {
    const destination = Rect.fromLTWH(0, 0, 2, 2);
    final motion = _laidOut(
      {'a': _a, 'b': _b},
      planner: _Planner(
        (_, entry) => LayoutPlan(
          animation: const Spring.response(0.05),
          rectAnimation: const RectAnimation.all(Spring.response(1)),
          destination: entry is LayoutLeaving ? destination : null,
          restDistance: () => 0.05,
          absent: const MotionPose(opacity: 0),
        ),
      ),
    );
    motion.layout(0, {'a': _a}, animation: _spring);
    motion.advance(0.5);
    expect(motion.item('b').pose.opacity, closeTo(0, 1e-9));
    expect(motion.contains('b'), isTrue);
    motion.advance(5);
    expect(motion.contains('b'), isFalse);
  });

  test("an item's rect rests within its plan's rest as the plan answers it "
      'now', () {
    var rest = 1000.0;
    final motion = _laidOut(
      {'a': _a},
      planner: _Planner(
        (_, _) => LayoutPlan(animation: _spring, restDistance: () => rest),
      ),
    );
    motion.layout(0, {'a': _far});
    motion.advance(0.05);
    expect(motion.itemRests('a'), isTrue);
    rest = MotionRest.length;
    expect(motion.itemRests('a'), isFalse);
  });

  test('a jump drops the items that leave', () {
    final motion = _laidOut({'a': _a, 'b': _b});
    motion.layout(0, {'a': _a}, animation: _spring);
    expect(motion.isLeaving('b'), isTrue);
    motion.layout(0.05, {'a': _far}, animation: Spring.immediate);
    expect(motion.contains('b'), isFalse);
  });

  test('under Reduce Motion an item enters with its absent opacity alone', () {
    final motion = LayoutMotion(
      planner: const LayoutPlanner.flip(
        insert: MotionPose(scale: 0.5, opacity: 0),
      ),
    )..traits = const MotionTraits(reduceMotion: true);
    motion.layout(0, {'a': _a});
    motion.layout(0, {'a': _a, 'b': _b}, animation: _spring);
    final entering = motion.item('b').pose;
    expect(entering.scale, 1);
    expect(entering.opacity, 0);
  });

  test('the mask of an item on its way in goes along as another layout sends '
      'it on, and none is left to one that has come to rest', () {
    const mask = Rect.fromLTWH(0, 20, 10, 10);
    for (final (time, left) in const [(0.05, true), (3.0, false)]) {
      final motion = _laidOut(
        const {'a': _a},
        planner: _Planner(
          (id, entry) => LayoutPlan(
            animation: _spring,
            origin: entry is LayoutEntering ? _a : null,
            mask: entry is LayoutEntering ? mask : null,
          ),
        ),
      );
      motion
        ..layout(0, const {'a': _a, 'b': _b}, animation: _spring)
        ..advance(time);
      expect(motion.item('b').mask, left ? mask : isNull);
      final on = _b.shift(const Offset(0, 40));
      motion
        ..layout(time, {'a': _a, 'b': on}, animation: _spring)
        ..advance(time + 0.05);
      expect(
        motion.item('b').mask,
        left ? mask.expandToInclude(on) : isNull,
        reason: 'on its way after $time s',
      );
    }
  });

  test("a bouncy enter stops at the item's own look, and an item at rest or "
      'only moving wears the identity pose itself', () {
    final motion = _laidOut(
      {'a': _a},
      planner: const LayoutPlanner.flip(
        insert: MotionPose(offset: Offset(0, 20), scale: 0.5),
      ),
    );
    motion.layout(
      0,
      {'a': _far, 'b': _b},
      animation: const Spring.response(0.3, dampingRatio: 0.3),
    );
    var overshot = false;
    for (var t = 0.01; t < 1; t += 0.01) {
      motion.advance(t);
      overshot = overshot || motion.presence('b') > 1;
      final pose = motion.item('b').pose;
      expect(pose.scale, lessThanOrEqualTo(1));
      expect(pose.offset.dy, greaterThanOrEqualTo(0));
      expect(identical(motion.item('a').pose, MotionPose.identity), isTrue);
    }
    expect(overshot, isTrue);
    motion.advance(5);
    expect(motion.isSettled, isTrue);
    motion.settle();
    expect(identical(motion.item('b').pose, MotionPose.identity), isTrue);
  });

  test('resolves layout springs against its own reduceMotion trait', () {
    const reducedSpring = Spring.response(0.2);
    const bouncy = Spring.response(
      0.4,
      dampingRatio: 0.5,
      reduced: reducedSpring,
    );
    final reduced = _laidOut({'a': _a})
      ..traits = const MotionTraits(reduceMotion: true);
    final normal = _laidOut({'a': _a});
    reduced.layout(0, {'a': _far}, animation: bouncy);
    normal.layout(0, {'a': _far}, animation: bouncy);
    final expected = MotionValue<double>(0, spring: reducedSpring)
      ..retarget(0, 100);
    expect(_at(reduced, 0.15, 'a').left, closeTo(expected.valueAt(0.15), 1e-6));
    expect(
      _at(reduced, 0.15, 'a').left,
      isNot(closeTo(_at(normal, 0.15, 'a').left, 1e-2)),
    );
  });

  test('under Reduce Motion a layout whose animation reduces to a jump '
      'jumps: an item that left goes at once', () {
    final motion = _laidOut({'a': _a, 'b': _b})
      ..traits = const MotionTraits(reduceMotion: true);
    motion.layout(
      0,
      {'a': _far},
      animation: const Spring.response(0.3, reduced: Spring.immediate),
    );
    expect(motion.contains('b'), isFalse);
    expect(_at(motion, 0, 'a'), _far);
  });

  test('a layout motion, its flip planner and a match policy describe '
      'themselves', () {
    const fade = MotionPose(opacity: 0);
    expect(
      '${const LayoutPlanner.flip(animation: _spring)}',
      'LayoutPlanner.flip(animation: $_spring, insert: $fade, remove: $fade)',
    );
    expect(
      '${LayoutMotion()}',
      matches(r'^LayoutMotion#[0-9a-f]{5}\(planner: LayoutPlanner\.flip\('),
    );
    expect(
      '${const MatchPolicy()}',
      'MatchPolicy(animation: ${const RectAnimation.all(Spring.smooth)})',
    );
  });
}
