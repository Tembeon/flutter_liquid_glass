import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/src/motions/glass_press.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:liquid_glass_renderer/painting.dart';

/// How a glass island comes and goes when no island hands it its
/// identity.
///
/// SwiftUI: `GlassEffectTransition`.
enum GlassIslandTransition {
  /// Grows out of the nearest island within its container's spacing, from
  /// a fifth of its size at that island's center, and shrinks back into
  /// one as it leaves, as iOS morphs glass by its id; an island with no id
  /// or no neighbour that near materializes instead.
  matched,

  /// Fades in with its glass and content while it settles from up to 16
  /// points larger on each side, and fades out growing as it leaves.
  materialize,

  /// Appears and leaves at once.
  identity,
}

/// How iOS 27 glass looks as it comes and goes: grown out of a neighbour or
/// materialized from nothing.
@immutable
final class GlassIslandAppearance {
  /// Creates an appearance.
  const GlassIslandAppearance({
    this.partnerScale = 0.2,
    this.growth = 0.2,
    this.reach = 16,
    this.fadesMatches = true,
  });

  /// The part of its size an island grows out of a neighbour from, at the
  /// neighbour's center, and shrinks into one to.
  final double partnerScale;

  /// How much larger a materializing body starts on each side, as a part
  /// of its extent, at most [reach] points.
  final double growth;

  /// The most a materializing body starts larger on each side, in points.
  final double reach;

  /// Whether glass growing out of a neighbour, or shrinking into one, fades
  /// with it.
  final bool fadesMatches;

  /// iOS 27's.
  static const standard = GlassIslandAppearance();

  /// iOS 27's under Reduce Motion: an island slides at full size and
  /// opaque from its neighbour and materializes by its opacity alone.
  static const reduced = GlassIslandAppearance(
    partnerScale: 1,
    growth: 0,
    reach: 0,
    fadesMatches: false,
  );

  /// The appearance under [traits]: [reduced] under Reduce Motion.
  GlassIslandAppearance under(MotionTraits traits) =>
      traits.reduceMotion ? reduced : this;

  /// Where an island laid out at [rest] grows out of the neighbour at
  /// [partner] from: [partnerScale] of its size, at the neighbour's center.
  Rect grownFrom(Rect rest, Rect partner) => Rect.fromCenter(
    center: partner.center,
    width: rest.width * partnerScale,
    height: rest.height * partnerScale,
  );

  /// The scale a materializing body of [extent] points draws at, at
  /// [presence]: 1 + min(growth x extent, reach) / extent at 0, falling to
  /// 1 at 1.
  double materializeScale(double extent, double presence) {
    if (extent <= 0) return 1;
    final grown = math.min(growth * extent, reach);
    return 1 + (1 - presence.clamp(0.0, 1.0)) * grown / extent;
  }

  @override
  bool operator ==(Object other) =>
      other is GlassIslandAppearance &&
      other.partnerScale == partnerScale &&
      other.growth == growth &&
      other.reach == reach &&
      other.fadesMatches == fadesMatches;

  @override
  int get hashCode => Object.hash(partnerScale, growth, reach, fadesMatches);
}

/// The settings a glass container moves its islands by.
///
/// iOS 27 runs one container law for app islands and bars, with a variant
/// per host; this is the one app islands take.
@immutable
final class GlassContainerVariant {
  /// Creates a variant.
  const GlassContainerVariant({
    required this.transition,
    this.appearance = GlassIslandAppearance.standard,
  });

  /// The spring islands come, go and move on where the change has no
  /// animation of its own; its reduced form, the same response critically
  /// damped, under Reduce Motion.
  final Spring transition;

  /// How islands look as they come and go.
  final GlassIslandAppearance appearance;

  /// How an island's identity flies to another island: on [transition],
  /// and on its reduced form under Reduce Motion.
  MatchPolicy get matchPolicy => MatchPolicy(
    springs: RectSprings.all(transition),
    reducedSprings: RectSprings.all(transition.resolve(reduceMotion: true)),
  );

  /// iOS 27's default container: response 0.5, damping 0.7.
  static const standard = GlassContainerVariant(
    transition: Spring.response(
      0.5,
      dampingRatio: 0.7,
      reduced: Spring.response(0.5),
    ),
  );

  @override
  bool operator ==(Object other) =>
      other is GlassContainerVariant &&
      other.transition == transition &&
      other.appearance == appearance;

  @override
  int get hashCode => Object.hash(transition, appearance);
}

/// What an island does as it comes in or leaves, as [GlassIslandLaw]
/// decides it.
sealed class GlassIslandPlan {
  const GlassIslandPlan();
}

