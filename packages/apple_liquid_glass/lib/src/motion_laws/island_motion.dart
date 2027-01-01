import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/followed.dart';
import 'package:apple_liquid_glass/src/motion_laws/glass_press_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/lost_lift.dart';
import 'package:flutter/painting.dart';
import 'package:meta/meta.dart';

export 'package:apple_liquid_glass/foundation.dart' show GlassFrame;
export 'package:apple_liquid_glass/motion/animation.dart'
    show MatchPolicy, MotionTraits, RectAnimation, RectVelocity, Spring;
export 'package:liquid_glass_renderer/painting.dart'
    show
        LiquidOval,
        LiquidPathShape,
        LiquidRoundedRectangle,
        LiquidRoundedSuperellipse,
        LiquidShape;

/// How a glass island comes and goes when no island hands it its
/// identity.
///
/// SwiftUI: `GlassEffectTransition`.
enum GlassIslandTransition() {
  /// Grows out of the nearest island within its container's spacing, from
  /// a fifth of its size at that island's center as it stood before the
  /// change, an island leaving in the same change included, and shrinks
  /// back into one as it leaves, as iOS morphs glass by its id; an island
  /// with no id or no neighbour that near materializes instead.
  matched,

  /// Fades in with its glass and content while it settles from up to 16
  /// points larger on each axis and sharpens from a blur, apart from its
  /// neighbours until it is fully there, and fades out growing and
  /// blurring as it leaves.
  materialize,

  /// Appears and leaves at once.
  identity,
}

