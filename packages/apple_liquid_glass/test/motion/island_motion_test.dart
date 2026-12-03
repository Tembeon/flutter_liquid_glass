import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/src/motions/island_motion.dart'
    show GlassContainerTuning;
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/painting.dart';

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

  test("an island grows out of a fifth of its size at its neighbour's "
      'center; under Reduce Motion it slides at full size', () {
    expect(
      GlassIslandAppearance.standard.grownFrom(
        _rest,
        const Rect.fromLTWH(0, 0, 40, 40),
      ),
      Rect.fromCenter(center: const Offset(20, 20), width: 16, height: 8),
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
    final policy = GlassIslandLaw.matchPolicy;
    expect(policy.springs, const RectSprings.all(transition));
    expect(
      policy.reducedSprings,
      const RectSprings.all(Spring.response(0.5)),
    );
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

  test('a body leaving without a neighbour fades out growing and is unseen '
      'once it rests', () {
    final motion = GlassIslandLeaveMotion();
    expect(motion.frame.opacity, 0);
    motion.leave(
      0,
      from: const Rect.fromLTWH(0, 0, 100, 40),
      plan: const GlassIslandMaterializes(),
      shape: LiquidRoundedSuperellipse.capsule,
      springs: const RectSprings.all(Spring.smooth),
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
        shape: LiquidRoundedSuperellipse.capsule,
        springs: const RectSprings.all(Spring.smooth),
        appearance: appearance,
      );
      motion.advance(0.1);
      final frame = motion.frame;
      expect(frame.rect!.left, greaterThan(0));
      expect(frame.scaleX, 1);
      expect(frame.opacity < 1, fades);
    }
  });
}