/// The island's identity lives on in another island of the container,
/// which it moves to: nothing leaves.
final class GlassIslandStays extends GlassIslandPlan {
  /// Creates the plan.
  const GlassIslandStays();
}

/// The island appears or leaves at once.
final class GlassIslandCut extends GlassIslandPlan {
  /// Creates the plan.
  const GlassIslandCut();
}

/// The island materializes in, or out, where it is.
final class GlassIslandMaterializes extends GlassIslandPlan {
  /// Creates the plan.
  const GlassIslandMaterializes();
}

/// The island grows out of a neighbour, or shrinks into one.
final class GlassIslandMatches extends GlassIslandPlan {
  /// Creates the plan with the rect at the neighbour's end.
  const GlassIslandMatches(this.partnerEnd);

  /// Where the body starts as it comes in, or ends as it leaves.
  final Rect partnerEnd;
}

/// How iOS 27 decides, for each island on its own, what it does as it
/// comes in or leaves when no island hands it its identity.
///
/// In order: an island leaving whose identity another island of the
/// container holds stays in it, unless Prefer Cross-Fade Transitions
/// refused that match; a change without animation, or an island whose
/// transition is [GlassIslandTransition.identity], cuts; an island with no
/// id, or one that asks to materialize, materializes; under Prefer
/// Cross-Fade Transitions a match is refused and the island materializes;
/// otherwise it matches the nearest island whose edge is within the
/// container's spacing (the gap included), and materializes when none is.
abstract final class GlassIslandLaw {
  /// What an island laid out at [rest] does as it comes in, beside
  /// [others] in its container.
  static GlassIslandPlan insertion(
    Rect rest, {
    required GlassIslandTransition transition,
    required bool hasId,
    required Iterable<Rect> others,
    required double spacing,
    required bool animates,
    required MotionTraits traits,
    GlassIslandAppearance appearance = GlassIslandAppearance.standard,
  }) => _plan(
    rest,
    transition: transition,
    hasId: hasId,
    others: others,
    spacing: spacing,
    animates: animates,
    traits: traits,
    appearance: appearance,
  );

  /// What an island last presented at [presented] does as it leaves,
  /// beside [others] in its container; [reused] when another island of the
  /// container holds its identity now.
  static GlassIslandPlan removal(
    Rect presented, {
    required GlassIslandTransition transition,
    required bool hasId,
    required Iterable<Rect> others,
    required double spacing,
    required bool animates,
    required MotionTraits traits,
    bool reused = false,
    GlassIslandAppearance appearance = GlassIslandAppearance.standard,
  }) => reused && !traits.prefersCrossFade
      ? const GlassIslandStays()
      : _plan(
    presented,
    transition: transition,
    hasId: hasId,
    others: others,
    spacing: spacing,
    animates: animates,
    traits: traits,
    appearance: appearance,
  );

  static GlassIslandPlan _plan(
    Rect rect, {
    required GlassIslandTransition transition,
    required bool hasId,
    required Iterable<Rect> others,
    required double spacing,
    required bool animates,
    required MotionTraits traits,
    required GlassIslandAppearance appearance,
  }) {
    if (!animates || transition == GlassIslandTransition.identity) {
      return const GlassIslandCut();
    }
    if (!hasId ||
        transition == GlassIslandTransition.materialize ||
        traits.prefersCrossFade) {
      return const GlassIslandMaterializes();
    }
    final partner = partnerOf(rect, others, spacing: spacing);
    if (partner == null) return const GlassIslandMaterializes();
    return GlassIslandMatches(
      appearance.under(traits).grownFrom(rect, partner),
    );
  }

  /// The island of [others] nearest [rect] whose edge is within [spacing]
  /// of its edge, or null for none.
  static Rect? partnerOf(
    Rect rect,
    Iterable<Rect> others, {
    required double spacing,
  }) {
    Rect? best;
    var nearest = double.infinity;
    for (final other in others) {
      final dx = math.max(
        0,
        math.max(other.left - rect.right, rect.left - other.right),
      );
      final dy = math.max(
        0,
        math.max(other.top - rect.bottom, rect.top - other.bottom),
      );
      final gap = math.sqrt(dx * dx + dy * dy);
      if (gap <= spacing + 1e-6 && gap < nearest) {
        nearest = gap;
        best = other;
      }
    }
    return best;
  }
}

/// The glass of one island: where its body is drawn while its identity
/// flies, its presence while it comes in, and the press of a touch on an
/// interactive island.
final class GlassIslandMotion extends Motion {
  /// Creates the motion of an island of [shape], fully present.
  GlassIslandMotion(this._shape, {super.clock});

  LiquidShape _shape;

  /// The outline of the glass.
  LiquidShape get shape => _shape;
  set shape(LiquidShape value) {
    if (value == _shape) return;
    _shape = value;
    changed();
  }