/// How iOS 27 glass looks as it comes and goes: grown out of a neighbour or
/// materialized from nothing.
@immutable
final class const GlassIslandAppearance({
  /// The part of the smaller of its size and a neighbour's, on each axis,
  /// that an island grows out of the neighbour from, and shrinks into one
  /// to; at 1 the island slides at its own size. iOS 27's is 0.2 (islands
  /// passport, per-change resolution, start rect; measured on the iOS 27.2
  /// simulator).
  final double partnerScale = 0.2,

  /// How much larger a materializing body starts on each axis, as a part
  /// of its extent, at most [reach] points. iOS 27's is 0.2 (islands
  /// passport, materialize; measured on the iOS 27.2 simulator).
  final double growth = 0.2,

  /// The most a materializing body starts larger on each axis, in points.
  /// iOS 27's is 16 (islands passport, materialize; measured on the iOS
  /// 27.2 simulator).
  final double reach = 16,

  /// Whether what lies on an island that grows out of a neighbour, or shrinks
  /// into one, fades as it does. The glass itself stays as dense as the
  /// neighbour's both ways (islands passport, timing), where that shows whole.
  final bool fadesMatches = true,

  /// The blur over a materializing body and its content as it starts, in
  /// points, falling to none as it comes fully in (islands passport,
  /// materialize: gaussian blur 10 (1 - p) over glass and content, iOS 27.2
  /// simulator). The radius stands as a sigma, as Core Animation's blur
  /// radius acts as a standard deviation (menu-button passport, fusion:
  /// the best fit 1.0 times).
  final double blur = 10,
}) {
  /// Creates an appearance.
  this;

  /// iOS 27's.
  static const standard = GlassIslandAppearance();

  /// iOS 27's under Reduce Motion: an island slides at full size and
  /// opaque from its neighbour and materializes by its opacity alone, with
  /// no scale and no blur (islands passport, materialize, Reduce Motion;
  /// measured on the iOS 27.2 simulator). That the sliding island stays
  /// opaque is not recorded.
  static const reduced = GlassIslandAppearance(
    partnerScale: 1,
    growth: 0,
    reach: 0,
    fadesMatches: false,
    blur: 0,
  );

  /// The appearance under [traits]: [reduced] under Reduce Motion, which
  /// Prefer Cross-Fade Transitions requires.
  GlassIslandAppearance under(MotionTraits traits) =>
      traits.reduceMotion ? reduced : this;

  /// Where an island laid out at [rest] grows out of the neighbour at
  /// [partner] from: [partnerScale] of the smaller of the two sizes on each
  /// axis, about the center of a rect that size inside the neighbour at its
  /// corner facing the island, its far edge on an axis where the two stand
  /// level, so a neighbour of the island's size starts it at its center
  /// (islands passport, start rect, iOS 27.2 simulator: 60 x 40 to the right
  /// of a 140 x 120 neighbour at (10, 377) starts at 12 x 8 about
  /// (120, 477); above one at (131, 467) about (241, 487)). An island inside
  /// the neighbour, as one that leaves a union or joins one is, grows out of
  /// its own center (islands passport, split and merge: an 80 x 50 island
  /// split off a 170 x 50 union starts at 16 x 10 about its own center).
  Rect grownFrom(Rect rest, Rect partner) {
    final width = math.min(rest.width, partner.width);
    final height = math.min(rest.height, partner.height);
    double facing(double at, double start, double end, double extent) =>
        at < (start + end) / 2 ? start + extent / 2 : end - extent / 2;
    const slack = 1e-6;
    final inside =
        rest.left >= partner.left - slack &&
        rest.top >= partner.top - slack &&
        rest.right <= partner.right + slack &&
        rest.bottom <= partner.bottom + slack;
    final center = inside
        ? rest.center
        : Offset(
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

  /// The blur over a materializing body at [presence]: [blur] at 0,
  /// falling to none at 1.
  double materializeBlur(double presence) =>
      blur * (1 - presence.clamp(0.0, 1.0));

  /// This appearance for content of the size [box] that comes and goes in
  /// glass that stays: it fades, under Reduce Motion too, and scales from
  /// [partnerScale] where it is as wide as it is tall, as a bar's item does.
  ///
  /// NEAR: a bar scales each of its items about its own center (bars passport,
  /// item transitions), and longer content, which is one piece here, shrinks
  /// by as many points as an item of its height, not into its center.
  GlassIslandAppearance ofContent(Size box) => GlassIslandAppearance(
    partnerScale: box.longestSide <= 0
        ? partnerScale
        : 1 - (1 - partnerScale) * box.shortestSide / box.longestSide,
    growth: growth,
    reach: reach,
    blur: blur,
  );

  // The content of a body laid out at [box] that grows out of a neighbour,
  // or shrinks into one, at [presence]: from [partnerScale] of its size
  // about the body's center, which carries it from the neighbour, blurred
  // by [blur], in place once the body is fully there. It shows by [opacity] in
  // the glass.
  static GlassFrame _matchedContent(
    GlassIslandAppearance appearance,
    Size box,
    double presence, {
    required LiquidShape shape,
    required double opacity,
  }) {
    if (presence >= 1) return GlassFrame(shape: shape);
    final rest = Offset.zero & box;
    return GlassMemberContentMotion.contentFrame(
      rest,
      appearance.grownFrom(rest, rest),
      presence,
      shape: shape,
      blur: appearance.blur,
      opacity: opacity,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GlassIslandAppearance &&
      other.partnerScale == partnerScale &&
      other.growth == growth &&
      other.reach == reach &&
      other.fadesMatches == fadesMatches &&
      other.blur == blur;

  @override
  int get hashCode =>
      Object.hash(partnerScale, growth, reach, fadesMatches, blur);

  @override
  String toString() =>
      'GlassIslandAppearance(partnerScale: $partnerScale, growth: $growth, '
      'reach: $reach, fadesMatches: $fadesMatches, blur: $blur)';
}

/// The springs of iOS 27's glass container law, one per host variant.
@internal
abstract final class GlassContainerTuning() {
  /// The default container's, which app islands take: response 0.5,
  /// damping 0.7; critically damped at the same response under Reduce
  /// Motion (islands passport, timing; measured on the iOS 27.2 simulator).
  static const standard = Spring.response(
    0.5,
    dampingRatio: 0.7,
    reduced: Spring.response(0.5),
  );

  /// The default container's for an island that only moves: response 0.5,
  /// critically damped (measured on the iOS 27.3 simulator: an island moved
  /// 20, 30 and 130 points beside another).
  static const standardMove = Spring.response(0.5);

  /// The toolbar variant's, which glass bars run: response 0.416, damping
  /// 0.75 (islands passport, timing; measured on the iOS 27.2 simulator), under
  /// Reduce Motion too (measured on the iOS 27.3 simulator: a bar's capsules on
  /// a push, on a pop and as a toolbar's items are replaced).
  static const toolbar = Spring.response(0.416, dampingRatio: 0.75);

  /// The search variant's, which the search field runs: response 0.25,
  /// damping 0.9; critically damped at the same response under Reduce
  /// Motion (islands passport, timing; measured on the iOS 27.2 simulator).
  static const search = Spring.response(
    0.25,
    dampingRatio: 0.9,
    reduced: Spring.response(0.25),
  );
}

/// The animation a glass container runs as its islands come, go and
/// change: the default container an app takes, the variants iOS 27 runs for
/// glass bars and the search field, or an app's own.
///
/// UIKit: the toolbar and search variants its bars' and search field's
/// glass containers run. SwiftUI: the default animation of a
/// `GlassEffectContainer` ([standard]).
///
/// A variant sets the spring the islands move on, how long an island growing
/// out of a partner stays in it first ([stagger]), how the partner swells
/// and is pushed ([partner]), and how islands grow, materialize and fade
/// ([appearance]) (islands passport, one API and timing; measured on the iOS
/// 27.2 simulator).
///
/// ```dart
/// GlassContainer(
///   variant: GlassContainerVariant.toolbar,
///   spacing: 12,
///   child: Row(children: items),
/// )
/// ```
///
/// See also:
///
///  * `GlassContainer.variant`, the variant a container runs by default.
///  * `GlassContainerChange.variant`, the variant one change asks for.
@immutable
final class const GlassContainerVariant({
  /// The spring the islands come, go, join and split on, and turn to another
  /// tint. Under Reduce Motion those of [standard] and [search] are critically
  /// damped at the same response ([Spring.reduced]), and [toolbar]'s stays as
  /// it is, as UIKit's do.
  required final Spring spring,

  /// The spring an island that only moves or takes another size slides on,
  /// glass that goes on as an island of another container of its slot, and what
  /// `withGlassContainerAnimation` takes along; [spring] where null.
  ///
  /// [standard]'s does not overshoot. [toolbar] has none, as UIKit's bars move
  /// their capsules on the one spring (measured on the iOS 27.3 simulator).
  /// NEAR: [search] has none either.
  final Spring? moveSpring,

  /// The shortest hold of an island growing out of a partner, in seconds
  /// ([stagger]).
  final double minHold = 0.1,

  /// The most the island's offset from its partner adds to the hold, in
  /// seconds ([stagger]).
  final double maxHold = 0.2,

  /// The hold the island's offset adds for each container diagonal it
  /// spans, in seconds ([stagger]).
  final double holdFactor = 0.4,

  /// How the partner of an island that grows out of it or shrinks into it
  /// swells and is pushed.
  final GlassPartnerMotionStyle partner = GlassPartnerMotionStyle.standard,

  /// How islands grow out of a partner, materialize and fade.
  final GlassIslandAppearance appearance = GlassIslandAppearance.standard,

  /// A name for the variant in debug output.
  final String? debugLabel,
}) {
  /// Creates a variant of the container law.
  this : assert(minHold >= 0 && maxHold >= 0 && holdFactor >= 0, 'Holds wait.');

  /// The default container's, which app islands take: response 0.5,
  /// damping 0.7, a hold of 0.1 + min(0.2, 0.4 r), r the island's offset
  /// from its partner over the container's diagonal. An island that only moves
  /// slides at the same response without overshoot.
  static const standard = GlassContainerVariant(
    spring: GlassContainerTuning.standard,
    moveSpring: GlassContainerTuning.standardMove,
    debugLabel: 'standard',
  );

  /// The toolbar's, which glass bars and their items run: response 0.416,
  /// damping 0.75, under Reduce Motion too, a hold of
  /// 0.083 + min(0.166, 0.33 r) (islands passport, timing; measured on the iOS
  /// 27.2 simulator), and a quicker swell and push of the partner
  /// ([GlassPartnerMotionStyle.toolbar]).
  static const toolbar = GlassContainerVariant(
    spring: GlassContainerTuning.toolbar,
    minHold: 0.083,
    maxHold: 0.166,
    holdFactor: 0.33,
    partner: GlassPartnerMotionStyle.toolbar,
    debugLabel: 'toolbar',
  );

  /// The search field's: response 0.25, damping 0.9 (islands passport,
  /// timing; measured on the iOS 27.2 simulator), a swell of at most 10
  /// points ([GlassPartnerMotionStyle.search]), and the default's hold,
  /// whose source for the search variant is not recorded (NEAR).
  static const search = GlassContainerVariant(
    spring: GlassContainerTuning.search,
    partner: GlassPartnerMotionStyle.search,
    debugLabel: 'search',
  );

  /// How an island's identity flies to its new place under this variant:
  /// on [spring].
  MatchPolicy get matchPolicy =>
      MatchPolicy(animation: RectAnimation.all(spring));

  /// How long an island growing out of a partner under this variant's
  /// animation stays in it before it sets off, in seconds, for its [offset]
  /// from the partner ([GlassIslandLaw.matchOffset]) in a [container] of
  /// that size: [minHold] + min([maxHold], [holdFactor] r), r = |offset| /
  /// |container| (islands passport, timing; iOS 27.2 simulator: 0.185 s at an
  /// offset of 110 points, 0.267 s at (200, 300) on a 402 x 874 screen, the
  /// formula's 0.146 / 0.249 and a frame or two of the timer).
  double stagger(Offset offset, Size container) {
    final extent = math.sqrt(
      container.width * container.width + container.height * container.height,
    );
    final r = extent <= 0 ? 0.0 : offset.distance / extent;
    return minHold + math.min(maxHold, holdFactor * r);
  }

  @override
  bool operator ==(Object other) =>
      other is GlassContainerVariant &&
      other.spring == spring &&
      other.moveSpring == moveSpring &&
      other.minHold == minHold &&
      other.maxHold == maxHold &&
      other.holdFactor == holdFactor &&
      other.partner == partner &&
      other.appearance == appearance;

  @override
  int get hashCode => Object.hash(
    spring,
    moveSpring,
    minHold,
    maxHold,
    holdFactor,
    partner,
    appearance,
  );

  @override
  String toString() => debugLabel != null
      ? 'GlassContainerVariant.$debugLabel'
      : 'GlassContainerVariant(spring: $spring, moveSpring: $moveSpring, '
            'minHold: $minHold, maxHold: $maxHold, holdFactor: $holdFactor)';
}

/// How a body growing out of a neighbour stands and moves when it turns to
/// leave, or a body shrinking into one when its island comes back: the
/// turn picks it up from there with its velocity (islands passport,
/// interruption, iOS 27.2 simulator: a match turned after its hold keeps
/// the velocity of its center and its opacity).
@immutable
final class const GlassIslandMomentum({
  /// How present the body is, 0 gone to 1 fully there.
  required final double presence,

  /// How fast [presence] changes, per second.
  final double presenceVelocity = 0,

  /// How fast the body's rect moves, in points per second.
  final RectVelocity velocity = RectVelocity.zero,

  /// How present a body whose glass shows in full is at the least: 1 for glass
  /// that fades with its content, 0 for that of a body that runs together with
  /// the neighbour it grows out of, whose content alone fades.
  final double denseFrom = 1,

  /// The tint of the neighbour a body shrinks into, which its glass takes as
  /// [presence] goes, or null for that of no tint.
  final Color? neighbourTint,
}) {
  /// Creates a momentum.
  this;

  /// This momentum of a body in a container that shows with [opacity].
  GlassIslandMomentum under(double opacity) => opacity >= 1
      ? this
      : GlassIslandMomentum(
          presence: presence * opacity,
          presenceVelocity: presenceVelocity * opacity,
          velocity: velocity,
          denseFrom: math.max(presence, denseFrom),
          neighbourTint: neighbourTint,
        );

  @override
  bool operator ==(Object other) =>
      other is GlassIslandMomentum &&
      other.presence == presence &&
      other.presenceVelocity == presenceVelocity &&
      other.velocity == velocity &&
      other.denseFrom == denseFrom &&
      other.neighbourTint == neighbourTint;

  @override
  int get hashCode => Object.hash(
    presence,
    presenceVelocity,
    velocity,
    denseFrom,
    neighbourTint,
  );

  @override
  String toString() =>
      'GlassIslandMomentum(presence: $presence, '
      'presenceVelocity: $presenceVelocity, velocity: $velocity, '
      'denseFrom: $denseFrom, neighbourTint: $neighbourTint)';
}

// How much of its glass a body shows that is [presence] of the way in and dense
// from [denseFrom] on, and how much of its content that glass.
double _glassOf(double presence, double denseFrom) =>
    denseFrom <= 0 || presence >= denseFrom ? 1 : presence / denseFrom;

double _onGlassOf(double presence, double denseFrom) =>
    math.max(presence, denseFrom);

// How fast that is, as [presence] goes at [velocity].
double _glassVelocityOf(double presence, double velocity, double denseFrom) =>
    denseFrom <= 0 || presence >= denseFrom ? 0 : velocity / denseFrom;

// From where on the glass of a body that turns to leave at [presence] fades:
// that of one that shows whole does from there, whatever it turned around on
// its way in.
double _leftFrom(double presence, double denseFrom) =>
    math.max(denseFrom, presence.clamp(MotionRest.opacity, 1.0));

/// What an island does as it comes in or leaves, as [GlassIslandLaw]
/// decides it.
sealed class const GlassIslandPlan();

/// The island's identity lives on in another island of the container,
/// which it moves to: nothing leaves.
final class const GlassIslandStays() extends GlassIslandPlan {
  /// Creates the plan.
  this;
}

/// The island appears or leaves at once.
final class const GlassIslandCut() extends GlassIslandPlan {
  /// Creates the plan.
  this;
}

/// The island materializes in, or out, where it is.
final class const GlassIslandMaterializes() extends GlassIslandPlan {
  /// Creates the plan.
  this;
}

/// The island grows out of a neighbour, or shrinks into one.
final class const GlassIslandMatches(
  /// Where the body starts as it comes in, or ends as it leaves.
  final Rect partnerEnd, {

  /// The neighbour, as the law read it, or null where the plan names none.
  final Rect? partner,

  /// How long an island coming in stays in the neighbour, which carries it as
  /// it swells and is pushed, before it sets off, in seconds.
  final double delay = 0,
}) extends GlassIslandPlan {
  /// Creates the plan with the rect at the neighbour's end.
  this;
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
/// that is not a third or less of its area, reached directly or through
/// islands that come in or leave with it, and materializes when none is.
abstract final class GlassIslandLaw() {
  /// How many times its area an island must be to pass over a neighbour
  /// as its partner: a 180 x 120 island ignores a 60 x 40 one (islands
  /// passport, partner rule; a big partner for a small island is fine).
  static const double partnerAreaRatio = 3;

  /// What an island laid out at [rest] does as it comes in, beside
  /// [others] in its container: the other islands where they stood before
  /// the change and the islands that left in it, as iOS reads a partner
  /// (islands passport: a partner as it was before the transaction; a
  /// removed and an inserted island with different ids cross-morph), one that
  /// an earlier change still moves where it is drawn (a partner on the move,
  /// iOS 27.3 simulator). The islands that come in with it, where they come to
  /// rest ([joining]), are never its partner, but it reaches one through them
  /// ([partnerOf]).
  ///
  /// An island that grows out of a partner starts as [variant]'s
  /// appearance has it. Where the change runs the container's own animation
  /// ([staggers]), it stays in the partner for as long as [variant] has it
  /// for its offset from the partner ([matchOffset]) in a [container] of
  /// that size, unless its place touches the partner (iOS 27.3 simulator: at a
  /// gap of 0 and of -8, not at 4), the partner left in the same change or
  /// layout moved or resized it in it (one of [changing]; bars passport, the
  /// birth and death law), or Reduce Motion is on.
  static GlassIslandPlan insertion(
    Rect rest, {
    required GlassIslandTransition transition,
    required bool hasId,
    required Iterable<Rect> others,
    required double spacing,
    required bool animates,
    required MotionTraits traits,
    Iterable<Rect> joining = const [],
    Iterable<Rect> changing = const [],
    bool staggers = false,
    Size container = Size.zero,
    GlassContainerVariant variant = GlassContainerVariant.standard,
  }) {
    final plan = _plan(
      rest,
      transition: transition,
      hasId: hasId,
      others: others,
      bridges: joining,
      spacing: spacing,
      animates: animates,
      traits: traits,
      appearance: variant.appearance,
    );
    if (plan is! GlassIslandMatches ||
        !staggers ||
        traits.reduceMotion ||
        changing.contains(plan.partner) ||
        !liesApart(rest, plan.partner!)) {
      return plan;
    }
    return GlassIslandMatches(
      plan.partnerEnd,
      partner: plan.partner,
      delay: variant.stagger(matchOffset(rest, plan.partner!), container),
    );
  }

  /// What an island last presented at [presented] does as it leaves,
  /// beside [others] in its container, the islands there after the change;
  /// [reused] when another island of the container holds its identity now.
  /// The islands that leave with it, where they were last presented
  /// ([leaving]), are never its partner, but it reaches one through them
  /// ([partnerOf]). One that shrinks into a partner ends as [variant]'s
  /// appearance has it.
  static GlassIslandPlan removal(
    Rect presented, {
    required GlassIslandTransition transition,
    required bool hasId,
    required Iterable<Rect> others,
    required double spacing,
    required bool animates,
    required MotionTraits traits,
    Iterable<Rect> leaving = const [],
    bool reused = false,
    GlassContainerVariant variant = GlassContainerVariant.standard,
  }) => reused && !traits.prefersCrossFade
      ? const GlassIslandStays()
      : _plan(
          presented,
          transition: transition,
          hasId: hasId,
          others: others,
          bridges: leaving,
          spacing: spacing,
          animates: animates,
          traits: traits,
          appearance: variant.appearance,
        );

  static GlassIslandPlan _plan(
    Rect rect, {
    required GlassIslandTransition transition,
    required bool hasId,
    required Iterable<Rect> others,
    required Iterable<Rect> bridges,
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
    final partner = partnerOf(
      rect,
      others,
      spacing: spacing,
      bridges: bridges,
    );
    if (partner == null) return const GlassIslandMaterializes();
    return GlassIslandMatches(
      appearance.under(traits).grownFrom(rect, partner),
      partner: partner,
    );
  }

  /// The island of [others] nearest [rect] whose edge is within [spacing]
  /// of its edge, or null for none: of two as near, the earlier in
  /// [others], as iOS takes the leading one. A spacing of 0 has none, and
  /// an island of [others] [partnerAreaRatio] times smaller than [rect] or
  /// less is passed over (islands passport, partner rule, iOS 27.2
  /// simulator: spacing 40 takes a gap of 39, not 41).
  ///
  /// With none near, [rect] reaches one through [bridges], the islands
  /// that come in or leave with it, each within [spacing] of the one before
  /// by the same rule: the nearest of [others] to the islands one step
  /// further out, step by step. A bridge is never the partner itself, and a
  /// partner serves every island that reaches it (islands passport, N to 1,
  /// iOS 27.2 simulator: B 30 points beside A and C 30 beyond B, 140 from
  /// A, come in together, and both grow out of A and shrink back into it).
  static Rect? partnerOf(
    Rect rect,
    Iterable<Rect> others, {
    required double spacing,
    Iterable<Rect> bridges = const [],
  }) {
    if (spacing <= 0) return null;
    final unreached = bridges.toList();
    var reached = [rect];
    while (reached.isNotEmpty) {
      Rect? best;
      var nearest = double.infinity;
      for (final from in reached) {
        for (final other in others) {
          final gap = _gapWithin(from, other, spacing);
          if (gap != null && gap < nearest - 1e-6) {
            nearest = gap;
            best = other;
          }
        }
      }
      if (best != null) return best;
      final next = [
        for (final bridge in unreached)
          if (reached.any((from) => _gapWithin(from, bridge, spacing) != null))
            bridge,
      ];
      unreached.removeWhere(next.contains);
      reached = next;
    }
    return null;
  }

  // The gap from [rect]'s edge to [other]'s where [other] may partner it:
  // within [spacing], and not [partnerAreaRatio] times smaller or less.
  static double? _gapWithin(Rect rect, Rect other, double spacing) {
    final otherArea = other.width * other.height;
    if (otherArea <= 0 ||
        rect.width * rect.height >= partnerAreaRatio * otherArea) {
      return null;
    }
    final gap = _gapBetween(rect, other);
    return gap <= spacing + 1e-6 ? gap : null;
  }

  /// Which bodies of a container go on as which of the container that takes
  /// its slot: for each of [from] that does, the index of the one of [to] it
  /// turns into, where they stand and come to rest.
  ///
  /// The two with the nearest centers go together first, one to one, so the
  /// glass that stays keeps its place and the rest comes out of it or goes
  /// into it (bars passport, the birth and death law: a toolbar's group goes
  /// on as the one whose center lies nearest). Two bodies never trade sides:
  /// one that would have to pass another to reach its place stays unpaired.
  /// Only two [alike] go together. [given] holds pairs settled before, which
  /// count as the first.
  static Map<int, int> successors(
    List<Rect> from,
    List<Rect> to, {
    Map<int, int> given = const {},
    bool Function(int from, int to)? alike,
  }) {
    final pairs = {...given};
    final taken = pairs.values.toSet();
    final ways = [
      for (var i = 0; i < from.length; i++)
        for (var j = 0; j < to.length; j++)
          if (alike?.call(i, j) ?? true)
            (i, j, (to[j].center - from[i].center).distanceSquared),
    ];
    ways.sort((a, b) {
      final nearer = a.$3.compareTo(b.$3);
      if (nearer != 0) return nearer;
      return a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2);
    });
    bool trades(int i, int j) => pairs.entries.any((pair) {
      final before = from[i].center - from[pair.key].center;
      final after = to[j].center - to[pair.value].center;
      return before.dx * after.dx + before.dy * after.dy < 0;
    });
    for (final (i, j, _) in ways) {
      if (pairs.containsKey(i) || taken.contains(j) || trades(i, j)) continue;
      pairs[i] = j;
      taken.add(j);
    }
    return pairs;
  }

  /// The offset of an island at [rect] from its [partner] that its hold grows
  /// with under a [GlassContainerVariant]: from the partner's center to its own
  /// while the two lie apart, none once they overlap (islands passport, timing;
  /// measured in SwiftUI 27.2: an insert's geometry is the difference of the
  /// centers for disjoint rects and zero for overlapping ones).
  static Offset matchOffset(Rect rect, Rect partner) =>
      rect.overlaps(partner) ? Offset.zero : rect.center - partner.center;

  /// Where the one body of a union whose first island has [shape] is drawn
  /// over its islands' [bounds]: the bounds, in that shape with its corner
  /// curve, a capsule rounding by half the bounds' height; an oval as a
  /// circle of the bounds' shorter side about their center, which leaves
  /// the rest of the islands uncovered (islands passport, union, iOS 27.2
  /// simulator: a circle first over 170 x 50 draws a circle of 50).
  static Rect unionRect(LiquidShape shape, Rect bounds) => shape is LiquidOval
      ? Rect.fromCenter(
          center: bounds.center,
          width: bounds.shortestSide,
          height: bounds.shortestSide,
        )
      : bounds;

  /// The point of a [partner] its swell holds still, as a part of its size
  /// on each axis, for the islands at [centers] that grew out of it or
  /// shrank into it in one change: the edge away from a single island, so
  /// the partner swells toward it (0 where it lies on the far side of the
  /// partner's center, 1 on the near side, 0.5 level with it), and the
  /// center for two or more (islands passport, partner pulse and kick, iOS
  /// 27.2 simulator).
  static Offset pulseAnchor(Rect partner, List<Offset> centers) {
    if (centers.length != 1) return const Offset(0.5, 0.5);
    double away(double at, double center) => (at - center).abs() < 1e-6
        ? 0.5
        : at > center
        ? 0
        : 1;
    final at = centers.single;
    return Offset(
      away(at.dx, partner.center.dx),
      away(at.dy, partner.center.dy),
    );
  }

  /// How far a [partner] is pushed toward the islands at [centers] that
  /// grew out of it in one change, apart from it: the mean of their offsets
  /// from its center over [factor], none for two on opposite sides alike
  /// (islands passport, partner pulse and kick, iOS 27.2 simulator: (110, 0)
  /// and (0, 80) push it by (55, 40) / 6).
  static Offset kickOf(Rect partner, List<Offset> centers, double factor) {
    if (centers.isEmpty) return Offset.zero;
    var sum = Offset.zero;
    for (final center in centers) {
      sum += center - partner.center;
    }
    return sum / (centers.length * factor);
  }
}

// The gap between the edges of [a] and [b], 0 where they touch or overlap.
double _gapBetween(Rect a, Rect b) {
  final dx = math.max(0, math.max(b.left - a.right, a.left - b.right));
  final dy = math.max(0, math.max(b.top - a.bottom, a.top - b.bottom));
  return math.sqrt(dx * dx + dy * dy);
}

/// Whether an island at [rect] has a gap to its [partner]: one that touches it
/// neither waits in it nor pushes it as it comes in (islands passport, a
/// partner on the move, iOS 27.3 simulator).
@internal
bool liesApart(Rect rect, Rect partner) => _gapBetween(rect, partner) > 1e-6;

/// The glass of one island: where its body is drawn while its identity
/// flies or layout moves it, its presence while it comes in, the body it
/// leaves with while its presence owner keeps it built, and the press of a
/// touch on an interactive island.
final class GlassIslandMotion({
  required var LiquidShape _shape,
  super.clock,
}) extends Motion {
  /// Creates the motion of an island of [shape], fully present.
  this {
    own(_presence);
  }

  /// The outline of the glass.
  LiquidShape get shape => followed(_shape);
  set shape(LiquidShape value) {
    if (value == _shape) return;
    _shape = value;
    changed();
  }

  /// The island's laid out size, which a materializing body grows from.
  Size get size => followed(_size);
  Size _size = Size.zero;
  set size(Size value) {
    _size = value;
    _partner.boxed(value);
    press.fit(value);
  }

  // Where the identity's flight draws the body, or null at rest; and whether
  // the body turned to leave on that flight, which carries it no further.
  Rect? _flown;
  bool _flewOff = false;

  // Until when a body stays in the neighbour it grows out of.
  double _holdUntil = double.negativeInfinity;

  // Where the body grows from out of a neighbour or a union, or slides from as
  // layout moves its box.
  late final _BodyRect _grown = own(_BodyRect(setsOff: _setOff));
  bool _growing = false;

  // The body it draws once it turned to leave, in place of its own.
  late final GlassIslandLeaveMotion _leaving = own(GlassIslandLeaveMotion());
  bool _left = false;

  Rect? get _placed {
    if (_flown != null || !_growing) return _flown;
    final t = now;
    if (_grown.settledAt(t)) return null;
    return _grown.valueAt(t);
  }

  // Owned as the motion is made: a read (a leave asking for its momentum as
  // the tree comes down) never adds a part.
  final MotionValue<double> _presence = MotionValue<double>(
    1,
    converter: MotionConverter.opacity,
  );

  // How a materializing body grows, or null for a body that only fades.
  GlassIslandAppearance? _materializing;

  // How the content on a body growing out of a neighbour grows with its
  // presence, or null for content that only fades with the body.
  GlassIslandAppearance? _matching;

  // From how present the body is on its glass shows in full
  // ([GlassIslandMomentum.denseFrom]).
  double _denseFrom = 1;

  // The tint of the neighbour it turned around in on its way there
  // ([GlassIslandMomentum.neighbourTint]).
  Color? _neighbourTint;

  // Whether a materializing body draws apart, until it first comes fully
  // in: a spring that overshoots dips under full presence once more, and
  // the body stays fused through it.
  bool _apart = false;

  /// The press of a touch on the island, drawn on its body ([frame]) once
  /// a host feeds it touches.
  late final GlassPressMotion press = own(GlassPressMotion());

  late final GlassPartnerMotion _partner = own(GlassPartnerMotion());
  late final _lostLift = own(LostLift());

  late final _BodyTint _tint = own(_BodyTint());
  late final _BodyShape _outline = own(_BodyShape());

  /// The outline the body draws while it turns from another island's into its
  /// own ([goOn]), or null once it is its own ([shape]).
  LiquidShape? get turningShape => _outline.turningAt(now);

  LiquidShape get _drawnShape => turningShape ?? _shape;

  /// The body as it draws now, or as it leaves once it turned to leave
  /// ([leave]), pressed.
  GlassFrame get frame => followed(
    press.pressing(_left ? _leaving.frame : _partner.reacting(_body)),
  );

  // The content of a member of a union as it joins or leaves the union.
  late final GlassMemberContentMotion _content = own(
    GlassMemberContentMotion(),
  );

  /// Where a member of a union draws its content, which has no body of its
  /// own: where layout's move has it, as it joins or leaves the union
  /// ([showContent], [leaveContent]), unseen once it left with nothing to
  /// draw.
  GlassFrame get contentFrame {
    final _ = now;
    if (_left) return _leavingContent;
    final placed = _placed;
    if (_content.isIdle) return GlassFrame(shape: _shape, rect: placed);
    return _content.frameIn(placed ?? Offset.zero & size, shape: _shape);
  }

  // The body is where its box or its flight has it from here on.
  void _stopGrowing() {
    _growing = false;
    _grown.drop();
  }

  // The body turns to leave, or its content alone: it goes its own way from
  // here, whatever moved it until now.
  void _turnOut() {
    _left = true;
    _stopGrowing();
    if (_flown != null) _flewOff = true;
    _flown = null;
  }

  // Content that leaves by itself, from where it was drawn in the box: nothing
  // that moved it until then carries it any further.
  GlassFrame get _leavingContent => _content.leaves
      ? _content.frameIn(Offset.zero & size, shape: _shape)
      : const GlassFrame(rect: Rect.zero, opacity: 0);

  /// Shows the content of a member of a union at [t] from [from], in its
  /// box, as it joins the union: it grows from there into its box on
  /// [animation] after [delay] seconds, fading in when [fades] and sharpening
  /// from a blur of [blur] points (islands passport, timing: what a match
  /// holds is its appearance, opacity, blur 10 to 0 and content scale 0.2
  /// to 1). Content still leaving turns back from where it stands, its
  /// speed kept, with no delay, as does content that left in the glass of
  /// another container of the slot, which stands at [start].
  void showContent(
    double t, {
    required Rect from,
    required MotionAnimation animation,
    bool fades = true,
    double blur = 0,
    double delay = 0,
    GlassIslandMomentum? start,
  }) {
    _content.show(
      t,
      from: from,
      box: Offset.zero & size,
      animation: animation,
      fades: fades,
      blur: blur,
      delay: delay,
      start: start,
    );
  }

  /// Takes the content of a member of a union away at [t] as the island
  /// leaves, its body drawn by the union: it shrinks from where it is drawn in
  /// its box into [to] on [animation] after [delay] seconds, fading out when
  /// [fades] and blurring to [blur] points, while the island's presence owner
  /// keeps it built ([leaves]).
  void leaveContent(
    double t, {
    required Rect to,
    required MotionAnimation animation,
    bool fades = true,
    double blur = 0,
    double delay = 0,
  }) => _leaveContent(
    t,
    to: to,
    animation: animation,
    fades: fades,
    blur: blur,
    delay: delay,
  );

  void _leaveContent(
    double t, {
    required Rect to,
    required MotionAnimation animation,
    required bool fades,
    required double blur,
    required double delay,
    GlassFrame? drawn,
    RectVelocity carried = RectVelocity.zero,
  }) {
    final from = drawn ?? (_contentStands ? standingContent : contentFrame);
    _turnOut();
    _content.leave(
      t,
      to: to,
      box: size,
      drawn: from,
      carried: carried,
      animation: animation,
      fades: fades,
      blur: blur,
      delay: delay,
    );
  }

  /// Where an island with a body of its own draws its content on that body
  /// ([frame]), in its laid out box: as a body growing out of a neighbour
  /// or shrinking into one ([fadeIn], [leave]) has it, scaled about the
  /// body's center from the appearance's partner scale of its size and
  /// blurred by the appearance's blur, both by the body's presence, and in
  /// place otherwise. It fades in glass that does not ([fadeIn]), as in glass
  /// that goes on from another island's ([goOn]); in any other its opacity is
  /// the body's own.
  GlassFrame get bodyContent {
    final _ = now;
    if (_left) return _leaving.contentIn(size);
    if (!_content.isIdle) {
      return _content.frameIn(Offset.zero & size, shape: _shape);
    }
    final appearance = _matching;
    if (appearance == null) return GlassFrame(shape: _shape);
    return GlassIslandAppearance._matchedContent(
      appearance,
      size,
      _presence.valueAt(now),
      shape: _shape,
      opacity: _onGlassOf(_presence.valueAt(now), _denseFrom),
    );
  }

  // The hand over of the content last carried ([carryContent]).
  ({double at, void Function() again})? _carried;

  bool _contentStands = false;

  /// Whether the identity's flight draws the body now ([place]).
  bool get flies => followed(_flown != null);

  GlassFrame get _body {
    final t = now;
    final p = _presence.valueAt(t);
    final mixing = _tint.mixesAt(t);
    final tint = _tint.drawnAt(t);
    if (p >= 1) {
      _apart = false;
      return GlassFrame(
        shape: _drawnShape,
        rect: _placed,
        tint: mixing ? tint : null,
      );
    }
    final extent = _placed?.size ?? size;
    final appearance = _materializing;
    return GlassFrame(
      shape: _drawnShape,
      rect: _placed,
      opacity: _glassOf(p, _denseFrom),
      tint: appearingTint(
        tint,
        p,
        materializing: appearance != null,
        from: _neighbourTint,
      ),
      scaleX: appearance?.materializeScale(extent.width, p) ?? 1,
      scaleY: appearance?.materializeScale(extent.height, p) ?? 1,
      apart: _apart,
      blur: _apart ? appearance?.materializeBlur(p) ?? 0 : 0,
    );
  }

  /// [tint] as a body [presence] of the way in draws it: by presence^2 of
  /// its alpha where the body materializes, by presence where it grows out
  /// of a neighbour, each under the body's own opacity (islands passport,
  /// materialize, tint: a = p^2 in, (1 - p)^2 out, p on a match insert, iOS
  /// 27.2 simulator). It mixes [from] the tint of the neighbour, where that
  /// has one the body took on its way into it.
  static Color? appearingTint(
    Color? tint,
    double presence, {
    required bool materializing,
    Color? from,
  }) {
    final p = presence.clamp(0.0, 1.0);
    return Color.lerp(from, tint, materializing ? p * p : p);
  }

  /// The island's glass has [tint], resolved for its context, as of [t]: on
  /// [animation] the body mixes to it from the tint it draws, frame by frame,
  /// a tint coming or going by its alpha alone (islands passport,
  /// materialize, tint to tint); with no animation, or an immediate one, it
  /// takes it at once, as when the glass turns clear or regular in the same
  /// change.
  ///
  /// With a [delay] in seconds the body keeps the tint it draws that long
  /// first.
  ///
  /// NEAR: the mix runs straight through the colors' channels, where iOS
  /// mixes them in a perceptual space.
  void tintTo(
    double t,
    Color? tint, {
    MotionAnimation? animation,
    double delay = 0,
  }) => _tint.to(t, tint, animation: animation, delay: delay);

  /// Reacts at [t] as the partner of the islands that grew out of it or
  /// shrank into it in one change, laid out at [box] with its body at [body]
  /// there, or over all of it when null: it swells about [anchor]
  /// ([GlassIslandLaw.pulseAnchor]) and is pushed by [kick]
  /// ([GlassIslandLaw.kickOf]) and back, as [variant] has it, [delay]
  /// seconds later, on top of a reaction still under way, drawn on its body
  /// ([frame]).
  void react(
    double t, {
    required Size box,
    required Offset anchor,
    Rect? body,
    Offset kick = Offset.zero,
    GlassContainerVariant variant = GlassContainerVariant.standard,
    double delay = 0,
  }) => _partner.react(
    t,
    box: box,
    body: body == null ? GlassBodyPart.whole : GlassBodyPart.of(body, box),
    anchor: anchor,
    kick: kick,
    style: variant.partner,
    delay: delay,
  );

  /// Draws the body at [rect] in the island's box, or over the box when
  /// null: where its identity's flight is.
  void place(Rect? rect) {
    if (_flewOff) {
      _flewOff = rect != null;
      return;
    }
    if (rect == _flown) return;
    if (rect != null) _stopGrowing();
    _flown = rect;
    // The flight takes the box in after the island handed its content over in
    // it: the content stays where it was drawn, in the flight as it is now. The
    // clock tells the frame: the time of a motion at rest is of one before.
    if (_carried case final carried? when carried.at == clock.now) {
      carried.again();
    }
    changed();
  }

  /// Draws the body from [from] in its box at [t], growing into the box on
  /// [animation] after [delay] seconds: an island grows this way out of a
  /// neighbour, or out of the union it split off, with no flight of its
  /// identity.
  void growFrom(
    double t,
    Rect from,
    RectAnimation animation, {
    double delay = 0,
  }) {
    _growing = true;
    _grown.grow(
      t,
      from: from,
      to: Offset.zero & size,
      animation: animation,
      delay: delay,
    );
  }

  // The body leaves the neighbour that carried it, and its content comes in
  // from here.
  void _setOff(double t, RectAnimation animation) {
    _holdUntil = t;
    _comeIn(_presence, t, animation);
  }

  // Whatever [presence] still waited for, it comes from nothing now.
  static void _comeIn(
    MotionValue<double> presence,
    double t,
    RectAnimation animation,
  ) {
    if (presence.valueAt(t) > 0) return;
    presence
      ..snap(t, 0)
      ..animate(t, 1, animation: animation.center);
  }

  /// Slides the body at [t] as layout moved the island's box from [from] to
  /// [to], both in one space: it starts where it was drawn in the box at
  /// [from], its speed kept, and moves into the box on [animation] after
  /// [delay] seconds, with no swell and no hold (islands passport: an
  /// island present before and after a change just moves). With no
  /// [animation] it stands in the box at once.
  void slide(
    double t, {
    required Rect from,
    required Rect to,
    RectAnimation? animation,
    double delay = 0,
  }) {
    _grown.setOff(t);
    final moving = _growing && !_grown.settledAt(t);
    final drawn = (moving ? _grown.valueAt(t) : Offset.zero & from.size).shift(
      from.topLeft - to.topLeft,
    );
    if (_contentStands) {
      // As it was drawn in the box it had, which layout has resized since; it
      // keeps its middle and its scale there, as glass that carries it has it.
      size = from.size;
      final content = standingContent;
      final body = GlassBody.of(content, from.size);
      _content.goOn(
        t,
        from: Rect.fromCenter(
          center: body.drawnRect.center + (from.topLeft - to.topLeft),
          width: to.width * content.scaleX,
          height: to.height * content.scaleY,
        ),
        box: Offset.zero & to.size,
        blur: content.contentBlur,
        presence: content.opacity,
        animation: animation?.center,
        delay: delay,
      );
    }
    size = to.size;
    if (animation == null) {
      _stopGrowing();
      changed();
      return;
    }
    _growing = true;
    if (moving) {
      _grown.shift(drawn.shift(to.topLeft - from.topLeft), drawn);
    } else {
      _grown.snap(t, drawn);
    }
    _grown.retarget(t, Offset.zero & size, animation: animation, delay: delay);
  }

  /// Where the body is drawn in the island's box before any swell, press or
  /// materializing scale, or null where it fills the box.
  Rect? get placed => followed(_placed);

  /// Turns the body to leave at [t] from [from], in the island's box, as
  /// [plan] says, on [animation] after [delay] seconds, looking as
  /// [appearance] has it, its tint [tint] and picking up [momentum] as
  /// [GlassIslandLeaveMotion.leave] does: what [frame] draws from then on,
  /// while the island's presence owner keeps it built, with its content
  /// live on it.
  void leave(
    double t, {
    required Rect from,
    required GlassIslandPlan plan,
    required RectAnimation animation,
    required GlassIslandAppearance appearance,
    Color? tint,
    GlassIslandMomentum? momentum,
    double delay = 0,
  }) {
    _turnOut();
    _leaving.leave(
      t,
      from: from,
      plan: plan,
      shape: _shape,
      animation: animation,
      appearance: appearance,
      tint: tint,
      momentum: momentum,
      delay: delay,
    );
  }

  /// Draws nothing from now on, as an island that leaves with no body of its
  /// own does: a member of a union whose body takes the change.
  void vanish() {
    _turnOut();
    _leaving.stop();
    _content.cut();
    changed();
  }

  /// Whether the body turned to leave and still draws, or the content of a
  /// member of a union still leaves ([leaveContent]).
  bool get leaves => followed(_left && (_leaving.isActive || _content.leaves));

  /// Hides the leaving body once it rests, as of [t].
  void hideLeaveAtRest(double t) => _leaving.hideAtRest(t);

  /// Comes back at [t] while it leaves, its box moved by [offset] since it
  /// turned to leave, on [animation] after [delay] seconds: a body shrinking
  /// into a neighbour grows again from where it is, keeping its presence and
  /// its speed, with no hold; one materializing out, or whose leave has just
  /// ended, materializes in from its own start, as [appearance] has it (islands
  /// passport, interruption). With no [animation] it stands in its box at once.
  ///
  /// Returns whether the body grows again out of the neighbour it shrank
  /// into, which then reacts as to an island coming in.
  bool comeBack(
    double t, {
    required GlassIslandAppearance appearance,
    Offset offset = Offset.zero,
    RectAnimation? animation,
    double delay = 0,
  }) {
    if (!_left) return false;
    // Its body has gone, or was its union's, which it does not come back to.
    final gone = !_leaving.isActive && (_contentStands || !_content.leaves);
    _left = false;
    _content.carry(offset);
    _content.comeBack(
      t,
      animation?.center,
      box: Offset.zero & size,
      delay: delay,
    );
    final momentum = _leaving.momentumAt(t);
    final materializes = gone || _leaving.isActive && momentum == null;
    final rect = _leaving.rectAt(t).shift(offset);
    _leaving.stop();
    _stopGrowing();
    if (animation == null || !materializes && momentum == null) {
      _materializing = null;
      _denseFrom = 1;
      _apart = false;
      _holdUntil = t;
      _presence.snap(t, 1);
      changed();
      return false;
    }
    if (materializes) {
      materialize(t, animation.center, appearance: appearance, delay: delay);
      return false;
    }
    _growing = true;
    _grown.snap(t, rect);
    _grown.setVelocity(t, momentum!.velocity);
    _grown.retarget(t, Offset.zero & size, animation: animation, delay: delay);
    fadeInFrom(
      t,
      animation.center,
      momentum,
      appearance: appearance,
      delay: delay,
    );
    return true;
  }

  /// Materializes the body from nothing at [t] on [animation], [delay]
  /// seconds later, settling from larger as [appearance] has it, apart from
  /// its neighbours until it is fully there (islands passport, materialize:
  /// drawn as its own group while p < 1, then joins).
  void materialize(
    double t,
    MotionAnimation animation, {
    required GlassIslandAppearance appearance,
    double delay = 0,
  }) {
    _materializing = appearance;
    _matching = null;
    _denseFrom = 1;
    _neighbourTint = null;
    _apart = true;
    _appear(t, animation, delay: delay);
  }

  /// Brings the body in at [t] on [animation], at its size, after [delay]
  /// seconds, as it grows out of a neighbour ([growFrom]). Its content
  /// ([bodyContent]) fades in, grows with it from [appearance]'s partner
  /// scale of its size and sharpens from its blur (iOS 27's appearance unless
  /// given).
  ///
  /// The glass itself shows [whole] from the first frame (islands passport,
  /// timing: opacity, blur 10 to 0 and scale 0.2 to 1 are the content's alone,
  /// the glass comes out of the neighbour as dense as that is), or fades in
  /// with its content where the neighbour has no glass to come out of.
  void fadeIn(
    double t,
    MotionAnimation animation, {
    GlassIslandAppearance appearance = GlassIslandAppearance.standard,
    bool whole = true,
    double delay = 0,
  }) {
    _materializing = null;
    _matching = appearance;
    _denseFrom = whole ? 0 : 1;
    _neighbourTint = null;
    _apart = false;
    _appear(t, animation, delay: delay);
  }

  void _showGlass(bool whole) {
    _denseFrom = whole ? 0 : 1;
    changed();
  }

  void _appear(double t, MotionAnimation animation, {double delay = 0}) {
    _holdUntil = t + delay;
    _presence.snap(t, 0);
    _presence.animate(t, 1, animation: animation, delay: delay);
  }

  /// Whether a body growing out of a neighbour is still in it at [t], its
  /// content to come: turned to leave now, it leaves from its full size and
  /// presence (islands passport, interruption, iOS 27.2 simulator: a match
  /// turned inside its hold snaps to its full target state, then shrinks
  /// back).
  bool holdsAt(double t) => t < _holdUntil;

  /// How the body comes in at [t], as a leave picks it up, its rect moving
  /// at [velocity], the velocity of its identity's flight; or null where
  /// its leave starts over: while it is still in its neighbour ([holdsAt]) or
  /// materializes, a materialize turning back from its own start (islands
  /// passport, interruption).
  GlassIslandMomentum? momentumAt(
    double t, {
    RectVelocity velocity = RectVelocity.zero,
  }) {
    if (holdsAt(t) || _materializing != null) return null;
    return GlassIslandMomentum(
      presence: _presence.valueAt(t),
      presenceVelocity: _presence.velocityAt(t),
      velocity: velocity,
      denseFrom: _denseFrom,
      neighbourTint: _neighbourTint,
    );
  }

  /// Fades the body in at [t] on [animation] from where [momentum] has it,
  /// with no hold but [delay] seconds: an island back while its body still
  /// shrank into a neighbour grows again from there (islands passport,
  /// interruption), its content with it as [appearance] has it ([fadeIn]).
  void fadeInFrom(
    double t,
    MotionAnimation animation,
    GlassIslandMomentum momentum, {
    GlassIslandAppearance appearance = GlassIslandAppearance.standard,
    double delay = 0,
  }) {
    _materializing = null;
    _matching = appearance;
    _denseFrom = momentum.denseFrom;
    _neighbourTint = momentum.neighbourTint;
    _holdUntil = t;
    _presence.setPresentation(
      t,
      momentum.presence,
      velocity: momentum.presenceVelocity,
    );
    _presence.animate(t, 1, animation: animation, delay: delay);
  }
}

/// The momentum of a body as another reads it.
@internal
extension GlassIslandMomentumInternal on GlassIslandMomentum {
  /// This momentum of a body whose rect moves at [velocity], in coordinates of
  /// the reader's.
  GlassIslandMomentum moving(RectVelocity velocity) => GlassIslandMomentum(
    presence: presence,
    presenceVelocity: presenceVelocity,
    velocity: velocity,
    denseFrom: denseFrom,
    neighbourTint: neighbourTint,
  );
}

/// Package-internal members of [GlassIslandMotion]: its glass going on as
/// another island's.
@internal
extension GlassIslandMotionInternal on GlassIslandMotion {
  /// The lift of a press in the content, as a change took the island out of one
  /// union into another.
  LostLift get lostLift => _lostLift;

  /// Moves what the island draws leaving by [offset] in its box, which a
  /// container that shrinks or grows around the island takes the other way.
  void carryLeave(Offset offset) {
    _leaving.carry(offset);
    _content.carry(offset);
  }

  /// Carries a body still sliding or growing into its box at [t] with a box
  /// that layout resized [from] one size [to] another as it animates by
  /// itself: the body heads for the box as it is now, and is as far from it as
  /// it was.
  void resized(double t, {required Size from, required Size to}) {
    size = to;
    if (from == to || !_growing || _grown.settledAt(t)) return;
    _grown.refit(t, Offset.zero & from, Offset.zero & to);
  }

  /// The neighbour the body grows out of carries it from [t] on as [ride] has
  /// it, until the delay of [growFrom] is over or the ride ends before
  /// ([GlassIslandRide.setOff]).
  void rideOn(double t, GlassIslandRide ride) => _grown.rideOn(t, ride);

  /// Tells the body that grows out of a neighbour from [t] on ([fadeIn])
  /// whether its glass is [whole] from there.
  void showGlass(double t, {required bool whole}) {
    if (_matching != null && _presence.valueAt(t) <= 0) _showGlass(whole);
  }

  /// What carries the glass of another body that waits in this one from [t]
  /// on, which stands at [stood] in the space of that one, before any swell.
  GlassIslandRide rideFor(double t, Rect stood) {
    final ride = GlassIslandRide(stood);
    if (_growing && _flown == null) _grown.take(t, ride);
    return ride;
  }

  /// Whether the body is still on its way out of a neighbour ([fadeIn]).
  bool get comesOut => followed(_matching != null && !_presence.settledAt(now));

  /// Where the leaving body comes to rest in its box
  /// ([GlassIslandLeaveMotionInternal.goesInto]).
  Rect? get goesInto => followed(_leaving.goesInto);

  /// Tells the leaving body what it shrinks [into]
  /// ([GlassIslandLeaveMotionInternal.showGlass]).
  void showLeavingGlass(double t, {required GlassTaker? into}) =>
      _leaving.showGlass(t, into: into);

  /// The neighbour the body grows out of from [t] on stands [by] from where
  /// [growFrom] took it to, in the box.
  void comeFrom(double t, Offset by) => _grown.comeFrom(t, by);

  /// Grows the body into its box as [growFrom] does, as the glass of a union
  /// left to its islands: as present as [glass] is, and on its way there as it
  /// was, its outline and its tint turning into the island's own. One island
  /// [alone] takes it whole, with its speed, its swell and its press; several
  /// have it in parts.
  void growOn(
    double t,
    Rect from,
    RectAnimation animation, {
    required GlassHandOver glass,
    required bool alone,
    double delay = 0,
  }) {
    fadeInFrom(t, animation.center, glass.momentum, delay: delay);
    _matching = null;
    _materializing = glass.materializes;
    _apart = glass.materializes != null;
    if (glass.shape != _shape) {
      _turnShape(t, glass, animation.center, delay: delay);
    }
    _turnTint(t, glass, animation.center, delay: delay);
    growFrom(t, from, animation, delay: delay);
    if (!alone) return;
    _grown.setVelocity(t, glass.momentum.velocity);
    _partner.takeOver(glass.partner, box: size);
    press.takeOver(t, glass.press);
  }

  // The outline and the tint of [glass], which the body goes on from, turn into
  // its own.
  void _turnShape(
    double t,
    GlassHandOver glass,
    MotionAnimation animation, {
    required double delay,
  }) => _outline.turn(
    t,
    from: (glass.shape, glass.size),
    to: (_shape, size),
    animation: animation,
    delay: delay,
  );

  /// Turns the outline [from], the shape the body drew and the size it had,
  /// into its own at [size] on [animation] from [t], [delay] seconds later: an
  /// island that changes its shape with its size draws the corners between.
  void reshape(
    double t, {
    required (LiquidShape, Size) from,
    required Size size,
    required MotionAnimation animation,
    double delay = 0,
  }) => _outline.turn(
    t,
    from: from,
    to: (_shape, size),
    animation: animation,
    delay: delay,
  );

  void _turnTint(
    double t,
    GlassHandOver glass,
    MotionAnimation animation, {
    required double delay,
  }) {
    final own = _tint.current;
    _tint
      ..to(t, glass.tint)
      ..to(t, own, animation: animation, delay: delay);
  }

  /// How fast the body carries what it draws as it grows or slides in its box.
  RectVelocity get placedVelocity => followed(
    _growing && _flown == null ? _grown.velocityAt(now) : RectVelocity.zero,
  );

  /// The content goes on at [t] as the island joins a union or leaves one from
  /// [content], how it was drawn, in the island's box as it is laid out now:
  /// into its place on [animation] after [delay] seconds, or there at once with
  /// none, at the speed it has and the one it was [carried] at. Where it
  /// [stands] its own glass grows around it ([standingContent]).
  void carryContent(
    double t,
    GlassFrame content, {
    required bool stands,
    RectVelocity carried = RectVelocity.zero,
    MotionAnimation? animation,
    double delay = 0,
  }) {
    _contentStands = stands;
    // The union's body takes the glass it was on, so what that did is over.
    if (!stands) {
      _stopGrowing();
      _partner.rest();
    }
    void hand([RectVelocity carried = RectVelocity.zero]) {
      final box = _flown ?? Offset.zero & size;
      _content.goOn(
        t,
        from: GlassBody.of(content, size).drawnRect.shift(-box.topLeft),
        box: Offset.zero & box.size,
        blur: content.contentBlur,
        presence: content.opacity,
        carried: carried,
        animation: animation,
        delay: delay,
      );
    }

    hand(carried);
    _carried = (at: t, again: hand);
  }

  /// Takes content that is drawn by itself away at [t], as [leaveContent] does,
  /// from where it was [drawn] in the box, at the speed it has and the one it
  /// was [carried] at, beside the glass that leaves with it ([leave]) if any.
  void takeContentAway(
    double t, {
    required Rect to,
    required MotionAnimation animation,
    required GlassFrame? drawn,
    required bool fades,
    required double blur,
    RectVelocity carried = RectVelocity.zero,
    double delay = 0,
  }) => _leaveContent(
    t,
    to: to,
    animation: animation,
    drawn: drawn,
    fades: fades,
    blur: blur,
    delay: delay,
    carried: carried,
  );

  /// Whether the content is drawn by itself ([standingContent]), over the glass
  /// of its own that grows around it since the island split off a union, until
  /// both rest or the island joins one again.
  bool get contentStands => followed(_contentStands);
  set contentStands(bool stands) => _contentStands = stands;

  /// Where an island draws content that stood in full before its glass did, as
  /// it splits off a union: in its laid out box, or on its way there from where
  /// it was drawn, under a press but not in the body that grows around it; or
  /// on its way out, as that body leaves ([takeContentAway]).
  GlassFrame get standingContent {
    final _ = now;
    if (_left) return press.pressing(_leavingContent);
    final flown = _flown;
    return press.pressing(
      _content.isIdle
          ? GlassFrame(shape: _shape, rect: flown)
          : _content.frameIn(flown ?? Offset.zero & size, shape: _shape),
    );
  }

  /// Where a body at [box] is drawn swollen and pushed for a neighbour, as
  /// [react] has it now.
  Rect swollen(Rect box) => GlassBody.of(
    _partner.reacting(GlassFrame(rect: box)),
    box.size,
  ).drawnRect;

  /// The glass as another body goes on from it at [t], its rect moving at
  /// [velocity]; or null where there is none to go on from: while the body is
  /// still in the neighbour it grows out of, and once it left.
  GlassHandOver? handOverAt(
    double t, {
    RectVelocity velocity = RectVelocity.zero,
  }) {
    if (_left || holdsAt(t)) return null;
    final presence = _presence.valueAt(t);
    final tint = _tint.drawnAt(t);
    return GlassHandOver(
      momentum: GlassIslandMomentum(
        presence: _glassOf(presence, _denseFrom),
        presenceVelocity: _glassVelocityOf(
          presence,
          _presence.velocityAt(t),
          _denseFrom,
        ),
        velocity: velocity,
      ),
      shape: _drawnShape,
      size: _placed?.size ?? size,
      tint: _denseFrom < 1
          ? GlassIslandMotion.appearingTint(
              tint,
              presence,
              materializing: false,
              from: _neighbourTint,
            )
          : tint,
      partner: _partner,
      press: press,
      materializes: presence < 1 ? _materializing : null,
    );
  }

  /// How present the content is in the glass at [t].
  GlassIslandMomentum contentMomentumAt(double t) => _content.momentumAt(t);

  /// Goes on at [t] from [glass], another island's, which its identity's
  /// flight brings from where that stood, taking [part] of its box: the body
  /// keeps that glass's presence, swell and press, and turns on [animation]
  /// after [delay] seconds from its outline and tint into its own, while its
  /// content comes in alone as [appearance] has it, or back from where
  /// [content] has it (bars passport, item transitions: the capsule that
  /// stays only takes its new frame, its items scale from 0.2, sharpen from a
  /// blur of 10 and fade in).
  void goOn(
    double t,
    MotionAnimation animation, {
    required GlassHandOver glass,
    GlassBodyPart part = GlassBodyPart.whole,
    GlassIslandMomentum? content,
    GlassIslandAppearance appearance = GlassIslandAppearance.standard,
    double delay = 0,
  }) {
    _materializing = null;
    _matching = null;
    _denseFrom = 1;
    _apart = false;
    _holdUntil = t;
    _presence.setPresentation(
      t,
      glass.momentum.presence,
      velocity: glass.momentum.presenceVelocity,
    );
    _presence.animate(t, 1, animation: animation, delay: delay);
    _partner.takeOver(glass.partner, box: size, body: part);
    press.takeOver(t, glass.press);
    _turnShape(t, glass, animation, delay: delay);
    _turnTint(t, glass, animation, delay: delay);
    if (content != null && content.presence >= 1) return;
    final box = Offset.zero & size;
    _content.show(
      t,
      from: appearance.ofContent(size).grownFrom(box, box),
      box: box,
      animation: animation,
      blur: appearance.blur,
      delay: delay,
      start: content ?? const GlassIslandMomentum(presence: 0),
    );
  }
}

/// The glass of an island that left with no island taking its identity:
/// its container shrinks it into a neighbour, or materializes it out, then
/// keeps it unseen.
final class GlassIslandLeaveMotion({super.clock}) extends Motion with _GoingIn {
  /// Creates the motion, unseen.
  this;

  late final MotionRect _rect = own(MotionRect(Rect.zero));

  @override
  late final MotionValue<double> _presence = own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );

  LiquidShape _shape = LiquidShape.capsule;
  Color? _tint;
  GlassIslandAppearance? _materializing;
  // How the content on a body shrinking into a neighbour shrinks with its
  // presence.
  GlassIslandAppearance? _matching;
  bool _active = false;
  bool _faded = false;
  // The press that lifted the island as it turned to leave, which lets go of
  // the body on its way.
  GlassPressMotion? _press;
  // The size the body rested at as it turned to leave.
  Size _resting = Size.zero;
  // Where the body was as it turned to leave, and how present.
  Rect _from = Rect.zero;
  double _full = 1;

  /// Whether a leaving body draws now.
  bool get isActive => followed(_active);

  /// Moves the body by [offset] at once, where it heads included, keeping
  /// its speed, as the space its rect is kept in moves under it: a glass
  /// container that grew or shrank around it.
  void carry(Offset offset) {
    _from = _from.shift(offset);
    _rect.shift(_rect.target, _rect.target.shift(offset));
  }

  /// The body as it draws now: unseen while nothing leaves, and apart from
  /// its neighbours while it materializes out.
  GlassFrame get frame {
    final _ = now;
    final body = _body;
    return _press?.pressing(body) ?? body;
  }

  GlassFrame get _body {
    if (!_active) return const GlassFrame(rect: Rect.zero, opacity: 0);
    final t = now;
    final rect = _rect.valueAt(t);
    final p = _presence.valueAt(t);
    final appearance = _materializing;
    // How much of what there was of it is left.
    final left = p / _full;
    return GlassFrame(
      shape: _shape,
      rect: rect,
      restingSize: _resting,
      opacity: _faded ? 0 : _glassOf(p, _denseFrom),
      // The tint it left with, which may be one that was still mixing.
      tint: p >= 1
          ? _tint
          : Color.lerp(
              _neighbourTint,
              _tint,
              p.clamp(0.0, 1.0) *
                  (appearance == null ? 1 : left.clamp(0.0, 1.0)),
            ),
      scaleX: appearance?.materializeScale(rect.width, left) ?? 1,
      scaleY: appearance?.materializeScale(rect.height, left) ?? 1,
      apart: appearance != null,
      blur: appearance?.materializeBlur(left) ?? 0,
    );
  }

  /// The content on the body as it draws now, in a box of [box] laid out at
  /// the body's size: as the content of an island coming in grows
  /// ([GlassIslandMotion.bodyContent]), backwards, while it shrinks into a
  /// neighbour (islands passport: removal reverses into the survivor), and
  /// in place otherwise, or as far as it had come on a body that was still
  /// growing out of a neighbour.
  GlassFrame contentIn(Size box) {
    final _ = now;
    final appearance = _matching ?? _materializing;
    if (!_active || appearance == null) return GlassFrame(shape: _shape);
    return GlassIslandAppearance._matchedContent(
      appearance,
      box,
      _matching == null ? _full : _presence.valueAt(now),
      shape: _shape,
      opacity: _onGlassOf(_presence.valueAt(now), _denseFrom),
    );
  }

  /// The content that stands in its place while the body leaves, as it draws
  /// now, in a box of its size at the body's center, which the body scales
  /// with it: its box [stood] this far from the top left of the body as that
  /// turned to leave. It blurs as content the body carries does
  /// ([contentIn]).
  GlassFrame standingContentIn(Rect stood) {
    final _ = now;
    final GlassFrame(:rect, :scaleX, :scaleY) = _body;
    if (!_active || rect == null) return GlassFrame(shape: _shape);
    final away = _from.topLeft + stood.center - rect.center;
    final content = contentIn(stood.size);
    return GlassFrame(
      shape: _shape,
      rect: away.scale(1 / scaleX, 1 / scaleY) & stood.size,
      scaleX: 1 / scaleX,
      scaleY: 1 / scaleY,
      opacity: content.opacity,
      contentBlur: content.contentBlur,
    );
  }

  /// Where content that [stood] this far from the top left of the body as
  /// that turned to leave stands from the body's top left at [t].
  Rect stoodAt(double t, Rect stood) =>
      stood.shift(_from.topLeft - _rect.valueAt(t).topLeft);

  /// Starts a body of [shape] and [tint], resolved, leaving at [t] from [from]
  /// as [plan] says, on [animation], looking as [appearance] has it, standing
  /// at [from] for [delay] seconds first. The body picks up the [momentum] of
  /// the island that turned to leave, if any. The body rests at [resting], the
  /// size of [from] when null.
  ///
  /// The glass fades with the content on it, that of one that came out of a
  /// neighbour dense ([GlassIslandMotion.fadeIn]) from here on, until its
  /// container finds it goes into glass that shows.
  void leave(
    double t, {
    required Rect from,
    required GlassIslandPlan plan,
    required LiquidShape shape,
    required RectAnimation animation,
    required GlassIslandAppearance appearance,
    Color? tint,
    GlassIslandMomentum? momentum,
    Size? resting,
    double delay = 0,
  }) {
    _shape = shape;
    _tint = tint;
    _faded = false;
    _leftAt = t;
    _denseFrom = _leftFrom(
      momentum?.presence ?? 1,
      momentum?.denseFrom ?? 1,
    );
    _neighbourTint = momentum?.neighbourTint;
    if (_press case final last?) disown(last);
    _press = null;
    _resting = resting ?? from.size;
    _from = from;
    _full = 1;
    _rect.snap(t, from);
    _presence.snap(t, 1);
    switch (plan) {
      case GlassIslandStays() || GlassIslandCut():
        _active = false;
        changed();
        return;
      case GlassIslandMaterializes():
        _materializing = appearance;
        _matching = null;
        if (momentum != null && momentum.presence < 1) {
          _full = math.max(momentum.presence, MotionRest.opacity);
          _pickUp(t, momentum);
        }
        _presence.animate(t, 0, animation: animation.center, delay: delay);
      case GlassIslandMatches(:final partnerEnd):
        _materializing = null;
        _matching = appearance;
        _rect.retarget(t, partnerEnd, animation: animation, delay: delay);
        if (momentum != null) {
          _rect.setVelocity(t, momentum.velocity);
          _pickUp(t, momentum);
        }
        if (appearance.fadesMatches) {
          _presence.animate(t, 0, animation: animation.center, delay: delay);
        }
    }
    _active = true;
    changed();
  }

  void _letGoFrom(double t, GlassPressMotion press) {
    if (!_active || press.isAtRest) return;
    _press = own(GlassPressMotion(law: press.law))..takeOver(t, press);
    changed();
  }

  void _pickUp(double t, GlassIslandMomentum momentum) =>
      _presence.setPresentation(
        t,
        momentum.presence,
        velocity: momentum.presenceVelocity,
      );

  /// How the body shrinks into a neighbour at [t], as its island coming
  /// back picks it up, or null where it materializes out or draws nothing:
  /// a materialize does not turn back (islands passport, interruption). Glass
  /// that has gone in the neighbour ([hideAtRest]) is not dense any more.
  GlassIslandMomentum? momentumAt(double t) =>
      !_active || _materializing != null
      ? null
      : GlassIslandMomentum(
          presence: _presence.valueAt(t),
          presenceVelocity: _presence.velocityAt(t),
          velocity: _rect.velocityAt(t),
          denseFrom: _faded ? 1 : _denseFrom,
          neighbourTint: _neighbourTint,
        );

  /// Where the body is drawn at [t], before any scale.
  Rect rectAt(double t) => _rect.valueAt(t);

  /// Hides the body once it rests, as of [t]. From the frame its presence,
  /// headed for nothing, has reached it, the body draws unseen: a presence
  /// that springs past nothing comes back for a few thousandths, a ghost
  /// the glass around it would still fuse with. Glass that is dense all the way
  /// goes once it lies in the neighbour's.
  void hideAtRest(double t) {
    if (!_active) return;
    if (!_faded &&
        _presence.target <= 0 &&
        _presence.valueAt(t) <= 0 &&
        (_denseFrom > 0 || _lies)) {
      _faded = true;
      changed();
    }
    if (settledAt(t)) stop();
  }

  /// Hides the body now, its springs stopped where they stand.
  void stop() {
    if (!_active) return;
    _active = false;
    final t = now;
    if (!settledAt(t)) {
      _rect.snap(t, _rect.valueAt(t));
      _presence.snap(t, _presence.valueAt(t));
    }
    changed();
  }
}

/// Package-internal members of [GlassIslandLeaveMotion]: the glass of an island
/// that joined a union going into its body.
@internal
extension GlassIslandLeaveMotionInternal on GlassIslandLeaveMotion {
  /// The body that has just turned to leave at [t] goes home on its way from
  /// how [press] lifted its island.
  void letGoFrom(double t, GlassPressMotion press) => _letGoFrom(t, press);

  /// Where the body comes to rest in the neighbour it shrinks into as its
  /// content fades, or null where it does neither.
  Rect? get goesInto => followed(
    _active && _matching != null && _presence.target <= 0 ? _rect.target : null,
  );

  /// Tells the body, as it turns to leave at [t] and after, what glass it
  /// shrinks [into]: its own is as dense until that covers it, and takes its
  /// tint on the way, or fades with its content from the moment there is none
  /// to go into.
  void showGlass(double t, {required GlassTaker? into}) =>
      _showGlass(t, into: into);

  /// Heads at [t] for a place inside the bounds [body] comes to rest at, on the
  /// animation that takes it there, where it does not head for one: at its
  /// size, but no larger than they are, as those of a union that loses a
  /// member. Under Reduce Motion, where it does not fade on its way, it does
  /// once [body] is over most of it: until the body is over it all it would
  /// draw a second one.
  void keepIn(double t, GlassUnionMotion body) {
    if (traits.reduceMotion && _presence.target > 0) {
      final rect = _rect.valueAt(t);
      final both = body._bounds.valueAt(t).intersect(rect);
      if (!both.isEmpty &&
          both.width * both.height > 0.8 * rect.width * rect.height) {
        _presence.animate(t, 0, animation: _covered);
      }
    }
    final to = _rect.target;
    final rest = body._bounds.target;
    final animation = body._animation;
    (double, double) within(double from, double end, double low, double high) {
      final length = math.min(end - from, high - low);
      final start = math.max(low, math.min(from, high - length));
      return (start, start + length);
    }

    final (left, right) = within(to.left, to.right, rest.left, rest.right);
    final (top, bottom) = within(to.top, to.bottom, rest.top, rest.bottom);
    final inside = Rect.fromLTRB(left, top, right, bottom);
    final away =
        (inside.topLeft - to.topLeft).distance +
        (inside.bottomRight - to.bottomRight).distance;
    if (animation == null || away < 0.5) return;
    _rect.retarget(t, inside, animation: animation);
  }
}

/// The glass that shows whole where a body that leaves comes to rest: its tint,
/// and whether it covers that body by now.
@internal
typedef GlassTaker = ({Color? tint, bool covers});

// A body that leaves into the glass of a neighbour.
base mixin _GoingIn on Motion {
  MotionValue<double> get _presence;

  // From how present the body is on its glass shows in full
  // ([GlassIslandMomentum.denseFrom]), and the tint it takes as it goes
  // ([GlassIslandMomentum.neighbourTint]).
  double _denseFrom = 1;
  Color? _neighbourTint;
  // Whether the neighbour's glass is over it by now.
  bool _lies = false;
  // When it turned to leave.
  double _leftAt = double.negativeInfinity;

  void _showGlass(double t, {required GlassTaker? into}) {
    final dense = _denseFrom <= 0;
    if (into == null) {
      if (!dense) return;
      _denseFrom = _leftFrom(_presence.valueAt(t), 0);
    } else {
      if (!dense && t != _leftAt) return;
      if (dense && into == (tint: _neighbourTint, covers: _lies)) return;
      _denseFrom = 0;
      _neighbourTint = into.tint;
      _lies = into.covers;
    }
    changed();
  }
}

// How glass goes that a body has come over. Not measured.
const Spring _covered = Spring.response(0.2);

// Whether two rects are one place, as far as anything draws.
bool _isPlace(Rect a, Rect b) =>
    (a.topLeft - b.topLeft).distance +
        (a.bottomRight - b.bottomRight).distance <
    1e-6;

// Where content is at one end of its way, in its box, and how it draws there.
typedef _ContentEnd = ({Rect rect, double opacity, double blur});

/// The content of an island that no glass of its own draws, as that of a member
/// of a union, on its way: from a rect in its box it grows into the box, fading
/// in and sharpening, or shrinks out of it; or it goes on from where something
/// else drew it.
///
/// It goes between two ends, each a place, an opacity and a blur, and one
/// spring says how far of the way it is. Whatever sends it another way finds
/// it where it is drawn, and the speed it had runs out beside the new way: how
/// opaque content draws never says how far it went.
@internal
final class GlassMemberContentMotion({super.clock}) extends Motion {
  /// Creates the motion, its content in place.
  this;

  // How far the content is from [_out] to [_home].
  late final MotionValue<double> _way = own(
    MotionValue<double>(1, converter: MotionConverter.opacity),
  );

  // What is left of the speed it had as it was sent this way.
  late final MotionRect _beside = own(MotionRect(Rect.zero));
  late final MotionValue<double> _fading = own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );

  // The end beside its place, which it comes from or leaves into, or null while
  // it stands in place; and the other end, its place when null.
  _ContentEnd? _out;
  _ContentEnd? _home;
  bool _leaving = false;

  // The box it was last told of.
  Size _box = Size.zero;

  /// Whether the content leaves and still draws.
  bool get leaves => followed(_leaving && !_way.settledAt(now));

  /// Whether the content stands in place: it neither comes nor goes.
  bool get isIdle => followed(_out == null);

  static _ContentEnd _placeIn(Size box) =>
      (rect: Offset.zero & box, opacity: 1, blur: 0);

  // How the content draws at [t] in a box of [box].
  _ContentEnd _drawnAt(double t, Size box) {
    final home = _home ?? _placeIn(box);
    final out = _out;
    if (out == null) return home;
    final p = _way.valueAt(t);
    final q = p.clamp(0.0, 1.0);
    final way = Rect.lerp(out.rect, home.rect, q)!;
    final beside = _beside.valueAt(t);
    return (
      rect: Rect.fromCenter(
        center: way.center + beside.center,
        width: way.width + beside.width,
        height: way.height + beside.height,
      ),
      opacity: _leaving && q <= 0
          ? 0
          : out.opacity + (home.opacity - out.opacity) * p + _fading.valueAt(t),
      blur: out.blur + (home.blur - out.blur) * q,
    );
  }

  // How fast the content is drawn moving and growing, and fading in.
  (RectVelocity, double) _speedAt(double t) {
    final out = _out;
    if (out == null) return (RectVelocity.zero, 0);
    final home = _home ?? _placeIn(_box);
    final speed = _way.velocityAt(t);
    final beside = _beside.velocityAt(t);
    return (
      RectVelocity(
        center: (home.rect.center - out.rect.center) * speed + beside.center,
        size: Size(
          (home.rect.width - out.rect.width) * speed + beside.size.width,
          (home.rect.height - out.rect.height) * speed + beside.size.height,
        ),
      ),
      (home.opacity - out.opacity) * speed + _fading.velocityAt(t),
    );
  }

  // Sends the content between two ends, from the one it is drawn at, at the
  // speed it has and [carried], that of what drew it until now.
  void _send(
    double t, {
    required _ContentEnd out,
    required _ContentEnd? home,
    required Size box,
    required bool leaving,
    required MotionAnimation animation,
    required RectVelocity carried,
    required double delay,
  }) {
    final (moving, fading) = _speedAt(t);
    final velocity = RectVelocity(
      center: moving.center + carried.center,
      size: moving.size + Offset(carried.size.width, carried.size.height),
    );
    _out = out;
    _home = home;
    _box = box;
    _leaving = leaving;
    // Content that never showed has nowhere to leave from.
    final hidden = leaving && home != null && home.opacity <= 0;
    _way
      ..snap(t, leaving && !hidden ? 1 : 0)
      ..animate(t, leaving ? 0 : 1, animation: animation, delay: delay);
    _beside.snap(t, Rect.zero);
    if (velocity != RectVelocity.zero) {
      _beside
        ..setVelocity(t, velocity)
        ..retarget(
          t,
          Rect.zero,
          animation: RectAnimation.all(animation),
          delay: delay,
        );
    }
    _fading.snap(t, 0);
    if (fading != 0) {
      _fading
        ..setVelocity(t, fading)
        ..animate(t, 0, animation: animation, delay: delay);
    }
    changed();
  }

  void _stand(double t) {
    _out = null;
    _home = null;
    _leaving = false;
    _way.snap(t, 1);
    _beside.snap(t, Rect.zero);
    _fading.snap(t, 0);
    changed();
  }

  /// Grows the content at [t] from [from] into its box on [animation] after
  /// [delay] seconds, fading in when [fades], sharpening from [blur]
  /// points. Content still on its way turns back from where it stands, its
  /// speed kept, with no delay, unless [start] says where it comes from.
  void show(
    double t, {
    required Rect from,
    required Rect box,
    required MotionAnimation animation,
    bool fades = true,
    double blur = 0,
    double delay = 0,
    GlassIslandMomentum? start,
  }) {
    if (start == null && _leaving) return comeBack(t, animation, box: box);
    if (start == null && !_way.settledAt(t)) {
      _way.animate(t, 1, animation: animation);
      changed();
      return;
    }
    _stand(t);
    _out = (rect: from, opacity: fades ? 0 : 1, blur: blur);
    _box = box.size;
    _way.snap(t, start?.presence ?? 0);
    if (start != null && start.presenceVelocity != 0) {
      _way.setVelocity(t, start.presenceVelocity);
    }
    _way.animate(t, 1, animation: animation, delay: delay);
  }

  /// Moves content drawn at [from] by another law, blurred by [blur] points
  /// and [presence] opaque, into its [box] from [t] on: on [animation] after
  /// [delay] seconds, or at once with none. It keeps the speed it has, and the
  /// one it was [carried] at.
  void goOn(
    double t, {
    required Rect from,
    required Rect box,
    required double blur,
    required double presence,
    RectVelocity carried = RectVelocity.zero,
    MotionAnimation? animation,
    double delay = 0,
  }) {
    final still =
        presence >= 1 &&
        blur <= 0 &&
        _isPlace(from, box) &&
        _speedAt(t).$1 == RectVelocity.zero &&
        carried == RectVelocity.zero;
    if (still || animation == null) return _stand(t);
    _send(
      t,
      out: (rect: from, opacity: presence.clamp(0.0, 1.0), blur: blur),
      home: null,
      box: box.size,
      leaving: false,
      animation: animation,
      carried: carried,
      delay: delay,
    );
  }

  // Whether [drawn] has content in its place, whole and sharp.
  static bool _stillIn(Size box, GlassFrame drawn) =>
      drawn.opacity >= 1 &&
      drawn.contentBlur <= 0 &&
      _isPlace(GlassBody.of(drawn, box).drawnRect, Offset.zero & box);

  /// How present the content is at [t].
  GlassIslandMomentum momentumAt(double t) => GlassIslandMomentum(
    presence: _drawnAt(t, _box).opacity,
    presenceVelocity: _speedAt(t).$2,
  );

  /// Shrinks the content at [t] into [to] on [animation] after [delay]
  /// seconds, fading out when [fades], blurring to [blur] points: from where it
  /// was [drawn], in its place in [box] when null, at the speed it has and the
  /// one it was [carried] at.
  void leave(
    double t, {
    required Rect to,
    required Size box,
    required MotionAnimation animation,
    GlassFrame? drawn,
    RectVelocity carried = RectVelocity.zero,
    bool fades = true,
    double blur = 0,
    double delay = 0,
  }) => _send(
    t,
    out: (rect: to, opacity: fades ? 0 : 1, blur: blur),
    home: drawn == null || _stillIn(box, drawn)
        ? null
        : (
            rect: GlassBody.of(drawn, box).drawnRect,
            opacity: drawn.opacity.clamp(0.0, 1.0),
            blur: drawn.contentBlur,
          ),
    box: box,
    leaving: true,
    animation: animation,
    carried: carried,
    delay: delay,
  );

  /// Takes the speed [other] has at [t], whose content it draws from now on.
  void takeSpeed(double t, GlassMemberContentMotion other) {
    final (moving, fading) = other._speedAt(t);
    if (moving == RectVelocity.zero && fading == 0) return;
    _out ??= _placeIn(_box);
    _beside.setVelocity(t, moving);
    _fading.setVelocity(t, fading);
  }

  /// Turns content that leaves back at [t] on [animation], from where it
  /// stands, its speed kept, after [delay] seconds; with no [animation] it
  /// stands in place at once.
  void comeBack(
    double t,
    MotionAnimation? animation, {
    required Rect box,
    double delay = 0,
  }) {
    if (!_leaving) return;
    if (animation != null && _home == null) {
      _leaving = false;
      _way.animate(t, 1, animation: animation, delay: delay);
      changed();
      return;
    }
    final (:rect, :opacity, :blur) = _drawnAt(t, box.size);
    goOn(
      t,
      from: rect,
      box: box,
      blur: blur,
      presence: opacity,
      animation: animation,
      delay: delay,
    );
  }

  /// Moves content that leaves by [offset], its box where it is.
  void carry(Offset offset) {
    final out = _out;
    if (!leaves || out == null || offset == Offset.zero) return;
    _ContentEnd moved(_ContentEnd end) =>
        (rect: end.rect.shift(offset), opacity: end.opacity, blur: end.blur);
    _out = moved(out);
    _home = moved(_home ?? _placeIn(_box));
    changed();
  }

  /// Stops a leave where it is: the content draws nothing from now on.
  void cut() {
    if (!_leaving) return;
    _way.snap(now, 0);
    changed();
  }

  /// The content as it draws now in a box laid out at [box], its rect in
  /// the box's own coordinates, as an island of [shape] draws it.
  GlassFrame frameIn(Rect box, {required LiquidShape shape}) {
    if (isIdle) return GlassFrame(shape: shape, rect: box);
    final (:rect, :opacity, :blur) = _drawnAt(now, box.size);
    return _frameOf(
      box.size,
      rect.shift(box.topLeft),
      shape: shape,
      blur: blur,
      opacity: opacity,
    );
  }

  /// Content laid out at [box] as it draws [progress] of the way from
  /// [from] into the box, as an island of [shape] draws it: moved and
  /// scaled from [from] to the box, blurred by [blur] times what is left of
  /// the way. An island's content comes in and leaves by it, on a union's body
  /// and on its own.
  static GlassFrame contentFrame(
    Rect box,
    Rect from,
    double progress, {
    required LiquidShape shape,
    double blur = 0,
    double opacity = 1,
  }) {
    final q = progress.clamp(0.0, 1.0);
    return _frameOf(
      box.size,
      Rect.lerp(from, box, q)!,
      shape: shape,
      blur: blur * (1 - q),
      opacity: opacity,
    );
  }

  // Content of a box of [box] drawn over [drawn].
  static GlassFrame _frameOf(
    Size box,
    Rect drawn, {
    required LiquidShape shape,
    required double blur,
    double opacity = 1,
  }) => GlassFrame(
    shape: shape,
    rect: Rect.fromCenter(
      center: drawn.center,
      width: box.width,
      height: box.height,
    ),
    scaleX: box.width > 0 ? drawn.width / box.width : 1,
    scaleY: box.height > 0 ? drawn.height / box.height : 1,
    opacity: opacity,
    contentBlur: blur,
  );

  @override
  void didAdvance(double t) {
    if (_out == null ||
        _leaving ||
        _way.target != 1 ||
        !_way.settledAt(t) ||
        !_beside.settledAt(t) ||
        !_fading.settledAt(t)) {
      return;
    }
    _out = null;
    _home = null;
  }
}

/// The contents of union members whose islands left with nothing to keep
/// them built, each shrinking from the box it was laid out in as a
/// [GlassMemberContentMotion] does: [T] is what the host draws of each, as
/// an image of how it last drew.
@internal
final class GlassMemberLeavesMotion<T extends Object>({
  /// Hears each content that has gone.
  required final void Function(T content) onGone,
  super.clock,
}) extends Motion {
  /// Creates the motion, with nothing leaving; [onGone] hears each content
  /// once it has gone, for its host to let it go.
  this;

  final _leaves = <(T, Rect, GlassMemberContentMotion, Object?)>[];

  /// Whether any content still leaves.
  bool get isActive => followed(_leaves.isNotEmpty);

  /// Moves each box by [offset], as the space they are kept in moves under
  /// them.
  void carry(Offset offset) {
    if (_leaves.isEmpty) return;
    for (var i = 0; i < _leaves.length; i++) {
      final (content, box, motion, id) = _leaves[i];
      _leaves[i] = (content, box.shift(offset), motion, id);
    }
    changed();
  }

  /// Each content leaving now, the box it was laid out in, and how it draws
  /// in that box.
  List<(T, Rect, GlassFrame)> get drawn => followed([
    for (final (content, box, motion, _) in _leaves)
      (
        content,
        box,
        motion.frameIn(
          Offset.zero & box.size,
          shape: LiquidShape.capsule,
        ),
      ),
  ]);

  /// Takes [content], laid out at [box], away at [t] as
  /// [GlassMemberContentMotion.leave] does, into [to] in the box: from where it
  /// was [drawn] there, at the speed the island [of] had it at and the one it
  /// was [carried] at.
  void leave(
    T content,
    Rect box,
    double t, {
    required Rect to,
    required MotionAnimation animation,
    GlassFrame? drawn,
    GlassIslandMotion? of,
    Object? id,
    RectVelocity carried = RectVelocity.zero,
    bool fades = true,
    double blur = 0,
    double delay = 0,
  }) {
    final motion = own(GlassMemberContentMotion());
    if (of != null) motion.takeSpeed(t, of._content);
    motion.leave(
      t,
      to: to,
      box: box.size,
      drawn: drawn,
      carried: carried,
      animation: animation,
      fades: fades,
      blur: blur,
      delay: delay,
    );
    _leaves.add((content, box, motion, id));
    changed();
  }

  /// Lets the contents that left as [id] go, and gives how the last of them is
  /// drawn at [t] in the box it was laid out in, and how fast it moves, for the
  /// island that draws it from now on; null where none leaves.
  (Rect, GlassFrame, RectVelocity)? takeBack(Object id, double t) {
    (Rect, GlassFrame, RectVelocity)? taken;
    for (final leave in [..._leaves]) {
      final (content, box, motion, of) = leave;
      if (of != id) continue;
      taken = (
        box,
        motion.frameIn(Offset.zero & box.size, shape: LiquidShape.capsule),
        motion._speedAt(t).$1,
      );
      _leaves.remove(leave);
      disown(motion);
      onGone(content);
    }
    if (taken != null) changed();
    return taken;
  }

  /// Lets every content go at once.
  void clear() {
    for (final (content, _, motion, _) in _leaves) {
      disown(motion);
      onGone(content);
    }
    _leaves.clear();
    changed();
  }

  @override
  void didAdvance(double t) {
    final gone = [
      for (final leave in _leaves)
        if (!leave.$3.leaves) leave,
    ];
    for (final leave in gone) {
      _leaves.remove(leave);
      disown(leave.$3);
      onGone(leave.$1);
    }
  }
}

/// How the partner of an island that grows out of it or shrinks into it
/// reacts in iOS 27's glass container law: a swell, and a push toward the
/// islands that come in.
///
/// Springs in SwiftUI's duration / bounce terms, here as response / damping
/// ratio = 1 - bounce.
///
/// See also:
///
///  * [GlassContainerVariant.partner], the variant that runs it.
@immutable
final class const GlassPartnerMotionStyle({
  /// The largest relative swell on an axis.
  required final double pulseMaxScale,

  /// The largest swell on an axis, in points.
  required final double pulseMaxPoints,

  /// The spring the swell rises on, from the change.
  required final Spring pulseUp,

  /// The spring the height returns on.
  required final Spring pulseHeightDown,

  /// The time from the change to the return of the height, in seconds.
  required final double pulseHeightDownDelay,

  /// The spring the width returns on.
  required final Spring pulseWidthDown,

  /// The time from the change to the return of the width, in seconds.
  required final double pulseWidthDownDelay,

  /// What the mean offset of the islands that came in is divided by for
  /// the push ([GlassIslandLaw.kickOf]).
  required final double kickFactor,

  /// The spring the push goes out on.
  required final Spring kickOut,

  /// The time from the change to the push, in seconds.
  required final double kickOutDelay,

  /// The spring the push comes back on, keeping its velocity.
  required final Spring kickBack,

  /// The time from the change to the push's return, in seconds.
  required final double kickBackDelay,
}) {
  /// Creates a partner motion style.
  this;

  /// The default container's (islands passport, partner pulse and kick;
  /// measured in SwiftUI 27.2, fitted on the iOS 27.2 simulator at rms 0.0025:
  /// an 80 x 50 partner's width reaches 1.245 at 0.17 s, 0.946 at 0.40 s and
  /// 1.012 at 0.73 s; an offset of (200, 300) pushes it 46 points at 0.23 s): a
  /// swell of min(1 + 16 / extent, 1.2) rising on 0.35 s with bounce 0.6, the
  /// height back on 0.5 s, bounce 0.5 after 0.135 s, the width on 0.5 s, bounce
  /// 0.6 after 0.17 s; a push of the mean offset / 6 out on 0.3 s, bounce 0,
  /// after 0.06 s and back on 0.6 s, bounce 0.2, after 0.18 s.
  static const standard = GlassPartnerMotionStyle(
    pulseMaxScale: 1.2,
    pulseMaxPoints: 16,
    pulseUp: Spring.response(0.35, dampingRatio: 0.4),
    pulseHeightDown: Spring.response(0.5, dampingRatio: 0.5),
    pulseHeightDownDelay: 0.135,
    pulseWidthDown: Spring.response(0.5, dampingRatio: 0.4),
    pulseWidthDownDelay: 0.17,
    kickFactor: 6,
    kickOut: Spring.response(0.3),
    kickOutDelay: 0.06,
    kickBack: Spring.response(0.6, dampingRatio: 0.8),
    kickBackDelay: 0.18,
  );

  /// The toolbar variant's (islands passport, partner pulse and kick;
  /// measured on the iOS 27.2 simulator): a swell rising on 0.292 s with
  /// bounce 0.5, the height back on 0.416 s, bounce 0.416 after 0.113 s, the
  /// width on 0.416 s, bounce 0.5 after 0.142 s; a push out on 0.25 s,
  /// bounce 0, after 0.05 s and back on 0.5 s, bounce 0.166, after 0.15 s.
  /// Its largest swell, min(1 + 16 / extent, 1.2), and its push of the mean
  /// offset / 6 are the default's, whose source for the toolbar variant is
  /// not recorded.
  static const toolbar = GlassPartnerMotionStyle(
    pulseMaxScale: 1.2,
    pulseMaxPoints: 16,
    pulseUp: Spring.response(0.292, dampingRatio: 0.5),
    pulseHeightDown: Spring.response(0.416, dampingRatio: 0.584),
    pulseHeightDownDelay: 0.113,
    pulseWidthDown: Spring.response(0.416, dampingRatio: 0.5),
    pulseWidthDownDelay: 0.142,
    kickFactor: 6,
    kickOut: Spring.response(0.25),
    kickOutDelay: 0.05,
    kickBack: Spring.response(0.5, dampingRatio: 0.834),
    kickBackDelay: 0.15,
  );

  /// The search variant's (islands passport, partner pulse and kick;
  /// measured on the iOS 27.2 simulator): a swell of at most 10 points
  /// rising on 0.1 s with bounce 0.25, the height back on 0.176 s, bounce
  /// 0.4 after 0.08 s, the width on 0.196 s, bounce 0.4 after 0.1 s. Its
  /// largest relative swell, 1.2, and its push are the default's, whose
  /// source for the search variant is not recorded.
  static const search = GlassPartnerMotionStyle(
    pulseMaxScale: 1.2,
    pulseMaxPoints: 10,
    pulseUp: Spring.response(0.1, dampingRatio: 0.75),
    pulseHeightDown: Spring.response(0.176, dampingRatio: 0.6),
    pulseHeightDownDelay: 0.08,
    pulseWidthDown: Spring.response(0.196, dampingRatio: 0.6),
    pulseWidthDownDelay: 0.1,
    kickFactor: 6,
    kickOut: Spring.response(0.3),
    kickOutDelay: 0.06,
    kickBack: Spring.response(0.6, dampingRatio: 0.8),
    kickBackDelay: 0.18,
  );

  /// The square root of the swell's peak for an [extent] in points:
  /// min(1 + [pulseMaxPoints] / extent, [pulseMaxScale]).
  double pulseRoot(double extent) => math.sqrt(
    extent <= 0
        ? pulseMaxScale
        : math.min(1 + pulseMaxPoints / extent, pulseMaxScale),
  );

  /// The swell on an axis of [extent] points, rise at [up] (0 to 1) and
  /// return at [down] (1 to 0): (1/s + up (s - 1/s)) (1/s + down (s - 1/s)),
  /// s = [pulseRoot], so 1 before and after and s^2 at the peak.
  double pulseScale(double extent, double up, double down) {
    final s = pulseRoot(extent);
    final span = s - 1 / s;
    return (1 / s + up * span) * (1 / s + down * span);
  }

  @override
  bool operator ==(Object other) =>
      other is GlassPartnerMotionStyle &&
      other.pulseMaxScale == pulseMaxScale &&
      other.pulseMaxPoints == pulseMaxPoints &&
      other.pulseUp == pulseUp &&
      other.pulseHeightDown == pulseHeightDown &&
      other.pulseHeightDownDelay == pulseHeightDownDelay &&
      other.pulseWidthDown == pulseWidthDown &&
      other.pulseWidthDownDelay == pulseWidthDownDelay &&
      other.kickFactor == kickFactor &&
      other.kickOut == kickOut &&
      other.kickOutDelay == kickOutDelay &&
      other.kickBack == kickBack &&
      other.kickBackDelay == kickBackDelay;

  @override
  int get hashCode => Object.hash(
    pulseMaxScale,
    pulseMaxPoints,
    pulseUp,
    pulseHeightDown,
    pulseHeightDownDelay,
    pulseWidthDown,
    pulseWidthDownDelay,
    kickFactor,
    kickOut,
    kickOutDelay,
    kickBack,
    kickBackDelay,
  );

  @override
  String toString() =>
      'GlassPartnerMotionStyle(pulseMaxScale: $pulseMaxScale, '
      'pulseMaxPoints: $pulseMaxPoints, pulseUp: $pulseUp, '
      'pulseHeightDown: $pulseHeightDown, '
      'pulseHeightDownDelay: $pulseHeightDownDelay, '
      'pulseWidthDown: $pulseWidthDown, '
      'pulseWidthDownDelay: $pulseWidthDownDelay, kickFactor: $kickFactor, '
      'kickOut: $kickOut, kickOutDelay: $kickOutDelay, kickBack: $kickBack, '
      'kickBackDelay: $kickBackDelay)';
}

/// The part of its box that an island's body takes, as a part of the box's
/// size on each axis: as a flight moves the box, the body moves with it.
@internal
final class const GlassBodyPart._(final Rect _part) {
  /// The part of a box of size [box] that [body], in the box's coordinates,
  /// takes.
  factory GlassBodyPart.of(Rect body, Size box) => GlassBodyPart._(
    Rect.fromLTRB(
      body.left / box.width,
      body.top / box.height,
      body.right / box.width,
      body.bottom / box.height,
    ),
  );

  /// The whole box.
  static const whole = GlassBodyPart._(Rect.fromLTWH(0, 0, 1, 1));

  /// Where the body stands in [box].
  Rect bodyIn(Rect box) => _part == whole._part
      ? box
      : Rect.fromLTRB(
          box.left + _part.left * box.width,
          box.top + _part.top * box.height,
          box.left + _part.right * box.width,
          box.top + _part.bottom * box.height,
        );

  /// The box whose body stands at [body].
  Rect boxOf(Rect body) {
    if (_part == whole._part || _part.isEmpty) return body;
    final width = body.width / _part.width;
    final height = body.height / _part.height;
    return Rect.fromLTWH(
      body.left - _part.left * width,
      body.top - _part.top * height,
      width,
      height,
    );
  }

  Offset _off(Size size) => Offset(
    (_part.center.dx - 0.5) * size.width,
    (_part.center.dy - 0.5) * size.height,
  );

  /// How the body moves in a box that moves at [box].
  RectVelocity bodyVelocity(RectVelocity box) => _part == whole._part
      ? box
      : RectVelocity(
          center: box.center + _off(box.size),
          size: Size(
            box.size.width * _part.width,
            box.size.height * _part.height,
          ),
        );

  /// How the box moves whose body moves at [body].
  RectVelocity boxVelocity(RectVelocity body) {
    if (_part == whole._part || _part.isEmpty) return body;
    final size = Size(
      body.size.width / _part.width,
      body.size.height / _part.height,
    );
    return RectVelocity(center: body.center - _off(size), size: size);
  }
}

/// The glass of a body that another goes on from: how present it is and how
/// fast it moves, the [shape] it draws at its [size], its [tint], how it still
/// [materializes], apart from its neighbours, or null, and the motions that
/// still swell and press it, which the other takes over.
@internal
final class const GlassHandOver({
  required final GlassIslandMomentum momentum,
  required final LiquidShape shape,
  required final Size size,
  required final Color? tint,
  required final GlassPartnerMotion partner,
  required final GlassPressMotion press,
  final GlassIslandAppearance? materializes,
}) {
  /// This glass as it shows under an [opacity] of its own.
  GlassHandOver under(double opacity) => opacity >= 1
      ? this
      : GlassHandOver(
          momentum: momentum.under(opacity),
          shape: shape,
          size: size,
          tint: tint,
          partner: partner,
          press: press,
          materializes: materializes,
        );
}

/// The swells and pushes a partner island runs ([GlassPartnerMotionStyle]),
/// each change's on top of the ones still under way.
@internal
final class GlassPartnerMotion({super.clock}) extends Motion {
  /// Creates the motion, at rest.
  this;

  final _pulses = <_PartnerPulse>[];
  final _kicks = <_PartnerKick>[];
  Size _box = Size.zero;
  GlassBodyPart _body = GlassBodyPart.whole;

  /// The box the body takes its part of is laid out at [box] from now on,
  /// which may be while the body reacts.
  void boxed(Size box) {
    if (box == _box) return;
    _box = box;
    if (_pulses.isNotEmpty || _kicks.isNotEmpty) changed();
  }

  /// Swells a body that takes [body] of a box laid out at [box] about
  /// [anchor] ([GlassIslandLaw.pulseAnchor]) and, unless [kick] is zero,
  /// pushes it by [kick] and back, as [style] has it, from [delay] seconds
  /// after [t].
  void react(
    double t, {
    required Size box,
    required Offset anchor,
    GlassBodyPart body = GlassBodyPart.whole,
    Offset kick = Offset.zero,
    GlassPartnerMotionStyle style = GlassPartnerMotionStyle.standard,
    double delay = 0,
  }) {
    _box = box;
    _body = body;
    final size = body.bodyIn(Offset.zero & box).size;
    final start = t + delay;
    // A progress rests within a tenth of a point of the swell it drives on
    // an axis of [extent], not within an opacity's step: a bouncy return
    // would keep the clock awake for a quarter second of swing no one sees.
    double restOn(double extent) {
      final s = style.pulseRoot(extent);
      return MotionRest.scale(extent * (s * s - 1));
    }

    MotionValue<double> progress(double value, double rest) => own(
      MotionValue<double>(
        value,
        converter: MotionConverter.opacity,
        restDistance: () => rest,
      ),
    );
    final pulse = _PartnerPulse(
      up: progress(0, math.min(restOn(size.width), restOn(size.height))),
      width: progress(1, restOn(size.width)),
      height: progress(1, restOn(size.height)),
      anchor: anchor,
      style: style,
      settlesFrom:
          start +
          math.max(style.pulseWidthDownDelay, style.pulseHeightDownDelay),
    );
    pulse.up.retarget(start, 1, spring: style.pulseUp);
    pulse.height.retarget(
      start,
      0,
      spring: style.pulseHeightDown,
      delay: style.pulseHeightDownDelay,
    );
    pulse.width.retarget(
      start,
      0,
      spring: style.pulseWidthDown,
      delay: style.pulseWidthDownDelay,
    );
    _pulses.add(pulse);
    if (kick == Offset.zero) return;
    final push = _PartnerKick(
      own(
        MotionValue<Offset>(Offset.zero),
      ),
      settlesFrom: start + style.kickBackDelay,
      back: style.kickBack,
    );
    push.offset.retarget(
      start,
      kick,
      spring: style.kickOut,
      delay: style.kickOutDelay,
    );
    _kicks.add(push);
    _returnOf(push);
  }

  void _returnOf(_PartnerKick kick) {
    kick.cancelReturn = at(kick.settlesFrom, (t) {
      kick.cancelReturn = null;
      kick.offset.retarget(t, Offset.zero, spring: kick.back);
    });
  }

  /// Lets every swell and push go: the body they moved is another's now.
  void rest() {
    if (_pulses.isEmpty && _kicks.isEmpty) return;
    for (final pulse in _pulses) {
      [pulse.up, pulse.width, pulse.height].forEach(disown);
    }
    _pulses.clear();
    for (final kick in _kicks) {
      kick.cancelReturn?.call();
      disown(kick.offset);
    }
    _kicks.clear();
    changed();
  }

  /// Takes the swells and pushes [other] still runs, which rests from then
  /// on, for a body that goes on as this one, over [body] of a box laid out
  /// at [box].
  void takeOver(
    GlassPartnerMotion other, {
    required Size box,
    GlassBodyPart body = GlassBodyPart.whole,
  }) {
    if (other._pulses.isEmpty && other._kicks.isEmpty) return;
    _box = box;
    _body = body;
    for (final pulse in other._pulses) {
      for (final part in [pulse.up, pulse.width, pulse.height]) {
        other.disown(part);
        own(part);
      }
      _pulses.add(pulse);
    }
    other._pulses.clear();
    for (final kick in other._kicks) {
      other.disown(kick.offset);
      own(kick.offset);
      _kicks.add(kick);
      if (kick.cancelReturn case final cancel?) {
        cancel();
        _returnOf(kick);
      }
    }
    other._kicks.clear();
  }

  /// [base] swollen and pushed as the partner stands now.
  GlassFrame reacting(GlassFrame base) => reactingAt(now, base);

  /// [base] swollen and pushed as the partner stands at [t].
  GlassFrame reactingAt(double t, GlassFrame base) {
    if ((_pulses.isEmpty && _kicks.isEmpty) || base.outline != null) {
      return base;
    }
    final box = base.rect ?? Offset.zero & _box;
    final rect = _body.bodyIn(box);
    var center = rect.center;
    var scaleX = 1.0;
    var scaleY = 1.0;
    for (final pulse in _pulses) {
      final up = pulse.up.valueAt(t);
      final kx = pulse.style.pulseScale(
        rect.width,
        up,
        pulse.width.valueAt(t),
      );
      final ky = pulse.style.pulseScale(
        rect.height,
        up,
        pulse.height.valueAt(t),
      );
      final held = Offset(
        rect.left + pulse.anchor.dx * rect.width,
        rect.top + pulse.anchor.dy * rect.height,
      );
      center = Offset(
        held.dx + kx * (center.dx - held.dx),
        held.dy + ky * (center.dy - held.dy),
      );
      scaleX *= kx;
      scaleY *= ky;
    }
    for (final kick in _kicks) {
      center += kick.offset.valueAt(t);
    }
    if (center == rect.center && scaleX == 1 && scaleY == 1) return base;
    return base.copyWith(
      rect: box.shift(center - rect.center),
      scaleX: base.scaleX * scaleX,
      scaleY: base.scaleY * scaleY,
    );
  }

  @override
  void didAdvance(double t) {
    for (final pulse in [..._pulses]) {
      if (t < pulse.settlesFrom ||
          !pulse.up.restsAt(t) ||
          !pulse.width.restsAt(t) ||
          !pulse.height.restsAt(t)) {
        continue;
      }
      _pulses.remove(pulse);
      disown(pulse.up);
      disown(pulse.width);
      disown(pulse.height);
    }
    for (final kick in [..._kicks]) {
      if (t < kick.settlesFrom || !kick.offset.restsAt(t)) continue;
      _kicks.remove(kick);
      disown(kick.offset);
    }
  }
}

final class _PartnerPulse({
  required final MotionValue<double> up,
  required final MotionValue<double> width,
  required final MotionValue<double> height,
  required final Offset anchor,
  required final GlassPartnerMotionStyle style,
  required final double settlesFrom,
}) {}

final class _PartnerKick(
  final MotionValue<Offset> offset, {
  // When it turns back, on the spring [back].
  required final double settlesFrom,
  required final Spring back,
}) {
  // Drops the turn back until it comes.
  VoidCallback? cancelReturn;
}

/// How the neighbour an island grows out of carries the island's glass until
/// that sets off: with it as it swells and is pushed (islands passport, timing:
/// a body that waits in its partner stands in the partner as that reacts), and
/// as it goes on the way an earlier change gave it (a partner on the move).
///
/// The one body that takes it ([GlassIslandMotionInternal.rideOn],
/// [GlassUnionMotion.appear]) owns it. It carries that by the reactions it
/// hears of ([react]), and not by one still under way from before.
@internal
final class GlassIslandRide(
  // Where the neighbour stood as the ride began, in the space of the rect it
  // carries.
  var Rect _stood, {
  super.clock,
}) extends Motion {
  /// Creates a ride on the neighbour that stands at `stood`.
  this;

  late final _reaction = own(GlassPartnerMotion());

  void Function(double t)? _end;

  // The body of a neighbour on its way, and where that had its center as the
  // ride began.
  _BodyRect? _neighbour;
  Offset _from = Offset.zero;

  /// Whether the body has set off.
  bool get isOver => followed(_end == null);

  /// The body sets off at [t], before its time: its neighbour goes or moves.
  void setOff(double t) => _end?.call(t);

  void _letGo() {
    _end = null;
    _neighbour?._riders.remove(this);
    _neighbour = null;
    changed();
  }

  // Where the neighbour stands at [t], before any swell.
  Rect _standsAt(double t) => switch (_neighbour) {
    final body? => _stood.shift(body._rect.valueAt(t).center - _from),
    null => _stood,
  };

  /// The neighbour reacts at [t] as [GlassPartnerMotion.react] has it.
  void react(
    double t, {
    required Offset anchor,
    required Offset kick,
    required GlassPartnerMotionStyle style,
    required double delay,
  }) => _reaction.react(
    t,
    box: _stood.size,
    anchor: anchor,
    kick: kick,
    style: style,
    delay: delay,
  );

  // Where a body at [rect] in the neighbour as it stood is in it at [t].
  Rect _carry(double t, Rect rect) {
    final from = _standsAt(t);
    final to = GlassBody.of(
      _reaction.reactingAt(t, GlassFrame(rect: from)),
      from.size,
    ).drawnRect;
    final scaleX = to.width / from.width;
    final scaleY = to.height / from.height;
    return Rect.fromCenter(
      center: to.center + (rect.center - _stood.center).scale(scaleX, scaleY),
      width: rect.width * scaleX,
      height: rect.height * scaleY,
    );
  }

  // How fast it moves there, read off where it is around [t].
  RectVelocity _carrySpeed(double t, Rect rect) {
    const around = 1 / 1024;
    final from = _carry(t - around, rect);
    final to = _carry(t + around, rect);
    return RectVelocity(
      center: (to.center - from.center) / (2 * around),
      size: Size(to.width - from.width, to.height - from.height) / (2 * around),
    );
  }
}

// The rect a body draws in, on its way to where it rests. While it is still in
// the neighbour it grows out of, that may carry it ([rideOn]): it sets off from
// where that has it, at the speed it has there.
final class _BodyRect({
  // Hears a body that a neighbour carried set off, and on what.
  required final void Function(double t, RectAnimation animation) _setsOff,
}) extends Motion {
  this;

  late final MotionRect _rect = own(MotionRect(Rect.zero));
  GlassIslandRide? _ride;
  final _riders = <GlassIslandRide>[];

  // The way it sets off on.
  double _from = double.negativeInfinity;
  RectAnimation? _animation;

  Rect get target => followed(_rect.target);

  Rect valueAt(double t) {
    final rect = _rect.valueAt(t);
    return _ride?._carry(t, rect) ?? rect;
  }

  RectVelocity velocityAt(double t) =>
      _ride?._carrySpeed(t, _rect.valueAt(t)) ?? _rect.velocityAt(t);

  void grow(
    double t, {
    required Rect from,
    required Rect to,
    required RectAnimation animation,
    double delay = 0,
  }) {
    snap(t, from);
    _rect.retarget(t, to, animation: animation, delay: delay);
    _from = t + delay;
    _animation = animation;
  }

  void comeFrom(double t, Offset by) {
    final to = _rect.target;
    _rect
      ..snap(t, _rect.valueAt(t).shift(by))
      ..retarget(
        t,
        to,
        animation: _animation,
        delay: math.max(_from - t, 0),
      );
    _moveRide(by);
  }

  void rideOn(double t, GlassIslandRide ride) {
    if (_from <= t) return;
    _ride = own(ride).._end = setOff;
    at(_from, setOff, slot: #setOff);
  }

  void setOff(double t) {
    final animation = _animation;
    if (_ride == null || animation == null) return;
    final to = _rect.target;
    final rect = valueAt(t);
    final velocity = velocityAt(t);
    drop();
    _rect
      ..snap(t, rect)
      ..setVelocity(t, velocity)
      ..retarget(t, to, animation: animation);
    _setsOff(t, animation);
  }

  // Nothing carries it any more.
  void drop() {
    final ride = _ride;
    if (ride == null) return;
    _ride = null;
    ride._letGo();
    unschedule(#setOff);
    disown(ride);
  }

  void snap(double t, Rect rect) {
    drop();
    _turns(t);
    _rect.snap(t, rect);
  }

  void setVelocity(double t, RectVelocity velocity) {
    _turns(t);
    _rect.setVelocity(t, velocity);
  }

  void retarget(
    double t,
    Rect to, {
    required RectAnimation? animation,
    double delay = 0,
  }) {
    setOff(t);
    _turns(t);
    _rect.retarget(t, to, animation: animation, delay: delay);
  }

  // The space it is in moves under it, and all that is there with it.
  void shift(Rect from, Rect to) {
    _rect.shift(from, to);
    _moveWith(to.center - from.center);
  }

  // The box it fills gets another size under it, as [MotionRect.refit] has it.
  void refit(double t, Rect from, Rect to) {
    _rect.refit(t, from, to);
    _moveWith(to.center - from.center);
  }

  void _moveWith(Offset by) {
    _moveRide(by);
    for (final ride in _riders) {
      ride._from += by;
    }
  }

  void _moveRide(Offset by) {
    if (_ride case final ride?) ride._stood = ride._stood.shift(by);
  }

  // [ride] goes along with the body from [t] on where that is on its way, until
  // a change turns it: what waits in the body sets off then, from where that
  // way has it ([_turns]).
  void take(double t, GlassIslandRide ride) {
    if (settledAt(t)) return;
    ride
      .._neighbour = this
      .._from = _rect.valueAt(t).center;
    _riders.add(ride);
  }

  void _turns(double t) {
    for (final ride in _riders.toList()) {
      ride.setOff(t);
    }
  }
}

/// The one body of a union of islands: its bounds, which move on a change's
/// animation as islands join or leave it, how present it is as the union
/// comes into its container whole or leaves it whole, its swell and push as
/// their partner ([GlassPartnerMotion]), and the press of a touch on an
/// interactive member.
@internal
final class GlassUnionMotion({super.clock}) extends Motion with _GoingIn {
  /// Creates the motion, its bounds not placed yet.
  this;

  late final _BodyRect _bounds = own(
    _BodyRect(
      setsOff: (t, animation) =>
          GlassIslandMotion._comeIn(_presence, t, animation),
    ),
  );
  late final GlassPartnerMotion _partner = own(GlassPartnerMotion());
  @override
  late final MotionValue<double> _presence = own(
    MotionValue<double>(1, converter: MotionConverter.opacity),
  );
  RectAnimation? _animation;
  bool _placed = false;

  // How a materializing body grows, or null for one that only fades, and
  // whether it draws apart from its neighbours, until it is fully there.
  GlassIslandAppearance? _materializing;
  bool _apart = false;
  bool _leaving = false;
  // Whether it leaves into a neighbour.
  bool _shrinks = false;
  // Whether a body that leaves has gone, though its springs still settle.
  bool _gone = false;

  late final _BodyTint _tint = own(_BodyTint());
  late final _BodyShape _outline = own(_BodyShape());

  /// The press of a touch on an interactive member, which lifts the whole
  /// body ([frameAt]) once a member feeds it touches, its size the body's.
  late final GlassPressMotion press = own(GlassPressMotion());

  /// Where the bounds stand at [t], or null before they are placed.
  Rect? boundsAt(double t) => _placed ? _bounds.valueAt(t) : null;

  /// Where the bounds come to rest, or null before they are placed.
  Rect? get restBounds => followed(_placed ? _bounds.target : null);

  // How much its glass shows at [t]. A body that leaves is gone from the frame
  // its presence reaches nothing, as [GlassIslandLeaveMotion.hideAtRest] has
  // it: the spring runs past nothing and back, and glass that is dense down to
  // a thousandth would show once more.
  double _glassAt(double t) {
    final p = _presence.valueAt(t);
    if (_leaving &&
        _presence.target <= 0 &&
        p <= 0 &&
        (_denseFrom > 0 || _lies)) {
      _gone = true;
    }
    return _gone ? 0 : _glassOf(p, _denseFrom);
  }

  /// The body in [shape] as other glass goes on from it at [t].
  GlassHandOver handOverAt(double t, LiquidShape shape) {
    final presence = _presence.valueAt(t);
    final glass = _glassAt(t);
    final tint = _tint.drawnAt(t);
    return GlassHandOver(
      momentum: GlassIslandMomentum(
        presence: glass,
        presenceVelocity: _gone
            ? 0
            : _glassVelocityOf(
                presence,
                _presence.velocityAt(t),
                _denseFrom,
              ),
        velocity: _bounds.velocityAt(t),
      ),
      shape: _outline.turningAt(t) ?? shape,
      size: _bounds.valueAt(t).size,
      tint: _denseFrom < 1
          ? GlassIslandMotion.appearingTint(
              tint,
              presence,
              materializing: false,
              from: _neighbourTint,
            )
          : tint,
      partner: _partner,
      press: press,
      materializes: _apart ? _materializing : null,
    );
  }

  /// Goes on at [t] from [glass], which stood at [bounds] and moved at
  /// [velocity]: the bounds are placed there, and the body keeps its swell
  /// and its press.
  void goOnFrom(
    double t,
    GlassHandOver glass, {
    required Rect bounds,
    required RectVelocity velocity,
  }) {
    _placed = true;
    _bounds
      ..snap(t, bounds)
      ..setVelocity(t, velocity);
    _partner.takeOver(glass.partner, box: bounds.size);
    press.takeOver(t, glass.press);
    _tint.to(t, glass.tint);
    changed();
  }

  /// Comes fully in at [t] from the presence and at the speed [glass] has, on
  /// [animation] after [delay] seconds, as the glass the body goes on from
  /// ([goOnFrom]) was still on its way in or out, and goes on materializing
  /// where that did.
  void comeInFrom(
    double t,
    GlassHandOver glass, {
    required MotionAnimation animation,
    double delay = 0,
  }) {
    _materializing = glass.materializes;
    _apart = glass.materializes != null;
    _denseFrom = 1;
    _neighbourTint = null;
    _presence
      ..setPresentation(
        t,
        glass.momentum.presence,
        velocity: glass.momentum.presenceVelocity,
      )
      ..animate(t, 1, animation: animation, delay: delay);
  }

  /// Turns the outline and the tint of [glass], which the body goes on from
  /// ([goOnFrom]), into [shape] at [size], where the body comes to rest, and
  /// [tint], on [animation] from [t], [delay] seconds later.
  void turnInto(
    double t,
    GlassHandOver glass, {
    required LiquidShape shape,
    required Size size,
    required Color? tint,
    required MotionAnimation animation,
    double delay = 0,
  }) {
    _outline.turn(
      t,
      from: (glass.shape, glass.size),
      to: (shape, size),
      animation: animation,
      delay: delay,
    );
    _tint.to(t, tint, animation: animation, delay: delay);
  }

  /// Turns the outline the body draws, [from] once it rests, into the shape
  /// and size [to] on [animation] at [t], after [delay] seconds, or at once
  /// without one, as the island's own `reshape` does.
  void reshape(
    double t, {
    required LiquidShape from,
    required (LiquidShape, Size) to,
    required MotionAnimation? animation,
    double delay = 0,
  }) {
    if (!_placed || animation == null || animation.isImmediate) return;
    _outline.turn(
      t,
      from: (_outline.turningAt(t) ?? from, _bounds.valueAt(t).size),
      to: to,
      animation: animation,
      delay: delay,
    );
  }

  /// Moves the bounds at once from where they head to where that is [carried],
  /// keeping their speed, as the space they are kept in moves under them.
  void carry(double t, Rect Function(Rect bounds) carried) {
    if (_placed) _bounds.refit(t, _bounds.target, carried(_bounds.target));
  }

  /// Carries the bounds with a layout that moved the islands' own [from] one
  /// rect [to] another as it animates by itself: they head for those as they
  /// are now, and are as far from them as they were.
  void resized(double t, {required Rect from, required Rect to}) {
    if (_placed && from != to) _bounds.refit(t, from, to);
  }

  /// Whether the union left its container whole and its body still draws.
  bool get leaves => followed(_leaving && !isSettled);

  /// Moves the bounds to [bounds] at [t]: on [animation] when given, after
  /// [delay] seconds; without it at once, unless they still move on the
  /// animation of a change, which then turns toward [bounds] where nothing
  /// [cuts] it.
  void follow(
    double t,
    Rect bounds, {
    RectAnimation? animation,
    double delay = 0,
    bool cuts = false,
  }) {
    if (!_placed) {
      _placed = true;
      _bounds.snap(t, bounds);
      return;
    }
    if (animation != null) {
      _animation = animation;
      _bounds.retarget(t, bounds, animation: animation, delay: delay);
      return;
    }
    if (_isPlace(_bounds.target, bounds)) return;
    if (cuts || _bounds.settledAt(t)) {
      _bounds.snap(t, bounds);
    } else {
      _bounds.retarget(t, bounds, animation: _animation);
    }
  }

  /// Where the body comes to rest in the neighbour it shrinks into as its
  /// content fades, or null where it does neither.
  Rect? get goesInto => followed(
    _leaving && _shrinks && !_apart && _presence.target <= 0
        ? _bounds.target
        : null,
  );

  /// Tells the body that leaves what it shrinks [into]
  /// ([GlassIslandLeaveMotionInternal.showGlass]).
  void showLeavingGlass(double t, {required GlassTaker? into}) =>
      _showGlass(t, into: into);

  /// Tells the body that grows out of a neighbour from [t] on ([appear])
  /// whether its glass is [whole] from there, or fades in with its content
  /// ([GlassIslandMotion.fadeIn]).
  void showGlass(double t, {required bool whole}) {
    if (_leaving || _apart || _presence.valueAt(t) > 0) return;
    _denseFrom = whole ? 0 : 1;
    changed();
  }

  /// What carries the glass of another body that waits in this one, as
  /// [GlassIslandMotionInternal.rideFor] has it for an island.
  GlassIslandRide rideFor(double t, Rect stood) {
    final ride = GlassIslandRide(stood);
    if (_placed) _bounds.take(t, ride);
    return ride;
  }

  /// Whether the body is still on its way out of a neighbour ([appear]).
  bool get comesOut =>
      followed(!_leaving && !_apart && !_presence.settledAt(now));

  /// Brings the body of a union that came into its container whole in at
  /// [t] over [bounds], as [plan] has it for its bounds: grown out of a
  /// neighbour from the plan's start on [animation] after the plan's stagger,
  /// which the neighbour carries it through as [ride] has it; or materialized
  /// as [appearance] has it, moving from [from] where given; each [delay]
  /// seconds later (islands passport, per-change resolution: a union is one
  /// element). A plan that cuts places it at once.
  void appear(
    double t,
    Rect bounds, {
    required GlassIslandPlan plan,
    required RectAnimation animation,
    required GlassIslandAppearance appearance,
    Rect? from,
    GlassIslandRide? ride,
    double delay = 0,
  }) {
    _placed = true;
    _animation = animation;
    _leaving = false;
    _gone = false;
    _denseFrom = 1;
    _neighbourTint = null;
    switch (plan) {
      case GlassIslandStays() || GlassIslandCut():
        _bounds.snap(t, bounds);
        _presence.snap(t, 1);
      case GlassIslandMaterializes():
        _bounds.snap(t, from ?? bounds);
        if (from != null) {
          _bounds.retarget(t, bounds, animation: animation, delay: delay);
        }
        _materializing = appearance;
        _apart = true;
        _presence.snap(t, 0);
        _presence.animate(t, 1, animation: animation.center, delay: delay);
      case GlassIslandMatches(:final partnerEnd, delay: final hold):
        _materializing = null;
        _apart = false;
        _bounds.grow(
          t,
          from: partnerEnd,
          to: bounds,
          animation: animation,
          delay: delay + hold,
        );
        if (ride != null) _bounds.rideOn(t, ride);
        if (appearance.fadesMatches) {
          _denseFrom = 0;
          _presence.snap(t, 0);
          _presence.animate(
            t,
            1,
            animation: animation.center,
            delay: delay + hold,
          );
        }
    }
    changed();
  }

  /// Stands the body at [t] where it heads, wholly there, as the glass that
  /// was drawn in its place is gone.
  void stand(double t) {
    if (!_placed || _leaving) return;
    _bounds.snap(t, _bounds.target);
    _presence.snap(t, 1);
    changed();
  }

  /// Takes the body of a union whose last members left its container away
  /// at [t], as [plan] has it for the body: shrunk into a neighbour at the
  /// plan's end on [animation], or materialized out as [appearance] has it,
  /// each [delay] seconds later; a plan that cuts hides it at once.
  void leave(
    double t, {
    required GlassIslandPlan plan,
    required RectAnimation animation,
    required GlassIslandAppearance appearance,
    double delay = 0,
  }) {
    _leaving = true;
    _shrinks = plan is GlassIslandMatches;
    _leftAt = t;
    _animation = animation;
    _denseFrom = _leftFrom(_presence.valueAt(t), _denseFrom);
    switch (plan) {
      case GlassIslandStays() || GlassIslandCut():
        _presence.snap(t, 0);
      case GlassIslandMaterializes():
        _materializing = appearance;
        _apart = true;
        _presence.animate(t, 0, animation: animation.center, delay: delay);
      case GlassIslandMatches(:final partnerEnd):
        // One still on its way in goes from the scale and the blur it has.
        if (!_apart || _presence.valueAt(t) >= 1) {
          _materializing = null;
          _apart = false;
        }
        _bounds.retarget(t, partnerEnd, animation: animation, delay: delay);
        _presence.animate(
          t,
          appearance.fadesMatches ? 0 : 1,
          animation: animation.center,
          delay: delay,
        );
    }
    changed();
  }

  /// Hides a body that leaves at once: the identity of its last member flew
  /// elsewhere, and its glass with it.
  void vanish() {
    if (!_leaving) return;
    _presence.snap(now, 0);
    changed();
  }

  /// Turns a body that leaves back at [t], as a member came back to it: one
  /// shrinking into a neighbour grows again from where it is, its speed
  /// kept, on [animation] after [delay] seconds; one materializing out
  /// materializes in from its own start (islands passport, interruption).
  /// With no [animation] it stands at once. One that [goesOn] materializes in
  /// from what still shows of it instead, as the group of a bar that comes back
  /// while it leaves turns around (`BarItemMotion`).
  void comeBack(
    double t, {
    required GlassIslandAppearance appearance,
    bool goesOn = false,
    RectAnimation? animation,
    double delay = 0,
  }) {
    if (!_leaving) return;
    _leaving = false;
    if (_gone) _denseFrom = 1;
    _gone = false;
    if (animation == null) {
      _materializing = null;
      _denseFrom = 1;
      _apart = false;
      _presence.snap(t, 1);
    } else if (_materializing != null && !_shrinks) {
      _materializing = appearance;
      _apart = true;
      if (!goesOn) {
        _denseFrom = 1;
        _presence.snap(t, 0);
      }
      _presence.animate(t, 1, animation: animation.center, delay: delay);
    } else {
      _presence.animate(t, 1, animation: animation.center, delay: delay);
    }
    changed();
  }

  /// The union's glass has [tint], its first member's, resolved, as of [t],
  /// which the body mixes to as [GlassIslandMotion.tintTo] has it.
  ///
  /// The body's frame carries the tint whole ([frameAt]), so the union's
  /// glass itself changes only for clear against regular, or a tint coming
  /// or going.
  void tintTo(
    double t,
    Color? tint, {
    MotionAnimation? animation,
    double delay = 0,
  }) => _tint.to(t, tint, animation: animation, delay: delay);

  /// Reacts at [t] as the partner of the islands that joined or left the
  /// union in one change ([GlassIslandMotion.react]), as [style] has it,
  /// [delay] seconds later.
  void react(
    double t, {
    required Size box,
    required Offset anchor,
    Offset kick = Offset.zero,
    GlassPartnerMotionStyle style = GlassPartnerMotionStyle.standard,
    double delay = 0,
  }) => _partner.react(
    t,
    box: box,
    anchor: anchor,
    kick: kick,
    style: style,
    delay: delay,
  );

  /// The body as it draws at [t] in [own], the shape of the union's first
  /// island ([GlassIslandLaw.unionRect]), and its tint ([tintTo]), coming in or
  /// leaving, swollen and pushed, and lifted by a press, or unseen before its
  /// bounds are placed.
  GlassFrame frameAt(double t, LiquidShape own) {
    advance(t);
    final bounds = boundsAt(t);
    if (bounds == null) return const GlassFrame(rect: Rect.zero, opacity: 0);
    final shape = _outline.turningAt(t) ?? own;
    final rect = GlassIslandLaw.unionRect(shape, bounds);
    final p = _presence.valueAt(t);
    if (p >= 1 && (_shrinks || !_leaving)) _apart = false;
    final appearance = _materializing;
    final glass = _glassAt(t);
    final tint = _tint.drawnAt(t);
    final body = p >= 1 && !_apart
        ? GlassFrame(
            shape: shape,
            rect: rect,
            restingSize: rect.size,
            tint: tint,
          )
        : GlassFrame(
            shape: shape,
            rect: rect,
            restingSize: rect.size,
            opacity: glass,
            tint: Color.lerp(
              _neighbourTint,
              tint,
              p.clamp(0.0, 1.0) * (appearance == null ? 1 : glass),
            ),
            scaleX: appearance?.materializeScale(rect.width, glass) ?? 1,
            scaleY: appearance?.materializeScale(rect.height, glass) ?? 1,
            apart: _apart,
            blur: _apart ? appearance?.materializeBlur(glass) ?? 0 : 0,
          );
    return press.pressing(_partner.reacting(body));
  }
}

// The resolved tint of a body's glass, and the two a change of it mixes
// between ([GlassIslandMotion.tintTo]).
final class _BodyTint() extends Motion {
  this;

  Color? _tint;
  Color? _from;
  Color? _to;
  late final MotionValue<double> _mix = own(
    MotionValue<double>(1, converter: MotionConverter.opacity),
  );

  Color? get current => followed(_tint);

  bool mixesAt(double t) => !_mix.settledAt(t);

  Color? drawnAt(double t) => mixesAt(t)
      ? Color.lerp(_from, _to, _mix.valueAt(t).clamp(0.0, 1.0))
      : _tint;

  void to(
    double t,
    Color? tint, {
    MotionAnimation? animation,
    double delay = 0,
  }) {
    if (tint == _tint) return;
    final from = drawnAt(t);
    _tint = tint;
    if (animation == null ||
        animation.isImmediate ||
        (from == null && tint == null)) {
      _mix.snap(t, 1);
      changed();
      return;
    }
    _from = from ?? tint!.withValues(alpha: 0);
    _to = tint ?? from!.withValues(alpha: 0);
    _mix.snap(t, 0);
    _mix.animate(t, 1, animation: animation, delay: delay);
  }
}

/// The outline of a body that turns from another's into its own: a body round
/// at both ends stays round on its way, two shapes of one kind mix by the
/// corners they draw at their sizes, a path mixes with any, and others turn at
/// once.
final class _BodyShape() extends Motion {
  this;

  LiquidShape? _from;
  LiquidShape? _to;
  late final MotionValue<double> _mix = own(
    MotionValue<double>(1, converter: MotionConverter.opacity),
  );

  LiquidShape? turningAt(double t) => _from == null || _mix.settledAt(t)
      ? null
      : ShapeBorder.lerp(_from, _to, _mix.valueAt(t).clamp(0.0, 1.0))
            as LiquidShape?;

  void turn(
    double t, {
    required (LiquidShape, Size) from,
    required (LiquidShape, Size) to,
    required MotionAnimation animation,
    double delay = 0,
  }) {
    final (start, end) = switch ((_cornersOf(from), _cornersOf(to))) {
      // A path mixes with any shape as it is.
      _ when from.$1 is LiquidPathShape || to.$1 is LiquidPathShape => (
        from.$1,
        to.$1,
      ),
      (null, null) => (_round(to.$1), _round(to.$1)),
      (null, final own?) => (_fitted(from, own), own),
      (final was?, null) => (was, _fitted(to, was)),
      (final was?, final own?) => (was, own),
    };
    final mixes =
        start.runtimeType == end.runtimeType ||
        start is LiquidPathShape ||
        end is LiquidPathShape;
    _from = mixes ? start : null;
    _to = mixes ? end : null;
    _mix.snap(t, 0);
    _mix.animate(t, 1, animation: animation, delay: delay);
  }

  static LiquidShape _round(LiquidShape shape) =>
      shape is LiquidRoundedRectangle
      ? const LiquidRoundedRectangle(radius: 10000)
      : LiquidShape.capsule;

  // The outline of a round [body], in the kind of [other], by the corners it
  // draws.
  static LiquidShape _fitted((LiquidShape, Size) body, LiquidShape other) {
    final radius = body.$2.shortestSide / 2;
    return other is LiquidRoundedRectangle
        ? LiquidRoundedRectangle(radius: radius)
        : LiquidRoundedSuperellipse(radius: radius);
  }

  // The outline by the corners it draws, or null for one as round as its size
  // allows.
  static LiquidShape? _cornersOf((LiquidShape, Size) body) {
    final (shape, size) = body;
    final most = size.shortestSide / 2;
    return switch (shape) {
      LiquidRoundedSuperellipse(
        :final topLeft,
        :final topRight,
        :final bottomLeft,
        :final bottomRight,
      )
          when [topLeft, topRight, bottomLeft, bottomRight].any(
            (radius) => radius < most,
          ) =>
        LiquidRoundedSuperellipse.only(
          topLeft: math.min(topLeft, most),
          topRight: math.min(topRight, most),
          bottomLeft: math.min(bottomLeft, most),
          bottomRight: math.min(bottomRight, most),
        ),
      LiquidRoundedRectangle(:final radius) when radius < most =>
        LiquidRoundedRectangle(radius: radius),
      _ => null,
    };
  }
}

/// Every motion a glass container makes, owned by one root its container
/// holds in a `MotionScope`: its leave slots', its unions' and the one of
/// the content of members that left. Each takes the motion preferences of
/// the container's place from its first command, however late its body is
/// built.
@internal
final class GlassContainerMotion({super.clock}) extends Motion {
  /// Creates the root, owning nothing yet.
  this;

  // Parts whose bodies have gone, let go at the next advance.
  final _gone = <Motion>[];

  /// Owns [motion], before its first command.
  M take<M extends Motion>(M motion) => own(motion);

  /// Lets [motion] go at the next advance.
  void letGo(Motion motion) {
    _gone.add(motion);
    changed();
  }

  @override
  void didAdvance(double t) {
    for (final motion in _gone) {
      disown(motion);
      // On its own from here, it stands at the time it was let go at.
      motion.advance(t);
    }
    _gone.clear();
  }
}
