import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/motion_laws/island_motion.dart'
    show GlassContainerTuning, GlassIslandMotionInternal, GlassUnionMotion;
import 'package:apple_liquid_glass/src/motion_laws/search_motion.dart'
    show SearchTuning;
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/onset.dart' show springProgress;

const _rest = Rect.fromLTWH(100, 0, 80, 40);
const _neighbour = Rect.fromLTWH(0, 0, 80, 40);

GlassIslandPlan _insert({
  GlassIslandTransition transition = GlassIslandTransition.matched,
  bool hasId = true,
  Iterable<Rect> others = const [_neighbour],
  double spacing = 20,
  bool animates = true,
  MotionTraits traits = const MotionTraits(),
}) => GlassIslandLaw.insertion(
  _rest,
  transition: transition,
  hasId: hasId,
  others: others,
  spacing: spacing,
  animates: animates,
  traits: traits,
);

void main() {
  test('a materializing body starts larger by a fifth of its extent, at most '
      '16 points a side, and settles to its size', () {
    const appearance = GlassIslandAppearance.standard;
    expect(appearance.materializeScale(40, 0), 1.2);
    expect(appearance.materializeScale(200, 0), 1 + 16 / 200);
    expect(appearance.materializeScale(200, 0.5), 1 + 8 / 200);
    expect(appearance.materializeScale(200, 1), 1);
  });

  for (final (name, to) in [
    ('on', const Rect.fromLTWH(-60, 0, 90, 48)),
    ('back', const Rect.fromLTWH(60, 0, 90, 48)),
    ('aside', const Rect.fromLTWH(0, 70, 90, 48)),
  ]) {
    test('content that stands while its glass grows keeps its speed as layout '
        'moves its box $name meanwhile', () {
      final clock = ManualMotionClock();
      const animation = RectAnimation.all(Spring.smooth);
      const box = Rect.fromLTWH(0, 0, 90, 48);
      final motion = GlassIslandMotion(shape: LiquidShape.capsule, clock: clock)
        ..size = box.size
        ..growFrom(0, const Rect.fromLTWH(30, 10, 30, 28), animation)
        ..carryContent(
          0,
          const GlassFrame(rect: Rect.fromLTWH(80, 0, 90, 48)),
          stands: true,
          animation: animation.center,
        );
      const step = 0.004;
      void go(double t) {
        clock.advanceTo(t);
        motion.advance(t);
      }

      Offset at(Rect box) => motion.standingContent.rect!.center + box.topLeft;
      go(0.1 - step);
      final first = at(box);
      go(0.1);
      final before = (at(box) - first) / step;
      expect(before.dx, lessThan(-200));
      motion.slide(clock.now, from: box, to: to, animation: animation);
      final moved = at(to);
      expect(
        moved,
        offsetMoreOrLessEquals(first + before * step, epsilon: 0.01),
      );
      go(0.1 + step);
      final after = (at(to) - moved) / step;
      // What the new springs add in that time is their pull, no jump.
      expect(after.dx, moreOrLessEquals(before.dx, epsilon: 60));
      expect(after.dy, moreOrLessEquals(before.dy, epsilon: 60));
      go(3);
      expect(motion.standingContent.rect, isNull, reason: 'in its box');
    });
  }

  test('a body that a press leans fills the box as layout resizes it', () {
    final clock = ManualMotionClock();
    final motion = GlassIslandMotion(shape: LiquidShape.capsule, clock: clock)
      ..size = const Size(114, 52);
    motion.press
      ..size = const Size(114, 52)
      ..pointerDown(0, const Offset(57, 26))
      ..pointerMove(0.1, const Offset(97, 26));
    clock.advanceTo(0.3);
    motion
      ..advance(0.3)
      ..size = const Size(300, 176);
    expect(motion.press.lean, isNot(Offset.zero));
    expect(motion.frame.rect!.size, const Size(300, 176));
  });

  test('content that turns to leave on its way leaves from where, how large '
      'and how opaque it is drawn, at the speed it has', () {
    final clock = ManualMotionClock();
    const animation = RectAnimation.all(Spring.smooth);
    const box = Rect.fromLTWH(0, 0, 90, 48);
    final motion = GlassIslandMotion(shape: LiquidShape.capsule, clock: clock)
      ..size = box.size
      ..carryContent(
        0,
        const GlassFrame(
          rect: Rect.fromLTWH(80, 0, 90, 48),
          scaleX: 0.5,
          scaleY: 0.5,
          opacity: 0.2,
          contentBlur: 6,
        ),
        stands: true,
        animation: animation.center,
      );
    const step = 0.002;
    GlassFrame go(double t) {
      clock.advanceTo(t);
      motion.advance(t);
      return motion.standingContent;
    }

    final first = go(0.1 - step);
    final before = go(0.1);
    motion.takeContentAway(
      0.1,
      to: const Rect.fromLTWH(-40, 10, 18, 10),
      drawn: before,
      animation: animation.center,
      fades: true,
      blur: 10,
    );
    final turned = motion.standingContent;
    expect(turned.rect, rectMoreOrLessEquals(before.rect!));
    expect(turned.scaleX, moreOrLessEquals(before.scaleX));
    expect(turned.opacity, moreOrLessEquals(before.opacity));
    expect(turned.contentBlur, moreOrLessEquals(before.contentBlur));
    final after = go(0.1 + step);
    double speed(double from, double to) => (to - from) / step;
    expect(
      speed(turned.rect!.center.dx, after.rect!.center.dx),
      moreOrLessEquals(
        speed(first.rect!.center.dx, before.rect!.center.dx),
        epsilon: 40,
      ),
    );
    expect(
      speed(turned.opacity, after.opacity),
      moreOrLessEquals(speed(first.opacity, before.opacity), epsilon: 0.5),
    );
    go(3);
    expect(motion.leaves, isFalse);
    expect(motion.standingContent.opacity, 0);
  });

  test('content that stands while its glass grows keeps its middle and its '
      'scale as its box is resized', () {
    final clock = ManualMotionClock();
    const animation = RectAnimation.all(Spring.smooth);
    final motion = GlassIslandMotion(shape: LiquidShape.capsule, clock: clock)
      ..size = const Size(90, 48)
      ..growFrom(0, const Rect.fromLTWH(30, 10, 30, 28), animation)
      ..carryContent(
        0,
        const GlassFrame(rect: Rect.fromLTWH(20, 0, 90, 48)),
        stands: true,
        animation: animation.center,
      );
    clock.advanceTo(0.1);
    final before = motion.standingContent;
    // Layout writes the new size before the container hears of the move.
    motion
      ..size = const Size(60, 48)
      ..slide(
        clock.now,
        from: const Rect.fromLTWH(10, 0, 90, 48),
        to: const Rect.fromLTWH(25, 0, 60, 48),
        animation: animation,
      );
    final after = motion.standingContent;
    expect(
      after.rect!.center.dx + 25,
      moreOrLessEquals(before.rect!.center.dx + 10),
    );
    expect(after.scaleX, moreOrLessEquals(before.scaleX));
    expect(after.scaleY, moreOrLessEquals(before.scaleY));
  });

  test('glass goes on as the nearest body of the container that takes its '
      'place, one to one, and never trades sides with another', () {
    Rect at(double x, [double width = 50]) =>
        Rect.fromCenter(center: Offset(x, 0), width: width, height: 50);
    expect(
      GlassIslandLaw.successors(
        [at(150, 260), at(320)],
        [at(150, 270), at(321)],
      ),
      {0: 0, 1: 1},
    );
    expect(
      GlassIslandLaw.successors([at(186, 330)], [at(150, 270), at(321)]),
      {0: 0},
      reason: 'the button is born out of the field',
    );
    expect(
      GlassIslandLaw.successors([at(20), at(200)], [at(190), at(230)]),
      {1: 0},
      reason: 'the left one would have to pass the right one to be the last',
    );
    expect(
      GlassIslandLaw.successors(
        [at(20), at(200)],
        [at(20), at(200)],
        given: {0: 1},
      ),
      {0: 1},
      reason: 'what is settled comes first, and nothing passes it',
    );
    expect(
      GlassIslandLaw.successors(
        [at(20), at(200)],
        [at(20), at(200)],
        alike: (from, to) => from == 0,
      ),
      {0: 0},
    );
    expect(GlassIslandLaw.successors([], [at(20)]), isEmpty);
  });

  test('an island grows out of a fifth of the smaller size, inside its '
      'neighbour at the corner facing it, the far edge where they stand '
      'level (iOS 27.2 simulator, six cases); under Reduce Motion it slides '
      'at full size', () {
    Rect start(Rect target, Rect partner) =>
        GlassIslandAppearance.standard.grownFrom(target, partner);
    Rect at(double x, double y, double w, double h) =>
        Rect.fromCenter(center: Offset(x, y), width: w, height: h);
    const big = Rect.fromLTWH(10, 377, 140, 120);
    expect(
      start(const Rect.fromLTWH(160, 417, 60, 40), big),
      at(120, 477, 12, 8),
    );
    expect(
      start(
        const Rect.fromLTWH(171, 417, 60, 40),
        const Rect.fromLTWH(131, 467, 140, 120),
      ),
      at(241, 487, 12, 8),
    );
    expect(
      start(
        const Rect.fromLTWH(101, 417, 60, 40),
        const Rect.fromLTWH(101, 367, 60, 40),
      ),
      at(131, 387, 12, 8),
    );
    expect(
      start(
        const Rect.fromLTWH(261, 417, 60, 40),
        const Rect.fromLTWH(101, 417, 60, 40),
      ),
      at(131, 437, 12, 8),
    );
    expect(
      start(
        const Rect.fromLTWH(181, 417, 60, 40),
        const Rect.fromLTWH(-3, 417, 174, 40),
      ),
      at(141, 437, 12, 8),
    );
    expect(
      start(
        const Rect.fromLTWH(0, 0, 180, 120),
        const Rect.fromLTWH(-130, 0, 120, 80),
      ),
      at(-70, 40, 24, 16),
    );
    expect(
      GlassIslandAppearance.standard.grownFrom(
        _rest,
        const Rect.fromLTWH(0, 0, 40, 40),
      ),
      Rect.fromCenter(center: const Offset(20, 20), width: 8, height: 8),
    );
    final reduced = GlassIslandAppearance.standard.under(
      const MotionTraits(reduceMotion: true, prefersCrossFade: false),
    );
    expect(reduced, GlassIslandAppearance.reduced);
    expect(
      reduced.grownFrom(_rest, const Rect.fromLTWH(0, 0, 40, 40)),
      Rect.fromCenter(center: const Offset(20, 20), width: 80, height: 40),
    );
    expect(reduced.materializeScale(40, 0), 1);
    expect(reduced.fadesMatches, isFalse);
  });

  test('the default container springs at response 0.5 and damping 0.7, '
      'critically damped under Reduce Motion, and flies identities so', () {
    const transition = GlassContainerTuning.standard;
    expect(transition.response, 0.5);
    expect(transition.dampingRatio, 0.7);
    expect(
      transition.resolve(reduceMotion: true),
      const Spring.response(0.5),
    );
    final policy = GlassContainerVariant.standard.matchPolicy;
    expect(policy.animation, const RectAnimation.all(transition));
    expect(
      policy.animation.center.resolve(reduceMotion: true),
      const Spring.response(0.5),
    );
  });

  test('an island growing out of a partner under the default container '
      'animation waits in it for 0.1 + min(0.2, 0.4 r): not beside a '
      'partner that changes too, not under Reduce Motion (iOS 27.2 '
      'simulator), not where its place touches the partner (iOS 27.3 '
      'simulator)', () {
    const screen = Size(402, 874);
    expect(
      GlassContainerVariant.standard.stagger(const Offset(110, 0), screen),
      moreOrLessEquals(0.1 + 0.4 * 110 / 961.99, epsilon: 1e-4),
    );
    expect(
      GlassContainerVariant.standard.stagger(const Offset(200, 300), screen),
      moreOrLessEquals(0.2499, epsilon: 1e-4),
    );
    expect(
      GlassContainerVariant.standard.stagger(const Offset(900, 0), screen),
      moreOrLessEquals(0.3),
    );
    double delay({
      bool staggers = true,
      Iterable<Rect> changing = const [],
      MotionTraits traits = const MotionTraits(),
    }) => switch (GlassIslandLaw.insertion(
      _rest,
      transition: GlassIslandTransition.matched,
      hasId: true,
      others: const [_neighbour],
      changing: changing,
      spacing: 20,
      animates: true,
      traits: traits,
      staggers: staggers,
      container: screen,
    )) {
      GlassIslandMatches(:final delay) => delay,
      _ => -1,
    };
    expect(
      delay(),
      moreOrLessEquals(
        GlassContainerVariant.standard.stagger(const Offset(100, 0), screen),
      ),
    );
    expect(delay(staggers: false), 0);
    expect(delay(changing: const [_neighbour]), 0);
    double offsetDelay(Rect rest, Rect partner) =>
        switch (GlassIslandLaw.insertion(
          rest,
          transition: GlassIslandTransition.matched,
          hasId: true,
          others: [partner],
          spacing: 40,
          animates: true,
          traits: const MotionTraits(),
          staggers: true,
          container: screen,
        )) {
          GlassIslandMatches(:final delay) => delay,
          _ => -1,
        };
    const big = Rect.fromLTWH(10, 377, 140, 120);
    const beside = Rect.fromLTWH(160, 417, 60, 40);
    expect(GlassIslandLaw.matchOffset(beside, big), const Offset(110, 0));
    expect(
      offsetDelay(beside, big),
      moreOrLessEquals(0.1 + 0.4 * 110 / 961.99, epsilon: 1e-4),
    );
    const over = Rect.fromLTWH(130, 400, 60, 40);
    expect(GlassIslandLaw.matchOffset(over, big), Offset.zero);
    expect(offsetDelay(over, big), 0);
    expect(offsetDelay(const Rect.fromLTWH(150, 417, 60, 40), big), 0);
    expect(
      offsetDelay(const Rect.fromLTWH(154, 417, 60, 40), big),
      greaterThan(0.1),
    );
    expect(
      delay(
        traits: const MotionTraits(reduceMotion: true, prefersCrossFade: false),
      ),
      0,
    );
  });

  test('every container variant keeps its response under Reduce Motion, the '
      'default 0.5 / 0.7 and the search 0.25 / 0.9 critically damped, the '
      'toolbar 0.416 / 0.75 as it is (measured)', () {
    for (final (spring, response, damping, reduced) in [
      (GlassContainerTuning.standard, 0.5, 0.7, 1.0),
      (GlassContainerTuning.toolbar, 0.416, 0.75, 0.75),
      (GlassContainerTuning.search, 0.25, 0.9, 1.0),
    ]) {
      expect(spring.response, response);
      expect(spring.dampingRatio, damping);
      expect(
        spring.resolve(reduceMotion: true),
        Spring.response(response, dampingRatio: reduced),
      );
    }
    expect(SearchTuning.transitionSpring, GlassContainerTuning.search);
  });

  test('the variants of the container law: the default, the toolbar and the '
      'search field (islands passport, timing and partner pulse and kick; '
      'SwiftUI 27.2 code)', () {
    const standard = GlassContainerVariant.standard;
    const toolbar = GlassContainerVariant.toolbar;
    const search = GlassContainerVariant.search;
    expect(standard.spring, GlassContainerTuning.standard);
    expect(toolbar.spring, GlassContainerTuning.toolbar);
    expect(search.spring, GlassContainerTuning.search);
    const screen = Size(402, 874);
    expect(
      toolbar.stagger(const Offset(110, 0), screen),
      moreOrLessEquals(0.083 + 0.33 * 110 / 961.99, epsilon: 1e-4),
    );
    expect(
      toolbar.stagger(const Offset(900, 0), screen),
      moreOrLessEquals(0.249),
    );
    expect(toolbar.stagger(Offset.zero, screen), 0.083);
    expect(search.stagger(Offset.zero, screen), 0.1);
    expect(standard.partner, GlassPartnerMotionStyle.standard);
    final pulses = {
      for (final (name, tuning) in [
        ('toolbar', GlassPartnerMotionStyle.toolbar),
        ('search', GlassPartnerMotionStyle.search),
      ])
        name: [
          tuning.pulseMaxPoints,
          tuning.pulseUp.response,
          tuning.pulseUp.dampingRatio,
          tuning.pulseHeightDown.response,
          tuning.pulseHeightDown.dampingRatio,
          tuning.pulseHeightDownDelay,
          tuning.pulseWidthDown.response,
          tuning.pulseWidthDown.dampingRatio,
          tuning.pulseWidthDownDelay,
          tuning.kickOut.response,
          tuning.kickOutDelay,
          tuning.kickBack.response,
          tuning.kickBack.dampingRatio,
          tuning.kickBackDelay,
        ],
    };
    expect(pulses, {
      'toolbar': [
        16,
        0.292,
        0.5,
        0.416,
        0.584,
        0.113,
        0.416,
        0.5,
        0.142,
        0.25,
        0.05,
        0.5,
        0.834,
        0.15,
      ],
      'search': [
        10,
        0.1,
        0.75,
        0.176,
        0.6,
        0.08,
        0.196,
        0.6,
        0.1,
        0.3,
        0.06,
        0.6,
        0.8,
        0.18,
      ],
    });
    expect(toolbar.partner, GlassPartnerMotionStyle.toolbar);
    expect(search.partner, GlassPartnerMotionStyle.search);
  });

  group('the law decides each island in order', () {
    test('a change without animation and an identity transition cut', () {
      expect(_insert(animates: false), isA<GlassIslandCut>());
      expect(
        _insert(transition: GlassIslandTransition.identity),
        isA<GlassIslandCut>(),
      );
    });

    test('no id, or materialize asked, materializes', () {
      expect(_insert(hasId: false), isA<GlassIslandMaterializes>());
      expect(
        _insert(transition: GlassIslandTransition.materialize),
        isA<GlassIslandMaterializes>(),
      );
    });

    test('Prefer Cross-Fade Transitions refuses the match', () {
      expect(
        _insert(
          traits: const MotionTraits(
            reduceMotion: true,
            prefersCrossFade: true,
          ),
        ),
        isA<GlassIslandMaterializes>(),
      );
    });

    test('otherwise the nearest island within the spacing, the gap '
        'included, is the partner; none that near materializes', () {
      final plan = _insert();
      expect(plan, isA<GlassIslandMatches>());
      expect(
        (plan as GlassIslandMatches).partnerEnd,
        Rect.fromCenter(center: const Offset(40, 20), width: 16, height: 8),
      );
      expect(_insert(spacing: 19.9), isA<GlassIslandMaterializes>());
      final nearer = _insert(
        others: const [_neighbour, Rect.fromLTWH(185, 0, 40, 40)],
      );
      expect(
        (nearer as GlassIslandMatches).partnerEnd.center,
        const Offset(205, 20),
      );
    });

    test('the partner rule: spacing inclusive and never at 0, the earlier '
        'of two as near, and none a third or less of the area (iOS 27.2 '
        'simulator)', () {
      Rect? partner(Rect rect, List<Rect> others, double spacing) =>
          GlassIslandLaw.partnerOf(rect, others, spacing: spacing);
      const target = Rect.fromLTWH(0, 0, 60, 40);
      expect(
        partner(target, const [Rect.fromLTWH(99, 0, 60, 40)], 40),
        isNotNull,
      );
      expect(
        partner(target, const [Rect.fromLTWH(101, 0, 60, 40)], 40),
        isNull,
      );
      expect(partner(target, const [Rect.fromLTWH(60, 0, 60, 40)], 0), isNull);
      const left = Rect.fromLTWH(-80, 0, 60, 40);
      const right = Rect.fromLTWH(80, 0, 60, 40);
      expect(partner(target, const [left, right], 20), left);
      expect(partner(target, const [right, left], 20), right);
      const big = Rect.fromLTWH(0, 0, 180, 120);
      const small = Rect.fromLTWH(190, 0, 60, 40);
      const middle = Rect.fromLTWH(210, 0, 120, 80);
      expect(partner(big, const [small, middle], 40), middle);
      expect(partner(big, const [small], 40), isNull);
      expect(partner(small, const [big], 40), big);
    });

    test('an island reaches a partner through the islands that change with '
        'it, never partnering one of them, and a partner serves them all '
        '(islands passport, N to 1, iOS 27.2 simulator)', () {
      const a = Rect.fromLTWH(0, 0, 80, 50);
      const b = Rect.fromLTWH(110, 0, 80, 50);
      const c = Rect.fromLTWH(220, 0, 80, 50);
      Rect? partner(Rect rect, List<Rect> bridges) => GlassIslandLaw.partnerOf(
        rect,
        const [a],
        spacing: 40,
        bridges: bridges,
      );
      expect(partner(b, const [c]), a);
      expect(partner(c, const [b]), a);
      expect(partner(c, const []), isNull);
      expect(
        GlassIslandLaw.partnerOf(c, const [], spacing: 40, bridges: [b]),
        isNull,
      );
      const far = Rect.fromLTWH(400, 0, 80, 50);
      expect(partner(c, const [far, b]), a);
      final inserted = GlassIslandLaw.insertion(
        c,
        transition: GlassIslandTransition.matched,
        hasId: true,
        others: const [a],
        joining: const [b],
        spacing: 40,
        animates: true,
        traits: const MotionTraits(),
      );
      expect((inserted as GlassIslandMatches).partner, a);
      expect(inserted.partnerEnd.center, a.center);
      final removed = GlassIslandLaw.removal(
        c,
        transition: GlassIslandTransition.matched,
        hasId: true,
        others: const [a],
        leaving: const [b],
        spacing: 40,
        animates: true,
        traits: const MotionTraits(),
      );
      expect((removed as GlassIslandMatches).partner, a);
    });

    test('a leaving island whose identity another island holds stays in '
        'it, unless Prefer Cross-Fade Transitions refused the match', () {
      GlassIslandPlan leave({required bool prefersCrossFade}) =>
          GlassIslandLaw.removal(
            _rest,
            transition: GlassIslandTransition.matched,
            hasId: true,
            others: const [_neighbour],
            spacing: 20,
            animates: true,
            reused: true,
            traits: MotionTraits(
              reduceMotion: true,
              prefersCrossFade: prefersCrossFade,
            ),
          );
      expect(leave(prefersCrossFade: false), isA<GlassIslandStays>());
      expect(leave(prefersCrossFade: true), isA<GlassIslandMaterializes>());
    });

    test('a removal follows the same order into its neighbour', () {
      final plan = GlassIslandLaw.removal(
        _rest,
        transition: GlassIslandTransition.matched,
        hasId: true,
        others: const [_neighbour],
        spacing: 20,
        animates: true,
        traits: const MotionTraits(),
      );
      expect(
        (plan as GlassIslandMatches).partnerEnd,
        Rect.fromCenter(center: const Offset(40, 20), width: 16, height: 8),
      );
    });
  });

  test('a body that swells for a neighbour as its box is laid out at another '
      'size while its identity flies fills that box as the flight lands', () {
    final motion = GlassIslandMotion(shape: LiquidShape.capsule)
      ..size = const Size(60, 48)
      ..place(const Rect.fromLTWH(-20, 0, 60, 48))
      ..react(0, box: const Size(60, 48), anchor: const Offset(0, 0.5))
      ..advance(0.1)
      ..size = const Size(110, 48)
      ..place(const Rect.fromLTWH(0, 0, 110, 48));
    double width() => (motion.frame.rect?.width ?? 110) * motion.frame.scaleX;
    final flown = width();
    expect(flown, greaterThan(110));
    motion.place(null);
    expect(width(), moreOrLessEquals(flown));
  });

  for (final whole in [true, false]) {
    test('a body still growing out of a neighbour in glass that '
        '${whole ? 'is whole' : 'fades in'} that leaves with none '
        'to shrink into goes from how present, large and sharp it is', () {
      const appearance = GlassIslandAppearance.standard;
      const box = Rect.fromLTWH(0, 0, 60, 48);
      const animation = RectAnimation.all(Spring.smooth);
      final motion = GlassIslandMotion(shape: LiquidShape.capsule)
        ..size = box.size
        ..fadeIn(0, animation.center, whole: whole)
        ..advance(0.15);
      final body = motion.frame;
      final content = motion.bodyContent;
      double shown() => motion.frame.opacity * motion.bodyContent.opacity;
      final seen = shown();
      expect(body.opacity, whole ? 1 : inExclusiveRange(0.2, 0.8));
      expect(seen, inExclusiveRange(0.2, 0.8));
      motion.leave(
        0.15,
        from: box,
        plan: const GlassIslandMaterializes(),
        animation: animation,
        appearance: appearance,
        momentum: motion.momentumAt(0.15),
      );
      expect(motion.frame.opacity, moreOrLessEquals(body.opacity));
      expect(motion.frame.scaleX, moreOrLessEquals(1));
      expect(motion.frame.blur, moreOrLessEquals(0));
      expect(shown(), moreOrLessEquals(seen));
      expect(motion.bodyContent.scaleX, moreOrLessEquals(content.scaleX));
      expect(
        motion.bodyContent.contentBlur,
        moreOrLessEquals(content.contentBlur),
      );
      motion.advance(0.45);
      expect(motion.frame.opacity, lessThan(body.opacity / 2));
      expect(motion.frame.scaleX, greaterThan(1));
    });
  }

  test('a partner swells about the edge away from the island, by up to '
      'min(1 + 16 / extent, 1.2) with its spring overshooting, settles back '
      'with one dip and comes to rest as it was (islands passport, partner '
      'pulse; iOS 27.2 simulator, an 80 x 50 partner: 1.245 at 0.17 s, 0.946 '
      'at 0.40 s, 1.012 at 0.73 s)', () {
    final motion = GlassIslandMotion(shape: LiquidShape.capsule);
    const box = Size(80, 50);
    motion.react(0, box: box, anchor: const Offset(0, 0.5));
    var tallest = 0.0;
    for (var t = 0.0; t < 0.17; t += 0.005) {
      motion.advance(t);
      if (motion.frame.scaleY > tallest) tallest = motion.frame.scaleY;
    }
    GlassFrame at(double t) {
      motion.advance(t);
      return motion.frame;
    }

    final swollen = at(0.17);
    expect(swollen.scaleX, moreOrLessEquals(1.245, epsilon: 0.005));
    final drawnLeft =
        swollen.rect!.center.dx - swollen.rect!.width * swollen.scaleX / 2;
    expect(drawnLeft, moreOrLessEquals(0));
    expect(swollen.rect!.center.dy, moreOrLessEquals(25));
    expect(tallest, moreOrLessEquals(1.230, epsilon: 0.005));
    expect(at(0.4).scaleX, moreOrLessEquals(0.946, epsilon: 0.005));
    expect(at(0.73).scaleX, moreOrLessEquals(1.012, epsilon: 0.005));
    motion.advance(3);
    expect(motion.frame, const GlassFrame());
    expect(motion.isSettled, isTrue);
  });

  test('a partner comes to rest once its swell moves it by less than a '
      'tenth of a point, not when the swell has an opacity step left', () {
    for (final extent in [44.0, 80.0, 200.0]) {
      final motion = GlassIslandMotion(
        shape: LiquidShape.capsule,
      );
      final box = Size(extent, 44);
      motion.react(0, box: box, anchor: const Offset(0, 0.5));
      var lastMoved = 0.0;
      double? restedAt;
      for (var frame = 1; frame < 180 && restedAt == null; frame++) {
        final t = frame / 60;
        motion.advance(t);
        final drawn = motion.frame;
        final off = math.max(
          (drawn.scaleX - 1).abs() * box.width,
          (drawn.scaleY - 1).abs() * box.height,
        );
        if (off >= MotionRest.length / 2) lastMoved = t;
        if (motion.isSettled) restedAt = t;
      }
      expect(restedAt, isNotNull, reason: 'extent $extent');
      expect(
        restedAt! - lastMoved,
        lessThanOrEqualTo(0.1),
        reason:
            'extent $extent: rests ${restedAt - lastMoved} s after its '
            'last move of a twentieth of a point',
      );
    }
  });

  test('a partner is pushed by its kick after 0.06 s and back after 0.18 s, '
      'keeping its velocity: about 0.78 of it at 0.22 s, a 1 % dip, at rest '
      'by 0.85 s (islands passport, partner kick; iOS 27.2 simulator: an '
      'offset of (200, 300) pushes it 46 points at 0.23 s)', () {
    final motion = GlassIslandMotion(shape: LiquidShape.capsule);
    const box = Size(80, 50);
    final kick = GlassIslandLaw.kickOf(
      Offset.zero & box,
      [box.center(Offset.zero) + const Offset(200, 300)],
      6,
    );
    expect(kick.distance, moreOrLessEquals(60.09, epsilon: 0.01));
    motion.react(0, box: box, anchor: const Offset(0.5, 0.5), kick: kick);
    Offset shiftAt(double t) {
      motion.advance(t);
      return motion.frame.rect!.center - box.center(Offset.zero);
    }

    expect(shiftAt(0.06), Offset.zero);
    var peak = 0.0;
    var peakAt = 0.0;
    var dip = 0.0;
    for (var t = 0.06; t < 1; t += 0.004) {
      final shift = shiftAt(t);
      expect(shift.dx * 300, moreOrLessEquals(shift.dy * 200, epsilon: 1e-6));
      final along = shift.dx.sign * shift.distance;
      if (along > peak) {
        peak = along;
        peakAt = t;
      }
      if (along < dip) dip = along;
    }
    expect(peak, inInclusiveRange(45.5, 48));
    expect(peakAt, inInclusiveRange(0.2, 0.24));
    expect(dip / kick.distance, inInclusiveRange(-0.03, 0));
    motion.advance(3);
    expect(motion.frame, const GlassFrame());
  });

  test('a partner swells toward a single island and about its center for '
      'two or more, and is pushed by the mean of the offsets of the islands '
      'that came in (islands passport, N to 1)', () {
    const partner = Rect.fromLTWH(0, 0, 80, 50);
    expect(
      GlassIslandLaw.pulseAnchor(partner, const [Offset(150, 25)]),
      const Offset(0, 0.5),
    );
    expect(
      GlassIslandLaw.pulseAnchor(partner, const [Offset(-70, -60)]),
      const Offset(1, 1),
    );
    expect(
      GlassIslandLaw.pulseAnchor(partner, const [
        Offset(150, 25),
        Offset(-70, 25),
      ]),
      const Offset(0.5, 0.5),
    );
    expect(
      GlassIslandLaw.kickOf(partner, const [
        Offset(150, 25),
        Offset(-70, 25),
      ], 6),
      Offset.zero,
    );
    expect(
      GlassIslandLaw.kickOf(partner, const [
        Offset(150, 25),
        Offset(40, 105),
      ], 6),
      const Offset(55, 40) / 6,
    );
    expect(GlassIslandLaw.kickOf(partner, const [], 6), Offset.zero);
  });

  test('a body slides on a curve, and a slide in the middle of one stacks on '
      'it, as UIKit stacks geometry: no jump, no lost speed', () {
    const curve = RectAnimation.all(TimingCurve.easeInOut(duration: 0.5));
    final motion = GlassIslandMotion(shape: LiquidShape.capsule);
    double drawnLeft(double box) => box + (motion.placed?.left ?? 0);
    motion.slide(
      0,
      from: const Rect.fromLTWH(0, 0, 100, 40),
      to: const Rect.fromLTWH(200, 0, 100, 40),
      animation: curve,
    );
    motion.advance(0.25);
    expect(drawnLeft(200), moreOrLessEquals(100, epsilon: 1e-6));
    motion.slide(
      0.25,
      from: const Rect.fromLTWH(200, 0, 100, 40),
      to: const Rect.fromLTWH(400, 0, 100, 40),
      animation: curve,
    );
    expect(drawnLeft(400), moreOrLessEquals(100, epsilon: 1e-6));
    motion.advance(0.5);
    expect(drawnLeft(400), moreOrLessEquals(300, epsilon: 1e-6));
    motion.advance(0.75);
    expect(motion.placed, isNull);
  });

  test('a body leaving without a neighbour fades out growing and is unseen '
      'once it rests', () {
    final motion = GlassIslandLeaveMotion();
    expect(motion.frame.opacity, 0);
    motion.leave(
      0,
      from: const Rect.fromLTWH(0, 0, 100, 40),
      plan: const GlassIslandMaterializes(),
      shape: LiquidShape.capsule,
      animation: const RectAnimation.all(Spring.smooth),
      appearance: GlassIslandAppearance.standard,
    );
    motion.advance(0.1);
    final fading = motion.frame;
    expect(fading.opacity, inExclusiveRange(0, 1));
    expect(fading.scaleX, greaterThan(1));
    motion.advance(3);
    motion.hideAtRest(3);
    expect(motion.isActive, isFalse);
    expect(motion.frame.opacity, 0);
  });

  test('a body that leaves as its tint still mixes stands in the tint it had, '
      'then fades in it', () {
    const mixed = Color(0x330A84FF);
    final motion = GlassIslandLeaveMotion()
      ..leave(
        0,
        from: const Rect.fromLTWH(0, 0, 100, 40),
        plan: const GlassIslandMatches(Rect.fromLTWH(120, 16, 20, 8)),
        shape: LiquidShape.capsule,
        animation: const RectAnimation.all(Spring.smooth),
        appearance: GlassIslandAppearance.standard,
        tint: mixed,
        delay: 0.05,
      )
      ..advance(0.04);
    expect(motion.frame.opacity, 1);
    expect(motion.frame.tint, mixed);
    motion.advance(0.15);
    expect(motion.frame.tint!.a, inExclusiveRange(0, mixed.a));
  });

  test('a body shrinking into its neighbour fades with it; under Reduce '
      'Motion it slides opaque', () {
    for (final (appearance, fades) in [
      (GlassIslandAppearance.standard, true),
      (GlassIslandAppearance.reduced, false),
    ]) {
      final motion = GlassIslandLeaveMotion();
      motion.leave(
        0,
        from: const Rect.fromLTWH(0, 0, 100, 40),
        plan: const GlassIslandMatches(Rect.fromLTWH(120, 16, 20, 8)),
        shape: LiquidShape.capsule,
        animation: const RectAnimation.all(Spring.smooth),
        appearance: appearance,
      );
      motion.advance(0.1);
      final frame = motion.frame;
      expect(frame.rect!.left, greaterThan(0));
      expect(frame.scaleX, 1);
      expect(frame.opacity < 1, fades);
    }
  });

  test("a union's body carries its tint whole and mixes to a new one on its "
      'animation through a follow, a partner reaction and a turn back; '
      'materializing in, it carries it by presence squared', () {
    const blue = Color(0xFF0A84FF);
    const red = Color(0xFFFF453A);
    const shape = LiquidShape.capsule;
    const bounds = Rect.fromLTWH(0, 0, 120, 40);
    const animation = RectAnimation.all(Spring.smooth);
    final motion = GlassUnionMotion();
    motion.tintTo(0, blue);
    motion.follow(0, bounds);
    expect(motion.frameAt(0, shape).tint, blue);

    motion.tintTo(0, red, animation: Spring.smooth);
    motion.follow(
      0.05,
      bounds.shift(const Offset(10, 0)),
      animation: animation,
    );
    motion.react(0.05, box: bounds.size, anchor: bounds.center);
    final moving = motion.frameAt(0.1, shape);
    final mixed = Color.lerp(blue, red, springProgress(Spring.smooth, 0.1))!;
    expect(moving.tint!.r, moreOrLessEquals(mixed.r, epsilon: 1e-6));
    expect(moving.tint!.b, moreOrLessEquals(mixed.b, epsilon: 1e-6));

    motion.leave(
      0.1,
      plan: const GlassIslandMaterializes(),
      animation: animation,
      appearance: GlassIslandAppearance.standard,
    );
    motion.comeBack(
      0.15,
      appearance: GlassIslandAppearance.standard,
      animation: animation,
    );
    final back = motion.frameAt(0.25, shape);
    final p = back.opacity;
    expect(p, inExclusiveRange(0, 1));
    final tint = Color.lerp(blue, red, springProgress(Spring.smooth, 0.25))!;
    expect(back.tint!.r, moreOrLessEquals(tint.r, epsilon: 1e-6));
    expect(back.tint!.a, moreOrLessEquals(p * p, epsilon: 1e-6));

    final rest = motion.frameAt(3, shape).tint!;
    expect(rest.r, moreOrLessEquals(red.r, epsilon: 1e-6));
    expect(rest.g, moreOrLessEquals(red.g, epsilon: 1e-6));
    expect(rest.b, moreOrLessEquals(red.b, epsilon: 1e-6));
    expect(rest.a, moreOrLessEquals(1, epsilon: 1e-6));
  });

  test("a union's body that leaves into a neighbour while it still comes in "
      'goes on from its scale, its blur and its tint, and grows back from '
      'where it is', () {
    const shape = LiquidShape.capsule;
    const bounds = Rect.fromLTWH(0, 0, 120, 40);
    const animation = RectAnimation.all(Spring.smooth);
    const appearance = GlassIslandAppearance.standard;
    final motion = GlassUnionMotion()
      ..tintTo(0, const Color(0xFF0A84FF))
      ..appear(
        0,
        bounds,
        plan: const GlassIslandMaterializes(),
        animation: animation,
        appearance: appearance,
      );
    final before = motion.frameAt(0.1, shape);
    expect(before.blur, greaterThan(1));
    void shrink(double t) => motion.leave(
      t,
      plan: const GlassIslandMatches(Rect.fromLTWH(140, 16, 20, 8)),
      animation: animation,
      appearance: appearance,
    );
    shrink(0.1);
    final after = motion.frameAt(0.1, shape);
    expect(after.scaleX, before.scaleX);
    expect(after.blur, before.blur);
    expect(after.opacity, before.opacity);
    expect(after.tint!.a, before.tint!.a);
    expect(after.apart, isTrue);

    final shrunk = motion.frameAt(0.2, shape);
    expect(shrunk.rect!.width, lessThan(120));
    motion
      ..comeBack(0.2, appearance: appearance, animation: animation)
      ..follow(0.2, bounds, animation: animation);
    final back = motion.frameAt(0.2, shape);
    expect(back.opacity, shrunk.opacity);
    expect(back.blur, shrunk.blur);
    expect(back.rect, shrunk.rect);

    // All there, it goes sharp and fused with its neighbours.
    final there = motion.frameAt(4, shape);
    expect(there.apart, isFalse);
    expect(there.blur, 0);
    shrink(4);
    final leaving = motion.frameAt(4.1, shape);
    expect(leaving.apart, isFalse);
    expect(leaving.blur, 0);
    expect(leaving.opacity, lessThan(1));
  });

  group("a union's body that grows out of a neighbour", () {
    const shape = LiquidShape.capsule;
    const bounds = Rect.fromLTWH(0, 0, 120, 40);
    const animation = RectAnimation.all(Spring(duration: 0.3, bounce: 0.25));
    const appearance = GlassIslandAppearance.standard;
    const plan = GlassIslandMatches(
      Rect.fromLTWH(140, 16, 20, 8),
      delay: 0.05,
    );
    GlassUnionMotion born() => GlassUnionMotion()
      ..appear(
        0,
        bounds,
        plan: plan,
        animation: animation,
        appearance: appearance,
      );
    void leave(GlassUnionMotion motion, double t) => motion.leave(
      t,
      plan: plan,
      animation: animation,
      appearance: appearance,
    );

    test('shows no more once it has shrunk back into it, whatever its spring '
        'does after', () {
      for (final at in [0.02, 0.05, 0.06, 0.08, 0.1, 0.2, 3.0]) {
        final motion = born();
        expect(motion.frameAt(at, shape).opacity, 1);
        leave(motion, at);
        final shown = <double>[];
        for (var t = at; motion.leaves; t += 1 / 60) {
          shown.add(motion.frameAt(t, shape).opacity);
        }
        expect(
          shown.skipWhile((opacity) => opacity > 0),
          everyElement(lessThanOrEqualTo(0)),
          reason: 'left at $at',
        );
      }
    });

    test('leaves as any other once it is there, though it turned back on its '
        'way in', () {
      final straight = born();
      final turned = born();
      leave(turned, 0.02);
      turned.comeBack(0.04, appearance: appearance, animation: animation);
      for (final motion in [straight, turned]) {
        expect(motion.frameAt(3, shape).opacity, 1);
        leave(motion, 3);
      }
      for (var t = 3.0; straight.leaves; t += 1 / 60) {
        expect(
          turned.frameAt(t, shape).opacity,
          moreOrLessEquals(straight.frameAt(t, shape).opacity, epsilon: 1e-3),
          reason: 'at $t',
        );
      }
    });
  });

  test("an app's own variant is a value: its spring, hold and partner run "
      'the law, an island grows out of a partner as its appearance has it, '
      'and two alike are equal', () {
    const appearance = GlassIslandAppearance(
      partnerScale: 0.5,
      growth: 0.1,
      reach: 0.5,
      fadesMatches: false,
      blur: 4,
    );
    const variant = GlassContainerVariant(
      spring: Spring.smooth,
      minHold: 0.05,
      maxHold: 0.1,
      holdFactor: 1,
      appearance: appearance,
    );
    expect(
      variant,
      const GlassContainerVariant(
        spring: Spring.smooth,
        minHold: 0.05,
        maxHold: 0.1,
        holdFactor: 1,
        appearance: appearance,
        debugLabel: 'mine',
      ),
    );
    expect(variant, isNot(GlassContainerVariant.standard));
    expect(
      variant.matchPolicy.animation,
      const RectAnimation.all(Spring.smooth),
    );
    const screen = Size(402, 874);
    expect(variant.stagger(Offset.zero, screen), 0.05);
    expect(
      variant.stagger(const Offset(900, 0), screen),
      moreOrLessEquals(0.15),
    );

    GlassIslandPlan insert(GlassContainerVariant variant) =>
        GlassIslandLaw.insertion(
          _rest,
          transition: GlassIslandTransition.matched,
          hasId: true,
          others: const [_neighbour],
          spacing: 20,
          animates: true,
          traits: const MotionTraits(),
          staggers: true,
          container: screen,
          variant: variant,
        );
    final own = insert(variant) as GlassIslandMatches;
    final standard =
        insert(GlassContainerVariant.standard) as GlassIslandMatches;
    expect(own.partnerEnd, appearance.grownFrom(_rest, _neighbour));
    expect(own.partnerEnd, isNot(standard.partnerEnd));
    expect(
      own.delay,
      variant.stagger(GlassIslandLaw.matchOffset(_rest, _neighbour), screen),
    );
    final leaves = GlassIslandLaw.removal(
      _rest,
      transition: GlassIslandTransition.matched,
      hasId: true,
      others: const [_neighbour],
      spacing: 20,
      animates: true,
      traits: const MotionTraits(),
      variant: variant,
    );
    expect(
      (leaves as GlassIslandMatches).partnerEnd,
      appearance.grownFrom(_rest, _neighbour),
    );
  });
}
