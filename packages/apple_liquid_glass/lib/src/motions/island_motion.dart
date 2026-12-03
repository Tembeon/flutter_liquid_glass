import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/src/motions/glass_press.dart';
import 'package:flutter/painting.dart';
import 'package:liquid_glass_renderer/painting.dart';
import 'package:meta/meta.dart';

/// How a glass island comes and goes when no island hands it its
/// identity.
///
/// SwiftUI: `GlassEffectTransition`.
///
/// See also:
///
///  * [GlassIslandLaw], which decides what an island does under one.
///  * [GlassIslandAppearance], how a match or a materialization looks.
enum GlassIslandTransition {
  /// Grows out of the nearest island within its container's spacing, from
  /// a fifth of its size at that island's center as it stood before the
  /// change, an island leaving in the same change included, and shrinks
  /// back into one as it leaves, as iOS morphs glass by its id; an island
  /// with no id or no neighbour that near materializes instead.
  matched,

  /// Fades in with its glass and content while it settles from up to 16
  /// points larger on each side, and fades out growing as it leaves.
  materialize,

  /// Appears and leaves at once.
  identity,
}

/// How iOS 27 glass looks as it comes and goes: grown out of a neighbour or
/// materialized from nothing.
///
/// From UIKit's code, checked on the iOS 27.2 simulator: [standard]
/// (islands passport, "Spec").
///
/// See also:
///
///  * [GlassIslandTransition], which of the two an island asks for.
///  * [GlassIslandMotion], which draws an island with it.
@immutable
final class GlassIslandAppearance {
  /// Creates an appearance.
  const GlassIslandAppearance({
    this.partnerScale = 0.2,
    this.growth = 0.2,
    this.reach = 16,
    this.fadesMatches = true,
  });

  /// The part of the smaller of its size and a neighbour's, on each axis,
  /// that an island grows out of the neighbour from, and shrinks into one
  /// to; at 1 the island slides at its own size.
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
  /// [partner] from: [partnerScale] of the smaller of the two sizes on each
  /// axis, about the center of a rect that size inside the neighbour at its
  /// corner facing the island, its far edge on an axis where the two stand
  /// level, so a neighbour of the island's size starts it at its center.
  ///
  /// Measured on the iOS 27.2 simulator (islands passport, "Spec").
  Rect grownFrom(Rect rest, Rect partner) {
    final width = math.min(rest.width, partner.width);
    final height = math.min(rest.height, partner.height);
    double facing(double at, double start, double end, double extent) =>
        at < (start + end) / 2 ? start + extent / 2 : end - extent / 2;
    final center = Offset(
      facing(rest.center.dx, partner.left, partner.right, width),
      facing(rest.center.dy, partner.top, partner.bottom, height),
    );
    return partnerScale >= 1
        ? Rect.fromCenter(
            center: center,
            width: rest.width,
            height: rest.height,
          )
        : Rect.fromCenter(
            center: center,
            width: width * partnerScale,
            height: height * partnerScale,
          );
  }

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

/// The springs of iOS 27's glass container law, one per host variant.
///
/// From UIKit's code (islands passport, "Spec").
@internal
abstract final class GlassContainerTuning {
  /// The default container's, which app islands take: response 0.5,
  /// damping 0.7; critically damped at the same response under Reduce
  /// Motion.
  static const standard = Spring.response(
    0.5,
    dampingRatio: 0.7,
    reduced: Spring.response(0.5),
  );

  /// The toolbar variant's, which glass bars run: response 0.416, damping
  /// 0.75; critically damped at the same response under Reduce Motion.
  static const toolbar = Spring.response(
    0.416,
    dampingRatio: 0.75,
    reduced: Spring.response(0.416),
  );

  /// How long an island growing out of a neighbour under the default
  /// container's animation holds its appearance, in seconds, for an
  /// [offset] from where it starts to where it rests in a [container] of
  /// that size: 0.1 + min(0.2, 0.4 r), r = |offset| / |container|.
  ///
  /// From UIKit's code, checked on the iOS 27.2 simulator (islands
  /// passport, "Spec"). NEAR: the timer fires a frame or two later there.
  static double standardStagger(Offset offset, Size container) {
    final extent = math.sqrt(
      container.width * container.width + container.height * container.height,
    );
    final r = extent <= 0 ? 0.0 : offset.distance / extent;
    return 0.1 + math.min(0.2, 0.4 * r);
  }
}

/// What an island does as it comes in or leaves, as [GlassIslandLaw]
/// decides it.
///
/// See also:
///
///  * [GlassIslandLaw], which decides it.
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
  const GlassIslandMatches(this.partnerEnd, {this.delay = 0});