  /// The island's laid out size, which a materializing body grows from.
  Size size = Size.zero;

  Rect? _placed;

  late final MotionValue<double> _presence = own(
    MotionValue<double>(1, restDistance: () => MotionRest.opacity),
  );

  // How a materializing body grows, or null for a body that only fades.
  GlassIslandAppearance? _materializing;

  /// The press of a touch on the island, drawn on its body ([frame]) once
  /// a host feeds it touches.
  late final GlassPress press = own(GlassPress());

  /// The body as it draws now, pressed.
  GlassFrame get frame => press.pressing(_body);

  GlassFrame get _body {
    final p = _presence.valueAt(now);
    if (p >= 1) return GlassFrame(shape: _shape, rect: _placed);
    final extent = _placed?.size ?? size;
    final appearance = _materializing;
    return GlassFrame(
      shape: _shape,
      rect: _placed,
      opacity: p,
      scaleX: appearance?.materializeScale(extent.width, p) ?? 1,
      scaleY: appearance?.materializeScale(extent.height, p) ?? 1,
    );
  }

  /// Draws the body at [rect] in the island's box, or over the box when
  /// null: where its identity's flight is.
  void place(Rect? rect) {
    if (rect == _placed) return;
    _placed = rect;
    changed();
  }

  /// Materializes the body from nothing at [t] on [spring], settling from
  /// larger as [appearance] has it.
  void materialize(
    double t,
    Spring spring, {
    required GlassIslandAppearance appearance,
  }) {
    _materializing = appearance;
    _appear(t, spring);
  }

  /// Fades the body in at [t] on [spring], at its size: while its flight
  /// grows it out of a neighbour.
  void fadeIn(double t, Spring spring) {
    _materializing = null;
    _appear(t, spring);
  }

  void _appear(double t, Spring spring) {
    _presence.snap(t, 0);
    _presence.retarget(t, 1, spring: spring);
  }
}

/// The glass of an island that left with no island taking its identity:
/// its container shrinks it into a neighbour, or materializes it out, then
/// keeps it unseen.
final class GlassIslandLeaveMotion extends Motion {
  /// Creates the motion, unseen.
  GlassIslandLeaveMotion({super.clock});

  late final MotionRect _rect = own(
    MotionRect(Rect.zero, springs: const RectSprings.all(Spring.smooth)),
  );

  late final MotionValue<double> _presence = own(
    MotionValue<double>(0, restDistance: () => MotionRest.opacity),
  );

  LiquidShape _shape = LiquidRoundedSuperellipse.capsule;
  GlassIslandAppearance? _materializing;
  bool _active = false;

  /// Whether a leaving body draws now.
  bool get isActive => _active;

  /// The body as it draws now: unseen while nothing leaves.
  GlassFrame get frame {
    if (!_active) return const GlassFrame(rect: Rect.zero, opacity: 0);
    final t = now;
    final rect = _rect.valueAt(t);
    final p = _presence.valueAt(t);
    final appearance = _materializing;
    return GlassFrame(
      shape: _shape,
      rect: rect,
      opacity: p,
      scaleX: appearance?.materializeScale(rect.width, p) ?? 1,
      scaleY: appearance?.materializeScale(rect.height, p) ?? 1,
    );
  }

  /// Starts a body of [shape] leaving at [t] from [from] as [plan] says, on
  /// [springs], looking as [appearance] has it.
  void leave(
    double t, {
    required Rect from,
    required GlassIslandPlan plan,
    required LiquidShape shape,
    required RectSprings springs,
    required GlassIslandAppearance appearance,
  }) {
    _shape = shape;
    _rect.snap(t, from);
    _presence.snap(t, 1);
    switch (plan) {
      case GlassIslandStays() || GlassIslandCut():
        _active = false;
        changed();
        return;
      case GlassIslandMaterializes():
        _materializing = appearance;
        _presence.retarget(t, 0, spring: springs.center);
      case GlassIslandMatches(:final partnerEnd):
        _materializing = null;
        _rect.retarget(t, partnerEnd, springs: springs);
        if (appearance.fadesMatches) {
          _presence.retarget(t, 0, spring: springs.center);
        }
    }
    _active = true;
    changed();
  }

  /// Hides the body once it rests, as of [t].
  void hideAtRest(double t) {
    if (!_active || !restsAt(t)) return;
    stop();
  }

  /// Hides the body now, its springs stopped where they stand.
  void stop() {
    if (!_active) return;
    _active = false;
    final t = now;
    if (!restsAt(t)) {
      _rect.snap(t, _rect.valueAt(t));
      _presence.snap(t, _presence.valueAt(t));
    }
    changed();
  }
}