  /// Where the body starts as it comes in, or ends as it leaves.
  final Rect partnerEnd;

  /// How long an island coming in holds its appearance (its opacity and
  /// its tint) while its shape already moves, in seconds.
  final double delay;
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
/// container's spacing (the gap included, never for a spacing of 0) and
/// that is not a third or less of its area, and materializes when none is.
///
/// From UIKit's code, checked on the iOS 27.2 simulator (islands passport,
/// "Spec").
///
/// See also:
///
///  * [GlassIslandPlan], what it answers.
///  * [GlassIslandTransition], what an island asks for.
abstract final class GlassIslandLaw {
  /// How many times its area an island must be to pass over a neighbour
  /// as its partner: a 180 x 120 island ignores a 60 x 40 one, while a big
  /// partner for a small island is fine.
  static const double partnerAreaRatio = 3;

  /// How the islands of a container move where a change has no animation of
  /// its own, iOS 27's default container animation: response 0.5, damping
  /// 0.7, critically damped under Reduce Motion.
  static final MatchPolicy matchPolicy = MatchPolicy(
    springs: const RectSprings.all(GlassContainerTuning.standard),
    reducedSprings: RectSprings.all(
      GlassContainerTuning.standard.resolve(reduceMotion: true),
    ),
  );

  /// What an island laid out at [rest] does as it comes in, beside
  /// [others] in its container: the other islands where they stood before
  /// the change and the islands that left in it, as iOS reads a partner, so
  /// a removed and an inserted island with different ids cross-morph.
  ///
  /// Where the change runs the default container's animation ([staggers]),
  /// an island that grows out of a partner holds its appearance for
  /// [GlassContainerTuning.standardStagger] of its offset in a [container]
  /// of that size, unless the partner comes in or leaves in the same change
  /// (one of [changing]) or Reduce Motion is on.
  static GlassIslandPlan insertion(
    Rect rest, {
    required GlassIslandTransition transition,
    required bool hasId,
    required Iterable<Rect> others,
    required double spacing,
    required bool animates,
    required MotionTraits traits,
    Iterable<Rect> changing = const [],
    bool staggers = false,
    Size container = Size.zero,
  }) {
    final plan = _plan(
      rest,
      transition: transition,
      hasId: hasId,
      others: others,
      spacing: spacing,
      animates: animates,
      traits: traits,
    );
    if (plan is! GlassIslandMatches || !staggers || traits.reduceMotion) {
      return plan;
    }
    final partner = partnerOf(rest, others, spacing: spacing);
    if (partner == null || changing.contains(partner)) return plan;
    return GlassIslandMatches(
      plan.partnerEnd,
      delay: GlassContainerTuning.standardStagger(
        rest.center - plan.partnerEnd.center,
        container,
      ),
    );
  }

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
        );

  static GlassIslandPlan _plan(
    Rect rect, {
    required GlassIslandTransition transition,
    required bool hasId,
    required Iterable<Rect> others,
    required double spacing,
    required bool animates,
    required MotionTraits traits,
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
      GlassIslandAppearance.standard.under(traits).grownFrom(rect, partner),
    );
  }

  /// The island of [others] nearest [rect] whose edge is within [spacing] of
  /// its edge, or null for none: of two as near, the earlier in [others], as
  /// iOS takes the leading one.
  ///
  /// A spacing of 0 has none, and an island of [others] [partnerAreaRatio]
  /// times smaller than [rect] or less is passed over. The spacing counts the
  /// gap itself.
  static Rect? partnerOf(
    Rect rect,
    Iterable<Rect> others, {
    required double spacing,
  }) {
    if (spacing <= 0) return null;
    final area = rect.width * rect.height;
    Rect? best;
    var nearest = double.infinity;
    for (final other in others) {
      final otherArea = other.width * other.height;
      if (otherArea <= 0 || area >= partnerAreaRatio * otherArea) continue;
      final dx = math.max(
        0,
        math.max(other.left - rect.right, rect.left - other.right),
      );
      final dy = math.max(
        0,
        math.max(other.top - rect.bottom, rect.top - other.bottom),
      );
      final gap = math.sqrt(dx * dx + dy * dy);
      if (gap <= spacing + 1e-6 && gap < nearest - 1e-6) {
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
///
/// See also:
///
///  * [GlassIslandLaw], which decides how it comes and goes.
///  * [GlassIslandAppearance], how that looks.
///  * `GlassIsland`, the widget it draws for.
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

  // The resolved tint of the island's glass, and the two a change of it
  // mixes between.
  Color? _tint;
  Color? _mixFrom;
  Color? _mixTo;
  late final MotionValue<double> _mix = own(
    MotionValue<double>(1, restDistance: () => MotionRest.opacity),
  );

  /// The body as it draws now, pressed.
  GlassFrame get frame => press.pressing(_body);

  GlassFrame get _body {
    final t = now;
    final p = _presence.valueAt(t);
    final mixing = !_mix.restsAt(t);
    final tint = mixing ? _mixedTint(t) : _tint;
    if (p >= 1) {
      return GlassFrame(
        shape: _shape,
        rect: _placed,
        tint: mixing ? tint : null,
      );
    }
    final extent = _placed?.size ?? size;
    final appearance = _materializing;
    return GlassFrame(
      shape: _shape,
      rect: _placed,
      opacity: p,
      tint: appearingTint(tint, p, materializing: appearance != null),
      scaleX: appearance?.materializeScale(extent.width, p) ?? 1,
      scaleY: appearance?.materializeScale(extent.height, p) ?? 1,
    );
  }

  /// [tint] as a body [presence] of the way in draws it: by presence^2 of
  /// its alpha where the body materializes, by presence where it grows out
  /// of a neighbour, both under the body's own opacity.
  ///
  /// Measured on the iOS 27.2 simulator (islands passport, "Spec").
  static Color? appearingTint(
    Color? tint,
    double presence, {
    required bool materializing,
  }) {
    if (tint == null) return null;
    final p = presence.clamp(0.0, 1.0);
    return tint.withValues(alpha: tint.a * (materializing ? p * p : p));
  }

  /// The island's glass has [tint], resolved for its context, as of [t]: on
  /// [spring] the body mixes to it from the tint it draws, frame by frame,
  /// a tint coming or going by its alpha alone; with no spring, or an
  /// immediate one, it takes it at once, as when the glass turns clear or
  /// regular in the same change.
  ///
  /// Measured on the iOS 27.2 simulator (islands passport, "Spec"). NEAR:
  /// the mix runs straight through the colors' channels, where iOS mixes
  /// them in a perceptual space.
  void tintTo(double t, Color? tint, {Spring? spring}) {
    if (tint == _tint) return;
    final from = _mix.restsAt(t) ? _tint : _mixedTint(t);
    _tint = tint;
    if (spring == null ||
        spring.isImmediate ||
        (from == null && tint == null)) {
      _mix.snap(t, 1);
      changed();
      return;
    }
    _mixFrom = from ?? tint!.withValues(alpha: 0);
    _mixTo = tint ?? from!.withValues(alpha: 0);
    _mix.snap(t, 0);
    _mix.retarget(t, 1, spring: spring);
  }

  Color? _mixedTint(double t) =>
      Color.lerp(_mixFrom, _mixTo, _mix.valueAt(t).clamp(0.0, 1.0));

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

  /// Fades the body in at [t] on [spring], at its size, after [delay]
  /// seconds: while its flight grows it out of a neighbour.
  void fadeIn(double t, Spring spring, {double delay = 0}) {
    _materializing = null;
    _appear(t, spring, delay: delay);
  }

  void _appear(double t, Spring spring, {double delay = 0}) {
    _presence.snap(t, 0);
    _presence.retarget(t, 1, spring: spring, delay: delay);
  }
}

/// The glass of an island that left with no island taking its identity:
/// its container shrinks it into a neighbour, or materializes it out, then
/// keeps it unseen.
///
/// See also:
///
///  * [GlassIslandMotion], the island while it is there.
///  * [GlassIslandPlan], how it leaves.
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
  Color? _tint;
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
      tint: p >= 1
          ? null
          : GlassIslandMotion.appearingTint(
              _tint,
              p,
              materializing: appearance != null,
            ),
      scaleX: appearance?.materializeScale(rect.width, p) ?? 1,
      scaleY: appearance?.materializeScale(rect.height, p) ?? 1,
    );
  }

  /// Starts a body of [shape] and [tint], resolved, leaving at [t] from
  /// [from] as [plan] says, on [springs], looking as [appearance] has it.
  void leave(
    double t, {
    required Rect from,
    required GlassIslandPlan plan,
    required LiquidShape shape,
    required RectSprings springs,
    required GlassIslandAppearance appearance,
    Color? tint,
  }) {
    _shape = shape;
    _tint = tint;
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
