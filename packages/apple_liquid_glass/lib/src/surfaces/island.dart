import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/foundation/clock_seconds.dart';
import 'package:apple_liquid_glass/src/foundation/in_place.dart';
import 'package:apple_liquid_glass/src/foundation/in_sight.dart';
import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:apple_liquid_glass/src/foundation/window_step.dart';
import 'package:apple_liquid_glass/src/motion_laws/island_motion.dart'
    show
        GlassBodyPart,
        GlassContainerMotion,
        GlassHandOver,
        GlassIslandLeaveMotionInternal,
        GlassIslandMomentumInternal,
        GlassIslandMotionInternal,
        GlassIslandRide,
        GlassMemberLeavesMotion,
        GlassTaker,
        GlassUnionMotion,
        liesApart;
import 'package:apple_liquid_glass/src/motion_laws/island_pulse_blur.dart';
import 'package:apple_liquid_glass/src/surfaces/body_content.dart';
import 'package:apple_liquid_glass/src/surfaces/clip.dart';
import 'package:apple_liquid_glass/src/surfaces/container_slot.dart';
import 'package:apple_liquid_glass/src/surfaces/group.dart';
import 'package:apple_liquid_glass/src/surfaces/surface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/foundation.dart' show Glass;
export 'package:apple_liquid_glass/motion/animation.dart' show MotionAnimation;
export 'package:apple_liquid_glass/motion/input.dart' show PointerFollower;
export 'package:apple_liquid_glass/motion/widgets.dart' show MotionNamespace;
export 'package:apple_liquid_glass/motion_laws.dart'
    show GlassContainerVariant, GlassIslandTransition;
export 'package:apple_liquid_glass/src/surfaces/container_slot.dart'
    show GlassContainerSlot;

/// Glass islands that belong together: they read what lies behind them
/// once, fuse where they come within [spacing] of each other, and morph
/// into each other by id.
///
/// UIKit: `UIGlassContainerEffect`. SwiftUI: `GlassEffectContainer`.
///
/// Put [GlassIsland]s anywhere below it. An island's id is the
/// container's own unless the island names a namespace: an island never
/// morphs into one of another container under the same id, as on iOS, but
/// where the two take turns in one [slot].
/// The islands a container shows in its first frame stand in place; later
/// ones come and go by their transition, each on its own, as
/// [GlassIslandLaw] decides, however many come or go at once. Under the
/// container's own animation, an island that others grew out of or shrank
/// into in a change swells once, toward a single one and about its center
/// for more, and is pushed toward those that came in. An island present
/// before and after a change that layout moved or resized slides there
/// from where it was drawn, its content riding its glass, with no swell
/// (iOS: a reused island just moves); a union's body follows its members.
///
/// An island that grows out of a neighbour comes out of its glass: its own is
/// whole from the first frame, one body with the neighbour's, and its content
/// alone fades in. Under the container's own animation it first stays in the
/// neighbour for the stagger, and rides its swell; where the same change also
/// moves or resizes the neighbour, or its place touches the neighbour, it sets
/// off at once. A neighbour that an earlier change still moves counts from
/// where it is drawn in that frame: the island comes out of it there, and rides
/// along while it waits.
/// Glass that shrinks back into a neighbour fades with its content, and so does
/// glass that comes out where none shows, as out of a neighbour whose own glass
/// went at once.
///
/// A change made inside [withGlassContainerAnimation] runs the container's
/// own animation: the [variant]'s spring (iOS 27's default container
/// animation, response 0.5 and damping 0.7, for
/// [GlassContainerVariant.standard]), with the swell, the push and the
/// stagger. So does a change with no animation of its own, a bare
/// `setState`, for islands that come, go and move alike: this package's
/// reading, which makes one `setState` animate the glass, where SwiftUI
/// cuts. A change made inside `withSpring` moves the islands on that spring
/// alone, with no swell and no stagger, and one inside `withoutAnimation`
/// cuts. Under Reduce Motion the container's spring is critically damped but
/// for that of a bar ([GlassContainerVariant.toolbar]), nothing swells, an
/// island slides from its neighbour at full size and materializes by its
/// opacity alone.
///
/// A window that takes another size is no change of the app's, nor is text that
/// turns to read the other way or takes another size: whatever the new layout
/// moves, brings in or takes out is there in the same frame, unless the app
/// changes it in a transaction of its own. An island on its way goes on from as
/// far from its new place.
///
/// Layout that moves an island frame after frame with no transaction, as an
/// implicit animation does, carries it along after the first frame rather than
/// sliding it again, until an island comes or goes. Such frames may as well be
/// changes one after another, so where the layout goes far in each the glass
/// takes a few of them to pick its speed up, and slides the rest of the way. A
/// scroll view inside the container moves no island by its scroll. A container
/// moved whole carries its islands, and slides none of them: by a scroll view
/// it is in, a parent's layout or a keyboard inset. One that grows or shrinks
/// around its islands, as a container wrapping a column bottom-aligned in it
/// grows upward as the column does, reads them where they stood on screen, or
/// in the content of a scroll view it is in: an island that stays where it
/// stood does not move, one coming in grows out of a neighbour where that one
/// stands, and one the change moves slides from where it stood. Where such a
/// container is also moved whole in the same change, the part of the move its
/// two edges share carries it.
///
/// ```dart
/// GlassContainer(
///   spacing: 12,
///   child: Row(
///     children: [
///       GlassIsland(id: #edit, child: editButton),
///       if (selecting) GlassIsland(id: #share, child: shareButton),
///     ],
///   ),
/// )
/// ```
///
/// Elsewhere, as the selection starts:
///
/// ```dart
/// withGlassContainerAnimation(() => setState(() => selecting = true));
/// ```
///
/// A leaving island's content leaves with its glass, faded and clipped with it.
/// An island whose presence owner keeps it built while it goes, a
/// [MotionLayout] or [SliverMotionList] item of its own between it and the
/// container, leaves on its own glass with its content live, and its union lets
/// it go at once. Any other leaves as an image of how its content last drew,
/// which no longer changes, or would draw where its glass never showed: an
/// island turned to leave while it is still in its neighbour for the stagger
/// snaps to its full state, content included, then leaves (islands passport,
/// interruption). An island that joins or leaves a union, or leaves the
/// container from one, moves the union's body to its new bounds and swells it;
/// one split off grows out of the union, one merged in shrinks its glass into
/// it, and a member that comes into the container or leaves it has no glass of
/// its own. Such a member's content grows from a fifth of its size, sharpening
/// from a blur and held for the stagger as an island's is, and shrinks back
/// into the union as it leaves, live or as an image as an island's does. A
/// union whose members all come in one change comes in as one body, growing out
/// of a neighbour or materializing, and one whose last members leave goes as
/// one body, their content with it (islands passport: a union is one element).
/// A union whose members stood before goes on from the glass of its first
/// member, or from the body of a union the change emptied, and one the change
/// leaves without members parts between them; NEAR, ours: iOS's own way there
/// is not measured.
///
/// A materializing island draws as a group of its own, fused with none of
/// its neighbours, until it is fully there, and blurs with its content by
/// iOS's 10 (1 - p) points, none under Reduce Motion. Under the container's
/// own animation, the island another grows out of or shrinks into blurs its
/// content for about half a second as it pulses, its glass fused in its
/// group, none under Reduce Motion.
///
/// Islands closer than the spacing fuse into one body, clear ones with clear
/// ones and regular with regular.
///
/// An island on a page of a [Navigator] inside the container, or in the overlay
/// child of an [OverlayPortal], such as a menu's, is outside of it, as one with
/// no container around: it shows where the container draws no glass.
///
/// Fidelity. On liquid glass the blur is drawn where the glass reads a copy
/// of what lies under it, as the composer this package installs has it do
/// wherever full glass draws; glass that reads its backdrop, over a platform
/// view or under `flutter test` by default, materializes sharp. An island
/// its presence owner keeps built draws apart, and blurs, from the second
/// frame of its leave, a frame later than on iOS. The pulse blurs the
/// partner's content; whether iOS also blurs its glass is not separated in
/// the captures. A union member's content grows and shrinks about its own
/// place as that of an island does that grows out of a neighbour (scale 0.2 to
/// 1, blur 10 to 0); how iOS moves a member's content is not captured.
class const GlassContainer({
  /// The subtree holding the islands.
  required final Widget child,

  /// How close islands come before they fuse and how far an island looks
  /// for a neighbour to grow out of, in points; null fuses none and grows
  /// no island out of a neighbour, so each one materializes.
  final double? spacing,

  /// The animation the islands run where a change asks for the container's
  /// own: a bare `setState`, or [withGlassContainerAnimation] with a change
  /// that names no variant.
  ///
  /// UIKit: [GlassContainerVariant.toolbar] and
  /// [GlassContainerVariant.search] are what its bars and search field
  /// run; an app's container runs [GlassContainerVariant.standard].
  final GlassContainerVariant variant = GlassContainerVariant.standard,

  /// Runs this container's changes apart from the frame's, as its owner
  /// asks; null leaves them to the frame's transaction.
  final GlassContainerController? controller,

  /// The place on screen the container takes in turns with others, or null
  /// for a place of its own.
  ///
  /// As it takes the slot its islands go on from the glass of the container it
  /// takes it from, each from the island with its id there, or else from the
  /// nearest one, and only those too many come or go
  /// ([GlassContainerSlot]). The ids are of one namespace, which the slot's
  /// containers share. The container of a page that takes a slot as the page
  /// comes in stands still, in the place the page brings it to, while the page
  /// slides.
  final GlassContainerSlot? slot,
  super.key,
}) extends StatefulWidget {
  /// Groups the islands in [child].
  this;

  /// The glass bodies [context]'s container draws now, as they draw:
  /// [GlassContainerDrawing.none] in release builds, as Flutter's members
  /// for tests answer nothing there.
  ///
  /// For tests: a read of what a container draws, which
  /// `apple_liquid_glass_test` builds its island probe on. [context] is the
  /// container's own or one under it.
  static GlassContainerDrawing debugDrawn(BuildContext context) {
    if (kReleaseMode) return GlassContainerDrawing.none;
    final own = context is StatefulElement ? context.state : null;
    final state = own is _GlassContainerState
        ? own
        : context.findAncestorStateOfType<_GlassContainerState>();
    if (state == null) {
      throw FlutterError('No GlassContainer is at or above $context.');
    }
    return GlassContainerDrawing(
      box: state._host,
      islands: {
        for (final island in {...state._islands, ...state._liveLeaving})
          if (island.mounted && island._unionSlot == null)
            island.context: island._drawn.value,
      },
      unions: [for (final slot in state._builtUnions) slot.frame.value],
      leaving: [
        for (final slot in state._slots)
          if (slot.hasGlass && slot.motion.isActive) slot.frame.value,
      ],
    );
  }

  @override
  State<GlassContainer> createState() => _GlassContainerState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DoubleProperty('spacing', spacing, defaultValue: null))
      ..add(
        DiagnosticsProperty<GlassContainerVariant>(
          'variant',
          variant,
          defaultValue: GlassContainerVariant.standard,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassContainerController>(
          'controller',
          controller,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassContainerSlot>(
          'slot',
          slot,
          defaultValue: null,
        ),
      );
  }
}

/// The glass bodies a [GlassContainer] draws at one moment, as
/// [GlassContainer.debugDrawn] reads them for tests: an island draws a body
/// of its own, the islands of a union draw one together, and an island that
/// left draws its body out where it was.
@immutable
final class const GlassContainerDrawing({
  /// The box whose coordinates are the container's, or null before it is in
  /// the tree: a container of a page that took a slot draws where the page
  /// brings it to, not where the page has it as it slides.
  required final RenderBox? box,

  /// The frame of each island that draws a body of its own, by the island's
  /// context: its rect in the island's coordinates, or null for the
  /// island's box.
  required final Map<BuildContext, GlassFrame> islands,

  /// The frame of each union's body, in the container's coordinates, in the
  /// order they are drawn.
  required final List<GlassFrame> unions,

  /// The frame of each body of an island leaving, in the container's
  /// coordinates, in the order they are drawn, faded out or not.
  required final List<GlassFrame> leaving,
}) {
  /// Describes what a container draws.
  this;

  /// A container that draws nothing.
  static const none = GlassContainerDrawing(
    box: null,
    islands: {},
    unions: [],
    leaving: [],
  );
}

/// What one change asks of the glass containers it reaches: which variant's
/// animation runs, whether islands that come and go grow out of neighbours,
/// and when it starts.
///
/// SwiftUI: the transaction of a change to a `GlassEffectContainer` that
/// asks for the default animation; UIKit sets the toolbar and search
/// variants on it for its bars and search field.
///
/// ```dart
/// // A page that cross-fades: every island that comes or goes materializes.
/// withGlassContainerAnimation(
///   () => setState(() => page = next),
///   change: const GlassContainerChange(matches: false),
/// );
/// ```
///
/// See also:
///
///  * [withGlassContainerAnimation], which runs changes with one.
///  * [GlassContainerVariant], the animations a change can ask for.
@immutable
final class const GlassContainerChange({
  /// The variant whose animation runs, or null for each container's own
  /// ([GlassContainer.variant]).
  ///
  /// Its spring is also the one layout follows, a `MotionLayout`'s
  /// children included; with none named that is the standard variant's, so
  /// a host whose content must move with the glass of a container of
  /// another variant, as a bar's does, names that variant here.
  final GlassContainerVariant? variant,

  /// Whether an island that comes or goes with no island handing it its
  /// identity grows out of a neighbour or shrinks into one; false
  /// materializes every one, as a page that cross-fades does. An identity
  /// that one island hands another flies either way.
  final bool matches = true,

  /// Whether an island that comes in with no neighbour to grow out of
  /// appears at once instead of materializing, as a toolbar's items do
  /// when a pop brings them back; one that grows out of a neighbour still
  /// does, and an island that leaves is not affected. With [matches] false
  /// no island grows out of a neighbour, so every one that comes in
  /// appears at once.
  final bool cutsUnmatchedInserts = false,

  /// The time from the call until the change starts: the islands, the
  /// values the changes set and the layout they cause all keep their
  /// course until then.
  final Duration delay = Duration.zero,
}) {
  /// Creates a change; by default each container runs its own variant,
  /// islands match their neighbours, and the change starts at once.
  this;

  // [delay] in the clock's seconds; one before the call starts at once.
  double get _wait => math.max(0, delay.inClockSeconds);

  @override
  bool operator ==(Object other) =>
      other is GlassContainerChange &&
      other.variant == variant &&
      other.matches == matches &&
      other.cutsUnmatchedInserts == cutsUnmatchedInserts &&
      other.delay == delay;

  @override
  int get hashCode =>
      Object.hash(variant, matches, cutsUnmatchedInserts, delay);

  @override
  String toString() =>
      'GlassContainerChange(variant: $variant, matches: $matches, '
      'cutsUnmatchedInserts: $cutsUnmatchedInserts, delay: $delay)';
}

/// How many times containers have recorded where their islands stood after
/// a frame: a test's check that a frame at rest records nothing.
@visibleForTesting
int debugIslandRecords = 0;

/// How many times containers have read where an island is laid out: a
/// test's check of what a frame at rest reads.
@visibleForTesting
int debugIslandPlaceReads = 0;

/// How many times containers have resolved a frame: a test's check that a
/// frame at rest resolves nothing.
@visibleForTesting
int debugIslandResolves = 0;

/// Whether containers record where their islands stood after every frame,
/// not only after a frame that may have moved one, and assert that a frame
/// that marked no change would leave the record as it was: a test's check
/// that every change marks its frame.
@visibleForTesting
bool debugCheckIslandRecords = false;

final _changeKey = MotionTransactionKey<GlassContainerChange?>(
  null,
  debugLabel: 'GlassContainerChange',
);

Spring _moveSpringOf(GlassContainerVariant variant) =>
    variant.moveSpring ?? variant.spring;

/// Runs [changes] on the glass containers' own animation, as [change] asks:
/// the islands of every container they change come and go on its variant's
/// spring, an island that grows out of a neighbour stays in it for the stagger
/// first, and the neighbour swells and is pushed.
///
/// SwiftUI: `withAnimation(.default)` around changes to a
/// `GlassEffectContainer`.
///
/// It is also a `withSpring` on the spring the variant moves islands on
/// ([GlassContainerVariant.moveSpring]), after the change's
/// [GlassContainerChange.delay]: the values the changes set, and the
/// children a `MotionLayout` lays out, move with the glass. In a container of
/// a variant the change does not name islands come and go on its own
/// variant's spring while layout follows the standard one, so name the
/// variant where content must keep to the glass of such a container.
///
/// Inside an enclosing `withoutAnimation` everything cuts. Inside an
/// enclosing `withSpring` the containers still run their own animation,
/// while layout follows the enclosing spring and starts when it does: the
/// change's delay then holds back only the values set inside it.
///
/// An island that layout moves in the change slides on the spring layout
/// follows, so it stays with the content around it.
///
/// ```dart
/// withGlassContainerAnimation(() => setState(() => open = !open));
/// ```
///
/// See also:
///
///  * [GlassContainer], whose islands it animates.
///  * [GlassContainerChange], what one change can ask.
///  * `withSpring`, which moves the islands on an app's spring instead.
void withGlassContainerAnimation(
  VoidCallback changes, {
  GlassContainerChange change = const GlassContainerChange(),
}) => withSpring(
  _moveSpringOf(change.variant ?? GlassContainerVariant.standard),
  () => withTransaction(_changeKey, change, changes),
  delay: change._wait,
);

/// Runs the changes of one [GlassContainer] apart from the frame's, for an
/// owner whose changes come out of its own layout, as a bar's capsules do:
/// a transaction opened there ([withGlassContainerAnimation],
/// `withoutAnimation`) would move every other container, layout and value
/// of the frame on it, and replace the one the app's change gave them.
///
/// What it asks holds for the changes the builds of the container's
/// subtree make until the frame that lands them has drawn, whatever
/// transaction that frame has; a later call replaces it.
///
/// SwiftUI: `.animation(_:value:)` on the container, which animates its
/// changes alone.
///
/// See also:
///
///  * [GlassContainer.controller], the container it runs.
final class GlassContainerController() {
  /// Creates a controller that asks nothing until it is called.
  this;

  ({
    GlassContainerChange? change,
    MotionAnimation? animation,
    Map<Object, Rect> unionOrigins,
  })?
  _asked;
  ({
    Set<Object> unions,
    GlassContainerChange change,
    MotionAnimation animation,
  })?
  _askedApart;
  Offset _carried = Offset.zero;

  /// The ids ([GlassIsland.id]) of islands that leave at once, whatever the
  /// frame's change asks: islands whose glass a presentation draws in its
  /// own place while it holds them, as a page that zooms out of a bar's
  /// capsule draws the capsule.
  Set<Object> leavesAtOnce = const {};

  /// Moves the glass of every island in the container, and of the unions
  /// they draw, by [offset] in this frame with their places, on their
  /// courses, mid-change or at rest: for layout that moves them all by
  /// [offset], as a bar riding on the keyboard does. Whatever moves beyond
  /// it runs as the frame's change; bodies on their way out stay where
  /// they are. Calls in one frame add up.
  void carry(Offset offset) {
    if (_carried == Offset.zero) {
      // After the frame: a carry no resolve of the frame took, a flag reset.
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => _carried = Offset.zero,
        debugLabel: 'GlassContainerController.carried',
      );
    }
    _carried += offset;
  }

  // See [GlassContainerControllerInternal].
  bool _ownsWidth = false;
  bool _turnsUnions = false;
  bool _ownsChanges = false;
  Set<Object> _hidden = const {};
  Rect Function(Object union, Rect rect)? _unionsCarried;

  bool get _carries => _carried != Offset.zero || _unionsCarried != null;

  // What [GlassContainerControllerInternal.carryUnions] asked, once, as
  // [_takeCarried].
  Rect Function(Object union, Rect rect)? _takeUnionsCarried() {
    final carried = _unionsCarried;
    _unionsCarried = null;
    return carried;
  }

  // What [carry] asked, once: the frame's resolve phase may run again.
  Offset _takeCarried() {
    final carried = _carried;
    _carried = Offset.zero;
    return carried;
  }

  /// Runs the changes as [change] asks: on the container's own animation,
  /// as [withGlassContainerAnimation] would for this container alone, or on
  /// [animation], on which the islands move, come and go with no stagger,
  /// swell or push, as a bar's do as its page cross-fades.
  ///
  /// A union that comes in whole with the changes and materializes, whose
  /// [GlassIsland.union] is a key of [unionOrigins], comes from that rect
  /// in the container's box: its body materializes there and moves to its
  /// place on the change's animation, its members' content with it, as a
  /// bar's item comes from its slot in the bar it replaces (search
  /// passport, arriving items).
  void animate({
    GlassContainerChange change = const GlassContainerChange(),
    MotionAnimation? animation,
    Map<Object, Rect> unionOrigins = const {},
  }) => _ask(change, animation, unionOrigins);

  /// Cuts the changes: the islands stand at their new places, come in and
  /// leave at once.
  void cut() => _ask(null, null, const {});

  void _ask(
    GlassContainerChange? change,
    MotionAnimation? animation,
    Map<Object, Rect> unionOrigins,
  ) {
    final asked = (
      change: change,
      animation: animation,
      unionOrigins: unionOrigins,
    );
    _asked = asked;
    // After the frame: the frame that lands the changes has taken the ask,
    // a flag reset.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (identical(_asked, asked)) _asked = null;
    }, debugLabel: 'GlassContainerController.asked');
  }
}

/// A container whose owner moves the islands across a new width itself, where
/// the container would keep each where it stood on screen: a bar, whose
/// capsules each go with the end of the bar they stand at.
@internal
extension GlassContainerControllerInternal on GlassContainerController {
  /// Leaves a new width of the container to [carryUnions].
  void ownWidth() => _ownsWidth = true;

  /// Has a union that comes back while it leaves go on from what still shows of
  /// it, as what its owner draws on it does, instead of materializing in anew.
  void turnUnions() => _turnsUnions = true;

  /// Leaves every change of the container's own to its owner, which moves
  /// the islands and shows them itself: they stand at once where layout has
  /// them, and none fuses with another. Only a turn of the container's slot
  /// animates them, and there they fuse.
  void ownChanges() => _ownsChanges = true;

  /// Runs the changes of the [unions] ([GlassIsland.union]) as [change] asks on
  /// [animation], with no swell or push, whatever
  /// [GlassContainerController.animate] or [GlassContainerController.cut] asks
  /// for the others in the same frame. Call it after those.
  void animateApart(
    Set<Object> unions, {
    required GlassContainerChange change,
    required MotionAnimation animation,
  }) {
    final asked = (unions: unions, change: change, animation: animation);
    _askedApart = asked;
    // After the frame: the frame that lands the changes has taken the ask,
    // a flag reset.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (identical(_askedApart, asked)) _askedApart = null;
    }, debugLabel: 'GlassContainerController.askedApart');
  }

  /// Draws nothing of the [unions] ([GlassIsland.union]) from the container's
  /// next build on, whose glass a presentation draws in their place. They stay
  /// in the container, so that one it gives back stands there at once, and goes
  /// on from there in a change of the same frame.
  set hiddenUnions(Set<Object> unions) => _hidden = unions;

  /// Moves the glass of the islands of each union, those leaving too, in this
  /// frame with their places, as [GlassContainerController.carry] moves them
  /// all: [carried] gives where a rect of the union of that
  /// [GlassIsland.union] goes, which may be of another size.
  void carryUnions(Rect Function(Object union, Rect rect) carried) {
    _unionsCarried = carried;
    // After the frame: a carry no resolve of the frame took, a flag reset.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (identical(_unionsCarried, carried)) _unionsCarried = null;
    }, debugLabel: 'GlassContainerController.unionsCarried');
  }
}

/// What the frame's change asks of one container, read from the
/// transaction it was made in.
final class const _FrameChange({
  // The animation the glass moves on, or null for a cut.
  required final RectAnimation? animation,
  // The variant whose law runs: its stagger and its partner's swell.
  required final GlassContainerVariant variant,
  // The animation an island that layout moved slides on, the layout's own as
  // a MotionLayout's children take them, or null for a cut.
  final RectAnimation? moveAnimation,
  // Whether the change runs the container's own animation, with its swell,
  // push and stagger.
  final bool byContainer = false,
  final bool matches = true,
  final bool cutsUnmatchedInserts = false,
  // Seconds from now until the change starts.
  final double wait = 0,
}) {
  // What an island does in this change where the law gives it [plan] as it
  // comes in ([inserted]) or leaves: a change that matches nothing
  // materializes an island that would grow out of a neighbour or shrink
  // into one, and one that cuts unmatched inserts shows at once an island
  // that would materialize in.
  GlassIslandPlan planOf(GlassIslandPlan plan, {required bool inserted}) {
    final matched = plan is GlassIslandMatches && !matches
        ? const GlassIslandMaterializes()
        : plan;
    return matched is GlassIslandMaterializes &&
            inserted &&
            cutsUnmatchedInserts
        ? const GlassIslandCut()
        : matched;
  }
}

/// Where one island's glass is drawn as it leaves: a body the container
/// builds in the frame the island first leaves, in the island's glass, and
/// keeps for its later leaves until the island has gone.
///
/// Where the glass goes on as another island's it draws the content alone,
/// inside the rect that glass takes.
final class _LeaveSlot(
  GlassContainerMotion owner,
  var Glass glass, {
  final GlassRole role = GlassRole.control,
  final bool hasGlass = true,
}) {
  this : motion = owner.take(GlassIslandLeaveMotion());

  // What draws the body in the place of its glass, or null for the glass.
  GlassIslandBody? body;

  final GlassIslandLeaveMotion motion;
  late final MotionSelection<GlassFrame> frame = motion.select(
    (motion) => motion.frame,
  );
  // The island's content as it last drew, where it drew it, while it
  // leaves.
  final content = ValueNotifier<_LeavingContent?>(null);
  // Where that content draws in the rect it drew in, as the body shrinks
  // into a neighbour.
  late final MotionSelection<GlassFrame> contentFrame = motion.select(
    (motion) => switch (content.value) {
      _LeavingContent(:final stood?) => motion.standingContentIn(stood),
      final content => motion.contentIn(content?.size ?? Size.zero),
    },
  );

  void showContent(_LeavingContent? next) {
    content.value?.image.dispose();
    content.value = next;
  }

  // The identity it draws leaving and the time it started, so an identity
  // taken in that frame stops it.
  (MotionNamespace, Object)? identity;
  double startedAt = double.nan;

  // What it draws leaving, for a container that takes the slot of this one
  // before it has gone; null for glass that merged into a union.
  _Departure? departure;

  // The member whose union its glass goes into, or null for what leaves the
  // container.
  _GlassIslandState? into;

  // Draws from [t] on what its [motion] takes away: the glass of [departure]
  // with its [content], or the glass of [into] as that joins a union.
  void begin(
    double t, {
    _Departure? departure,
    _LeavingContent? content,
    _GlassIslandState? into,
  }) {
    identity = departure?.identity;
    this.departure = departure;
    this.into = into;
    startedAt = t;
    showContent(content);
  }

  // Whether it stands where the body of the union has yet to come, as under
  // Reduce Motion, where nothing fades or shrinks: gone at once, it would
  // leave its member's content over no glass. It goes along to where that body
  // comes to rest, wherever later changes send it.
  bool holdsAt(double t) {
    final body = into?._unionSlot?.motion;
    if (body == null || (motion.momentumAt(t)?.presence ?? 0) < 0.5) {
      return false;
    }
    motion.keepIn(t, body);
    final bounds = body.boundsAt(t);
    return !(body.settledAt(t) && motion.settledAt(t)) &&
        bounds != null &&
        bounds.expandToInclude(motion.rectAt(t).deflate(0.5)) != bounds;
  }

  // The content it draws, which its taker draws from now on, on a body that
  // leaves from where this one is at [t].
  _LeavingContent? takeContent(double t) {
    final taken = content.value;
    content.value = null;
    return switch (taken) {
      _LeavingContent(:final image, :final stood?) => _LeavingContent.standing(
        image,
        motion.stoodAt(t, stood),
      ),
      _ => taken,
    };
  }

  // Its island has gone: it goes once it rests.
  bool retired = false;
}

/// Where a body draws in its glass group, by its frame: apart from its
/// neighbours, and on a layer of its own while it blurs.
typedef _Placement = ({bool apart, bool blurred});

_Placement _placementOf(GlassFrame frame) =>
    (apart: frame.apart, blurred: frame.blur > 0);

/// A leaving island's content: an image of it as it last drew, and the size
/// it drew at. The body it lies on has its place, unless it [stood] in one
/// of its own: its box, from the top left of the body it leaves with.
final class const _LeavingContent._(
  final ui.Image image,
  final Size size,
  final Rect? stood,
) {
  const _LeavingContent(ui.Image image, Size size) : this._(image, size, null);

  _LeavingContent.standing(ui.Image image, Rect stood)
    : this._(image, stood.size, stood);
}

/// A union in a container: its namespace, its id and whether its glass is
/// clear.
typedef _UnionKey = (MotionNamespace, Object, bool);

/// The one glass body of the islands of a union: drawn by the container
/// under their content, over their bounding box, in its first member's
/// shape and glass.
final class _UnionSlot(
  final _GlassContainerState _container,
  // [GlassIsland.union] of its members, null for a body taken over from
  // another container.
  final Object? id,
  var Glass glass, {
  // What draws the body in the place of its glass, or null for the glass.
  var GlassIslandBody? body,
}) {
  this : motion = _container._motions.take(GlassUnionMotion());

  final members = <_GlassIslandState>[];
  final GlassUnionMotion motion;
  late final press = _BodyPress(motion.press, _place);

  final frame = ValueNotifier<GlassFrame>(
    const GlassFrame(rect: Rect.zero, opacity: 0),
  );
  // Where its body drew as the container last built it.
  _Placement? builtAs;

  // The shape of its first member, which the body keeps while it leaves.
  LiquidShape shape = LiquidShape.capsule;

  // Whether its last members left the container in one change and its body
  // leaves: the container keeps it until the body has gone, and a member
  // that comes back turns it around.
  bool leaving = false;

  // When its last members left, and their identities: one taken elsewhere
  // in that frame takes the body with it.
  ({double at, Set<(MotionNamespace, Object)> identities})? left;

  // From the screen into the body's box, of the size it comes to rest at about
  // where its middle is now, and that size: a body that still grows into place
  // is lifted as the one it becomes.
  (Matrix4, Size)? _place() {
    final host = _container._host;
    final bounds = motion.boundsAt(_container._clock.now);
    final rest = motion.restBounds;
    if (host == null || !host.attached || bounds == null || rest == null) {
      return null;
    }
    final toHost = _fromScreen(host);
    if (toHost == null) return null;
    final size = GlassIslandLaw.unionRect(shape, rest).size;
    final corner = bounds.center - size.center(Offset.zero);
    return (
      Matrix4.translationValues(-corner.dx, -corner.dy, 0)..multiply(toHost),
      size,
    );
  }

  Rect? bodyRect() {
    final host = _container._host;
    final frame = this.frame.value;
    if (host == null || !host.attached || !host.hasSize || frame.opacity <= 0) {
      return null;
    }
    return MatrixUtils.transformRect(
      host.getTransformTo(null),
      GlassBody.of(frame, host.size).drawnRect,
    );
  }
}

/// An island leaving while it owned its identity, as its container sees it
/// until the frame's resolve phase decides what to draw.
final class _Departure({
  // Null for one that another container of its slot takes over.
  required final _GlassIslandState? island,
  required final (MotionNamespace, Object) identity,
  required final SourceGeometry presented,
  required final RectAnimation? animation,
  required final GlassIslandTransition transition,
  required final LiquidShape shape,
  required final GlassRole role,
  required final Glass glass,
  required final bool hasId,
  required final _LeavingContent? Function(Size size) content,
  required final Color? tint,
  // The union whose body drew the island's glass, if any: while the union
  // keeps another member, the island leaves no glass of its own.
  required final _UnionSlot? union,
  // Whether the island was still in the neighbour it grew out of as it turned
  // to leave: it leaves from where it was laid out as the last frame ended, at
  // its full size and presence, not from where it was presented.
  required final bool holds,
  // How the island came in as it turned to leave, if a leave picks it up,
  // its velocity in global coordinates.
  required final GlassIslandMomentum? momentum,
  // Where the island's body was drawn as the last frame ended, in the box it
  // had there ([_Ledger.boxOf]), or null for one whose identity flew:
  // [presented] is read in the build, where a scroll since the last layout has
  // not moved the screen's coordinates yet.
  final Rect? inBox,
  // How the content was drawn in that box where the glass that leaves did not
  // carry it, as a member's of a union or over glass that grew around it.
  final _Look? look,
  // The island itself, where its presence owner keeps it built as it
  // leaves: it draws its own leave, with its content live.
  final _GlassIslandState? live,
  // The part of the island's box its body takes.
  final GlassBodyPart part = GlassBodyPart.whole,
  // The size the glass rested at, where it already left another container
  // of its slot and is not at it, or null for the size it leaves from.
  final Size? resting,
  // How the glass and the content in it go on where the container that takes
  // the slot has a body for it, or null for glass that does not go on.
  final ({GlassHandOver glass, GlassIslandMomentum content})? onward,
  // The body its glass goes on as, where its content alone leaves in it.
  final _Successor? successor,
}) {
  // The departure as another container of the slot draws it, which knows the
  // island by its glass alone.
  _Departure handedOver({
    required RectAnimation? animation,
    required _UnionSlot? union,
    required GlassIslandMomentum? momentum,
    SourceGeometry? presented,
    _LeavingContent? Function(Size size)? content,
    Size? resting,
    _Successor? successor,
  }) => _Departure(
    island: null,
    identity: identity,
    presented: presented ?? this.presented,
    animation: animation,
    transition: transition,
    shape: shape,
    role: role,
    glass: glass,
    hasId: hasId,
    content: content ?? this.content,
    tint: tint,
    union: union,
    holds: false,
    momentum: momentum,
    resting: resting ?? this.resting,
    onward: onward,
    successor: successor ?? this.successor,
  );
}

/// How the last frame drew the content of an island, in the box the island had
/// there, and how fast glass of its own carried it: what whoever draws it next
/// goes on from.
typedef _Look = ({GlassFrame frame, RectVelocity carried});

/// The body of a union of the container that had the slot: where it stood and
/// how fast it moved on screen.
typedef _UnionOnScreen = ({
  Rect rect,
  RectVelocity velocity,
  GlassHandOver from,
});

/// The body that glass of the container that had the slot goes on as: its
/// identity, a union's its slot, and where it comes to rest, on screen.
typedef _Successor = ({(MotionNamespace, Object) identity, Rect rest});

/// The glass of an island, or of a union, of the container that had the slot,
/// as a body of the one that takes it goes on from it: where it stood on
/// screen, and how it moved and showed.
final class const _Given({
  required final (MotionNamespace, Object) identity,
  required final Rect rect,
  required final RectVelocity velocity,
  required final GlassHandOver from,
  required final bool isClear,
  // The island, or the union's members, whose contents leave in it.
  required final List<_Departure> contents,
}) {}

/// What an island coming in may grow out of, on screen: the sources and the
/// island or union each of them is, those of them that have gone or that layout
/// has elsewhere or at another size now, and what comes in with it.
typedef _Partners = ({
  List<Rect> sources,
  List<Rect> joining,
  List<Rect> changing,
  Map<Rect, Object> owners,
});

/// The glass of an island, or of a union born whole, that waits in the
/// neighbour it grows out of, an island or a union: where that stood beside
/// it, and how it carries it.
typedef _Waiting = ({
  Object body,
  Object neighbour,
  Rect? stood,
  GlassIslandRide ride,
});

/// An island whose glass set out of a neighbour in this frame, at a time: the
/// island or the union that is, where that had its glass, and where the
/// island's box stood, both on the screen.
typedef _Birth = ({
  double at,
  _GlassIslandState island,
  Object? neighbour,
  Rect? shown,
  Rect box,
});

/// What an island did to the partner of a [_Match].
enum _Meeting() {
  /// It grew out of the partner, from which its place lies apart.
  came,

  /// It grew out of the partner in a place that touches it or lies in it.
  cameTouching,

  /// It shrank into the partner.
  left,

  /// It is the partner, whose glass other content came into.
  turned,
}

/// An island that met a partner in a change under the container's own
/// animation, as the partner reacts to it: an island's state or a union's
/// slot, [rect] the partner as the law read it, [center] the island's, where
/// it rests or was last presented.
final class const _Match(
  final Object partner,
  final Rect rect,
  final Offset center,
  final _Meeting meeting,
);

/// A union that islands joined or left in a change under the container's own
/// animation, in the container's coordinates: its bounds before the change, the
/// centers of those islands, and the centers of those that split off it.
typedef _Regrouped = ({
  Rect bounds,
  List<Offset> centers,
  List<Offset> split,
});

/// Where a container has an island: its box in the container's coordinates,
/// null while it is not laid out, and that box as the scroll views inside the
/// container have it at their start, the last one known.
typedef _Place = ({Rect? box, Rect? laidOut});

/// The members each union's body was drawn over, the first one first, where
/// they stood in the container.
typedef _Drawn = Map<_UnionSlot, Map<_GlassIslandState, Rect>>;

/// What a frame left of a container's islands, as the next one finds it: a
/// value, moved whole into the coordinates of a container that grew around its
/// islands and written by nothing.
///
/// It is in the container's own coordinates, so a move that carries the
/// container whole keeps it true.
@immutable
final class const _Ledger({
  // Where each island stood: one coming in finds its neighbours where they
  // were before the change, as iOS reads them.
  final Map<_GlassIslandState, _Place> places = const {},

  final _Drawn unions = const {},

  // Where the container stood, in the content of the scroll views above it,
  // and the size it was laid out at.
  final ({Rect rect, Size size})? host,

  // The islands layout moved, and how it takes each along.
  final Map<_GlassIslandState, LayoutCarry> moving = const {},
}) {
  Rect? boxOf(_GlassIslandState? island) => places[island]?.box;

  bool had(_GlassIslandState island) => boxOf(island) != null;

  // The islands that stood in the container.
  Iterable<_GlassIslandState> get islands => places.keys.where(had);

  _Ledger moved({
    required Rect Function(_GlassIslandState island, Rect rect) islands,
    required Rect Function(_UnionSlot union, Rect rect) unions,
  }) => _Ledger(
    places: movedPlaces(places, islands),
    unions: movedUnions(this.unions, unions),
    host: host,
    moving: moving,
  );

  // As though [island] had stood at [box].
  _Ledger having(_GlassIslandState island, Rect box) => _Ledger(
    places: {
      ...places,
      island: (box: box, laidOut: places[island]?.laidOut),
    },
    unions: unions,
    host: host,
    moving: moving,
  );

  static Map<_GlassIslandState, _Place> movedPlaces(
    Map<_GlassIslandState, _Place> places,
    Rect Function(_GlassIslandState island, Rect rect) carried,
  ) => {
    for (final MapEntry(key: island, value: (:box, :laidOut)) in places.entries)
      island: (
        box: box == null ? null : carried(island, box),
        laidOut: laidOut == null ? null : carried(island, laidOut),
      ),
  };

  static _Drawn movedUnions(
    _Drawn unions,
    Rect Function(_UnionSlot union, Rect rect) carried,
  ) => {
    for (final MapEntry(key: union, value: members) in unions.entries)
      union: {
        for (final MapEntry(key: member, value: rect) in members.entries)
          member: carried(union, rect),
      },
  };

  // Whether [other] holds what this does. Where a container with no islands
  // stands is nothing a change finds: the first island that comes in finds it
  // stood elsewhere and marks its frame.
  bool agreesWith(_Ledger other) =>
      islands.length == other.islands.length &&
      places.entries.every((entry) {
        final now = other.places[entry.key];
        return _samePlace(entry.value.box, now?.box) &&
            _samePlace(entry.value.laidOut, now?.laidOut);
      }) &&
      (islands.isEmpty ||
          _samePlace(host?.rect, other.host?.rect) &&
              host?.size == other.host?.size);
}

// Whether two rects are one place, as far as anything draws.
bool _samePlace(Rect? a, Rect? b, {double within = 1e-6}) =>
    a == null || b == null
    ? a == b
    : (a.left - b.left).abs() < within &&
          (a.top - b.top).abs() < within &&
          (a.right - b.right).abs() < within &&
          (a.bottom - b.bottom).abs() < within;

// [rect] with each edge moved as that of [from] to that of [to].
Rect _with(Rect rect, {required Rect from, required Rect to}) => Rect.fromLTRB(
  rect.left + to.left - from.left,
  rect.top + to.top - from.top,
  rect.right + to.right - from.right,
  rect.bottom + to.bottom - from.bottom,
);

// How far the edge that goes farthest goes from [a] to [b].
double _farthest(Rect a, Rect b) => [
  a.left - b.left,
  a.top - b.top,
  a.right - b.right,
  a.bottom - b.bottom,
].fold(0, (far, by) => math.max(far, by.abs()));

/// A frame of a container's islands: what the [last] one left, and what this
/// one has found and done since. It ends in the ledger the next one starts from
/// ([_GlassContainerState._endFrame]), and all it holds goes with it; one that
/// marks no change goes on in the next.
final class _Frame(var _Ledger last) {
  this : places = last.places, unions = last.unions, host = last.host;

  // Where the islands are as far as the frame has read, at first where the
  // last one left them; what its last resolve drew the unions over; and where
  // the container stands.
  Map<_GlassIslandState, _Place> places;
  _Drawn unions;
  ({Rect rect, Size size})? host;

  // Whether [last] was moved to the size the container has now, whether the
  // frame resolved, and whether it may have moved what its ledger holds. A
  // frame marks itself where that changes: which islands there are, where one
  // is and where the container stands, as the resolve phase finds them and as
  // its last round leaves them, and what it writes here.
  bool anchored = false;
  bool resolved = false;
  bool marked = false;

  // Where the islands that left were last drawn, by identity, on screen or in
  // the box one had in the last frame: an island coming in grows out of one, as
  // that one shrinks into it.
  final gone =
      <(MotionNamespace, Object), ({Rect rect, _GlassIslandState? of})>{};

  // The islands layout moved, as the ledger has them ([_Ledger.moving]), and
  // those of them that slide there or stand there at once, as a union of theirs
  // does with them.
  final moved = <_GlassIslandState, LayoutCarry>{};
  final slid = <_GlassIslandState>{};

  // The box each island had, and how far of the way from there to the one it
  // has its glass went along: the body of its union goes as far. Not of one
  // whose identity flies, as its glass is not in its box.
  final along = <_GlassIslandState, ({Rect from, Rect to})>{};

  // The islands that came back while their glass shrank into a neighbour, whose
  // glass grows again or goes into the union they came back to.
  final regrown = <_GlassIslandState>{};

  // Where the glass of islands of this container stands that another
  // container of the slot drew leaving when this one took the slot back: each
  // grows again from there. The glass of the container that had the slot which
  // islands of this one go on from, the unions whose bodies do, and how far the
  // content of an island had gone where it comes back into that glass.
  final returned =
      <(MotionNamespace, Object), (Rect rect, GlassIslandMomentum momentum)>{};
  final successions = <_GlassIslandState, _Given>{};
  final taken = <_UnionSlot>{};
  final contentsBack = <(MotionNamespace, Object), GlassIslandMomentum>{};

  // The islands whose glass set out of a neighbour in it, and with them the
  // unions born whole, whose content fades in.
  final births = <_Birth>[];
  final comingOut = <Object>{};

  // Whether the frame did nothing a frame marks itself for.
  bool get isStill =>
      gone.isEmpty && slid.isEmpty && moved.isEmpty && last.moving.isEmpty;
}

/// What the builds, the identities and the slot asked of a container since its
/// last resolve, which the next one takes whole: what it asks itself on the way
/// is the resolve's after it.
final class _Asks() {
  // The islands that left the tree.
  final departures = <_Departure>[];

  // The islands that turned to leave while their presence owner keeps them
  // built, and those that came back while they left.
  final leaving = <_GlassIslandState>{};
  final returning = <_GlassIslandState>{};

  // The islands that grew out of a partner or shrank into one: each partner
  // reacts once to all of its own, when every island of the change has found
  // its own.
  final matches = <_Match>[];

  // The unions that islands joined or left, which react with [matches].
  final regrouped = <_UnionSlot, _Regrouped>{};

  // The islands whose tint changed alone.
  final retints = <_GlassIslandState>{};

  // The outline each island drew, and at which size, before a build gave it
  // another shape.
  final reshapes = <_GlassIslandState, (LiquidShape, Size)>{};

  // The content of each island that someone else draws from this frame on, as
  // it joins a union, leaves one or leaves the container with content that no
  // glass carries.
  final handed = <_GlassIslandState, _Look>{};

  bool get isEmpty =>
      departures.isEmpty &&
      leaving.isEmpty &&
      returning.isEmpty &&
      matches.isEmpty &&
      regrouped.isEmpty &&
      retints.isEmpty &&
      reshapes.isEmpty &&
      handed.isEmpty;
}

/// How a frame of a container goes:
///
///  1. It starts from [_Frame.last], the ledger the last one left: where each
///     island stood, and the container. Nothing writes a ledger.
///  2. The widgets build. What they change of the islands is asked for in
///     [_asks]; what a build must know of the last frame it reads there, never
///     from the render tree, which holds no frame while it builds.
///  3. In the frame's resolve phase, once it is laid out, [_resolve] takes the
///     ledger along to where the container stands now ([_anchor],
///     [_takeCarries]), reads where the islands are, and gives the islands, the
///     unions, the bodies that leave and the contents what they draw, all from
///     the ledger, the asks and where the motions are. A later round that
///     changes something resolves again, in the same frame.
///  4. After the frame [_endFrame] writes the ledger of the next.
///
/// What another draws from a frame on goes on from where the last frame drew
/// it, at the speed it had. That is written down in one place for each: glass
/// in a [GlassHandOver], which the motion that drew it gives and the one that
/// draws it next takes, and content in [_Asks.handed], as the build that takes
/// it from the one and gives it to the other reads it, in the box the island
/// had. The resolve moves it once, by as far as the box moved, to whoever has
/// it: the island in its union or out of it ([_carryContents]), or its leave,
/// live or from an image ([_leaveContent]).
///
/// Where a body or a content goes on from another it is a motion that carries
/// it on; the state holds which bodies there are and no place of any.
class _GlassContainerState()
    extends State<GlassContainer>
    implements SlotMember {
  final _ownNamespace = MotionNamespace(debugLabel: 'GlassContainer');
  MotionNamespace get _namespace => _slot?.turns.namespace ?? _ownNamespace;
  final _islands = <_GlassIslandState>{};
  final _slots = <_LeaveSlot>[];
  final _unions = <_UnionKey, _UnionSlot>{};
  late final MotionClock _clock = MotionClockScope.of(context);
  late final _motions = GlassContainerMotion(clock: _clock);
  // Changes in each frame any glass of the container moves in.
  late final MotionSelection<double> _stepped = _motions.select(
    (motions) => motions.now,
  );
  _RenderIslandHost? _host;
  bool _settled = false;
  bool _settling = false;
  // The two layers of bodies: the unions' and the content of members that
  // left, under the islands, and the leave slots over them; whether each is
  // to be built again in the frame's resolve phase; and the unions the last
  // build made.
  _RenderBodies? _under;
  _RenderBodies? _over;
  bool _underDirty = false;
  bool _overDirty = false;
  List<_UnionSlot> _builtUnions = const [];
  final _letGoUnions = <_UnionSlot>[];
  // The glass that is still in the neighbour it grows out of.
  final _waitingGlass = <_Waiting>[];
  // This frame and, in it, the last one; what the next resolve is asked;
  // whether the frame's ledger is asked for once it is over; and whether the
  // container's motion moved since the last resolve, or had not come to rest
  // as that ended.
  _Frame _frame = _Frame(const _Ledger());

  final WindowStep _window = WindowStep();
  _Asks _asks = _Asks();
  bool _recordArmed = false;
  bool _motionMoved = false;
  bool _restless = false;
  // Islands whose presence owner keeps them built as they leave, which draw
  // their own leave.
  final _liveLeaving = <_GlassIslandState>{};
  // The MotionLayout item the container itself is in, if any, which an
  // island of the container leaves to its layout.
  ValueListenable<LayoutItem>? _outerItem;
  // The contents of union members that left with no presence owner.
  late final _leavingMembers = _motions.take(
    GlassMemberLeavesMotion<ui.Image>(onGone: (image) => image.dispose()),
  );
  // The contents of islands that left with no presence owner while their own
  // glass still grew around them, over that glass.
  late final _leavingOver = _motions.take(
    GlassMemberLeavesMotion<ui.Image>(onGone: (image) => image.dispose()),
  );

  @override
  void initState() {
    super.initState();
    _standInPlace();
    _recordAfterFrame();
  }

  // The slot the container takes turns in, its route and whether it shows
  // there; whether another has the slot, and the islands that wait for this
  // one to take it.
  GlassContainerSlot? _slot;
  ModalRoute<Object?>? _route;
  bool _onStage = true;
  bool _yielded = false;
  // When the container took the islands of another over.
  double _tookAt = double.nan;
  final _waiting = <_GlassIslandState>{};
  final _bodyKey = GlobalKey(debugLabel: 'GlassContainer.body');
  final _standKey = GlobalKey(debugLabel: 'GlassContainer.stand');
  // From the container to the screen, as last read.
  Matrix4? _stoodOnScreen;
  @override
  GlassContainerSlot? get slot => _slot;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _window.read(context);
    _takeTurns();
  }

  @override
  void didUpdateWidget(GlassContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.slot, oldWidget.slot)) _takeTurns();
    // This may be the build of the frame's last round, after which nothing
    // else has the container resolve.
    final hidden = widget.controller?._hidden ?? const {};
    final hides = !setEquals(hidden, _hidden);
    _shownAgain.addAll(_hidden.difference(hidden));
    _hidden = hidden;
    if (hides || (widget.controller?._carries ?? false)) {
      _host?.scheduleResolve();
    }
  }

  // The unions it draws nothing of now
  // ([GlassContainerControllerInternal.hiddenUnions]), and those it draws again
  // from the next resolve on.
  late Set<Object> _hidden = widget.controller?._hidden ?? const {};
  final Set<Object> _shownAgain = {};

  void _takeTurns() {
    final slot = widget.slot;
    if (!identical(slot, _slot)) {
      _slot?.turns.leave(this);
      if (_yielded) takeSlot(null, opacity: 0);
      _slot = slot;
      slot?.turns.join(this);
      // Its islands go by other names in another slot, and none of them moves
      // for it.
      if (_settled) _standInPlace();
    }
    final route = slot == null ? null : ModalRoute.of(context);
    if (!identical(route, _route)) {
      _route?.animation?.removeStatusListener(_routeMoved);
      _route = route;
      route?.animation?.addStatusListener(_routeMoved);
    }
    _onStage = slot == null || isShownAt(context);
    _stir();
  }

  // A pop leaves the popped page's build alone, so the container hears it
  // from its route's animation, as its islands do.
  void _routeMoved(AnimationStatus _) => _stir();

  void _stir() => _slot?.turns.stir();

  @override
  bool get isSeen => _onStage && (_host?.attached ?? _stoodOnScreen != null);

  @override
  bool get canHold {
    final host = _host;
    return host != null &&
        host.attached &&
        host.hasSize &&
        _onStage &&
        !routeLeaves(_route) &&
        (_islands.isNotEmpty || _waiting.isNotEmpty);
  }

  @override
  void scheduleTurn() => _host?.scheduleResolve();

  // Every island leaves the container as though the tree let it go, and
  // waits, unseen, for the container to take the slot again. What they and
  // the islands already shrinking into others leave behind is given back for
  // the container that takes the slot to draw; islands that materialize out,
  // and those their presence owner keeps built, go on leaving here.
  ({List<_Departure> departures, List<_Departure> ghosts}) _giveUp() {
    final toScreen = switch (_host) {
      final host? when host.attached => host.getTransformTo(null),
      _ => _stoodOnScreen,
    };
    final now = _clock.now;
    for (final island in _islands) {
      island._participant.away = true;
    }
    final departures = List.of(_asks.departures);
    _asks.departures.clear();
    final ghosts = <_Departure>[];
    for (final slot in _slots) {
      final departure = slot.departure;
      final momentum = slot.motion.momentumAt(now);
      if (departure == null || momentum == null || toScreen == null) continue;
      final content = slot.takeContent(now);
      ghosts.add(
        departure.handedOver(
          animation: departure.animation,
          union: null,
          momentum: momentum.moving(momentum.velocity.transformed(toScreen)),
          presented: SourceGeometry(
            rect: MatrixUtils.transformRect(toScreen, slot.motion.rectAt(now)),
          ),
          content: (_) => content,
          resting: slot.frame.value.restingSize,
        ),
      );
      slot.motion.stop();
    }
    final given = [
      for (final departure in departures)
        departure.handedOver(
          animation: departure.animation,
          union: departure.union,
          momentum: departure.momentum,
          presented: SourceGeometry(
            rect: toScreen == null
                ? departure.presented.rect
                : _shownOf(departure, toScreen),
            velocity: departure.presented.velocity,
          ),
        ),
    ];
    return (departures: given, ghosts: ghosts);
  }

  @override
  void yieldSlot() {
    if (_yielded) return;
    _giveUp();
    _standAside();
  }

  void _standAside() {
    for (final island in [..._islands]) {
      _unite(island, null, from: island._union);
      _islands.remove(island);
      _waiting.add(island);
      island._motion.vanish();
    }
    _yielded = true;
    _stand?.holds = false;
    _frame = _Frame(_Ledger(host: _frame.last.host))
      ..anchored = _frame.anchored;
    _recordAfterFrame();
    _host?.scheduleResolve();
  }

  RenderSlotStand? get _stand => _host == null
      ? null
      : _standKey.currentContext?.findRenderObject() as RenderSlotStand?;

  @override
  void takeSlot(SlotMember? holder, {required double opacity}) {
    final from = holder is _GlassContainerState && !holder._yielded
        ? holder
        : null;
    _stand?.holds = true;
    if (from != null) {
      final unions = from._unionsOnScreen();
      final given = from._giveUp();
      _settled = true;
      _tookAt = _clock.now;
      _stand?.stand();
      _comeIn();
      _adopt(given.departures, given.ghosts, unions, opacity: opacity);
      from._standAside();
    } else {
      if (_yielded) _standInPlace();
      _comeIn();
    }
    _host?.scheduleResolve();
  }

  // The islands that come into the container in this frame stand in place at
  // once, as in its first.
  void _standInPlace() {
    _settled = false;
    if (_host?.hasSize ?? false) _settleAfterFrame();
  }

  // The first frame of a container is the one that lays it out, which on a page
  // built under another comes only once it shows.
  void _laidOut() {
    if (!_settled) _settleAfterFrame();
  }

  void _settleAfterFrame() {
    if (_settling) return;
    _settling = true;
    // After the frame: the islands stood in place in it, a flag reset.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _settling = false;
      _settled = true;
    }, debugLabel: 'GlassContainer.settled');
  }

  // The islands that waited come into the container, as new ones do.
  void _comeIn() {
    if (!_yielded) return;
    _yielded = false;
    final waiting = List.of(_waiting);
    _waiting.clear();
    _islands.addAll(waiting);
    for (final island in waiting) {
      island._stepIn();
    }
    _recordAfterFrame();
  }

  // Each union's body on screen, before its members go.
  Map<_UnionSlot, _UnionOnScreen> _unionsOnScreen() {
    final host = _host;
    final toScreen = host != null && host.attached
        ? host.getTransformTo(null)
        : _stoodOnScreen;
    final now = _clock.now;
    final onScreen = <_UnionSlot, _UnionOnScreen>{};
    if (toScreen == null) return onScreen;
    for (final slot in _unions.values) {
      final bounds = slot.motion.boundsAt(now);
      if (bounds == null || _membersOf(slot).isEmpty) continue;
      final from = slot.motion.handOverAt(now, slot.shape);
      onScreen[slot] = (
        rect: MatrixUtils.transformRect(toScreen, bounds),
        velocity: from.momentum.velocity.transformed(toScreen),
        from: from,
      );
    }
    return onScreen;
  }

  bool _holds((MotionNamespace, Object) identity) =>
      _islands.any((island) => island._identity == identity);

  // The islands of the container that had the slot, [departures], hand their
  // glass to the bodies of this one ([_succeed]), and what is left leaves
  // here, as does what was still leaving there, [ghosts]: one of an island
  // here turns back instead. They showed with [opacity].
  void _adopt(
    List<_Departure> departures,
    List<_Departure> ghosts,
    Map<_UnionSlot, _UnionOnScreen> unions, {
    required double opacity,
  }) {
    final host = _host;
    final toHost = host == null || !host.attached ? null : _fromScreen(host);
    final change = _change();
    final animation = change.animation;
    if (toHost == null) return;
    _anchor();
    _recordAfterFrame();
    final now = _clock.now;
    _Departure own(
      _Departure departure, {
      _UnionSlot? union,
      _Successor? successor,
    }) => departure.handedOver(
      animation: successor == null ? animation : change.moveAnimation,
      union: union,
      momentum: departure.momentum?.under(opacity),
      successor: successor,
    );

    final matches = animation != null && !_motions.traits.prefersCrossFade;
    final contents = <_Departure>[];
    for (final ghost in ghosts) {
      final momentum = ghost.momentum;
      if (ghost.successor != null) {
        contents.add(ghost);
      } else if (matches && momentum != null && _holds(ghost.identity)) {
        ghost.content(Size.zero)?.image.dispose();
        _frame.returned[ghost.identity] = (ghost.presented.rect, momentum);
      } else {
        _asks.departures.add(own(ghost));
      }
    }

    final given = matches
        ? _givenBy(departures, unions, opacity)
        : const <_Given>[];
    if (matches) {
      for (final departure in departures) {
        _keep(departure, opacity, toHost, animation);
      }
    }
    final successors = _succeed(given, contents, toHost, {
      for (final departure in departures) departure.identity,
    });
    for (final content in contents) {
      final momentum = content.momentum;
      final next = switch (content.successor) {
        final was? when matches =>
          successors[was.identity] ?? _restOf(was.identity),
        _ => null,
      };
      if (next == null || momentum == null || _holds(content.identity)) {
        content.content(Size.zero)?.image.dispose();
        if (momentum != null) _frame.contentsBack[content.identity] = momentum;
      } else {
        _asks.departures.add(own(content, successor: next));
      }
    }
    final gone = <_Departure>{};
    for (final (body, next) in [
      for (final body in given)
        if (successors[body.identity] case final next?) (body, next),
      if (matches) ..._keepUnions(departures, unions, opacity, toHost),
    ]) {
      gone.addAll(body.contents);
      _asks.departures.addAll([
        for (final content in body.contents)
          _contentOf(content, body, next, change.moveAnimation!),
      ]);
    }

    final adopted = <_UnionSlot, _UnionSlot>{};
    _UnionSlot? adopt(_UnionSlot? union) {
      final body = unions[union];
      if (union == null || body == null || animation == null) return null;
      return adopted.putIfAbsent(union, () {
        final slot = _UnionSlot(this, null, union.glass, body: union.body)
          ..shape = union.shape;
        slot.motion.goOnFrom(
          now,
          body.from,
          bounds: MatrixUtils.transformRect(toHost, body.rect),
          velocity: body.velocity.transformed(toHost),
        );
        _unions[(_namespace, slot, union.glass.isClear)] = slot;
        _underDirty = true;
        return slot;
      });
    }

    for (final departure in departures) {
      if (gone.contains(departure)) continue;
      _depart(own(departure, union: adopt(departure.union)));
    }
  }

  // An island here with the identity of [departure] flies from it as islands
  // in one container do: its glass goes on from that one's, or into the body of
  // the union it is in here, its content as it showed there.
  void _keep(
    _Departure departure,
    double opacity,
    Matrix4 toHost,
    RectAnimation animation,
  ) {
    final onward = departure.onward;
    if (onward == null || departure.union != null) return;
    for (final island in _islands) {
      if (island._identity != departure.identity || !island._matches) continue;
      island._goOn(
        onward.glass.under(opacity),
        animation,
        content: onward.content,
      );
      _keepContent(island, departure, opacity, toHost);
      return;
    }
  }

  // [island] stood where [departure] did as the last frame ended, and what of
  // its content no glass of its own carries here goes on from there.
  Rect _keepContent(
    _GlassIslandState island,
    _Departure departure,
    double opacity,
    Matrix4 toHost,
  ) {
    final body = MatrixUtils.transformRect(toHost, departure.presented.rect);
    final box = island._part.boxOf(body);
    _frame.last = _frame.last.having(island, box);
    if (island._unionSlot == null) return box;
    final size = body.size;
    // Unseen until now, its motion did not go with the clock.
    island._motion.advance(_clock.now);
    final drawn = departure.union == null
        ? island._motion.swollen(Offset.zero & size)
        : Offset.zero & size;
    _asks.handed[island] = (
      frame: GlassFrame(
        rect: Rect.fromCenter(
          center: drawn.center,
          width: size.width,
          height: size.height,
        ),
        scaleX: size.isEmpty ? 1 : drawn.width / size.width,
        scaleY: size.isEmpty ? 1 : drawn.height / size.height,
        opacity: (departure.onward!.content.presence * opacity).clamp(0, 1),
      ),
      carried: departure.presented.velocity.transformed(toHost),
    );
    return box;
  }

  // The islands here with the identities of members of a union of the container
  // that had the slot, one of [unions], stood in their union here, whose body
  // goes on from that of the first such union. Gives each body that does, and
  // what it went on as.
  List<(_Given, _Successor)> _keepUnions(
    List<_Departure> departures,
    Map<_UnionSlot, _UnionOnScreen> unions,
    double opacity,
    Matrix4 toHost,
  ) {
    final taken = <_UnionSlot, (_Given, _Successor)>{};
    for (final MapEntry(key: union, value: body) in unions.entries) {
      final own = [
        for (final departure in departures)
          if (identical(departure.union, union) && departure.onward != null)
            departure,
      ];
      for (final departure in own) {
        final island = _islands
            .where((island) => island._identity == departure.identity)
            .firstOrNull;
        final next = island?._unionSlot;
        if (island == null ||
            next == null ||
            !island._matches ||
            next.glass.isClear != union.glass.isClear) {
          continue;
        }
        final rest = _boundsOf([
          for (final member in next.members) ?member._restRect(),
        ]);
        if (rest == null) continue;
        final box = _keepContent(island, departure, opacity, toHost);
        _frame.unions = {
          ..._frame.unions,
          next: {..._membersOf(next), island: box},
        };
        taken.putIfAbsent(next, () {
          final given = _Given(
            identity: (_namespace, union),
            rect: body.rect,
            velocity: body.velocity,
            from: body.from.under(opacity),
            isClear: union.glass.isClear,
            contents: [
              for (final departure in own)
                if (!_holds(departure.identity)) departure,
            ],
          );
          return (
            given,
            (
              identity: _takeOver(next, given, rest, toHost, _change()),
              rest: rest,
            ),
          );
        });
      }
    }
    return [...taken.values];
  }

  // The bodies of the container that had the slot that may go on as ones
  // here: [departures] with an id that match, but for one whose identity an
  // island here takes itself, and the body in [unions] of a union of such.
  List<_Given> _givenBy(
    List<_Departure> departures,
    Map<_UnionSlot, _UnionOnScreen> unions,
    double opacity,
  ) {
    bool goesOn(_Departure departure) =>
        departure.onward != null &&
        departure.hasId &&
        departure.transition == GlassIslandTransition.matched &&
        !_holds(departure.identity);
    return [
      for (final departure in departures)
        if (departure.union == null && goesOn(departure))
          _Given(
            identity: departure.identity,
            rect: departure.presented.rect,
            velocity: departure.presented.velocity,
            from: departure.onward!.glass.under(opacity),
            isClear: departure.glass.isClear,
            contents: [departure],
          ),
      for (final MapEntry(key: union, value: body) in unions.entries)
        if ([
              for (final departure in departures)
                if (identical(departure.union, union)) departure,
            ]
            case [final first, ...] && final own when own.every(goesOn))
          _Given(
            identity: (first.identity.$1, union),
            rect: body.rect,
            velocity: body.velocity,
            from: body.from.under(opacity),
            isClear: union.glass.isClear,
            contents: own,
          ),
    ];
  }

  // Hands the glass of [given] to the bodies here it goes on as
  // ([GlassIslandLaw.successors]): an island's identity flies from it, and a
  // union's body starts there; none that keeps its own, one of [kept]. Glass
  // whose content was still leaving in it, one of [contents], goes back to the
  // body that content is from. Gives what each went on as.
  Map<(MotionNamespace, Object), _Successor> _succeed(
    List<_Given> given,
    List<_Departure> contents,
    Matrix4 toHost,
    Set<(MotionNamespace, Object)> kept,
  ) {
    if (given.isEmpty) return const {};
    bool takes(_GlassIslandState island) =>
        island._matches &&
        !_frame.returned.containsKey(island._identity) &&
        !kept.contains(island._identity);
    final own = <({Object body, bool isClear, Rect rest})>[
      for (final island in _islands)
        if (island._unionSlot == null && takes(island))
          if (island._restRect() case final rest?)
            (body: island, isClear: island.widget.glass.isClear, rest: rest),
      for (final slot in _unions.values)
        if (slot.members.where(_islands.contains) case final members
            when members.every(takes))
          if (_boundsOf([for (final member in members) ?member._restRect()])
              case final rest?)
            (body: slot, isClear: slot.glass.isClear, rest: rest),
    ];
    int bodyOf((MotionNamespace, Object) identity) => own.indexWhere(
      (own) => switch (own.body) {
        _UnionSlot(:final members) => members.any(
          (member) => member._identity == identity,
        ),
        final body => body is _GlassIslandState && body._identity == identity,
      },
    );
    final back = <int, int>{};
    for (final content in contents) {
      final from = given.indexWhere(
        (body) => body.identity == content.successor!.identity,
      );
      final to = bodyOf(content.identity);
      if (from < 0 || to < 0 || back.containsValue(to)) continue;
      back.putIfAbsent(from, () => to);
    }
    final pairs = GlassIslandLaw.successors(
      [for (final body in given) body.rect],
      [for (final body in own) body.rest],
      given: back,
      alike: (from, to) => given[from].isClear == own[to].isClear,
    );
    final change = _change();
    return {
      for (final MapEntry(key: from, value: to) in pairs.entries)
        given[from].identity: (
          identity: _takeOver(
            own[to].body,
            given[from],
            own[to].rest,
            toHost,
            change,
          ),
          rest: own[to].rest,
        ),
    };
  }

  // [body], an island or a union's slot, goes on from [given] to [rest], where
  // it comes to rest, as though it had stood there as the last frame ended.
  // Gives its identity.
  (MotionNamespace, Object) _takeOver(
    Object body,
    _Given given,
    Rect rest,
    Matrix4 toHost,
    _FrameChange change,
  ) {
    final now = _clock.now;
    final from = MatrixUtils.transformRect(toHost, given.rect);
    if (body is _GlassIslandState) {
      _frame.successions[body] = given;
      _frame.last = _frame.last.having(body, body._part.boxOf(from));
      return body._identity;
    }
    final slot = body as _UnionSlot;
    slot.motion
      ..goOnFrom(
        now,
        given.from,
        bounds: from,
        velocity: given.velocity.transformed(toHost),
      )
      ..turnInto(
        now,
        given.from,
        shape: slot.members.first.widget.shape,
        size: rest.size,
        tint: slot.members.first._tint,
        animation: change.animation!.center,
        delay: change.wait,
      );
    _frame.taken.add(slot);
    final identity = (_namespace, slot);
    _frame.gone[identity] = (rect: given.rect, of: null);
    return identity;
  }

  // Where the island here that holds [identity] rests, for the content that
  // leaves in its glass.
  _Successor? _restOf((MotionNamespace, Object) identity) {
    for (final island in _islands) {
      if (island._identity != identity || island._unionSlot != null) continue;
      if (island._restRect() case final rest?) {
        return (identity: identity, rest: rest);
      }
    }
    return null;
  }

  // [content], of the island [body] was or of a member of its union, leaves
  // in that glass on its way to [successor]: a member's where it stands.
  _Departure _contentOf(
    _Departure content,
    _Given body,
    _Successor successor,
    RectAnimation animation,
  ) {
    final onward = content.onward!.content;
    final whole = content.union == null;
    final stood = content.presented.rect.shift(-body.rect.topLeft);
    return content.handedOver(
      animation: animation,
      union: null,
      momentum: onward.moving(body.velocity),
      presented: SourceGeometry(rect: body.rect),
      content: whole
          ? null
          : (_) => switch (content.content(stood.size)) {
              final drawn? => _LeavingContent.standing(drawn.image, stood),
              null => null,
            },
      resting: body.rect.size,
      successor: successor,
    );
  }

  // A hot reload lays everything out again, whatever changed for it.
  @override
  void reassemble() {
    super.reassemble();
    _recordAfterFrame();
  }

  // This frame may move what its ledger holds: it is taken after it.
  void _recordAfterFrame() {
    _frame.marked = true;
    _armRecord();
  }

  void _armRecord() {
    if (_recordArmed) return;
    _recordArmed = true;
    // After the frame: once nothing lays out, where the islands stand, for
    // the next frame's change to find them; nothing draws from it.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _recordArmed = false;
      if (!mounted) return;
      _endFrame();
      if (_frame.last.moving.isNotEmpty) {
        _recordAfterFrame();
      } else if (debugCheckIslandRecords) {
        _armRecord();
      }
    }, debugLabel: 'GlassContainer.before');
  }

  // The frame is over: its ledger is what the next one starts from. After a
  // frame that marked no change, which only [debugCheckIslandRecords] ends, it
  // asserts that the ledger stays.
  void _endFrame() {
    if (kDebugMode) debugIslandRecords++;
    _anchor();
    final frame = _frame;
    final host = switch (_host) {
      final host? when host.attached && host.hasSize => host,
      _ => null,
    };
    // One still leaving on its own glass stands there for no other, but goes
    // on from there if it comes back.
    _Place placeOf(_GlassIslandState island) {
      final (:box, :laidOut) = host == null
          ? (box: null, laidOut: frame.places[island]?.laidOut)
          : _placeIn(host, island);
      return (box: _islands.contains(island) ? box : null, laidOut: laidOut);
    }

    final places = {
      for (final island in _islands.followedBy(_liveLeaving))
        island: placeOf(island),
    };
    final next = _Ledger(
      places: places,
      unions: frame.unions,
      host: host == null ? null : (rect: _standing(host), size: host.size),
      moving: {
        for (final MapEntry(key: island, value: (:box, :laidOut))
            in places.entries)
          if (frame.moved.containsKey(island) ||
              box != null &&
                  frame.places[island]?.laidOut != null &&
                  !_samePlace(frame.places[island]!.laidOut, laidOut))
            island: frame.moved[island] ?? LayoutCarry(at: _clock.now),
      },
    );
    assert(
      frame.marked || frame.isStill,
      'A GlassContainer wrote a record in a frame that marked no change.',
    );
    assert(
      frame.marked || next.agreesWith(frame.last),
      'A GlassContainer recorded islands that moved in a frame that marked '
      'no change.',
    );
    assert(
      frame.resolved || !debugCheckIslandRecords || _unionsHold(),
      'A GlassContainer left a frame unresolved in which a union moved.',
    );
    assert(
      !debugCheckIslandRecords || _recordsAgree(),
      'A GlassContainer drew an island it does not have, or drew one twice.',
    );
    // A later round that moved an island or the container after the frame's
    // resolve leaves the unions' bodies to the next one.
    if (!next.agreesWith(_Ledger(places: frame.places, host: frame.host))) {
      _restless = true;
    }
    _frame = _Frame(next);
  }

  // Where [island] is in [host] now.
  _Place _placeIn(_RenderIslandHost host, _GlassIslandState island) =>
      switch (island._rectIn(host)) {
        final box? => (box: box, laidOut: island._laidOutFrom(box, host)),
        null => (box: null, laidOut: _frame.places[island]?.laidOut),
      };

  // Whether what the frame drew is what the container has: each union over
  // islands of its own, which draw no glass, and no island both in the
  // container and on its way out of it.
  bool _recordsAgree() =>
      _islands.intersection(_liveLeaving).isEmpty &&
      _frame.unions.entries.every(
        (entry) =>
            _unions.containsValue(entry.key) &&
            entry.value.keys.every(
              (member) =>
                  _islands.contains(member) &&
                  identical(member._unionSlot, entry.key),
            ),
      );

  // Whether each union's body stands over its members where they stand
  // now, as a resolve would place it: what a frame left unresolved keeps. One
  // that rests may be short of them by what no one sees, where the app stilled
  // it in its last frames.
  bool _unionsHold() {
    final host = _host;
    if (host == null || !host.attached || !host.hasSize) return true;
    final now = _clock.now;
    for (final slot in _unions.values) {
      final shown = _standingIn(slot, host);
      final drawn = _membersOf(slot);
      if (shown.length != drawn.length) return false;
      for (final MapEntry(key: member, value: rect) in shown.entries) {
        final was = drawn[member];
        if (was == null || !_samePlace(was, rect)) return false;
      }
      final bounds = _boundsOf(shown.values);
      if (bounds == null) continue;
      final body = slot.motion.boundsAt(now);
      final slack = _motions.isSettled ? MotionRest.length : 1e-6;
      if (body == null || !_samePlace(body, bounds, within: slack)) {
        return false;
      }
    }
    return true;
  }

  // Whether a finger presses a union's body, whose members ride it before
  // anything moves.
  bool _pressed() => _unions.values.any((slot) => !slot.motion.press.isAtRest);

  // Whether the container's motion may still move what a resolve places.
  bool _stirs() => !_motions.isSettled || _pressed();

  // In a round of the frame's resolve phase, whether it may find anything
  // to resolve: a change the container heard of that waits for it, a motion
  // that moved, or stirs, or did as the last resolve ended, or a place the
  // last resolve read, of the container or of an island, that is not where
  // it was. Nothing tells the container that a layout, a scroll or a
  // transform above an island moved it, so each round reads where they
  // stand, and only that.
  bool _wantsResolve(_RenderIslandHost host) {
    if (_motionMoved ||
        _restless ||
        _pressed() ||
        _underDirty ||
        _overDirty ||
        !_asks.isEmpty ||
        _islands.any((island) => island._motion.contentStands) ||
        (widget.controller?._carries ?? false) ||
        _liveLeaving.any(
          (island) => island._motion.leaves || island._releaseLeave != null,
        ) ||
        _slots.any((slot) => slot.motion.isActive)) {
      return true;
    }
    final Map(:entries) = _frame.places;
    if (entries.any(
      (entry) => entry.value.box != null && !_islands.contains(entry.key),
    )) {
      return true;
    }
    return _hasMoved(host);
  }

  // Whether an island or the container stands elsewhere than the frame has read
  // it so far.
  bool _hasMoved(_RenderIslandHost host) {
    // One that has left and is still built comes back from where it is.
    if (_islands.isEmpty && _liveLeaving.isEmpty) return false;
    final stood = _frame.host;
    return stood == null ||
        !host.hasSize ||
        stood.size != host.size ||
        _islands.any(
          (island) => _placeIn(host, island) != _frame.places[island],
        ) ||
        _liveLeaving.any(
          (island) => _movedAsItLeaves(host, island),
        ) ||
        stood.rect != _standing(host);
  }

  // Once the frame's resolve phase is over: a round after the container's last
  // turn, or a deeper host in that one, may have moved an island or the
  // container. The frame draws them there, so the next one starts from there
  // and slides nothing.
  void _markLateMoves(_RenderIslandHost host) {
    if (!_frame.marked && _hasMoved(host)) _recordAfterFrame();
  }

  // In the frame's resolve phase: a container that stands elsewhere, or at
  // another size, than it did as the last record was taken marks the frame.
  void _resolveStanding(_RenderIslandHost host) {
    final stands = (rect: _standing(host), size: host.size);
    _frame.host = stands;
    final stood = _frame.last.host;
    if (stood?.size != stands.size || !_samePlace(stood?.rect, stands.rect)) {
      _recordAfterFrame();
    }
  }

  // Where [host] stands in the content of the scroll views above it, the
  // view's where there are none.
  Rect _standing(RenderBox host) {
    final toScreen = host.getTransformTo(null);
    if (_slot != null) _stoodOnScreen = toScreen;
    return MatrixUtils.transformRect(
      toScreen,
      Offset.zero & host.size,
    ).shift(scrollOffsetOf(host));
  }

  // Once a frame, after its layout and before anything the last frame
  // recorded is read: a container laid out at another size than in the
  // last frame grew or shrank around its islands, which stand where they
  // stood in the content of the scroll views above it, or on screen, not
  // where they stood in the container, as a column bottom-aligned in a
  // container that wraps it stays put while the container grows upward.
  // What it keeps in its own coordinates moves back by as far as its edge
  // moved on each axis whose extent changed, less what its two edges moved
  // alike, which carries it whole, as a scroll, a parent's layout or a
  // keyboard inset does.
  void _anchor() {
    final frame = _frame;
    if (frame.anchored) return;
    final host = _host;
    final stood = frame.last.host;
    if (host == null ||
        stood == null ||
        !host.attached ||
        !host.hasSize ||
        host.size == stood.size) {
      return;
    }
    frame.anchored = true;
    final inverse = _fromScreen(host);
    if (inverse == null) return;
    final now = _standing(host);
    double own(double near, double far) {
      if (near.sign != far.sign) return near;
      return near.abs() > far.abs() ? near - far : 0;
    }

    final moved = Offset(
      host.size.width == stood.size.width ||
              (widget.controller?._ownsWidth ?? false)
          ? 0
          : own(now.left - stood.rect.left, now.right - stood.rect.right),
      host.size.height == stood.size.height
          ? 0
          : own(now.top - stood.rect.top, now.bottom - stood.rect.bottom),
    );
    final shift =
        MatrixUtils.transformPoint(inverse, -moved) -
        MatrixUtils.transformPoint(inverse, Offset.zero);
    if (shift.distanceSquared < 1e-12) return;
    _move(
      islands: (_, rect) => rect.shift(shift),
      unions: (_, rect) => rect.shift(shift),
    );
    for (final slot in _slots) {
      slot.motion.carry(shift);
    }
    _leavingMembers.carry(shift);
    _leavingOver.carry(shift);
    for (final island in _liveLeaving) {
      if (island._motion.leaves) island._motion.carryLeave(shift);
    }
  }

  // Everything the last frame left in the container's coordinates, but for the
  // bodies on their way out: its ledger, and the unions, those let go in this
  // frame too.
  void _move({
    required Rect Function(_GlassIslandState island, Rect rect) islands,
    required Rect Function(_UnionSlot union, Rect rect) unions,
  }) {
    _frame
      ..last = _frame.last.moved(islands: islands, unions: unions)
      ..places = _Ledger.movedPlaces(_frame.places, islands)
      ..unions = _Ledger.movedUnions(_frame.unions, unions);
    for (final slot in _letGoUnions.followedBy(_unions.values)) {
      slot.motion.carry(_clock.now, (bounds) => unions(slot, bounds));
    }
  }

  // Moves what the last frame left with its places, as the container's
  // controller asks for this frame, once: [GlassContainerController.carry]
  // the islands that stay, and
  // [GlassContainerControllerInternal.carryUnions] each union's, those leaving
  // too.
  void _takeCarries() {
    final controller = widget.controller;
    if (controller == null) return;
    final carried = controller._takeCarried();
    final unionCarried = controller._takeUnionsCarried();
    if (carried == Offset.zero && unionCarried == null) return;
    Rect of(Object? union, Rect rect, {required bool stays}) {
      final moved = stays ? rect.shift(carried) : rect;
      return union == null || unionCarried == null
          ? moved
          : unionCarried(union, moved);
    }

    final laidOut = {
      for (final island in _islands) island: ?_frame.places[island]?.laidOut,
    };
    _move(
      islands: (island, rect) =>
          of(island.widget.union, rect, stays: _islands.contains(island)),
      unions: (union, rect) => of(union.id, rect, stays: !union.leaving),
    );
    for (final MapEntry(key: island, value: was) in laidOut.entries) {
      final now = _frame.places[island]!.laidOut!;
      if (now.size == was.size) continue;
      island._motion.resized(_clock.now, from: was.size, to: now.size);
    }
    _recordAfterFrame();
  }

  // The members [slot] was drawn over in the last resolve, where they stood.
  Map<_GlassIslandState, Rect> _membersOf(_UnionSlot slot) =>
      _frame.unions[slot] ?? const {};

  // The members of [slot] where they stand in [host] now.
  Map<_GlassIslandState, Rect> _standingIn(
    _UnionSlot slot,
    _RenderIslandHost host,
  ) => {
    for (final member in slot.members)
      if (_islands.contains(member))
        if (member._shownRectIn(host) ??
                // One of a container that has just taken its slot takes its
                // identity a round later.
                (_tookAt == _clock.now && _frame.last.had(member)
                    ? member._restRectIn(host)
                    : null)
            case final rect?)
          member: rect,
  };

  // The union whose body drew [island]'s glass in the last frame, if any:
  // that union, one element over its members' bounds, is a partner, not
  // the member (islands passport, union).
  _UnionSlot? _drawingUnion(_GlassIslandState island) {
    for (final slot in _unions.values) {
      if (_membersOf(slot).containsKey(island)) return slot;
    }
    return null;
  }

  static Rect? _boundsOf(Iterable<Rect> rects) {
    Rect? bounds;
    for (final rect in rects) {
      bounds = bounds?.expandToInclude(rect) ?? rect;
    }
    return bounds;
  }

  // What the islands of [own], one or those of a [union] born with them, may
  // grow out of as they come in now: the other islands and the unions where
  // they stood before the change, those still on their way there where they are
  // drawn ([_drawnAt]) unless what comes in [turnsBack] from its leave, which
  // began in one of them; the islands that left in it with no island holding
  // their identity, which are [changing], as are those that layout moved or
  // resized in it; and the islands that came in with them, where they are now,
  // through which they reach a partner.
  _Partners _partnersBeside(
    Set<_GlassIslandState> own, {
    required bool turnsBack,
    _UnionSlot? union,
  }) {
    _anchor();
    final sources = <Rect>[];
    final owners = <Rect, Object>{};
    final joining = <Rect>[];
    final changing = <Rect>[];
    final host = _host;
    final toGlobal = host == null || !host.attached
        ? null
        : host.getTransformTo(null);
    for (final other in _islands) {
      if (own.contains(other) || _drawingUnion(other) != null) continue;
      final before = _frame.last.boxOf(other);
      if (before != null && toGlobal != null) {
        final rect = other._part.bodyIn(
          MatrixUtils.transformRect(toGlobal, before),
        );
        final stood = turnsBack ? rect : _drawnAt(other, rect);
        sources.add(stood);
        owners[stood] = other;
        if (!_samePlace(before, other._rectIn(host))) changing.add(stood);
      } else if (other._restRect() case final rect?) {
        joining.add(rect);
      }
    }
    if (toGlobal != null) {
      for (final slot in _unions.values) {
        if (identical(slot, union)) continue;
        final bounds = _boundsOf([
          for (final member in _membersOf(slot).keys)
            ?_frame.last.boxOf(member),
        ]);
        if (bounds == null) continue;
        final rect = MatrixUtils.transformRect(toGlobal, bounds);
        final stood = turnsBack ? rect : _drawnAt(slot, rect);
        sources.add(stood);
        owners[stood] = slot;
        if (!_samePlace(bounds, _laidOutBounds(slot))) changing.add(stood);
      }
    }
    for (final MapEntry(key: identity, value: (:rect, :of))
        in _frame.gone.entries) {
      if (_islands.any((other) => other._identity == identity)) continue;
      final shown = switch ((of, toGlobal)) {
        (null, _) => rect,
        (final of?, final toGlobal?) => MatrixUtils.transformRect(
          toGlobal,
          rect.shift(_frame.last.boxOf(of)!.topLeft),
        ),
        _ => null,
      };
      if (shown == null) continue;
      sources.add(shown);
      changing.add(shown);
    }
    return (
      sources: sources,
      joining: joining,
      changing: changing,
      owners: owners,
    );
  }

  // Where the law reads [body], an island or a union that rests at [rest] on
  // the screen: where it is drawn while an earlier change still moves it, so
  // that what comes in grows out of it as near as it is in that frame (islands
  // passport, a partner on the move, iOS 27.3 simulator: out of one drawn 38
  // points off or nearer where the spacing is 40, in its own place beside one
  // 41 off or more, wherever that heads). One still on its way out of a
  // neighbour of its own is read where it rests, as iOS does.
  Rect _drawnAt(Object body, Rect rest) {
    if (_comesOut(body)) return rest;
    final shown = _shownRect(body);
    return shown == null || _samePlace(shown, rest, within: _still)
        ? rest
        : shown;
  }

  static bool _flies(Object body) =>
      body is _GlassIslandState && body._motion.flies;

  static bool _comesOut(Object body) => switch (body) {
    _GlassIslandState(:final _motion) => _motion.comesOut,
    _UnionSlot(:final motion) => motion.comesOut,
    _ => false,
  };

  // What the members of [slot] span where layout has them now.
  Rect? _laidOutBounds(_UnionSlot slot) => _boundsOf([
    for (final member in slot.members)
      if (_islands.contains(member)) ?member._rectIn(_host),
  ]);

  // How [neighbour] carries the glass of [body], an island or a union born
  // whole, until that sets off: it stands at [stood], in the box of the island
  // or in the container.
  GlassIslandRide _rideOf(Object body, Object neighbour, Rect stood) {
    final now = _clock.now;
    final ride = switch (neighbour) {
      _GlassIslandState(:final _motion) => _motion.rideFor(now, stood),
      _UnionSlot(:final motion) => motion.rideFor(now, stood),
      _ => GlassIslandRide(stood),
    };
    _waitingGlass.add((
      body: body,
      neighbour: neighbour,
      stood: _besides(body, neighbour),
      ride: ride,
    ));
    return ride;
  }

  // Where [neighbour] is laid out beside [body], or null for one that is no
  // body of its own any more.
  Rect? _besides(Object body, Object neighbour) {
    final rect = switch (neighbour) {
      _GlassIslandState(:final _unionSlot)
          when _unionSlot == null && _islands.contains(neighbour) =>
        neighbour._rectIn(_host),
      final _UnionSlot union => _laidOutBounds(union),
      _ => null,
    };
    final box = body is _GlassIslandState ? body._rectIn(_host) : null;
    return box == null ? rect : rect?.shift(-box.topLeft);
  }

  // A later round of the frame may lay the island and its neighbour out
  // elsewhere, as a [MotionLayout] that has yet to take its old size does: the
  // glass of the island still sets out from where the neighbour has its own.
  void _resolveBirths() {
    final births = _frame.births;
    final now = _clock.now;
    for (final (i, birth) in births.indexed) {
      final (:at, :island, :neighbour, :shown, :box) = birth;
      final to = _islands.contains(island) ? island._rectIn(null) : null;
      if (at != now || to == null) continue;
      final stands = neighbour == null ? null : _shownRect(neighbour);
      final moved =
          (stands == null || shown == null
              ? Offset.zero
              : stands.topLeft - shown.topLeft) -
          (to.topLeft - box.topLeft);
      if (moved.distanceSquared < 1e-12) continue;
      final toBox = _fromScreen(
        island.context.findRenderObject()! as RenderBox,
      );
      if (toBox == null) continue;
      island._motion.comeFrom(
        now,
        MatrixUtils.transformPoint(toBox, moved) -
            MatrixUtils.transformPoint(toBox, Offset.zero),
      );
      births[i] = (
        at: at,
        island: island,
        neighbour: neighbour,
        shown: stands ?? shown,
        box: to,
      );
      for (final (i, (:body, :neighbour, stood: _, :ride))
          in _waitingGlass.indexed) {
        if (body != island) continue;
        _waitingGlass[i] = (
          body: body,
          neighbour: neighbour,
          stood: _besides(body, neighbour),
          ride: ride,
        );
      }
    }
  }

  // Glass sets off at once from a neighbour that goes, joins a union, moves
  // beside it or flies, whatever is left of its wait.
  void _resolveWaiting() {
    if (_waitingGlass.isEmpty) return;
    final now = _clock.now;
    _waitingGlass.removeWhere((glass) {
      final (:body, :neighbour, :stood, :ride) = glass;
      if (!_islands.contains(body) && !_unions.containsValue(body)) return true;
      if (_flies(neighbour) || !_samePlace(stood, _besides(body, neighbour))) {
        ride.setOff(now);
      }
      return ride.isOver;
    });
  }

  // The glass of [island] comes out of [neighbour], which stands at [stood],
  // from [from], both in the island's box, on [animation]: [wait] seconds from
  // now, and where it [holds] first in that neighbour, which carries it through
  // that, as many later.
  void _growOut(
    _GlassIslandState island, {
    required Rect from,
    required Rect? stood,
    required Object? neighbour,
    required RectAnimation animation,
    required GlassIslandAppearance appearance,
    required double wait,
    required double holds,
  }) {
    final now = _clock.now;
    island._motion.growFrom(now, from, animation, delay: wait + holds);
    if (island._rectIn(null) case final box?) {
      _frame.births.add((
        at: now,
        island: island,
        neighbour: neighbour,
        shown: neighbour == null ? null : _shownRect(neighbour),
        box: box,
      ));
    }
    if (appearance.fadesMatches) {
      island._motion.fadeIn(
        now,
        animation.center,
        appearance: appearance,
        delay: wait + holds,
      );
      _frame.comingOut.add(island);
    }
    if (holds > 0 && neighbour != null && stood != null) {
      island._motion.rideOn(now, _rideOf(island, neighbour, stood));
    }
  }

  // Glass that comes out of a neighbour is whole from its first frame where it
  // lies in glass that shows, whether the two run together or not (islands
  // passport, timing: clear glass out of regular, iOS 27.3 simulator). It
  // fades in as its content does where there is none: where its neighbour left
  // with no glass to see, as under a page over the bars.
  void _resolveComingOut() {
    if (_frame.comingOut.isEmpty) return;
    final now = _clock.now;
    for (final body in _frame.comingOut) {
      switch (body) {
        case _GlassIslandState(:final _motion):
          if (!_islands.contains(body) || _motion.leaves) continue;
          _motion.showGlass(now, whole: _liesInGlass(body));
        case _UnionSlot(:final motion):
          motion.showGlass(now, whole: _liesInGlass(body));
      }
    }
  }

  // Glass that shrinks into a neighbour stays as dense as that until it lies in
  // it, while only its content fades (islands passport, timing), where the two
  // run together and the neighbour shows whole. It fades with its content from
  // the frame the neighbour goes, fades itself or comes to rest elsewhere: it
  // would stand alone. NEAR: it takes the neighbour's tint on the way, or it
  // would be gone in a frame in glass of another color; what iOS does there,
  // and where the neighbour is of the other kind, goes or moves, is not
  // captured.
  void _resolveGoingIn(_RenderIslandHost host) {
    final now = _clock.now;
    for (final slot in _slots) {
      if (!slot.hasGlass) continue;
      if (slot.motion.goesInto case final end?) {
        slot.motion.showGlass(
          now,
          into: _takerOf(slot.glass, slot.motion.rectAt(now), end, host),
        );
      }
    }
    for (final island in _liveLeaving) {
      final end = island._motion.goesInto;
      final box = end == null ? null : island._rectIn(host);
      if (box == null) continue;
      Rect inHost(Rect rect) => island._part.bodyIn(rect.shift(box.topLeft));
      island._motion.showLeavingGlass(
        now,
        into: _takerOf(
          island.widget.glass,
          inHost(island._motion.frame.rect ?? Offset.zero & box.size),
          inHost(end!),
          host,
        ),
      );
    }
    for (final union in _unions.values) {
      final end = union.motion.goesInto;
      final bounds = end == null ? null : union.motion.boundsAt(now);
      if (bounds == null) continue;
      union.motion.showLeavingGlass(
        now,
        into: _takerOf(union.glass, bounds, end!, host),
      );
    }
  }

  // The body [glass] drawn at [body] goes into, one that shows whole, is of the
  // same kind and rests over [end], where that comes to rest as it leaves, both
  // in the coordinates of [host]; or null where there is none.
  GlassTaker? _takerOf(
    Glass glass,
    Rect body,
    Rect end,
    _RenderIslandHost host,
  ) {
    bool takes(Glass other, GlassFrame frame, Rect? rest) =>
        other.isClear == glass.isClear &&
        frame.opacity >= 1 &&
        rest != null &&
        rest.expandToInclude(end) == rest;
    GlassTaker taker(Object other, Color? tint) {
      final shown = _shownRect(other)?.inflate(_still);
      final drawn = MatrixUtils.transformRect(host.getTransformTo(null), body);
      return (
        tint: tint,
        covers: shown != null && shown.expandToInclude(drawn) == shown,
      );
    }

    for (final island in _islands) {
      if (island._unionSlot != null ||
          (island._participant.membership?.hidden ?? false)) {
        continue;
      }
      final frame = island._motion.frame;
      if (takes(island.widget.glass, frame, island._restRectIn(host))) {
        return taker(island, frame.tint ?? island._tint);
      }
    }
    for (final union in _unions.values) {
      final frame = union.frame.value;
      if (!union.leaving &&
          takes(union.glass, frame, union.motion.restBounds)) {
        return taker(union, frame.tint);
      }
    }
    return null;
  }

  // Whether whole glass shows all over [body], that of none that comes out of
  // its own neighbour in this frame.
  bool _liesInGlass(Object body) {
    final host = _host;
    final shown = _shownRect(body);
    if (host == null || shown == null) return false;
    final now = _clock.now;
    final toGlobal = host.getTransformTo(null);
    bool holds(double opacity, Rect? rect) {
      if (opacity < 1 || rect == null) return false;
      final reach = rect.inflate(_still);
      return reach.expandToInclude(shown) == reach;
    }

    return _islands.any(
          (island) =>
              island._unionSlot == null &&
              !_frame.comingOut.contains(island) &&
              !(island._participant.membership?.hidden ?? false) &&
              holds(island._motion.frame.opacity, _shownRect(island)),
        ) ||
        _unions.values.any(
          (union) =>
              !_frame.comingOut.contains(union) &&
              holds(union.frame.value.opacity, _shownRect(union)),
        ) ||
        _slots.any(
          (slot) =>
              slot.hasGlass &&
              slot.motion.isActive &&
              holds(
                slot.motion.frame.opacity,
                MatrixUtils.transformRect(toGlobal, slot.motion.rectAt(now)),
              ),
        ) ||
        _liveLeaving.any((island) {
          final box = island._rectIn(host);
          if (box == null || !island._motion.leaves) return false;
          final frame = island._motion.frame;
          return holds(
            frame.opacity,
            MatrixUtils.transformRect(
              toGlobal,
              (frame.rect ?? Offset.zero & box.size).shift(box.topLeft),
            ),
          );
        });
  }

  void _matched(_Match match) {
    _asks.matches.add(match);
    _host?.scheduleResolve();
  }

  // Each partner swells once for the islands that grew out of it or shrank
  // into it in the change, about its center for two or more, and is pushed
  // toward the islands that came in. Glass other content came into swells the
  // same way about its center (bars passport, item transitions: a capsule
  // swells as its items change), its contents blurred by their turn alone. A
  // union that islands joined or left swells once for them and for those beside
  // it, as a capsule whose items change does while another shrinks into it
  // (bars passport, "the birth and death law").
  void _react(_RenderIslandHost host, _Asks asks) {
    final _Asks(:matches, :regrouped) = asks;
    if (matches.isEmpty && regrouped.isEmpty) return;
    final byPartner = <Object, List<_Match>>{
      for (final slot in regrouped.keys) slot: [],
    };
    for (final match in matches) {
      (byPartner[match.partner] ??= []).add(match);
    }
    final now = _clock.now;
    final change = _change();
    final style = change.variant.partner;
    for (final MapEntry(key: partner, value: own) in byPartner.entries) {
      final union = regrouped[partner];
      final inverse = union == null || own.isEmpty ? null : _fromScreen(host);
      Offset centerOf(_Match match) => inverse == null
          ? match.center
          : MatrixUtils.transformPoint(inverse, match.center);
      final rect = union?.bounds ?? own.first.rect;
      final anchor = GlassIslandLaw.pulseAnchor(rect, [
        ...?union?.centers,
        for (final match in own) centerOf(match),
      ]);
      final kick = GlassIslandLaw.kickOf(rect, [
        ...?union?.split,
        for (final match in own)
          if (match.meeting == .came) centerOf(match),
      ], style.kickFactor);
      for (final (:neighbour, :ride, body: _, stood: _) in _waitingGlass) {
        if (!identical(neighbour, partner)) continue;
        ride.react(
          now,
          anchor: anchor,
          kick: kick,
          style: style,
          delay: change.wait,
        );
      }
      switch (partner) {
        case _UnionSlot(:final motion):
          motion.react(
            now,
            box: rect.size,
            anchor: anchor,
            kick: kick,
            style: style,
            delay: change.wait,
          );
        case _GlassIslandState(:final mounted) when mounted:
          final box = partner.context.findRenderObject();
          if (box is! RenderBox || !box.hasSize) continue;
          partner._motion.react(
            now,
            box: box.size,
            body: partner._part.bodyIn(Offset.zero & box.size),
            anchor: anchor,
            kick: kick,
            variant: change.variant,
            delay: change.wait,
          );
          if (!partner._motion.traits.reduceMotion &&
              !own.every((match) => match.meeting == .turned)) {
            partner._pulse.pulse(now, delay: change.wait);
          }
      }
    }
  }

  // The slot [island] leaves in, made as it first leaves: built in this frame's
  // resolve phase. A body that still leaves in it goes its way in one of no
  // island. [body] draws what leaves in the place of its glass.
  _LeaveSlot _slotOf(_GlassIslandState island, {GlassIslandBody? body}) {
    if (island._slot case final slot? when slot.motion.isActive) {
      slot.retired = true;
      island._slot = null;
    }
    final slot = island._slot ??= _newSlot(
      island.widget.glass,
      island.widget.role,
    );
    if (slot.body != body) {
      slot.body = body;
      _overDirty = true;
    }
    return slot;
  }

  _LeaveSlot _newSlot(Glass glass, GlassRole role, {bool hasGlass = true}) {
    final slot = _LeaveSlot(_motions, glass, role: role, hasGlass: hasGlass);
    _slots.add(slot);
    _overDirty = true;
    return slot;
  }

  // The body built of [union] hears its frame until the layer under the
  // islands is built without it, a frame later where its last member left as
  // a frame ended, wherever the container moves in the tree meanwhile.
  void _letGo(_UnionSlot union) {
    _motions.letGo(union.motion);
    _letGoUnions.add(union);
  }

  void _disposeLetGo() {
    for (final union in _letGoUnions) {
      union.frame.dispose();
    }
    _letGoUnions.clear();
  }

  // Content that was drawn by a union's law or on its island's own glass goes
  // on by the other's from where it was: nothing a person reads jumps or goes
  // as the glass under it changes hands.
  void _carryContents(
    _RenderIslandHost host,
    Map<_GlassIslandState, _Look> handed,
  ) {
    if (handed.isEmpty) return;
    final change = _change();
    for (final MapEntry(key: island, value: look) in handed.entries) {
      if (!_islands.contains(island)) continue;
      final box = island._rectIn(host);
      final moved = _movedBack(host, island);
      if (moved == null || box == null) continue;
      island._motion
        ..size = box.size
        ..carryContent(
          _clock.now,
          look.frame.copyWith(rect: look.frame.rect!.shift(moved)),
          carried: look.carried,
          stands: island._union == null,
          animation: change.animation?.center,
          delay: change.wait,
        );
    }
  }

  // From where [island]'s box is now to where the last frame had it: what that
  // drew in the box, by this much on, stays where it was. One that still left
  // stood there for no other, but its place is known; or null for one that had
  // none.
  Offset? _movedBack(_RenderIslandHost host, _GlassIslandState island) {
    final now = _placeIn(host, island);
    return switch ((_frame.last.places[island], now)) {
      ((:final box?, laidOut: _), (box: final to?, laidOut: _)) =>
        box.topLeft - to.topLeft,
      ((box: null, :final laidOut?), (box: _, laidOut: final to?)) =>
        laidOut.topLeft - to.topLeft,
      _ => null,
    };
  }

  // The frame's resolve: from what the last frame left and what this one was
  // asked, what each island, union, leaving body and content draws.
  void _resolve(_RenderIslandHost host) {
    _slot?.turns.settle();
    final asks = _asks;
    _asks = _Asks();
    _motionMoved = false;
    _frame.resolved = true;
    _anchor();
    _takeCarries();
    _resolveReturns(host, asks.returning);
    _resolveLeaves(host, asks);
    _resolveMoves(host);
    _resolveBirths();
    _resolveWaiting();
    _resolveStanding(host);
    _resolveTints(asks.retints);
    _resolveShapes(asks.reshapes);
    _resolveUnions(host);
    _resolveComingOut();
    _resolveGoingIn(host);
    _react(host, asks);
    _carryContents(host, asks.handed);
    _settle();
    _buildBodies();
    _restless = _stirs();
  }

  // Puts [island] in the union [key], or in none, where it was in [from].
  void _unite(
    _GlassIslandState island,
    _UnionKey? key, {
    _UnionKey? from,
  }) {
    if (from == key || _yielded) return;
    if (from != null) {
      final left = _unions[from];
      left?.members.remove(island);
      if (left != null && left.members.isEmpty && !left.leaving) {
        _unions.remove(from);
        _letGo(left);
        _underDirty = true;
      }
    }
    if (key != null) {
      final slot = _unions.putIfAbsent(key, () {
        _underDirty = true;
        return _UnionSlot(
          this,
          key.$2,
          island.widget.glass,
          body: island.widget._drawnBody,
        );
      });
      if (!slot.members.contains(island)) slot.members.add(island);
    }
    _host?.scheduleResolve();
  }

  // What the frame's change asks of the container: a change inside
  // withGlassContainerAnimation, or with no animation of its own, runs the
  // container's own animation on its variant, the one the change names
  // first; one inside withAnimation or withSpring moves the glass on that
  // animation alone; and one inside withoutAnimation cuts, as one with no
  // animation of its own does in the frame of a [WindowStep]. Under Reduce
  // Motion the container's own animation runs on its variant's reduced spring,
  // with no swell and no stagger. An island that layout moved slides as layout
  // does, on the animation of the enclosing transaction, or on the
  // container's own with none.
  _FrameChange _change() {
    if ((widget.controller?._ownsChanges ?? false) && _tookAt != _clock.now) {
      return _FrameChange(animation: null, variant: widget.variant);
    }
    if (widget.controller?._asked case (
      :final change,
      :final animation,
      unionOrigins: _,
    )) {
      if (change == null) {
        return _FrameChange(animation: null, variant: widget.variant);
      }
      if (animation == null) {
        return _changeOf(
          change,
          _moveSpringOf(change.variant ?? widget.variant),
          change._wait,
        );
      }
      return _changeOn(animation, change);
    }
    final asked = MotionTransaction.layoutValue(_changeKey);
    final given = MotionTransaction.layoutAnimation;
    if (_window.taken && asked == null && given == null) {
      return _FrameChange(animation: null, variant: widget.variant);
    }
    return _changeOf(asked, given, MotionTransaction.layoutWait(_clock));
  }

  // The change of the body of [union]: the frame's, or its own where the
  // container's controller has it apart
  // ([GlassContainerControllerInternal.animateApart]).
  _FrameChange _changeOfUnion(_UnionSlot union) =>
      switch (widget.controller?._askedApart) {
        (:final unions, :final change, :final animation)
            when unions.contains(union.id) =>
          _changeOn(animation, change),
        _ => _change(),
      };

  // The change [asked] makes on [animation].
  _FrameChange _changeOn(
    MotionAnimation animation,
    GlassContainerChange asked,
  ) {
    if (animation
        .resolve(reduceMotion: _motions.traits.reduceMotion)
        .isImmediate) {
      return _FrameChange(animation: null, variant: widget.variant);
    }
    final own = RectAnimation.all(animation);
    return _FrameChange(
      animation: own,
      moveAnimation: own,
      variant: asked.variant ?? widget.variant,
      matches: asked.matches,
      cutsUnmatchedInserts: asked.cutsUnmatchedInserts,
      wait: asked._wait,
    );
  }

  // The change [asked] makes where layout moves on [given], [wait] seconds
  // from now.
  _FrameChange _changeOf(
    GlassContainerChange? asked,
    MotionAnimation? given,
    double wait,
  ) {
    if (given
            ?.resolve(reduceMotion: _motions.traits.reduceMotion)
            .isImmediate ??
        false) {
      return _FrameChange(animation: null, variant: widget.variant);
    }
    final layout = given == null ? null : RectAnimation.all(given);
    if (asked == null && layout != null) {
      return _FrameChange(
        animation: layout,
        moveAnimation: layout,
        variant: widget.variant,
        wait: wait,
      );
    }
    final variant = asked?.variant ?? widget.variant;
    final own = RectAnimation.all(variant.spring);
    return _FrameChange(
      animation: own,
      moveAnimation: layout ?? RectAnimation.all(_moveSpringOf(variant)),
      variant: variant,
      byContainer: !_motions.traits.reduceMotion,
      matches: asked?.matches ?? true,
      cutsUnmatchedInserts: asked?.cutsUnmatchedInserts ?? false,
      wait: wait,
    );
  }

  // Each union's body over its members' boxes, as they are laid out now.
  // Where islands joined or left it, a union whose body stood before moves
  // to its new bounds on the change's animation and swells as their partner
  // (islands passport, split and merge): an island split off grows out of
  // it and pushes it, an island merged into it shrinks its own glass into
  // it, an island that came into the container with it shows its content
  // from a fifth of its size, and one that left the container shrinks its
  // content into it, with no glass of its own. A union whose members all
  // came into the container in the change comes in as one body; one whose
  // last members left it leaves as one, until its body has gone. Otherwise
  // the body follows the layout. A press on an interactive member lifts
  // the body, the members' content with it.
  void _resolveUnions(_RenderIslandHost host) {
    final was = _frame.unions;
    if (_unions.isEmpty && was.isEmpty) return;
    // What every union draws over now, before any of them is drawn: one that
    // is born beside another finds it as it will be.
    _frame.unions = {
      for (final slot in _unions.values)
        if (_standingIn(slot, host) case final members when members.isNotEmpty)
          slot: members,
    };
    final now = _clock.now;
    final wasIn = {
      for (final MapEntry(key: slot, value: members) in was.entries)
        for (final member in members.keys) member: slot,
    };
    final stood = {
      for (final slot in {...wasIn.values}) slot: slot.motion.boundsAt(now),
    };
    // The islands a change took out of the unions it left with no member.
    final freed = {
      for (final slot in stood.keys)
        if (!slot.leaving && !slot.members.any(_islands.contains))
          slot: _freedOf(slot, was),
    };
    final handed = <_UnionSlot>{};
    late final appearance = _change().variant.appearance.under(
      _motions.traits,
    );
    final gone = <_UnionKey>[];
    for (final MapEntry(key: key, value: slot) in _unions.entries) {
      final shown = _membersOf(slot);
      final previous = was[slot] ?? const {};
      if (shown.isEmpty) {
        if (slot.leaving && slot.motion.leaves) {
          slot.frame.value = _frameOf(slot, now);
          continue;
        }
        // A member that comes in the frame that ends the leave hides until
        // the one that left lets go of their identity, after the frame. One
        // that has drawn nothing for a frame goes too, however its members
        // went: the next to come would find its body standing.
        if (!slot.members.any(_islands.contains) &&
            (slot.leaving ||
                previous.isEmpty ||
                _heirsOf(slot, was).isNotEmpty)) {
          gone.add(key);
        }
        slot.frame.value = const GlassFrame(rect: Rect.zero, opacity: 0);
        continue;
      }
      final first = shown.keys.first;
      final shape = slot.shape;
      slot.shape = first.widget.shape;
      if (!_drawsAlike(first.widget.glass, slot.glass)) {
        slot.glass = first.widget.glass;
        _underDirty = true;
      }
      if (slot.body != first.widget._drawnBody) _underDirty = true;
      slot.body = first.widget._drawnBody;
      final bounds = shown.values.reduce(
        (bounds, rect) => bounds.expandToInclude(rect),
      );
      // Another first member brings its tint on the change that made it so.
      final turns = previous.isNotEmpty && previous.keys.first != first
          ? _changeOfUnion(slot)
          : null;
      // What comes to rest by now stands where it rests: a page that is covered
      // meanwhile gets no tick that would place it there.
      slot.motion
        ..advance(now)
        ..settle()
        ..tintTo(
          now,
          first._tint,
          animation: turns?.animation?.center,
          delay: turns?.wait ?? 0,
        );
      if (_shownAgain.contains(slot.id)) slot.motion.stand(now);
      final before = slot.motion.boundsAt(now);
      if (before == null) {
        _bear(
          slot,
          shown,
          bounds,
          host,
          appearance,
          origin: widget.controller?._asked?.unionOrigins[key.$2],
          gather: () => _gather(slot, shown, bounds, host, appearance, {
            for (final member in shown.keys)
              if (wasIn[member] case final union?)
                if (stood[union] case final rect?) member: (union, rect),
          }, handed),
        );
        slot.frame.value = _frameOf(slot, now);
        _liftMembers(slot, shown, now, wasIn: wasIn, was: was);
        continue;
      }
      final joined = [
        for (final member in shown.keys)
          if (!previous.containsKey(member)) member,
      ];
      final left = [
        for (final member in previous.keys)
          if (!shown.containsKey(member)) member,
      ];
      if (slot.leaving) {
        slot.leaving = false;
        final change = _changeOfUnion(slot);
        slot.motion.comeBack(
          now,
          appearance: appearance,
          goesOn: widget.controller?._turnsUnions ?? false,
          animation: change.animation,
          delay: change.wait,
        );
        if (slot.motion.frameAt(now, slot.shape).opacity <= 0) {
          _frame.comingOut.add(slot);
        }
      }
      if (shape != slot.shape) {
        final change = _changeOfUnion(slot);
        slot.motion.reshape(
          now,
          from: shape,
          to: (slot.shape, bounds.size),
          animation: change.animation?.center,
          delay: change.wait,
        );
      }
      final reshaped = joined.isNotEmpty || left.isNotEmpty;
      if (!reshaped) {
        slot.motion.resized(
          now,
          from: _boundsOf(previous.values)!,
          to: _boundsOf([
            for (final MapEntry(key: member, value: rect) in previous.entries)
              switch (_frame.along[member]) {
                (:final from, :final to) => _with(rect, from: from, to: to),
                null => rect,
              },
          ])!,
        );
      }
      final moved = !reshaped && shown.keys.any(_frame.slid.contains);
      final change = !(reshaped || moved) ? null : _changeOfUnion(slot);
      final animation = change?.animation;
      slot.motion.follow(
        now,
        bounds,
        animation: moved || _frame.taken.contains(slot)
            ? change?.moveAnimation
            : animation,
        delay: change?.wait ?? 0,
        cuts: change != null && animation == null,
      );
      if (reshaped && change != null && animation != null) {
        final split = [
          for (final island in left)
            if (_islands.contains(island) && island._union == null) island,
        ];
        final rested = _boundsOf(previous.values);
        final still =
            _samePlace(rested, bounds) &&
            _samePlace(rested, before, within: _still);
        for (final island in split) {
          _splitOff(
            island,
            before,
            animation,
            change,
            appearance,
            union: slot,
            still: still,
          );
        }
        for (final island in joined) {
          if (wasIn[island] case final union?) {
            // The body of a union the change emptied goes the same way.
            final from = stood[union];
            if (from == null ||
                union.members.any(_islands.contains) ||
                !handed.add(union)) {
              continue;
            }
            _mergeInto(
              island,
              bounds,
              animation,
              change,
              appearance,
              from: (union, from),
            );
          } else if (_hadGlass(island)) {
            _mergeInto(island, bounds, animation, change, appearance);
          } else {
            _showMember(island, shown[island]!, before, change, appearance);
          }
        }
        if (change.byContainer) {
          _asks.regrouped[slot] = (
            bounds: before,
            centers: [
              for (final island in joined) shown[island]!.center,
              for (final island in left) previous[island]!.center,
            ],
            split: [for (final island in split) previous[island]!.center],
          );
          host.scheduleResolve();
        }
      }
      slot.frame.value = _frameOf(slot, now);
      _liftMembers(slot, shown, now, wasIn: wasIn, was: was);
    }
    _shownAgain.clear();
    final lifted = {
      for (final members in _frame.unions.values) ...members.keys,
    };
    for (final island in wasIn.keys) {
      if (!lifted.contains(island)) island._dropLift();
    }
    for (final MapEntry(key: union, value: members) in freed.entries) {
      final rect = stood[union];
      if (rect == null) continue;
      if (!handed.contains(union)) {
        _dissolve(union, members, rect, host, appearance);
        continue;
      }
      // The body went on as another union's: they split off it, as off one
      // that keeps a member.
      final change = _change();
      final animation = change.animation;
      if (animation == null) continue;
      for (final island in members) {
        _splitOff(island, rect, animation, change, appearance, union: union);
      }
    }
    if (gone.isEmpty) return;
    for (final key in gone) {
      if (_unions.remove(key) case final slot?) {
        slot.members.clear();
        _letGo(slot);
      }
    }
    _underDirty = true;
  }

  // How the body of [slot] draws now.
  GlassFrame _frameOf(_UnionSlot slot, double now) => _hidden.contains(slot.id)
      ? const GlassFrame(rect: Rect.zero, opacity: 0)
      : slot.motion.frameAt(now, slot.shape);

  // A union seen for the first time, its members laid out at [bounds]. One
  // whose members all came into the container in the frame's change comes
  // in as one body, as an island does (islands passport, per-change
  // resolution: a union is one element): it grows out of the neighbour the
  // law gives its bounds, which swells and is pushed, or materializes, from
  // [origin] where the change gives one; its members' content comes in with
  // it, held as it is. One of islands that stood before gathers them
  // ([_gather]). Any other stands at once.
  void _bear(
    _UnionSlot slot,
    Map<_GlassIslandState, Rect> members,
    Rect bounds,
    _RenderIslandHost host,
    GlassIslandAppearance appearance, {
    required bool Function() gather,
    Rect? origin,
  }) {
    final now = _clock.now;
    final whole =
        _settled &&
        members.keys.every(
          (member) => !_hadGlass(member) && !member._motion.flies,
        );
    final change = whole ? _changeOfUnion(slot) : null;
    final animation = change?.animation;
    final toGlobal = host.getTransformTo(null);
    final inverse = _fromScreen(host);
    if (change == null || animation == null || inverse == null) {
      if (whole || !gather()) slot.motion.follow(now, bounds);
      return;
    }
    final first = members.keys.first;
    final global = MatrixUtils.transformRect(toGlobal, bounds);
    final (plan, neighbour) = _planInsert(
      global,
      first,
      change: change,
      own: members.keys.toSet(),
      union: slot,
      traits: _motions.traits,
    );
    slot.motion.appear(
      now,
      bounds,
      plan: switch (plan) {
        GlassIslandMatches(:final partnerEnd, :final delay) =>
          GlassIslandMatches(
            MatrixUtils.transformRect(inverse, partnerEnd),
            delay: delay,
          ),
        _ => plan,
      },
      from: origin,
      animation: animation,
      appearance: appearance,
      ride: switch (plan) {
        GlassIslandMatches(:final partner?, :final delay)
            when delay > 0 && neighbour != null =>
          _rideOf(slot, neighbour, MatrixUtils.transformRect(inverse, partner)),
        _ => null,
      },
      delay: change.wait,
    );
    if (plan is GlassIslandMatches && appearance.fadesMatches) {
      _frame.comingOut.add(slot);
    }
    final materializes = plan is GlassIslandMaterializes;
    if (!materializes && plan is! GlassIslandMatches) {
      members.keys.forEach(_takeContentBack);
      return;
    }
    final comes = materializes && origin != null
        ? origin.center - bounds.center
        : Offset.zero;
    final hold = plan is GlassIslandMatches ? plan.delay : 0.0;
    for (final MapEntry(key: member, value: rest) in members.entries) {
      if (_goesOnFromLeave(member, rest, animation.center, change.wait)) {
        continue;
      }
      member._motion
        ..size = rest.size
        ..showContent(
          now,
          from: materializes
              ? _materialized(
                  rest,
                  bounds,
                  appearance,
                ).shift(comes - rest.topLeft)
              : appearance.grownFrom(rest, rest).shift(-rest.topLeft),
          animation: animation.center,
          fades: materializes || appearance.fadesMatches,
          blur: appearance.blur,
          delay: change.wait + hold,
        );
    }
  }

  // The partners of an island at [rect] in the order the law reads them. The
  // islands of two containers of a slot have no order between them, and lie
  // over each other: there the one with the nearest center comes first.
  Iterable<Rect> _nearestFirst(Rect rect, Iterable<Rect> partners) {
    if (_tookAt != _clock.now) return partners;
    double away(Rect partner) => (partner.center - rect.center).distanceSquared;
    return partners.toList()..sort((a, b) => away(a).compareTo(away(b)));
  }

  // What [island], or a union born whole with [island] first, does as it
  // comes in at [rest], in global coordinates, in [change]: the law's plan
  // for it beside what it may grow out of, as the change has it, and the island
  // or union that is, if it still stands. The partner it grows out of hears of
  // it. [own] are the islands that come in as one.
  (GlassIslandPlan, Object?) _planInsert(
    Rect rest,
    _GlassIslandState island, {
    required _FrameChange change,
    required Set<_GlassIslandState> own,
    required MotionTraits traits,
    bool turnsBack = false,
    _UnionSlot? union,
  }) {
    final host = _host;
    final partners = _partnersBeside(own, turnsBack: turnsBack, union: union);
    final plan = change.planOf(
      GlassIslandLaw.insertion(
        rest,
        transition: island.widget.transition,
        hasId: island.widget.id != null,
        others: _nearestFirst(rest, partners.sources),
        joining: partners.joining,
        changing: partners.changing,
        spacing: widget.spacing ?? 0,
        animates: true,
        traits: traits,
        staggers: change.byContainer,
        container: host != null && host.hasSize ? host.size : Size.zero,
        variant: change.variant,
      ),
      inserted: true,
    );
    if (plan case GlassIslandMatches(:final partner?)) {
      _meet(
        plan,
        partners.owners,
        rest.center,
        liesApart(rest, partner) ? .came : .cameTouching,
        change,
      );
      final neighbour = partners.owners[partner];
      return (_fromShown(plan, partner, neighbour), neighbour);
    }
    return (plan, null);
  }

  // [plan] to grow out of [neighbour], which the law read at [partner], from
  // where that has its glass now: one still on its way out of a neighbour of
  // its own has it elsewhere, and glass that waited where it rests would show
  // beside it. So none waits in that one, nor in one whose identity flies,
  // which no [GlassIslandRide] follows. iOS ends such a way out in that frame
  // instead, with a jump of all three, which is not taken over. NEAR: nothing
  // is measured beside a flight.
  GlassIslandMatches _fromShown(
    GlassIslandMatches plan,
    Rect partner,
    Object? neighbour,
  ) {
    final shown = neighbour == null ? null : _shownRect(neighbour);
    if (shown == null || _samePlace(shown, partner, within: _still)) {
      return neighbour != null && _flies(neighbour)
          ? GlassIslandMatches(plan.partnerEnd, partner: partner)
          : plan;
    }
    return GlassIslandMatches(_carried(plan.partnerEnd, partner, shown));
  }

  // Within how much of where it rests glass stands still, in logical pixels.
  static const double _still = 0.5;

  // Where [body], an island or a union, has its glass now, before any swell,
  // on the screen: an island in the box the frame read it in last, which its
  // motion goes by, whatever box layout has given it since.
  Rect? _shownRect(Object body) {
    final host = _host;
    if (host == null || !host.attached) return null;
    final toGlobal = host.getTransformTo(null);
    switch (body) {
      case _GlassIslandState(:final _part, :final _motion, :final _participant):
        if (_participant.membership?.presented case final flown?) {
          return _part.bodyIn(flown.rect);
        }
        final box = _frame.places[body]?.box;
        if (box == null) return null;
        final placed = _motion.flies ? null : _motion.placed;
        return MatrixUtils.transformRect(
          toGlobal,
          _part.bodyIn(placed?.shift(box.topLeft) ?? box),
        );
      case _UnionSlot(:final motion):
        final bounds = motion.boundsAt(_clock.now);
        return bounds == null
            ? null
            : MatrixUtils.transformRect(toGlobal, bounds);
      default:
        return null;
    }
  }

  // Under the container's own animation the one of [owners] an island at
  // [center] grows out of, or shrinks into, by [plan] reacts to it.
  void _meet(
    GlassIslandPlan plan,
    Map<Rect, Object> owners,
    Offset center,
    _Meeting meeting,
    _FrameChange change,
  ) {
    if (plan case GlassIslandMatches(:final partner?) when change.byContainer) {
      if (owners[partner] case final owner?) {
        _matched(_Match(owner, partner, center, meeting));
      }
    }
  }

  // Where [rect] of a [body] stands while the body materializes by
  // [appearance], as it starts to come in or has gone.
  static Rect _materialized(
    Rect rect,
    Rect body,
    GlassIslandAppearance appearance,
  ) => _carried(
    rect,
    body,
    Rect.fromCenter(
      center: body.center,
      width: body.width * appearance.materializeScale(body.width, 0),
      height: body.height * appearance.materializeScale(body.height, 0),
    ),
  );

  // [rect] inside [from] moved to where it stands inside [to] as [from]
  // turns into [to].
  static Rect _carried(Rect rect, Rect from, Rect to) {
    double x(double at) => from.width > 0
        ? to.left + (at - from.left) * to.width / from.width
        : to.center.dx;
    double y(double at) => from.height > 0
        ? to.top + (at - from.top) * to.height / from.height
        : to.center.dy;
    return Rect.fromLTRB(
      x(rect.left),
      y(rect.top),
      x(rect.right),
      y(rect.bottom),
    );
  }

  // Whether [island] drew glass of its own in the last frame, in its place or
  // as it left, which goes into a union it joins.
  bool _hadGlass(_GlassIslandState island) =>
      _frame.last.had(island) || _frame.regrown.contains(island);

  // Of the members [union] was [drawn] over last, the islands a change took
  // out of it into none, which stay in the container with glass of their own.
  List<_GlassIslandState> _freedOf(_UnionSlot union, _Drawn drawn) => [
    for (final member in drawn[union]?.keys ?? const <_GlassIslandState>[])
      if (_islands.contains(member) &&
          member._union == null &&
          _frame.last.had(member))
        member,
  ];

  // Of the members [union] was [drawn] over last, those its glass goes on with
  // as the change leaves it with none: the freed ones ([_freedOf]) and those
  // that went into another union, whose body goes on from this one's
  // ([_gather], [_mergeInto]).
  List<_GlassIslandState> _heirsOf(_UnionSlot union, _Drawn drawn) => [
    ..._freedOf(union, drawn),
    for (final member in drawn[union]?.keys ?? const <_GlassIslandState>[])
      if (_islands.contains(member) && _frame.last.had(member))
        if (member._unionSlot case final next?
            when next != union && next.glass.isClear == union.glass.isClear)
          member,
  ];

  // The islands a [union] that stood at [stood] [freed] as the change left it
  // with no member each go on with the part of its body beside them, which
  // draws into their own on the frame's change: the body parts between them,
  // or goes on whole as the one island it is left to. One the body has not
  // reached yet splits off it, or goes on in the glass it still stands in
  // elsewhere; where it has reached none of the others, as layout moved them
  // all away from it, it parts as it would over them. NEAR, ours: iOS's own way
  // out of a union that is no more is not measured.
  void _dissolve(
    _UnionSlot union,
    List<_GlassIslandState> freed,
    Rect stood,
    _RenderIslandHost host,
    GlassIslandAppearance appearance,
  ) {
    final change = _change();
    final animation = change.animation;
    if (animation == null) return;
    final now = _clock.now;
    final parts = <_GlassIslandState, Rect>{};
    final heirs = <_GlassIslandState>[];
    for (final member in freed) {
      final standing = _standingOf(member)?.motion.rectAt(now);
      if (standing == null || standing.overlaps(stood)) {
        heirs.add(member);
      } else {
        _splitOff(member, stood, animation, change, appearance, union: union);
      }
    }
    if (heirs.isEmpty) return;
    final boxes = [for (final member in heirs) _frame.last.boxOf(member)!];
    final away = boxes.any((box) => box.overlaps(stood))
        ? Offset.zero
        : stood.center - _boundsOf(boxes)!.center;
    for (final (i, member) in heirs.indexed) {
      final box = boxes[i].shift(away);
      if (box.overlaps(stood)) {
        parts[member] = box;
      } else {
        _splitOff(member, stood, animation, change, appearance, union: union);
      }
    }
    final alone = parts.length == 1;
    final glass = union.motion.handOverAt(now, union.shape);
    // One island takes the body's swell over; several part it as swollen.
    final body = alone
        ? stood
        : GlassBody.of(
            union.motion.frameAt(now, union.shape),
            stood.size,
          ).drawnRect;
    for (final MapEntry(key: member, value: part) in parts.entries) {
      final rest = member._rectIn(host);
      if (rest == null) continue;
      member._landIn();
      var Rect(:left, :top, :right, :bottom) = body;
      for (final other in parts.values) {
        if (other == part) continue;
        if (other.top < part.bottom && other.bottom > part.top) {
          if (other.right <= part.left) {
            left = math.max(left, (other.right + part.left) / 2);
          } else if (other.left >= part.right) {
            right = math.min(right, (other.left + part.right) / 2);
          }
        } else if (other.bottom <= part.top) {
          top = math.max(top, (other.bottom + part.top) / 2);
        } else if (other.top >= part.bottom) {
          bottom = math.min(bottom, (other.top + part.bottom) / 2);
        }
      }
      member._motion
        ..size = rest.size
        ..growOn(
          now,
          _withStanding(
            member,
            Rect.fromLTRB(left, top, right, bottom),
          ).shift(-rest.topLeft),
          animation,
          glass: glass,
          alone: alone,
          delay: change.wait,
        );
    }
  }

  // [part] of a union's body with the glass that [member] still stands in
  // beside it ([_standingOf]), which it gives up as it goes on.
  Rect _withStanding(_GlassIslandState member, Rect part) =>
      switch (_standingOf(member)) {
        final slot? => part.expandToInclude(slot.motion.rectAt(_clock.now)),
        null => part,
      };

  // The glass [member] joined a union in, while it stands for the body that has
  // yet to come ([_LeaveSlot.holdsAt]): under Reduce Motion alone, as it fades
  // and shrinks into the union else.
  _LeaveSlot? _standingOf(_GlassIslandState member) =>
      !_motions.traits.reduceMotion
      ? null
      : _slots
            .where(
              (slot) =>
                  slot.into == member &&
                  slot.motion.isActive &&
                  (slot.motion.momentumAt(_clock.now)?.presence ?? 0) >= 0.5,
            )
            .firstOrNull;

  // Forms a union's body at [bounds] out of islands that stood in the last
  // frame, on the frame's change; false where there is nothing to move it
  // from. It goes on from the body of a union its members were in ([was], and
  // where that stood), where the change took all of that one's members and no
  // other union went on from it ([handed]); else from the glass of its first
  // member, or out of the union that one was in as an island split off does.
  // The members' own glass, and any other union that lost its members to it,
  // shrinks into it, as an island's that joins a union does, and one new to
  // the container comes in with its content. NEAR, ours: iOS's own way to such
  // a union is not measured.
  bool _gather(
    _UnionSlot slot,
    Map<_GlassIslandState, Rect> members,
    Rect bounds,
    _RenderIslandHost host,
    GlassIslandAppearance appearance,
    Map<_GlassIslandState, (_UnionSlot, Rect)> was,
    Set<_UnionSlot> handed,
  ) {
    if (!_settled) return false;
    // A member whose glass turned clear or regular takes its new body at once.
    if (was.values.any(
      (stood) => stood.$1.glass.isClear != slot.glass.isClear,
    )) {
      return false;
    }
    final change = _change();
    final animation = change.animation;
    final standing = [
      for (final member in members.keys)
        if (_frame.last.had(member)) member,
      ...members.keys.where(_frame.regrown.contains),
    ];
    if (animation == null || standing.isEmpty) return false;
    final now = _clock.now;
    // One member of each union the change emptied, for its body.
    final emptied = [
      for (final member in standing)
        if (was[member] case (final union, _)?)
          if (!union.members.any(_islands.contains) && handed.add(union))
            member,
    ];
    final first = emptied.firstOrNull ?? standing.first;
    final GlassHandOver? glass;
    final Rect from;
    if (was[first] case (final union, final stood)?) {
      final goesOn = emptied.isNotEmpty;
      glass = goesOn ? union.motion.handOverAt(now, union.shape) : null;
      from = goesOn ? stood : appearance.grownFrom(bounds, stood);
    } else {
      final box = _glassBoxOf(first, host);
      if (box == null) return false;
      glass = first._motion.handOverAt(now);
      from = first._part.bodyIn(
        first._motion.placed?.shift(box.topLeft) ?? box,
      );
    }
    if (glass == null) {
      slot.motion.appear(
        now,
        bounds,
        plan: GlassIslandMatches(from),
        animation: animation,
        appearance: appearance,
        delay: change.wait,
      );
    } else {
      slot.motion
        ..goOnFrom(
          now,
          glass,
          bounds: from,
          velocity: glass.momentum.velocity,
        )
        ..comeInFrom(
          now,
          glass,
          animation: animation.center,
          delay: change.wait,
        )
        ..turnInto(
          now,
          glass,
          shape: slot.shape,
          size: bounds.size,
          tint: first._tint,
          animation: animation.center,
          delay: change.wait,
        )
        ..follow(now, bounds, animation: animation, delay: change.wait);
    }
    for (final MapEntry(key: member, value: rest) in members.entries) {
      if (member == first) continue;
      if (was[member] case final union?) {
        if (!emptied.contains(member)) continue;
        _mergeInto(member, bounds, animation, change, appearance, from: union);
      } else if (_hadGlass(member)) {
        _mergeInto(member, bounds, animation, change, appearance);
      } else {
        _showMember(member, rest, from, change, appearance);
      }
    }
    return true;
  }

  // [island] came into the container in the change as a member of a union
  // whose body stood at [union]: it has no glass of its own, and its content
  // grows from a fifth of its size where it would grow out of the union, its
  // appearance held for the stagger under the container's own animation
  // (islands passport, timing: content scale 0.2 to 1 and blur 10 to 0). A
  // change that matches nothing materializes it in place, and one that also
  // cuts unmatched islands shows it at once.
  void _showMember(
    _GlassIslandState island,
    Rect rest,
    Rect union,
    _FrameChange change,
    GlassIslandAppearance appearance,
  ) {
    final animation = change.animation;
    if (animation == null) return;
    final host = _host;
    final grows = GlassIslandMatches(
      appearance.grownFrom(rest, union),
      partner: union,
      delay: change.byContainer && host != null
          ? change.variant.stagger(
              GlassIslandLaw.matchOffset(rest, union),
              host.size,
            )
          : 0,
    );
    final (from, hold, fades) = switch (change.planOf(grows, inserted: true)) {
      GlassIslandMatches(:final partnerEnd, :final delay) => (
        partnerEnd,
        delay,
        appearance.fadesMatches,
      ),
      GlassIslandMaterializes() => (
        _materialized(rest, rest, appearance),
        0.0,
        true,
      ),
      _ => (null, 0.0, false),
    };
    if (from == null) {
      _takeContentBack(island);
      return;
    }
    if (_goesOnFromLeave(island, rest, animation.center, change.wait)) return;
    final back = _frame.contentsBack.remove(island._identity);
    island._motion
      ..size = rest.size
      ..showContent(
        _clock.now,
        from: from.shift(-rest.topLeft),
        animation: animation.center,
        fades: fades,
        blur: appearance.blur,
        delay: back == null ? change.wait + hold : 0,
        start: back,
      );
  }

  // The image of the content that still leaves as [island], which came back:
  // the island draws that content itself from now on.
  (Rect, GlassFrame, RectVelocity)? _takeContentBack(_GlassIslandState island) {
    final now = _clock.now;
    final over = _leavingOver.takeBack(island._identity, now);
    return _leavingMembers.takeBack(island._identity, now) ?? over;
  }

  // Whether the content of [island], which came back into a union and rests at
  // [rest], goes on from where an image of it still leaves.
  bool _goesOnFromLeave(
    _GlassIslandState island,
    Rect rest,
    MotionAnimation animation,
    double delay,
  ) {
    final taken = _takeContentBack(island);
    if (taken == null) return false;
    final (box, drawn, velocity) = taken;
    island._motion
      ..size = rest.size
      ..carryContent(
        _clock.now,
        drawn.copyWith(rect: drawn.rect!.shift(box.topLeft - rest.topLeft)),
        carried: velocity,
        stands: false,
        animation: animation,
        delay: delay,
      );
    return true;
  }

  // Each member of [slot] draws its content lifted with the union's body by
  // a press on it, about the body's center. One the frame's change brought in,
  // of the unions [was] drew, goes on from how it was lifted there.
  void _liftMembers(
    _UnionSlot slot,
    Map<_GlassIslandState, Rect> members,
    double now, {
    required Map<_GlassIslandState, _UnionSlot> wasIn,
    required _Drawn was,
  }) {
    final press = slot.motion.press;
    final bounds = slot.motion.boundsAt(now);
    final center = bounds == null
        ? null
        : GlassIslandLaw.unionRect(slot.shape, bounds).center;
    final animated =
        members.keys.any((member) => wasIn[member] != slot) &&
        _change().animation != null;
    for (final MapEntry(key: member, value: rect) in members.entries) {
      // As layout has it: the glass may still be on its flight into it.
      final box = member._motion.size;
      final _Lift? lift;
      if (press.isAtRest || center == null) {
        lift = null;
      } else {
        final anchor = center - rect.topLeft + member._shownFrom;
        final GlassPressMotion(:scaleX, :scaleY, :lean) = press;
        lift = (
          box: box,
          move: anchor + lean - anchor.scale(scaleX, scaleY),
          scaleX: scaleX,
          scaleY: scaleY,
        );
      }
      final from = wasIn[member];
      if (from == slot) {
        member._liftBy(lift, box: box);
      } else if (animated && (from != null || _hadGlass(member))) {
        member._turnLift(
          lift,
          box: box,
          by: rect.topLeft - (was[from]?[member] ?? rect).topLeft,
          size: bounds?.size ?? box,
        );
      } else {
        member
          .._dropLift()
          .._liftBy(lift, box: box);
      }
    }
  }

  // [island] left the [union] whose body stood at [stood], in the container's
  // coordinates, and stays in the container: its glass grows out of the
  // union as one coming in grows out of its partner, and so waits in it first
  // only where that is [still] over the members it had.
  void _splitOff(
    _GlassIslandState island,
    Rect stood,
    RectAnimation animation,
    _FrameChange change,
    GlassIslandAppearance appearance, {
    required _UnionSlot union,
    bool still = false,
  }) {
    final host = _host;
    final box = island.context.findRenderObject();
    if (host == null || box is! RenderBox || !box.hasSize) return;
    final rest = island._rectIn(host);
    if (rest == null) return;
    island._landIn();
    final now = _clock.now;
    // The body never came: it goes on in the glass it stood in for it.
    if (_standingOf(island)?.motion case final standing?) {
      island._motion
        ..size = box.size
        ..fadeInFrom(
          now,
          animation.center,
          standing.momentumAt(now)!,
          delay: change.wait,
        )
        ..growFrom(
          now,
          standing.rectAt(now).shift(-rest.topLeft),
          animation,
          delay: change.wait,
        );
      return;
    }
    island._motion.size = box.size;
    _growOut(
      island,
      from: appearance.grownFrom(rest, stood).shift(-rest.topLeft),
      stood: stood.shift(-rest.topLeft),
      neighbour: union,
      animation: animation,
      appearance: appearance,
      wait: change.wait,
      holds: still && change.byContainer
          ? change.variant.stagger(
              GlassIslandLaw.matchOffset(rest, stood),
              host.size,
            )
          : 0,
    );
  }

  // [island] stood on its own in the last frame and joined a union whose
  // body now spans [union]: its own glass shrinks into the union, in its
  // leave slot, while its content stays with it; or the body of the union it
  // was in, which stood at [from]. Either goes from where it was drawn,
  // swollen for a neighbour of an earlier change as it may still be. A union
  // it draws nothing of ([_hidden]) has no glass to give.
  void _mergeInto(
    _GlassIslandState island,
    Rect union,
    RectAnimation animation,
    _FrameChange change,
    GlassIslandAppearance appearance, {
    (_UnionSlot, Rect)? from,
  }) {
    final now = _clock.now;
    final Rect was;
    final GlassHandOver? glass;
    if (from case (final union, final stood)?) {
      if (_hidden.contains(union.id)) return;
      final bounds = union.motion.boundsAt(now) ?? stood;
      was = GlassBody.of(
        union.motion.frameAt(now, union.shape),
        stood.size,
      ).drawnRect.shift(stood.center - bounds.center);
      glass = union.motion.handOverAt(now, union.shape);
    } else {
      final host = _host;
      final box = host == null ? null : _glassBoxOf(island, host);
      // Glass still in the neighbour it grows out of never came out of it.
      if (box == null || island._motion.holdsAt(now)) return;
      was = GlassBody.of(
        island._motion.frame,
        box.size,
      ).drawnRect.shift(box.topLeft);
      glass = island._motion.handOverAt(now);
    }
    // Glass that had gone in a neighbour has none to give as it comes back.
    if (glass != null && glass.momentum.presence <= 0) return;
    _slotOf(island, body: from?.$1.body)
      ..begin(now, into: island)
      ..motion.leave(
        now,
        from: was,
        plan: GlassIslandMatches(appearance.grownFrom(was, union)),
        shape: glass?.shape ?? island.widget.shape,
        animation: animation,
        appearance: appearance,
        tint: glass?.tint,
        momentum: glass?.momentum,
        delay: change.wait,
      );
  }

  // The box [island]'s motion still has its glass in: the one it stood in as
  // the last frame ended while its identity flies, whose flight hears of the
  // new one after the container, or as the container takes its slot; the one it
  // is laid out in otherwise.
  Rect? _glassBoxOf(_GlassIslandState island, _RenderIslandHost host) =>
      (island._motion.flies || _tookAt == _clock.now
          ? _frame.last.boxOf(island)
          : null) ??
      island._rectIn(host);

  void _restyle(_LeaveSlot slot, Glass glass) {
    if (slot.glass == glass) return;
    slot.glass = glass;
    _overDirty = true;
    _host?.scheduleResolve();
  }

  // An island has gone for good: its slot goes once nothing leaves in it.
  void _release(_LeaveSlot slot) {
    slot.retired = true;
    _dropRetired();
  }

  // A slot whose body has come to rest lets its content go, and the slot of
  // an island that has gone goes; an island leaving on its own body hides
  // it once it rests and ends its leave, which lets its presence owner let
  // it go, as does one that leaves with nothing to draw.
  void _settle() {
    final now = _clock.now;
    for (final slot in _slots) {
      if (slot.holdsAt(now)) continue;
      slot.motion.hideAtRest(now);
      if (!slot.motion.isActive) slot.showContent(null);
    }
    for (final island in _islands) {
      island._takeContentAtRest();
    }
    for (final island in _liveLeaving) {
      island._motion.hideLeaveAtRest(now);
      if (!island._motion.leaves) island._endLeave();
    }
    _dropRetired();
  }

  // [island]'s presence owner lets it go and keeps it built while it leaves:
  // it is no longer one of the container's islands, its union drops it at
  // once, and in the frame's resolve phase it leaves by the law on its own
  // body, its content live.
  void _leaveLive(_GlassIslandState island) {
    _dismiss(island);
    if (_yielded) {
      _liveLeaving.add(island);
      _host?.scheduleResolve();
      return;
    }
    // The owner moved the island to keep it, which its identity heard as a
    // departure.
    _asks.departures.removeWhere(
      (departure) => identical(departure.island, island),
    );
    _liveLeaving.add(island);
    _asks.returning.remove(island);
    _asks.leaving.add(island);
    final before = _frame.last.boxOf(island);
    if (before != null) {
      _frame.gone[island._identity] = (
        rect: Offset.zero & before.size,
        of: island,
      );
      _recordAfterFrame();
    }
    _host?.scheduleResolve();
  }

  // [island]'s presence owner takes it back while it leaves: it turns back
  // from where its leave has it in the frame's resolve phase.
  void _comeBack(_GlassIslandState island) {
    if (!_liveLeaving.remove(island)) return;
    _admit(island);
    if (_yielded) return;
    _frame.gone.remove(island._identity);
    // Its leave was over, and another in the owner's child held on to it.
    if (island._participant.away) {
      island._stepIn();
      return;
    }
    // Its union's body may have gone while the island was still leaving.
    if (island._union case final union?) {
      _unite(island, union);
      island._unionSlot = _unions[union];
    }
    if (_asks.leaving.remove(island)) return;
    _asks.returning.add(island);
    _host?.scheduleResolve();
  }

  // [island] moved with a global key and came back in the same build: what
  // its identity heard as a departure when it was taken out is none.
  void _moved(_GlassIslandState island) {
    final count = _asks.departures.length;
    _asks.departures.removeWhere(
      (departure) => identical(departure.island, island),
    );
    if (_asks.departures.length != count) _frame.gone.remove(island._identity);
  }

  void _admit(_GlassIslandState island) {
    if (_yielded) {
      if (!_waiting.add(island)) return;
      island._motion.vanish();
      island._participant.away = true;
    } else {
      if (!_islands.add(island)) return;
      _recordAfterFrame();
    }
    if (_islands.length + _waiting.length == 1) _stir();
  }

  void _dismiss(_GlassIslandState island) {
    if (!_waiting.remove(island)) {
      if (!_islands.remove(island)) return;
      _recordAfterFrame();
    }
    if (_islands.isEmpty && _waiting.isEmpty) _stir();
  }

  void _forget(_GlassIslandState island) {
    _liveLeaving.remove(island);
    _asks.leaving.remove(island);
    _asks.returning.remove(island);
  }

  // In the frame's resolve phase: each island that came back while it left
  // turns back from where its leave has it, as its box now stands. One
  // that grows again out of the neighbour it shrank into under the
  // container's own animation makes that neighbour swell and push once
  // more (islands passport, interruption).
  void _resolveReturns(
    _RenderIslandHost host,
    Set<_GlassIslandState> returning,
  ) {
    if (returning.isEmpty) return;
    final change = _change();
    final now = _clock.now;
    for (final island in returning) {
      if (!island.mounted) continue;
      final appearance = change.variant.appearance.under(
        island._motion.traits,
      );
      final moved = _movedBack(host, island) ?? Offset.zero;
      _frame.places = {..._frame.places, island: _placeIn(host, island)};
      final regrows = island._motion.comeBack(
        now,
        appearance: appearance,
        offset: moved,
        animation: change.animation,
        delay: change.wait,
      );
      if (regrows) _frame.regrown.add(island);
      if (regrows && island._motion.frame.opacity <= 0) {
        _frame.comingOut.add(island);
      }
      if (regrows && change.byContainer) _rematch(island, change);
    }
  }

  // [island] grows again out of the neighbour the law gives it now: that
  // neighbour reacts as to an island coming in.
  void _rematch(_GlassIslandState island, _FrameChange change) {
    final rest = island._restRect();
    if (rest == null) return;
    _planInsert(
      rest,
      island,
      change: change,
      own: {island},
      traits: island._motion.traits,
      turnsBack: true,
    );
  }

  // In the frame's resolve phase: each island present before and after the
  // change whose place layout moved slides from where it was drawn to its
  // new place, on the frame's move animation, with no swell (islands
  // passport: a reused island just moves). One that moved in the frame
  // before too goes along as fast as it can ([LayoutCarry]) and slides the rest
  // of the way, unless the frame has a transaction or an island came or went in
  // it: that is a change, whatever else animates. One whose identity flies is
  // moved by its flight. A carry is no move.
  void _resolveMoves(_RenderIslandHost host) {
    if (!_settled) return;
    final frame = _frame;
    final places = frame.places;
    frame.places = {
      for (final MapEntry(key: island, value: (box: _, :laidOut))
          in places.entries)
        island: (box: null, laidOut: laidOut),
      for (final island in _islands) island: _placeIn(host, island),
    };
    _FrameChange? change;
    final now = _clock.now;
    frame.along.clear();
    late final changed =
        MotionTransaction.layoutAnimation != null ||
        widget.controller?._asked != null ||
        frame.last.islands.any((island) => !_islands.contains(island)) ||
        _islands.any(
          (island) =>
              !frame.last.had(island) && frame.places[island]!.box != null,
        );
    // Layout may close up the slot of one that leaves in a later round too.
    if (_liveLeaving.isNotEmpty) _recordAfterFrame();
    for (final island in _liveLeaving) {
      if (island._motion.leaves || !_movedAsItLeaves(host, island)) continue;
      frame.places[island] = (
        box: null,
        laidOut: _placeIn(host, island).laidOut,
      );
    }
    for (final island in _islands) {
      final (:box, :laidOut) = frame.places[island]!;
      if (box == null || laidOut == null) continue;
      if (!_samePlace(frame.last.boxOf(island), box)) _recordAfterFrame();
      final was = places[island]?.laidOut;
      if (was == null) continue;
      final flies = island._motion.flies;
      final stays = _samePlace(was, laidOut);
      final along = stays
          ? laidOut
          : _goAlong(island, from: was, to: laidOut, changed: changed);
      if (places[island]?.box case final stood? when !flies) {
        frame.along[island] = (
          from: stood,
          to: _with(box, from: laidOut, to: along),
        );
      }
      if (stays) continue;
      _recordAfterFrame();
      if (flies) continue;
      island._motion.resized(now, from: was.size, to: along.size);
      if (along == laidOut) continue;
      change ??= _change();
      final animation = change.moveAnimation;
      island._motion.slide(
        now,
        from: along,
        to: laidOut,
        animation: animation,
        delay: change.wait,
      );
      frame.slid.add(island);
    }
  }

  // How far of the way [from] where layout had [island] [to] where it has it
  // now the glass goes along with it: a change that is one for sure slides it
  // all the way, a step of the window none of it.
  Rect _goAlong(
    _GlassIslandState island, {
    required Rect from,
    required Rect to,
    required bool changed,
  }) {
    final now = _clock.now;
    final last =
        _frame.moved[island] ??
        _frame.last.moving[island] ??
        LayoutCarry(at: now);
    final step = _farthest(from, to);
    final went = changed
        ? 0.0
        : island._motion.flies || _window.taken
        ? step
        : last.along(step, now);
    _frame.moved[island] = changed ? last.past(now) : last.went(went, now);
    return went == step ? to : Rect.lerp(from, to, went / step)!;
  }

  // Whether layout has [island], which leaves and is still built, elsewhere
  // than the frame read it, as its slot closes up: it goes on from there if it
  // comes back.
  bool _movedAsItLeaves(_RenderIslandHost host, _GlassIslandState island) =>
      !_samePlace(
        _placeIn(host, island).laidOut,
        _frame.places[island]?.laidOut,
      );

  void _dropRetired() {
    _slots.removeWhere((slot) {
      if (!slot.retired || slot.motion.isActive) return false;
      _motions.letGo(slot.motion);
      _overDirty = true;
      return true;
    });
  }

  @override
  void dispose() {
    _slot?.turns.leave(this);
    _route?.animation?.removeStatusListener(_routeMoved);
    for (final slot in _slots) {
      slot.showContent(null);
    }
    for (final union in _unions.values) {
      union.frame.dispose();
    }
    _disposeLetGo();
    _leavingMembers.clear();
    _leavingOver.clear();
    super.dispose();
  }

  // In the frame's resolve phase, once it has written this frame's frames:
  // a layer whose unions or slots changed is built again in this frame's
  // layout, and so are the unions' bodies when one this phase moved turns
  // apart or blurred, so a body stands, and stands where it draws, in the
  // frame that decides it. A frame the clock writes reaches a body before
  // the build, where the body places itself.
  void _buildBodies() {
    if (_under case final under?
        when _underDirty ||
            _builtUnions.any(
              (slot) => slot.builtAs != _placementOf(slot.frame.value),
            )) {
      _underDirty = false;
      under.rebuild();
    }
    if (_over case final over? when _overDirty) {
      _overDirty = false;
      over.rebuild();
    }
  }

  Widget _buildUnder() {
    _disposeLetGo();
    _builtUnions = [..._unions.values];
    for (final slot in _builtUnions) {
      slot.builtAs = _placementOf(slot.frame.value);
    }
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        for (final slot in _builtUnions)
          if (slot.body case final body?)
            Builder(
              key: ObjectKey(slot),
              builder: (context) => body.build(context, slot.frame),
            )
          else
            GlassSurface.live(
              key: ObjectKey(slot),
              frame: slot.frame,
              glass: slot.glass,
              child: const SizedBox.expand(),
            ),
        _MemberLeavesView(_leavingMembers),
      ],
    );
  }

  Widget _buildOver() => Stack(
    clipBehavior: Clip.none,
    fit: StackFit.expand,
    children: [
      for (final slot in _slots)
        if (slot.body case final body?)
          Builder(
            key: ObjectKey(slot),
            builder: (context) => body.build(context, slot.frame),
          )
        else if (slot.hasGlass)
          GlassSurface.live(
            key: ObjectKey(slot),
            frame: slot.frame,
            role: slot.role,
            glass: slot.glass,
            child: _LeavingContentImage(slot.content, slot.contentFrame),
          )
        else
          GlassClip.live(
            key: ObjectKey(slot),
            frame: slot.frame,
            child: _LeavingContentImage(
              slot.content,
              slot.contentFrame,
              body: slot.frame,
            ),
          ),
      if (_leavingOver.isActive) _MemberLeavesView(_leavingOver),
    ],
  );

  void _retint(_GlassIslandState island) {
    _asks.retints.add(island);
    _host?.scheduleResolve();
  }

  // In the frame's resolve phase, before the unions draw: each tint that
  // changed alone mixes on the change's spring, the container's where the
  // change has none, and so does the body of the union it was first of.
  void _resolveTints(Set<_GlassIslandState> retints) {
    if (retints.isEmpty) return;
    final change = _change();
    final animation = change.animation?.center;
    final now = _clock.now;
    for (final island in retints) {
      if (!island.mounted) continue;
      island._motion.tintTo(
        now,
        island._tint,
        animation: animation,
        delay: change.wait,
      );
      if (island._unionSlot case final slot?
          when _membersOf(slot).keys.firstOrNull == island) {
        slot.motion.tintTo(
          now,
          island._tint,
          animation: animation,
          delay: change.wait,
        );
      }
    }
  }

  void _reshape(_GlassIslandState island, LiquidShape shape, Size size) {
    _asks.reshapes.putIfAbsent(island, () => (shape, size));
    _host?.scheduleResolve();
  }

  // In the frame's resolve phase: an outline that changed turns on the change's
  // spring, as the size it goes with does.
  void _resolveShapes(Map<_GlassIslandState, (LiquidShape, Size)> reshapes) {
    if (reshapes.isEmpty) return;
    final change = _change();
    final animation = change.animation?.center;
    if (animation == null || animation.isImmediate) return;
    final now = _clock.now;
    for (final MapEntry(key: island, value: (from, size)) in reshapes.entries) {
      final box = island.mounted ? island._box : null;
      if (box == null || island._isMember) continue;
      island._motion.reshape(
        now,
        from: (from, size),
        size: box,
        animation: animation,
        delay: change.wait,
      );
    }
  }

  // Whether a union's body drawn in [a] looks as one in [b] once its frame
  // carries the tint ([GlassUnionMotion.tintTo]): the flat renderer rims a
  // tinted body apart from an untinted one.
  static bool _drawsAlike(Glass a, Glass b) =>
      a.isClear == b.isClear && (a.tint == null) == (b.tint == null);

  // The slot whose body still leaves as [identity] from an earlier change,
  // if any: one that left in this change leaves beside the island.
  _LeaveSlot? _leavingAs((MotionNamespace, Object) identity) {
    final now = _clock.now;
    for (final slot in _slots) {
      if (slot.identity == identity &&
          slot.hasGlass &&
          slot.startedAt < now &&
          slot.motion.isActive) {
        return slot;
      }
    }
    return null;
  }

  // What the glass of [identity] flies to its island on: it only moves there,
  // from another island or the glass of the container that had the slot, and
  // one still leaving comes back. NEAR, ours: iOS cuts glass whose id goes to
  // another view.
  RectAnimation? _flightOf((MotionNamespace, Object) identity) {
    final change = _change();
    final comesBack =
        _frame.returned.containsKey(identity) || _leavingAs(identity) != null;
    return comesBack ? change.animation : change.moveAnimation;
  }

  // Stops the body of [identity] still leaving from an earlier change, and
  // gives where it stands on screen and how it moves there, or null where it
  // does not turn back.
  (Rect, GlassIslandMomentum)? _turnBack((MotionNamespace, Object) identity) {
    if (_frame.returned.remove(identity) case final returned?) return returned;
    final ghost = _leavingAs(identity);
    if (ghost == null) return null;
    final now = _clock.now;
    final momentum = ghost.motion.momentumAt(now);
    final rect = ghost.motion.rectAt(now);
    ghost.motion.stop();
    final host = _host;
    if (momentum == null || host == null) return null;
    final toGlobal = host.getTransformTo(null);
    return (
      MatrixUtils.transformRect(toGlobal, rect),
      momentum.moving(momentum.velocity.transformed(toGlobal)),
    );
  }

  // Where the island that left was drawn, in the container and, through
  // [toGlobal], on screen.
  Rect? _drawnOf(_Departure departure) => switch (departure.inBox) {
    final rect? => rect.shift(_frame.last.boxOf(departure.island)!.topLeft),
    null => null,
  };

  Rect _shownOf(_Departure departure, Matrix4 toGlobal) =>
      switch (_drawnOf(departure)) {
        final drawn? => MatrixUtils.transformRect(toGlobal, drawn),
        null => departure.presented.rect,
      };

  void _depart(_Departure departure) {
    _asks.departures.add(departure);
    if (departure.animation != null) {
      _frame.gone[departure.identity] = switch (departure.inBox) {
        final rect? => (rect: rect, of: departure.island),
        null => (rect: departure.presented.rect, of: null),
      };
      _recordAfterFrame();
    }
    _host?.scheduleResolve();
  }

  // A participant elsewhere, such as a bar's capsule, took the identity of
  // an island that left in this frame or leaves still built: the glass
  // flies there, so the container draws none of it leaving, whichever of
  // the two resolved first. A body of the same identity from an earlier
  // frame keeps leaving.
  void _taken((MotionNamespace, Object) identity) {
    final now = _clock.now;
    _asks.departures.removeWhere((departure) => departure.identity == identity);
    for (final island in _liveLeaving) {
      if (island._identity == identity) island._motion.vanish();
    }
    _frame.gone.remove(identity);
    for (final slot in _slots) {
      if (slot.identity == identity && slot.startedAt == now) {
        slot.motion.stop();
      }
    }
    for (final union in _unions.values) {
      if (union.left case (:final at, :final identities)
          when at == now && identities.contains(identity)) {
        _frame.gone.remove((_namespace, union));
        union.motion.vanish();
      }
    }
  }

  // In the frame's resolve phase: an island that left with no island of
  // the container taking its identity leaves as the law says, in its slot,
  // or on its own body where its presence owner keeps it built. A member of
  // a union that keeps others, or leaves its body to islands that left it in
  // the same change ([_heirsOf]), leaves no glass of its own: its content
  // shrinks into theirs. The last members of a union leave as one body,
  // their content with it.
  void _resolveLeaves(_RenderIslandHost host, _Asks asks) {
    final _Asks(:departures, :leaving, :handed) = asks;
    if (departures.isEmpty && leaving.isEmpty) return;
    final now = _clock.now;
    final change = _change();
    final toGlobal = host.getTransformTo(null);
    for (final island in leaving) {
      if (island._liveDeparture(
            host,
            toGlobal,
            change.animation,
            handed[island],
          )
          case final departure?) {
        departures.add(departure);
      } else {
        island._motion.vanish();
      }
    }
    final inverse = _fromScreen(host);
    if (!_settled || inverse == null) {
      for (final departure in departures) {
        departure.live?._motion.vanish();
      }
      return;
    }
    Rect local(Rect global) => MatrixUtils.transformRect(inverse, global);
    // An island of the container that holds the identity now takes the
    // glass over, unless Prefer Cross-Fade refuses the match: then the one
    // that left still leaves.
    bool reused(_Departure departure) =>
        !_motions.traits.prefersCrossFade &&
        _islands.any((island) => island._identity == departure.identity);
    final islands = <_Departure>[];
    final contents = <_Departure>[];
    final members = <_Departure>[];
    final wholes = <_UnionSlot, List<_Departure>>{};
    // A participant elsewhere took the identity from an island that still
    // showed it, as a page's island takes a bar's capsule before the bar
    // lets the capsule go: the glass flew there, unless Prefer Cross-Fade
    // refused the match.
    bool flownAway(_Departure departure) =>
        !_motions.traits.prefersCrossFade &&
        (departure.live?._participant.membership?.hidden ?? false) &&
        !_islands.any((island) => island._identity == departure.identity);
    for (final departure in departures) {
      final union = departure.union;
      if (departure.animation == null ||
          flownAway(departure) ||
          (widget.controller?.leavesAtOnce.contains(departure.identity.$2) ??
              false)) {
        departure.live?._motion.vanish();
      } else if (departure.successor != null) {
        contents.add(departure);
      } else if (union == null) {
        islands.add(departure);
      } else if (reused(departure)) {
        departure.live?._motion.vanish();
      } else if (union.members.any(_islands.contains) ||
          _heirsOf(union, _frame.unions).isNotEmpty) {
        members.add(departure);
      } else {
        (wholes[union] ??= []).add(departure);
      }
    }
    final bodies = {
      for (final MapEntry(key: union, value: own) in wholes.entries)
        union: switch (union.motion.boundsAt(now)) {
          final bounds? => MatrixUtils.transformRect(toGlobal, bounds),
          null => _boundsOf([
            for (final departure in own) _shownOf(departure, toGlobal),
          ])!,
        },
    };
    // A member is no element of its own: an island coming in grows out of
    // the body of a union that left whole, not out of its members.
    for (final departure in [
      ...members,
      ...wholes.values.expand((own) => own),
    ]) {
      _frame.gone.remove(departure.identity);
    }
    for (final MapEntry(key: union, value: body) in bodies.entries) {
      _frame.gone[(_namespace, union)] = (rect: body, of: null);
      _recordAfterFrame();
    }
    final bodiesLeaving = <(Object, Rect)>[
      for (final departure in islands)
        if (!reused(departure)) (departure, _shownOf(departure, toGlobal)),
      for (final MapEntry(key: union, value: body) in bodies.entries)
        (union, body),
    ];
    // What stands after the change: each island of no union, and each union
    // with a member left as one body, one born in the change included.
    final survivors = <Rect, Object>{
      for (final island in _islands)
        if (island._unionSlot == null)
          if (island._restRect() case final rect?) rect: island,
    };
    for (final slot in _unions.values) {
      final bounds = _boundsOf([
        for (final member in slot.members)
          if (_islands.contains(member)) ?member._restRect(),
      ]);
      if (bounds != null) survivors[bounds] = slot;
    }
    final appearance = change.variant.appearance.under(_motions.traits);
    GlassIslandPlan removal(
      Object leaver,
      Rect presented, {
      required GlassIslandTransition transition,
      required bool hasId,
      bool reused = false,
    }) => change.planOf(
      GlassIslandLaw.removal(
        presented,
        transition: transition,
        hasId: hasId,
        others: _nearestFirst(presented, survivors.keys),
        leaving: [
          for (final (other, rect) in bodiesLeaving)
            if (!identical(other, leaver)) rect,
        ],
        spacing: widget.spacing ?? 0,
        animates: true,
        traits: _motions.traits,
        reused: reused,
        variant: change.variant,
      ),
      inserted: false,
    );
    GlassIslandPlan inside(GlassIslandPlan plan) => switch (plan) {
      GlassIslandMatches(:final partnerEnd) => GlassIslandMatches(
        local(partnerEnd),
      ),
      _ => plan,
    };
    GlassIslandMomentum? inHost(GlassIslandMomentum? momentum) =>
        momentum?.moving(momentum.velocity.transformed(inverse));
    for (final departure in contents) {
      final from = local(departure.presented.rect);
      final content = departure.content(from.size);
      if (content == null) continue;
      _newSlot(departure.glass, departure.role, hasGlass: false)
        ..retired = true
        ..begin(now, departure: departure, content: content)
        ..motion.leave(
          now,
          from: from,
          resting: departure.resting,
          plan: GlassIslandMatches(local(departure.successor!.rest)),
          shape: departure.shape,
          animation: departure.animation!,
          appearance: appearance.ofContent(content.size),
          momentum: inHost(departure.momentum),
          delay: change.wait,
        );
    }
    // Content that its glass did not carry goes where the glass goes, by
    // itself.
    void contentsBeside(_Departure departure, GlassIslandPlan plan) {
      if (departure.look == null) return;
      final rect = _memberBox(departure, host, local);
      _leaveContent(
        host,
        departure,
        rect,
        to: switch (plan) {
          GlassIslandMatches(:final partner?) => appearance.grownFrom(
            rect,
            local(partner),
          ),
          _ => _materialized(rect, rect, appearance),
        },
        animation: departure.animation!.center,
        fades: plan is! GlassIslandMatches || appearance.fadesMatches,
        blur: appearance.blur,
        delay: change.wait,
      );
    }

    for (final departure in islands) {
      final animation = departure.animation!;
      final live = departure.live;
      final momentum = inHost(departure.momentum);
      final shown = _shownOf(departure, toGlobal);
      final plan = removal(
        departure,
        shown,
        transition: departure.transition,
        hasId: departure.hasId,
        reused: reused(departure),
      );
      if (plan is GlassIslandStays || plan is GlassIslandCut) {
        live?._motion.vanish();
        continue;
      }
      _meet(plan, survivors, shown.center, .left, change);
      final island = departure.island;
      final rest = switch (_frame.last.boxOf(island)) {
        final box? when departure.holds => departure.part.bodyIn(box),
        _ => null,
      };
      // As swollen as it is for a neighbour of an earlier change.
      final from =
          rest ??
          switch (_drawnOf(departure) ?? local(shown)) {
            final drawn when island != null => departure.part.bodyIn(
              island._motion.swollen(departure.part.boxOf(drawn)),
            ),
            final drawn => drawn,
          };
      final localPlan = inside(plan);
      final box = live?._rectIn(host);
      if (live != null && box != null) {
        final part = departure.part;
        Rect inBox(Rect body) => part.boxOf(body).shift(-box.topLeft);
        live._motion.leave(
          now,
          from: inBox(from),
          plan: switch (localPlan) {
            GlassIslandMatches(:final partnerEnd) => GlassIslandMatches(
              inBox(partnerEnd),
            ),
            _ => localPlan,
          },
          animation: animation,
          appearance: appearance,
          tint: departure.tint,
          momentum: momentum?.moving(part.boxVelocity(momentum.velocity)),
          delay: change.wait,
        );
        contentsBeside(departure, plan);
        continue;
      }
      live?._motion.vanish();
      final slot = island == null
          ? (_newSlot(departure.glass, departure.role)..retired = true)
          : _slotOf(island);
      slot
        ..begin(
          now,
          departure: departure,
          content: departure.look == null ? departure.content(from.size) : null,
        )
        ..motion.leave(
          now,
          from: from,
          resting: departure.resting,
          plan: localPlan,
          shape: departure.shape,
          animation: animation,
          appearance: appearance,
          tint: departure.tint,
          momentum: momentum,
          delay: change.wait,
        );
      if (island != null) slot.motion.letGoFrom(now, island._motion.press);
      contentsBeside(departure, plan);
    }
    for (final departure in members) {
      final union = departure.union!;
      final rest = _boundsOf([
        for (final member in union.members.followedBy(
          _heirsOf(union, _frame.unions),
        ))
          if (_islands.contains(member)) ?member._restRect(),
      ]);
      final rect = _memberBox(departure, host, local);
      if (rest == null) {
        departure.live?._motion.vanish();
        continue;
      }
      _leaveContent(
        host,
        departure,
        rect,
        to: appearance.grownFrom(rect, local(rest)),
        animation: departure.animation!.center,
        fades: appearance.fadesMatches,
        blur: appearance.blur,
        delay: change.wait,
      );
    }
    for (final MapEntry(key: union, value: own) in wholes.entries) {
      final body = bodies[union]!;
      final first = own.firstWhere(
        (departure) => identical(departure.island, union.members.firstOrNull),
        orElse: () => own.first,
      );
      final plan = removal(
        union,
        body,
        transition: first.transition,
        hasId: first.hasId,
      );
      final animation = first.animation!;
      final localPlan = inside(plan);
      final bounds = local(body);
      union
        ..leaving = true
        ..left = (
          at: now,
          identities: {for (final departure in own) departure.identity},
        )
        ..motion.leave(
          now,
          plan: localPlan,
          animation: animation,
          appearance: appearance,
          delay: change.wait,
        );
      if (localPlan is! GlassIslandMatches &&
          localPlan is! GlassIslandMaterializes) {
        for (final departure in own) {
          departure.live?._motion.vanish();
        }
        continue;
      }
      _meet(plan, survivors, body.center, .left, change);
      final end = switch (localPlan) {
        GlassIslandMatches(:final partnerEnd) => partnerEnd,
        _ => _materialized(bounds, bounds, appearance),
      };
      for (final departure in own) {
        final rect = _memberBox(departure, host, local);
        _leaveContent(
          host,
          departure,
          rect,
          to: _carried(rect, bounds, end),
          animation: animation.center,
          fades:
              localPlan is GlassIslandMaterializes || appearance.fadesMatches,
          blur: appearance.blur,
          delay: change.wait,
        );
      }
    }
  }

  // Where the box of the member [departure] left stood, in the container's
  // coordinates through [local] from the screen's.
  Rect _memberBox(
    _Departure departure,
    _RenderIslandHost host,
    Rect Function(Rect global) local,
  ) =>
      _frame.last.boxOf(departure.island) ??
      departure.live?._rectIn(host) ??
      local(departure.presented.rect);

  // The content of an island that left from the box [rect], which no glass of
  // its own carries, shrinks into [to] from where it was drawn, both in the
  // container's coordinates: live where its presence owner keeps it built, from
  // an image of it otherwise.
  void _leaveContent(
    _RenderIslandHost host,
    _Departure departure,
    Rect rect, {
    required Rect to,
    required MotionAnimation animation,
    required bool fades,
    required double blur,
    double delay = 0,
  }) {
    final now = _clock.now;
    final inBox = to.shift(-rect.topLeft);
    final live = departure.live;
    final (:frame, :carried) =
        departure.look ??
        (
          frame: GlassFrame(rect: Offset.zero & rect.size),
          carried: RectVelocity.zero,
        );
    if (live != null && !live._out) {
      final by = switch (live._rectIn(host)) {
        final box? => rect.topLeft - box.topLeft,
        null => Offset.zero,
      };
      live._motion
        ..size = rect.size
        ..takeContentAway(
          now,
          to: inBox.shift(by),
          drawn: frame.copyWith(rect: frame.rect!.shift(by)),
          carried: carried,
          animation: animation,
          fades: fades,
          blur: blur,
          delay: delay,
        );
      return;
    }
    final content = departure.content(rect.size);
    if (content == null) return;
    final over = departure.union == null;
    if (over) _overDirty = true;
    (over ? _leavingOver : _leavingMembers).leave(
      content.image,
      rect,
      now,
      to: inBox,
      drawn: frame,
      of: departure.island?._motion,
      id: departure.identity,
      carried: carried,
      animation: animation,
      fades: fades,
      blur: blur,
      delay: delay,
    );
  }

  @override
  Widget build(BuildContext context) {
    _outerItem = MotionLayout.maybeItemOf(context);
    final slot = _slot;
    final body = MotionScope(
      key: _bodyKey,
      motion: _motions,
      child: GlassGroup(
        spacing: widget.spacing,
        child: MotionNamespaceScope(
          namespace: _namespace,
          child: _ContainerScope(
            state: this,
            variant: widget.variant,
            child: _IslandHost(
              state: this,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: _Bodies(state: this, over: false),
                    ),
                  ),
                  widget.child,
                  Positioned.fill(
                    child: IgnorePointer(
                      child: _Bodies(state: this, over: true),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (slot == null || !slot.isOfPage) return body;
    return SlotStand(
      key: _standKey,
      turns: slot.turns,
      route: _route,
      child: RepaintBoundary(child: body),
    );
  }
}

class const _ContainerScope({
  required final _GlassContainerState state,
  // The islands fly their identities on its match policy.
  required final GlassContainerVariant variant,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_ContainerScope oldWidget) =>
      !identical(state, oldWidget.state) || variant != oldWidget.variant;
}

class const _IslandHost({
  required final _GlassContainerState state,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderIslandHost(state)..following = followsMotion(context);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderIslandHost renderObject,
  ) {
    renderObject.following = followsMotion(context);
  }
}

class _RenderIslandHost(final _GlassContainerState _state)
    extends RenderProxyBox
    with MotionResolveHost, RenderMotionFollowMixin {
  this {
    motionFollow.hear([(_state._stepped, _resolveInFrame)]);
  }

  // A union's body that its motion alone moves, as a press lifts it, is
  // placed by the resolve of the frame it moves in, on any clock.
  void _resolveInFrame() {
    _state._motionMoved = true;
    owner?.requestVisualUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _state
      .._host = this
      .._stir();
  }

  @override
  void detach() {
    if (identical(_state._host, this)) {
      _state
        .._host = null
        .._stir();
    }
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    _state._laidOut();
  }

  // In each round that may move one of its islands or bodies, or let an
  // island leaving on its own glass go.
  @override
  bool get resolvesEveryFrame => _state._wantsResolve(this);

  @override
  void resolve() {
    if (kDebugMode) debugIslandResolves++;
    _state._resolve(this);
  }

  @override
  void didResolve() => _state._markLateMoves(this);
}

/// One layer of a container's bodies, built in layout from the container's
/// state: in its first layout, then only when the container's resolve phase
/// asks for it ([_RenderBodies.rebuild]).
class const _Bodies({
  required final _GlassContainerState state,
  // The leave slots over the islands, or the unions' bodies under them.
  required final bool over,
}) extends AbstractLayoutBuilder<int> {
  @override
  Widget Function(BuildContext context, int revision) get builder =>
      (context, _) => over ? state._buildOver() : state._buildUnder();

  @override
  bool updateShouldRebuild(_Bodies oldWidget) => false;

  @override
  _RenderBodies createRenderObject(BuildContext context) =>
      _RenderBodies(state, over: over);
}

/// Lays out a layer of bodies over the container's box. It answers as the
/// overlay it is, whatever it holds: dry, its size is the constraints', it
/// has no baseline and no intrinsic size.
class _RenderBodies(
  final _GlassContainerState _state, {
  required final bool over,
}) extends RenderBox
    with
        RenderObjectWithChildMixin<RenderBox>,
        RenderObjectWithLayoutCallbackMixin,
        RenderAbstractLayoutBuilderMixin<int, RenderBox> {
  int _revision = 0;

  /// Builds the layer again in the next layout.
  void rebuild() {
    _revision++;
    scheduleLayoutCallback();
  }

  @override
  int get layoutInfo => _revision;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    if (over) {
      _state._over = this;
    } else {
      _state._under = this;
    }
  }

  @override
  void detach() {
    if (identical(_state._over, this)) _state._over = null;
    if (identical(_state._under, this)) _state._under = null;
    super.detach();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => null;

  @override
  void performLayout() {
    runLayoutCallback();
    child?.layout(constraints);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child case final child?) context.paintChild(child, offset);
  }
}

/// Paints the contents of union members that left with no presence owner,
/// each from its image where its motion has it.
class const _MemberLeavesView(
  final GlassMemberLeavesMotion<ui.Image> motion,
) extends LeafRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMemberLeaves(motion)..following = followsMotion(context);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMemberLeaves renderObject,
  ) {
    renderObject.following = followsMotion(context);
  }
}

class _RenderMemberLeaves(GlassMemberLeavesMotion<ui.Image> motion)
    extends RenderBox
    with RenderMotionFollowMixin {
  this {
    motionFollow.hear([(_drawn, markNeedsPaint)]);
  }

  final MotionSelection<List<(ui.Image, Rect, GlassFrame)>> _drawn = motion
      .select((motion) => motion.drawn, equals: listEquals);

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final (image, rect, frame) in _drawn.value) {
      if (frame.drawnOpacity <= 0) continue;
      // Asked for only here: a canvas asked for records a picture.
      _paintImageIn(
        context.canvas,
        rect.shift(offset),
        image,
        frame,
        opacity: frame.drawnOpacity,
        layered: true,
      );
    }
  }
}

// Paints [image], drawn over [box], where [frame] has it: moved and blurred by
// it, at [opacity]; in a layer of its own while it needs one, or [layered] as
// what fades from its first frame to its last.
void _paintImageIn(
  Canvas canvas,
  Rect box,
  ui.Image image,
  GlassFrame frame, {
  required double opacity,
  bool layered = false,
}) {
  final toBox = GlassBody.of(frame, box.size).childToBox;
  final blur = GlassFrame.visibleBlur(frame.contentBlur);
  void paint(Rect rect) =>
      paintImage(canvas: canvas, rect: rect, image: image, fit: BoxFit.fill);
  final inLayer = layered || blur > 0 || opacity < 1;
  if (toBox == null && !inLayer) return paint(box);
  canvas
    ..save()
    ..translate(box.left, box.top);
  if (toBox != null) canvas.transform(toBox.storage);
  if (inLayer) {
    final layer = Paint()..color = Color.fromRGBO(0, 0, 0, opacity);
    if (blur > 0) layer.imageFilter = GlassContentLayers.blurOf(blur);
    canvas.saveLayer(null, layer);
  }
  paint(Offset.zero & box.size);
  if (inLayer) canvas.restore();
  canvas.restore();
}

/// Paints a leaving island's content where it drew, placed in that rect by
/// [frame].
class const _LeavingContentImage(
  final ValueListenable<_LeavingContent?> content,
  final ValueListenable<GlassFrame> frame, {
  // The body it lies on where that is another island's glass, which places it
  // and by whose presence it shows; null where the body does both itself.
  final ValueListenable<GlassFrame>? body,
}) extends LeafRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLeavingContent(content, frame, body);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLeavingContent renderObject,
  ) => renderObject.draw(content, frame, body);
}

class _RenderLeavingContent(
  var ValueListenable<_LeavingContent?> _content,
  var ValueListenable<GlassFrame> _frame,
  var ValueListenable<GlassFrame>? _body,
) extends RenderBox with RenderMotionFollowMixin {
  this {
    _hear();
  }

  void _hear() => motionFollow.hear([
    (_content, markNeedsPaint),
    (_frame, markNeedsPaint),
    if (_body case final body?) (body, markNeedsPaint),
  ]);

  void draw(
    ValueListenable<_LeavingContent?> content,
    ValueListenable<GlassFrame> frame,
    ValueListenable<GlassFrame>? body,
  ) {
    if (identical(content, _content) &&
        identical(frame, _frame) &&
        identical(body, _body)) {
      return;
    }
    _content = content;
    _frame = frame;
    _body = body;
    _hear();
    markNeedsPaint();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void paint(PaintingContext context, Offset offset) {
    final content = _content.value;
    if (content == null) return;
    final body = _body?.value;
    final frame = _frame.value;
    final opacity = (body?.drawnOpacity ?? 1) * frame.drawnOpacity;
    if (opacity <= 0) return;
    // A glass body centers its child on itself, wherever it stands.
    final box = switch (body?.rect) {
      final rect? => Rect.fromCenter(
        center: rect.shift(offset).center,
        width: content.size.width,
        height: content.size.height,
      ),
      null => Alignment.center.inscribe(content.size, offset & size),
    };
    _paintImageIn(
      context.canvas,
      box,
      content.image,
      frame,
      opacity: opacity,
    );
  }
}

/// How many images of leaving content islands have taken: a test's check
/// that an island its presence owner keeps built leaves with its content
/// live.
int debugGlassIslandSnapshots = 0;

/// A glass body with an identity: in a [GlassContainer] it fuses with its
/// neighbours, and when it comes, goes or takes the identity from another
/// island its glass morphs instead of cutting.
///
/// UIKit: a `UIVisualEffectView` with a `UIGlassEffect` in a
/// `UIGlassContainerEffect`. SwiftUI: `glassEffect(_:in:)` with
/// `glassEffectID(_:in:)` and `glassEffectTransition(_:)`.
///
/// When an island with the same [id] leaves in the build this one comes
/// in, the glass flies from where that one was to here, shape and size
/// included, and this island's content rides it there, clipped to the
/// glass, as it rides a slide; the content of the island that left
/// disappears at once. Content that should stay at its own place while the
/// glass comes to it and goes, as a message field, is not carried
/// ([carriesChild]); content that should show wherever the glass is, as a
/// chip's label under a selection pill, is drawn over the island rather than
/// as its [child]. An island that comes or goes alone follows [transition],
/// and one that layout moves slides as its [GlassContainer] says.
///
/// Inside a [MotionLayout] item, or a [SliverMotionList] row, within its
/// container the island draws the item itself ([MotionLayout.adoptItemOf]):
/// its own slides, entries and leaves stand in for the layout's, so what
/// else that item draws beside the island moves as layout puts it. As the
/// layout lets the item go and keeps it built, the island leaves by
/// [GlassIslandLaw] on its own glass, its content live, holding the item's
/// leave ([MotionLayout.holdLeaveOf]) until its own ends, on its own
/// spring, however soon the layout's would; it turns back if the layout
/// takes the item back before it has gone.
///
/// An [interactive] island lifts under a touch as
/// `GlassSurface.interactive` does, in place, through a flight and while it
/// materializes, and alone, its neighbours unmoved; a member of a [union]
/// lifts the union's whole body. A [controller] lets any region of the app's
/// feed that press, and reads where the body stands.
///
/// Fidelity. iOS 27.2 cuts where one id moves from one view to another
/// (islands passport): the glass and the content stand at the new place at
/// once. The flight is this package's. The glass keeps this island's
/// [shape] through it, its corners following the size rather than turning
/// from the other island's.
class const GlassIsland._({
  /// The content drawn over the glass.
  required final Widget child,

  /// The identity the island morphs by, equal by `==`, or null for none.
  final Object? id,

  /// The space of [id], or null for the container's.
  final MotionNamespace? namespace,

  /// The union the island joins, equal by `==` in its container, or null for
  /// none: the islands of one union draw one glass body over their bounding
  /// box ([GlassIslandLaw.unionRect]), however far apart, in the shape, corner
  /// curve and glass of the union's first island, and each draws only its
  /// content. The first island is the earliest to join; a clear and a regular
  /// island are never one union.
  ///
  /// [namespace] is that of [id] alone: an island whose identity flies to
  /// another container is in one union with its neighbours that have ids of
  /// the container's own. Unions under a [MotionNamespaceScope] inside the
  /// container are apart from those around it.
  ///
  /// A touch on an [interactive] member lifts the union's whole body, as a
  /// press on a glass surface of the body's size does, the members' content
  /// with it, as a bar's capsule lifts; an island of no union lifts alone,
  /// its neighbours unmoved (as observed on iOS 27: a press on one
  /// button of a capsule lifts the capsule, and a button in a capsule of
  /// its own lifts alone; the islands passport's "a press changes only the
  /// pressed member" is about separate islands).
  ///
  /// SwiftUI: `glassEffectUnion(id:namespace:)`.
  final Object? union,

  /// The outline of the glass.
  final LiquidShape shape = LiquidShape.capsule,

  /// The glass it is made of.
  final Glass glass = const Glass.regular(),

  /// How the island comes and goes when no island hands it its identity.
  final GlassIslandTransition transition = GlassIslandTransition.matched,

  /// Whether a touch lifts the glass: it grows, stretches and leans after a
  /// finger and glows under it, and the content takes the touch.
  ///
  /// Put what answers a tap, such as a [GestureDetector], inside [child]: one
  /// around the island never hears it.
  ///
  /// SwiftUI: `.glassEffect(.regular.interactive())`.
  final bool interactive = false,

  /// Drives the island's press from outside and reads where its body
  /// stands, or null for the island's own.
  ///
  /// The press of a body with a [frame] of its own is in that frame: the
  /// controller only reads such an island.
  final GlassIslandController? controller,

  /// The body of a [GlassIsland.live] as its owner moves it, in the island's
  /// box: a control's, whose press, drag or size is a motion of its own; null
  /// in the other islands, whose body fills the box.
  ///
  /// The island comes, goes and slides with that body as it stands: it grows
  /// out of a neighbour into it, and shrinks from it.
  final MotionSelection<GlassFrame>? frame,

  /// What the body is, as `GlassSurface.role` has it.
  final GlassRole role = GlassRole.control,

  /// The states the body of a control shows, as
  /// `GlassSurface.statesListenable` has them, or null for none.
  final ValueListenable<Set<WidgetState>>? statesListenable,

  /// Whether the glass carries [child] as it moves, as a button's label
  /// rides its glass, kept at the center of it.
  ///
  /// False leaves [child] where it is laid out, for a page of text or a
  /// message field that grows by a line: the glass uncovers it as it grows
  /// and covers it as it shrinks, and [child] fades in and out with the
  /// glass, and blurs as a carried one does while another island grows out of
  /// this one or shrinks into it. On a body with a [frame] of its own, [child]
  /// lies over the body whole, as the items of a selector that move by
  /// themselves. An island of a [union] always carries its child.
  final bool carriesChild = true,

  // What draws the one body of the island's [union] in the place of its glass
  // ([GlassIslandInternal.drawn]), or null for the glass.
  final GlassIslandBody? _drawnBody,
  super.key,
}) extends StatefulWidget {
  /// Draws [child] on a glass island.
  const GlassIsland({
    required Widget child,
    Object? id,
    MotionNamespace? namespace,
    Object? union,
    LiquidShape shape = LiquidShape.capsule,
    Glass glass = const Glass.regular(),
    GlassIslandTransition transition = GlassIslandTransition.matched,
    bool interactive = false,
    bool carriesChild = true,
    GlassIslandController? controller,
    Key? key,
  }) : this._(
         child: child,
         id: id,
         namespace: namespace,
         union: union,
         shape: shape,
         glass: glass,
         transition: transition,
         interactive: interactive,
         carriesChild: carriesChild,
         controller: controller,
         key: key,
       );

  /// Draws [child] on the glass body of a control, which follows [frame], as
  /// an island: at rest it is the `GlassSurface.live` the control would draw.
  ///
  /// ```dart
  /// RawGlassButton(
  ///   onPressed: compose,
  ///   semanticLabel: 'Compose',
  ///   builder: (context, details) => GlassIsland.live(
  ///     id: #compose,
  ///     frame: details.body,
  ///     statesListenable: details.statesListenable,
  ///     child: details.label,
  ///   ),
  ///   child: const Icon(CupertinoIcons.square_pencil),
  /// )
  /// ```
  ///
  /// While the island comes, goes or slides, its glass is not where [frame] has
  /// it: a panel that takes the [id] of a bar's line grows from that line into
  /// its own frame. [GlassIslandController.frame] of [controller] is the glass
  /// as it is drawn, for what rides it all the way.
  const GlassIsland.live({
    required MotionSelection<GlassFrame> frame,
    required Widget child,
    Object? id,
    MotionNamespace? namespace,
    GlassRole role = GlassRole.control,
    Glass glass = const Glass.regular(),
    ValueListenable<Set<WidgetState>>? statesListenable,
    bool carriesChild = true,
    GlassIslandController? controller,
    GlassIslandTransition transition = GlassIslandTransition.matched,
    Key? key,
  }) : this._(
         frame: frame,
         child: child,
         id: id,
         namespace: namespace,
         role: role,
         glass: glass,
         statesListenable: statesListenable,
         carriesChild: carriesChild,
         controller: controller,
         transition: transition,
         key: key,
       );

  @override
  State<GlassIsland> createState() => _GlassIslandState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<Object>('id', id, defaultValue: null))
      ..add(
        DiagnosticsProperty<MotionNamespace>(
          'namespace',
          namespace,
          defaultValue: null,
        ),
      )
      ..add(DiagnosticsProperty<Object>('union', union, defaultValue: null))
      ..add(
        DiagnosticsProperty<LiquidShape>(
          'shape',
          shape,
          defaultValue: LiquidShape.capsule,
        ),
      )
      ..add(
        DiagnosticsProperty<Glass>(
          'glass',
          glass,
          defaultValue: const Glass.regular(),
        ),
      )
      ..add(
        EnumProperty<GlassIslandTransition>(
          'transition',
          transition,
          defaultValue: GlassIslandTransition.matched,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'interactive',
          interactive,
          defaultValue: false,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassIslandController>(
          'controller',
          controller,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<MotionSelection<GlassFrame>>(
          'frame',
          frame,
          defaultValue: null,
        ),
      )
      ..add(
        EnumProperty<GlassRole>('role', role, defaultValue: GlassRole.control),
      )
      ..add(
        DiagnosticsProperty<ValueListenable<Set<WidgetState>>>(
          'statesListenable',
          statesListenable,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'carriesChild',
          carriesChild,
          defaultValue: true,
        ),
      );
  }
}

/// What draws the body of a union's islands in the place of its glass.
///
/// The container moves it as it moves the glass: it comes, goes, slides,
/// stretches and lifts by the same frames. It is no glass of the container, so
/// it runs together with no neighbour.
///
/// A container builds the body again where this differs by `==`.
@internal
@immutable
abstract class const GlassIslandBody() {
  /// Builds what draws the body at [frame], in the box it is laid out in: the
  /// container's.
  Widget build(BuildContext context, ValueListenable<GlassFrame> frame);
}

/// Islands whose body their owner draws.
@internal
extension GlassIslandInternal on GlassIsland {
  /// An island of the [union] whose body [body] draws, or glass for null.
  static GlassIsland drawn({
    required GlassIslandBody? body,
    required Widget child,
    required Object id,
    required MotionNamespace? namespace,
    required Object union,
    required LiquidShape shape,
    required Glass glass,
    required GlassIslandController controller,
  }) => GlassIsland._(
    id: id,
    namespace: namespace,
    union: union,
    shape: shape,
    glass: glass,
    controller: controller,
    drawnBody: body,
    child: child,
  );
}

class _GlassIslandState() extends State<GlassIsland> {
  late final MotionClock _clock = MotionClockScope.of(context);
  late final _motion = GlassIslandMotion(shape: widget.shape, clock: _clock);
  late final MotionSelection<GlassFrame> _frame = _motion.select(
    (motion) => motion.frame,
  );
  // The blur over the content while the island pulses for a neighbour that
  // grows out of it or shrinks into it, and the frame it draws with.
  late final _pulse = GlassIslandPulseBlur(clock: _clock);
  late final MotionSelection<double> _pulseBlur = _pulse.select(
    (pulse) => pulse.blur,
  );
  late final MotionSelection<GlassFrame> _drawn = MotionSelection(() {
    final frame = _frame.value;
    final blur = _pulseBlur.value;
    final own = blur > 0 ? frame.copyWith(contentBlur: blur) : frame;
    final body = _driver.value?.value;
    if (body == null) return own;
    final container = _container?.widget.controller;
    return _drive(
      body,
      own,
      _motion.size,
      shape: _motion.turningShape,
      apart: (container?._ownsChanges ?? false) && own.rect == null,
    );
  }, clock: _clock);
  // [GlassIsland.frame], as last built.
  late final _driver = MotionSignal(widget.frame, clock: _clock);
  // Where content that its owner's body does not carry draws, as the island
  // comes, goes or slides.
  late final MotionSelection<GlassFrame> _overFrame = MotionSelection(() {
    final frame = _frame.value;
    final content = _bodyContent.value;
    return GlassFrame(
      shape: frame.shape,
      rect: frame.rect,
      scaleX: frame.scaleX * content.scaleX,
      scaleY: frame.scaleY * content.scaleY,
      opacity: frame.opacity * content.opacity,
      contentBlur: frame.blur + content.contentBlur + _pulseBlur.value,
    );
  }, clock: _clock);

  // Content that stands where it is laid out while the glass uncovers it.
  late final MotionSelection<GlassFrame> _standing = MotionSelection(() {
    final frame = _frame.value;
    final content = _bodyContent.value;
    return GlassFrame(
      shape: frame.shape,
      opacity: frame.opacity * content.opacity,
      contentBlur: frame.blur + content.contentBlur + _pulseBlur.value,
    );
  }, clock: _clock);

  // [body], as its owner moves it in a box of [size], where the island has it
  // by [frame].
  static GlassFrame _drive(
    GlassFrame body,
    GlassFrame frame,
    Size size, {
    required LiquidShape? shape,
    required bool apart,
  }) {
    final box = Offset.zero & size;
    final rect = frame.rect;
    return body.copyWith(
      shape: shape,
      rect: rect == null || size.isEmpty
          ? null
          : _GlassContainerState._carried(body.rect ?? box, box, rect),
      scaleX: body.scaleX * frame.scaleX,
      scaleY: body.scaleY * frame.scaleY,
      tint: frame.tint,
      opacity: body.opacity * frame.opacity,
      apart: apart || body.apart || frame.apart,
      blur: body.blur + frame.blur,
      contentBlur: body.contentBlur + frame.contentBlur,
    );
  }

  // The part of the island's box its body takes.
  GlassBodyPart get _part {
    final frame = widget.frame?.value;
    final size = _motion.size;
    if (frame == null || size.isEmpty) return GlassBodyPart.whole;
    return GlassBodyPart.of(GlassBody.of(frame, size).drawnRect, size);
  }

  // Where a member of a union draws its content, lifted with the union's
  // body by a press on it.
  late final MotionSelection<GlassFrame> _contentFrame = _motion.select(
    (motion) => motion.contentFrame,
  );
  // Where the island draws its content on its own body.
  late final MotionSelection<GlassFrame> _bodyContent = _motion.select(
    (motion) => motion.bodyContent,
  );
  // Where the island draws content that stands while its own body grows.
  late final MotionSelection<GlassFrame> _standingContent = _motion.select(
    (motion) => motion.standingContent,
  );
  // How the press on the union's body lifts the island, and how far that was
  // from how it was lifted before a change took it into the union.
  late final _unionLift = MotionSignal<_Lift?>(null, clock: _clock);
  late final _lost = MotionSignal<_Lift?>(null, clock: _clock);
  late final MotionSelection<double> _lostLeft = _motion.select(
    (motion) => motion.lostLift.left,
  );
  late final MotionSelection<_Lift?> _lift = MotionSelection(() {
    final lift = _unionLift.value;
    final lost = _lost.value;
    final left = _lostLeft.value;
    if (lost == null || left == 0) return lift;
    return (
      box: lift?.box ?? lost.box,
      move: (lift?.move ?? Offset.zero) + lost.move * left,
      scaleX: (lift?.scaleX ?? 1) + lost.scaleX * left,
      scaleY: (lift?.scaleY ?? 1) + lost.scaleY * left,
    );
  }, clock: _clock);
  // The lift as the controller publishes it: the map of the island's box.
  late final MotionSelection<Matrix4?> _liftMap = MotionSelection(
    () => switch (_lift.value) {
      null => null,
      (:final move, :final scaleX, :final scaleY, box: _) =>
        Matrix4.translationValues(
          move.dx,
          move.dy,
          0,
        )..scaleByDouble(scaleX, scaleY, 1, 1),
    },
    clock: _clock,
  );
  late final MotionSelection<GlassFrame> _memberFrame = MotionSelection(() {
    final frame = _contentFrame.value;
    final lift = _lift.value;
    if (lift == null) return frame;
    final rect = frame.rect ?? Offset.zero & lift.box;
    return frame.copyWith(
      rect: Rect.fromCenter(
        center: rect.center.scale(lift.scaleX, lift.scaleY) + lift.move,
        width: rect.width,
        height: rect.height,
      ),
      scaleX: frame.scaleX * lift.scaleX,
      scaleY: frame.scaleY * lift.scaleY,
    );
  }, clock: _clock);
  // The frame as the controller publishes it.
  late final MotionSelection<GlassFrame> _shown = MotionSelection(
    () => _isMember ? _memberFrame.value : _drawn.value,
    clock: _clock,
  );
  GlassIslandController? _ownController;
  GlassIslandController get _controller =>
      widget.controller ?? (_ownController ??= GlassIslandController());
  late var _follow = [FollowInteraction(_controller.press)];
  late final _ownPress = _BodyPress(_motion.press, _place);

  // The press on the union lifts the island by [lift] in its [box], and what is
  // left of the lift before that is in the same box, whatever layout made of it
  // since.
  void _liftBy(_Lift? lift, {required Size box}) {
    if (_lost.value case final lost? when lost.box != box) {
      final (:move, :scaleX, :scaleY, box: _) = lost;
      _lost.write(
        _clock.now,
        (box: box, move: move, scaleX: scaleX, scaleY: scaleY),
      );
    }
    if (lift == _unionLift.value) return;
    _unionLift.write(_clock.now, lift);
  }

  // The union the island came into lifts it by [lift] in its [box]: its content
  // goes on from how it was lifted before, in the union it was in, its box [by]
  // away from there. The press is on a body of [size].
  void _turnLift(
    _Lift? lift, {
    required Size box,
    required Offset by,
    required Size size,
  }) {
    final was = _lift.value;
    if (was != null || lift != null) {
      final (:move, :scaleX, :scaleY, box: _) =
          was ?? (box: box, move: Offset.zero, scaleX: 1.0, scaleY: 1.0);
      final lost = (
        box: box,
        move:
            move +
            by.scale(scaleX - 1, scaleY - 1) -
            (lift?.move ?? Offset.zero),
        scaleX: scaleX - (lift?.scaleX ?? 1),
        scaleY: scaleY - (lift?.scaleY ?? 1),
      );
      _lost.write(_clock.now, lost);
      _motion.lostLift.lose(
        _clock.now,
        size,
        reach: math.max(
          lost.move.dx.abs() + lost.scaleX.abs() * box.width,
          lost.move.dy.abs() + lost.scaleY.abs() * box.height,
        ),
      );
    }
    _liftBy(lift, box: box);
  }

  // The island is in no union: its glass, and its content with it, go on from
  // where they were drawn.
  void _dropLift() {
    if (_lost.value != null) _lost.write(_clock.now, null);
    _liftBy(null, box: Size.zero);
  }

  // The press of the body the island draws, or null where the body's owner
  // moves it with its press.
  _BodyPress? get _bodyPress => widget.frame != null
      ? null
      : _container?._drawingUnion(this)?.press ?? _ownPress;

  // From the screen into the island's box, and the box's size.
  (Matrix4, Size)? _place() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final toBox = _fromScreen(box);
    return toBox == null ? null : (toBox, box.size);
  }

  // Whether the island is out of the tree, though its element lives on until
  // the frame's end.
  bool _out = false;

  Rect? _bodyRect() {
    if (_out) return null;
    if (_container?._drawingUnion(this) case final slot?) {
      return slot.bodyRect();
    }
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return MatrixUtils.transformRect(
      box.getTransformTo(null),
      GlassBody.of(_drawn.value, box.size).drawnRect,
    );
  }

  _GlassContainerState? _container;
  _LeaveSlot? _slot;
  late (MotionNamespace, Object) _identity;
  _UnionKey? _union;

  // Glass of one kind joins a union: a clear island and a regular one under
  // one union id are two unions. An island's own namespace is where its
  // identity is known, which says nothing of the body it is part of.
  _UnionKey? _unionNow() => switch (widget.union) {
    final union? => (
      MotionNamespaceScope.of(context),
      union,
      widget.glass.isClear,
    ),
    null => null,
  };
  final _content = _ContentHandle();
  final _contentKey = GlobalKey(debugLabel: 'GlassIsland.content');
  final _surfaceKey = GlobalKey(debugLabel: 'GlassIsland.surface');
  double _pixelRatio = 1;
  // Whether the MotionLayout item the island draws, between it and its
  // container, is leaving.
  bool _leaving = false;
  // The glass's tint as last built, resolved, and whether a change of it
  // mixes, until the build that takes it.
  Color? _tint;
  bool _tintMixes = false;

  (MotionNamespace, Object) _identityNow() =>
      (widget.namespace ?? MotionNamespaceScope.of(context), widget.id ?? this);

  @override
  void initState() {
    super.initState();
    _controller._attach(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final container = dependOnInPlace<_ContainerScope>(context)?.state;
    if (!identical(container, _container)) {
      _leaveContainer();
      _container = container;
      container?._admit(this);
      _union = null;
    }
    _identity = _identityNow();
    _reunite();
    final item = MotionLayout.maybeItemOf(context);
    final owned =
        item != null &&
        container != null &&
        !identical(item, container._outerItem);
    if (owned) MotionLayout.adoptItemOf(context);
    _hearLeaving(owned && MotionLayout.leavingOf(context));
  }

  // The presence owner let the island go and keeps it built while it
  // leaves, or took it back. The island holds the leave, so the owner keeps
  // it until the island's own leave ends, however long that takes; one
  // taken back keeps holding for its next leave.
  void _hearLeaving(bool leaving) {
    if (leaving == _leaving) return;
    _leaving = leaving;
    final container = _container;
    if (container == null) return;
    if (leaving) {
      if (_isMember || _motion.contentStands) _handContent();
      _releaseLeave = MotionLayout.holdLeaveOf(context);
      container._leaveLive(this);
    } else {
      container._comeBack(this);
    }
  }

  VoidCallback? _releaseLeave;

  // The island's own leave is over: nothing of it shows, so its identity has no
  // place to go on from, and its presence owner may let it go.
  void _endLeave() {
    _participant.away = true;
    _releaseLeave?.call();
    _releaseLeave = null;
  }

  // The island comes in as a new one: its container took its slot again, or its
  // presence owner took it back after its leave was over.
  void _stepIn() {
    _motion.comeBack(
      _clock.now,
      appearance: GlassIslandAppearance.standard,
    );
    _participant.away = false;
    final union = _union;
    if (union == null) return;
    _container?._unite(this, union);
    _unionSlot = _container?._unions[union];
  }

  // Whether the island draws its content alone, over a union's body.
  bool get _isMember => _union != null && _container != null;

  void _reunite() {
    final next = _unionNow();
    if ((next == null) != (_union == null)) {
      final splits = _isMember;
      _motion.contentStands = _handContent() && splits;
    }
    _container?._unite(this, next, from: _union);
    _union = next;
    _unionSlot = next == null ? null : _container?._unions[next];
  }

  // The frames the content is drawn through, the outermost first.
  List<GlassFrame> get _contentFrames => _isMember
      ? [_memberFrame.value]
      : _motion.contentStands
      ? [_standingContent.value]
      : widget.carriesChild
      ? [_drawn.value, _bodyContent.value]
      : _stands
      ? [_standing.value]
      : [_overFrame.value];

  // Someone else draws the content from this build on: its container's resolve
  // has it go on from how it was drawn first, or false where the last frame had
  // no such island.
  bool _handContent() {
    final asks = _container?._asks;
    if (asks == null || asks.handed.containsKey(this)) return asks != null;
    final look = _drawnContent();
    if (look == null) return false;
    asks.handed[this] = look;
    return true;
  }

  // How the last frame drew the content in the box it had the island in: the
  // build reads it from that frame alone, as a list that takes this very change
  // in has its rows laid out nowhere.
  _Look? _drawnContent() {
    final container = _container;
    final size = _motion.size;
    if (container == null || size.isEmpty) return null;
    if (!container._frame.last.had(this) &&
        !(container._liveLeaving.contains(this) && _motion.leaves)) {
      return null;
    }
    final frames = _contentFrames;
    var drawn = Offset.zero & size;
    for (final frame in frames.reversed) {
      if (GlassBody.of(frame, size).childToBox case final toBox?) {
        drawn = MatrixUtils.transformRect(toBox, drawn);
      }
    }
    return (
      frame: GlassFrame(
        rect: Rect.fromCenter(
          center: drawn.center,
          width: size.width,
          height: size.height,
        ),
        scaleX: drawn.width / size.width,
        scaleY: drawn.height / size.height,
        opacity: frames.fold(1, (all, frame) => all * frame.opacity),
        contentBlur: frames.fold(
          0,
          (all, frame) => all + frame.blur + frame.contentBlur,
        ),
      ),
      carried: _motion.contentStands
          ? RectVelocity.zero
          : _motion.placedVelocity,
    );
  }

  bool get _contentRests =>
      _motion.contentStands &&
      !_leaving &&
      _motion.isSettled &&
      _pulse.isSettled;

  void _takeContentAtRest() {
    if (!_contentRests) return;
    _clock.schedulePublish(() {
      if (!mounted || !_contentRests) return;
      setState(() => _motion.contentStands = false);
    });
  }

  // The union whose body the container draws under this island's content.
  _UnionSlot? _unionSlot;

  @override
  void didUpdateWidget(GlassIsland oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A tint that changes with the glass turning clear or regular snaps;
    // alone it mixes on the change's spring, which the container reads.
    _tintMixes =
        oldWidget.glass.tint != widget.glass.tint &&
        oldWidget.glass.isClear == widget.glass.isClear;
    if (widget.shape != oldWidget.shape && widget.frame == null && !_isMember) {
      final size = _motion.frame.rect?.size ?? _box;
      if (size != null) _container?._reshape(this, _shapeOf(oldWidget), size);
    }
    _motion.shape = widget.shape;
    if (!identical(widget.frame, _driver.value)) {
      _driver.write(_clock.now, widget.frame);
    }
    _identity = _identityNow();
    _reunite();
    if (_slot case final slot?) _container?._restyle(slot, widget.glass);
    // A union's body takes its first member's shape and glass in the
    // container's resolve.
    if (_unionSlot != null &&
        (widget.shape != oldWidget.shape ||
            widget.glass != oldWidget.glass ||
            widget._drawnBody != oldWidget._drawnBody)) {
      _container?._host?.scheduleResolve();
    }
    if (widget.controller != oldWidget.controller) {
      (oldWidget.controller ?? _ownController)?._detach(this);
      _controller._attach(this);
      _follow = [FollowInteraction(_controller.press)];
    }
  }

  // An island taken out of the tree leaves its container's islands in that
  // build, not when it is disposed after the frame; one moved with a global
  // key comes back in the same build.
  @override
  void deactivate() {
    _out = true;
    _container?._dismiss(this);
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _out = false;
    _container?._moved(this);
    if (!_leaving) _container?._admit(this);
  }

  @override
  void dispose() {
    _controller._detach(this);
    _leaveContainer();
    super.dispose();
  }

  void _leaveContainer() {
    final container = _container;
    if (container == null) return;
    _leaving = false;
    container
      .._dismiss(this)
      .._forget(this);
    container._unite(this, null, from: _union);
    _union = null;
    _unionSlot = null;
    if (_slot case final slot?) container._release(slot);
    _slot = null;
    // An island disposed after its frame's layout: the next frame builds
    // its container's bodies without it.
    if (container._underDirty || container._overDirty) {
      container._host?.scheduleResolve();
      SchedulerBinding.instance.scheduleFrame();
    }
  }

  Rect? _restRect() => _restRectIn(null);

  // Where the island's body rests in [ancestor]'s coordinates, the screen's
  // when null.
  Rect? _restRectIn(RenderObject? ancestor) => switch (_rectIn(ancestor)) {
    final box? => _part.bodyIn(box),
    null => null,
  };

  // Where the island's glass stands in [host]'s coordinates: where its
  // identity's flight draws it, or its box as laid out. Not by way of the
  // screen, where a turned container's rects are the bounds of what they were.
  Rect? _shownRectIn(RenderObject host) {
    if (_participant.membership?.hidden ?? false) return null;
    final flown = _motion.flies ? _motion.placed : null;
    final box = context.findRenderObject();
    if (flown == null || box is! RenderBox || !box.attached) {
      return _restRectIn(host);
    }
    return MatrixUtils.transformRect(transformBetween(box, host), flown);
  }

  // Where in the island's box the glass [_shownRectIn] tells of starts.
  Offset get _shownFrom =>
      ((_motion.flies ? _motion.placed : null) ??
              _part.bodyIn(Offset.zero & _motion.size))
          .topLeft;

  // Ends the flight the identity was on as the island goes on out of a union,
  // whose body was drawn in its place: the glass grows from there, and a flight
  // would have it where it was itself.
  void _landIn() {
    if (!_motion.flies) return;
    _participant.membership?.land();
    _motion.place(null);
  }

  // [rect], where the island's box is in [host]'s coordinates now, as the
  // scroll views between them have it at their start.
  Rect _laidOutFrom(Rect rect, RenderObject host) => rect.shift(
    scrollOffsetOf(context.findRenderObject()!, ancestor: host),
  );

  // The size its last layout gave it.
  Size? get _box => switch (context.findRenderObject()) {
    RenderBox(hasSize: true, :final size) => size,
    _ => null,
  };

  // Where the island's box is laid out in [ancestor]'s coordinates, the
  // screen's when null: nowhere once it is out of the tree, where its container
  // still counts one that was leaving until the frame's end.
  Rect? _rectIn(RenderObject? ancestor) {
    if (kDebugMode) debugIslandPlaceReads++;
    if (_out) return null;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return MatrixUtils.transformRect(
      transformBetween(box, ancestor),
      Offset.zero & box.size,
    );
  }

  SourceGeometry? _appear(SourceGeometry rest) {
    final container = _container;
    if (container == null || !container._settled) return null;
    final change = container._change();
    final animation = change.animation;
    if (animation == null) return null;
    final part = _part;
    final body = part.bodyIn(rest.rect);
    // An island coming into a union has no glass of its own: the union's
    // body moves to take it in, or comes in with it.
    if (_unionSlot != null) return null;
    if (container._frame.successions.remove(this) case final given?) {
      return _goOnFrom(given, rest, animation);
    }
    final traits = _motion.traits;
    final appearance = change.variant.appearance.under(traits);
    final now = _clock.now;
    // The body of this identity still leaving: a match shrinking into a
    // neighbour turns back from where it stands, with no hold; a
    // materialize does not turn back, its body dropped as this one starts
    // over (islands passport, interruption).
    final back = container._turnBack(_identity);
    final (plan, neighbour) = container._planInsert(
      body,
      this,
      change: change,
      own: {this},
      traits: traits,
      turnsBack: back != null,
    );
    container._takeContentBack(this);
    switch (plan) {
      case GlassIslandStays() || GlassIslandCut():
        return null;
      case GlassIslandMaterializes():
        _motion.materialize(
          now,
          animation.center,
          appearance: appearance,
          delay: change.wait,
        );
        return null;
      case GlassIslandMatches(:final partnerEnd, :final partner, :final delay):
        if (back case (final rect, final momentum)?) {
          _motion.fadeInFrom(
            now,
            animation.center,
            momentum,
            appearance: appearance,
            delay: change.wait,
          );
          if (_motion.frame.opacity <= 0) container._frame.comingOut.add(this);
          return SourceGeometry(
            rect: part.boxOf(rect),
            borderRadius: rest.borderRadius,
            velocity: part.boxVelocity(momentum.velocity),
          );
        }
        final box = context.findRenderObject()! as RenderBox;
        final toBox = _fromScreen(box);
        if (toBox == null) return null;
        container._growOut(
          this,
          from: part.boxOf(MatrixUtils.transformRect(toBox, partnerEnd)),
          stood: partner == null
              ? null
              : MatrixUtils.transformRect(toBox, partner),
          neighbour: neighbour,
          animation: animation,
          appearance: appearance,
          wait: change.wait,
          holds: delay,
        );
        return null;
    }
  }

  // Where the island has its glass while no flight of its identity does.
  SourceGeometry? get _standsAt {
    final rect = _motion.flies ? null : _motion.placed;
    return rect == null
        ? null
        : SourceGeometry(rect: rect, velocity: _motion.placedVelocity);
  }

  // Whether the glass goes on as an island's of another container of its slot,
  // or from one: an island that matches, where it draws any.
  bool get _matches =>
      widget.id != null &&
      widget.transition == GlassIslandTransition.matched &&
      (widget.frame?.value.drawnOpacity ?? 1) > 0;

  // Where the identity flies from as the island goes on from [given].
  SourceGeometry _goOnFrom(
    _Given given,
    SourceGeometry rest,
    RectAnimation animation,
  ) {
    _goOn(
      given.from,
      animation,
      content: _container!._frame.contentsBack.remove(_identity),
    );
    if (_container!._change().byContainer) {
      _container!._matched(
        _Match(this, given.rect, given.rect.center, .turned),
      );
    }
    final part = _part;
    return SourceGeometry(
      rect: part.boxOf(given.rect),
      borderRadius: rest.borderRadius,
      velocity: part.boxVelocity(given.velocity),
    );
  }

  void _goOn(
    GlassHandOver glass,
    RectAnimation animation, {
    required GlassIslandMomentum? content,
  }) {
    final change = _container!._change();
    _motion.goOn(
      _clock.now,
      animation.center,
      glass: glass,
      part: _part,
      content: content,
      appearance: change.variant.appearance.under(_motion.traits),
      delay: change.wait,
    );
  }

  void _departed(SourceGeometry presented) {
    final container = _container;
    if (container == null || _leaving) return;
    final part = _part;
    container._depart(
      _departure(
        SourceGeometry(
          rect: part.bodyIn(presented.rect),
          borderRadius: presented.borderRadius,
          velocity: part.bodyVelocity(presented.velocity),
        ),
        container._change().animation,
      ),
    );
  }

  // Where the island leaves from as its presence owner lets it go and keeps
  // it built, in [host], on the way to the screen by [toGlobal].
  _Departure? _liveDeparture(
    RenderObject host,
    Matrix4 toGlobal,
    RectAnimation? animation,
    _Look? look,
  ) {
    final box = _rectIn(host);
    if (box == null) return null;
    return _departure(
      SourceGeometry(
        rect: MatrixUtils.transformRect(
          toGlobal,
          _bodyFrom(box.size).shift(box.topLeft),
        ),
        velocity: _part.bodyVelocity(
          _participant.membership?.presented?.velocity ??
              _motion.placedVelocity.transformed(toGlobal),
        ),
      ),
      animation,
      live: true,
      look: look,
    );
  }

  // Where the body is drawn in its box of [size], or comes to stand while it is
  // still in the neighbour it grows out of.
  Rect _bodyFrom(Size size) => _part.bodyIn(
    _motion.holdsAt(_clock.now)
        ? Offset.zero & size
        : _motion.placed ?? Offset.zero & size,
  );

  // The island leaving from its body at [presented], on screen.
  _Departure _departure(
    SourceGeometry presented,
    RectAnimation? animation, {
    bool live = false,
    _Look? look,
  }) {
    final now = _clock.now;
    final holds = _motion.holdsAt(now);
    // The identity flies on the screen, but one still built draws the flight in
    // its own box.
    final box = _motion.flies && !live
        ? null
        : _container!._frame.last.boxOf(this);
    final velocity = presented.velocity;
    final stood = _stands && !live
        ? (Offset.zero & _motion.size).shift(
            holds ? Offset.zero : -(_motion.placed?.topLeft ?? Offset.zero),
          )
        : null;
    return _Departure(
      island: this,
      identity: _identity,
      presented: presented,
      animation: animation,
      transition: widget.transition,
      shape: _shape,
      role: widget.role,
      glass: widget.glass,
      hasId: widget.id != null,
      content: (size) => _snapshot(size, stood: stood),
      tint: _tint,
      union: _unionSlot,
      holds: holds,
      momentum: _motion.momentumAt(now, velocity: velocity),
      onward: switch (_motion.handOverAt(now, velocity: velocity)) {
        // One that materializes does so in the container it is in.
        final glass? when _matches && !live && glass.materializes == null => (
          glass: glass,
          content: _motion.contentMomentumAt(now),
        ),
        _ => null,
      },
      part: _part,
      inBox: box == null ? null : _bodyFrom(box.size),
      look: _isMember || _motion.contentStands ? look ?? _drawnContent() : null,
      live: live ? this : null,
    );
  }

  // Whether the content stands where it is laid out as the glass moves.
  bool get _stands =>
      !widget.carriesChild && widget.frame == null && !_isMember;

  // An image of the content as it last drew, at [size] or where it [stood],
  // taken only for an island that draws leaving: the content's layer lives
  // until the frame ends.
  _LeavingContent? _snapshot(Size size, {Rect? stood}) {
    assert(() {
      debugGlassIslandSnapshots++;
      return true;
    }(), 'counts snapshots in debug only');
    final body = widget.carriesChild
        ? null
        : _part.bodyIn(Offset.zero & _motion.size);
    final image = _content.box?.snapshot(_pixelRatio, of: body);
    if (image == null) return null;
    return stood == null
        ? _LeavingContent(image, size)
        : _LeavingContent.standing(image, stood);
  }

  late final _participant = _IslandParticipant(this);

  LiquidShape get _shape => _shapeOf(widget);

  LiquidShape _shapeOf(GlassIsland widget) =>
      _motion.turningShape ?? widget.frame?.value.shape ?? widget.shape;

  Widget _body(Widget child) => GlassSurface.live(
    frame: _drawn,
    role: widget.role,
    glass: widget.glass,
    statesListenable: widget.statesListenable,
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    _pixelRatio = GlassTraits.of(context).viewPixelRatio;
    final tint = widget.glass.tint;
    final was = _tint;
    _tint = tint == null ? null : GlassDynamicColor.resolve(tint, context);
    final container = _container;
    // A union's body takes its first member's tint in the container's
    // resolve.
    if (_isMember && _tint != was) container?._host?.scheduleResolve();
    if (_tintMixes && container != null) {
      container._retint(this);
    } else {
      _motion.tintTo(_clock.now, _tint);
    }
    _tintMixes = false;
    // The child keeps its state as the island joins a union or leaves one.
    final content = _IslandContent(
      key: _contentKey,
      handle: _content,
      child: widget.child,
    );
    // A member of a union draws its content alone, over the body its
    // container draws for the union.
    final surface = _isMember
        ? _PlacedContent(frame: _memberFrame, child: content)
        : widget.carriesChild && !_motion.contentStands
        ? _body(_PlacedContent(frame: _bodyContent, child: content))
        : Stack(
            fit: StackFit.passthrough,
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: _body(const SizedBox.expand())),
              if (_motion.contentStands)
                _PlacedContent(frame: _standingContent, child: content)
              else if (_stands)
                GlassClip.live(
                  frame: _drawn,
                  child: _PlacedContent(frame: _standing, child: content),
                )
              else
                _PlacedContent(frame: _overFrame, child: content),
            ],
          );
    // The glass keeps its layers, and what it turns from, as the island turns
    // interactive or no longer is.
    final keyed = KeyedSubtree(key: _surfaceKey, child: surface);
    return _IslandBox(
      motion: _motion,
      // One with a frame of its own goes where that puts it.
      carries:
          container != null &&
          (_isMember || widget.carriesChild && widget.frame == null),
      child: Matched(
        id: _identity.$2,
        namespace: _identity.$1,
        policy: (container?.widget.variant ?? GlassContainerVariant.standard)
            .matchPolicy,
        participant: _participant,
        child: MotionScope(
          motion: _motion,
          child: widget.interactive
              ? InputRegion(interactions: _follow, child: keyed)
              : keyed,
        ),
      ),
    );
  }
}

/// The island's box as layout has it, whose size its motion takes.
class const _IslandBox({
  required final GlassIslandMotion motion,

  /// Whether the island takes its content along from place to place.
  required final bool carries,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderIslandBox createRenderObject(BuildContext context) =>
      _RenderIslandBox(motion, carries: carries);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderIslandBox renderObject,
  ) => renderObject.carries = carries;
}

class _RenderIslandBox(
  final GlassIslandMotion _motion, {
  required var bool carries,
}) extends RenderProxyBox implements MotionCarrier {
  Offset _center = Offset.zero;

  @override
  Offset? get carriedCenter => carries ? _center : null;

  @override
  void performLayout() {
    super.performLayout();
    _motion.size = size;
    _center = size.center(Offset.zero);
  }
}

/// An island as a participant of its identity: it draws the identity's
/// flight as its glass body, grows out of a neighbour or materializes as an
/// identity no participant held, and hands its container its last shape as
/// it leaves.
final class _IslandParticipant(final _GlassIslandState _island)
    extends MatchedParticipant {
  @override
  bool get drawsFlight => true;

  @override
  bool get fades => false;

  // An identity flies to the island on its container's animation, as the
  // frame's change asks it.
  @override
  RectAnimation? flightAnimation() => switch (_island._container) {
    final container? => container._flightOf(_island._identity),
    null => super.flightAnimation(),
  };

  // A member of a union moves the union's body, which its container places
  // in its resolve.
  @override
  void presentedChanged(SourceGeometry? local) {
    _island._motion.place(local?.rect);
    if (_island._unionSlot != null) {
      _island._container?._host?.scheduleResolve();
    }
  }

  // A member of a union that took or lost its identity joins or leaves the
  // union's body in the frame's next round: the container resolved before
  // the identity's owner was decided.
  @override
  void ownerChanged() {
    super.ownerChanged();
    if (_island._unionSlot != null) {
      _island._container?._host?.scheduleResolve();
    }
  }

  @override
  SourceGeometry? appearFrom(SourceGeometry rest, RectAnimation? animation) =>
      _island._appear(rest);

  @override
  SourceGeometry? get standsAt => _island._standsAt;

  @override
  void departed(SourceGeometry presented, RectAnimation? animation) =>
      _island._departed(presented);

  // Heard in the resolve phase, after the island's state may have gone.
  @override
  void taken() => _island._container?._taken(_island._identity);
}

/// How a press on a union's body moves a member's content with it, in the
/// member's box: scaled about its corner, then moved.
typedef _Lift = ({Size box, Offset move, double scaleX, double scaleY});

/// Drives one island's glass from outside: a press any region of the app's
/// own feeds, where the body the island draws stands and moves, and how a
/// press carries what lies on it.
///
/// An island left without one makes its own. A controller drives one
/// island at a time: an island that takes it from another takes it over,
/// as an item of a page that cross-fades in takes the controller of its
/// item on the page that goes, and the one it left must be leaving by the
/// end of that frame.
///
/// See also:
///
///  * [GlassIsland.controller], the island it drives.
///  * [FollowInteraction], which feeds [press] from a region.
final class GlassIslandController() {
  /// Creates a controller that drives no island until one takes it.
  this;

  // What follows the controller hears it move to another island, on the clock
  // of the one that took it or gave it up last.
  final _driven = MotionSignal<_GlassIslandState?>(null);
  _GlassIslandState? get _island => _driven.value;
  void _drive(_GlassIslandState? island) {
    if (island != null) _driven.clock = island._clock;
    _driven.write(_driven.clock.now, island);
  }

  late final _press = _IslandPress(this);

  /// Feeds a touch to the body the island draws: its own, or its union's
  /// ([GlassIsland.union]).
  ///
  /// Positions are read from each input's global position, so a region
  /// anywhere may feed it (`FollowInteraction(controller.press)`). The body
  /// follows one pointer at a time, whichever region it came through: a
  /// second finger is not heard until the first lifts, as one region hears
  /// one ([FollowInteraction]).
  ///
  /// A touch moves nothing on an island with a frame of its own
  /// ([GlassIsland.live]), whose owner has the press in that frame.
  PointerFollower get press => _press;

  /// Where the body the island draws stands now, in global coordinates, as
  /// it is drawn (pressed, swollen or in flight), or null while the island
  /// draws none or is not laid out.
  Rect? bodyRect() => _island?._bodyRect();

  /// How a press on the body of the island's union carries what lies on the
  /// island, as the island's own content rides it: a map of the island's
  /// box, the body's lean and scale about the union's center, or null while
  /// nothing presses the union. An island that comes from another union goes on
  /// from how that lifted it.
  ///
  /// For content drawn over the island rather than as its child, such as a
  /// bar's glyph above its capsule: drawn through this map, it moves with
  /// the pressed body. It notifies in the frame the press moves, in time for
  /// a render object that hears it through `RenderListening` to paint that
  /// frame. An island in no union draws its content on its own body, which
  /// a press lifts in place, and its [lift] stays null.
  ValueListenable<Matrix4?> get lift => _lift;
  late final _lift = _ControllerValue(
    this,
    of: (island) => island._liftMap,
    idle: null,
  );

  /// The glass the island draws, in the island's box, as it slides, grows and
  /// fades, or a body with no opacity while the controller drives no island.
  /// In a union, whose one body its container draws, it is where the island
  /// draws its content.
  ///
  /// For what the app moves by the glass itself, such as a handle that rides
  /// the upper edge of a panel as the panel grows:
  ///
  /// ```dart
  /// final rise = MotionSelection(() => panel.frame.value.rect?.top ?? 0);
  ///
  /// final view = GlassContainer(
  ///   child: Stack(
  ///     children: [
  ///       GlassIsland(controller: panel, carriesChild: false, child: rows),
  ///       MotionTransition(translateY: rise, child: handle),
  ///     ],
  ///   ),
  /// );
  /// ```
  ///
  /// It notifies in the frame the body moves, in time for a render object
  /// that hears it through `RenderListening` to paint that frame.
  ValueListenable<GlassFrame> get frame => _frame;
  late final _frame = _ControllerValue(
    this,
    of: (island) => island._shown,
    idle: const GlassFrame(opacity: 0),
  );

  void _attach(_GlassIslandState island) {
    if (identical(_island, island)) return;
    final left = _island;
    if (kDebugMode && left != null) {
      // After the frame: the island it left hears its leave in a later
      // build of the frame than the one that takes it; a report.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (left.mounted && !left._leaving && identical(_island, island)) {
          throw FlutterError(
            'A GlassIslandController drives one island at a time: an island '
            'took it from another that stays.',
          );
        }
      }, debugLabel: 'GlassIslandController.handOver');
    }
    _lift._move(island);
    _frame._move(island);
    _drive(island);
  }

  void _detach(_GlassIslandState island) {
    if (!identical(_island, island)) return;
    _lift._move(null);
    _frame._move(null);
    _drive(null);
  }
}

/// Package-internal members of [GlassIslandController].
@internal
extension GlassIslandControllerInternal on GlassIslandController {
  /// Whether glass elsewhere holds the identity of the island, which then
  /// draws none; so does one no island has taken yet. An island whose body has
  /// still to come in, held for a change's delay, is not elsewhere.
  bool get isElsewhere => switch (_island) {
    final island? => island._participant.membership?.hidden ?? false,
    null => true,
  };
}

// What a controller reads [of] the island it drives, or [idle], which never
// moves, while it drives none; its listeners move with the controller from
// island to island and hear it move.
final class _ControllerValue<T>(
  final GlassIslandController _controller, {
  required final MotionSelection<T> Function(_GlassIslandState island) of,
  required final T idle,
}) implements ValueListenable<T>, RenderListenable {
  final _listeners = <VoidCallback>[];
  final _renderListeners = <VoidCallback>[];
  late final _idle = MotionSelection<T>(() => idle);

  MotionSelection<T> _sourceOf(_GlassIslandState? island) =>
      island == null ? _idle : of(island);

  MotionSelection<T> get _source => _sourceOf(_controller._island);

  @override
  T get value => _source.value;

  @override
  MotionClock get clock => _source.clock;

  @override
  void addListener(VoidCallback listener) {
    _listeners.add(listener);
    _source.addListener(listener);
    _controller._driven.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    if (!_listeners.remove(listener)) return;
    _source.removeListener(listener);
    _controller._driven.removeListener(listener);
  }

  @override
  void addRenderListener(VoidCallback listener) {
    _renderListeners.add(listener);
    _source.addRenderListener(listener);
    _controller._driven.addRenderListener(listener);
  }

  @override
  void removeRenderListener(VoidCallback listener) {
    if (!_renderListeners.remove(listener)) return;
    _source.removeRenderListener(listener);
    _controller._driven.removeRenderListener(listener);
  }

  // Called before the controller takes [island], or gives up its own.
  void _move(_GlassIslandState? island) {
    final from = _source;
    final to = _sourceOf(island);
    for (final listener in _listeners) {
      from.removeListener(listener);
      to.addListener(listener);
    }
    for (final listener in _renderListeners) {
      from.removeRenderListener(listener);
      to.addRenderListener(listener);
    }
  }
}

// A controller's door: each pointer goes to the body its island draws as
// the pointer touches down.
final class _IslandPress(final GlassIslandController _controller)
    extends PointerFollower {
  final _bodies = <int, _BodyPress>{};

  @override
  void down(PointerDownInput input) {
    final body = _controller._island?._bodyPress;
    if (body == null) return;
    _bodies[input.pointer] = body;
    body.down(input);
  }

  @override
  void move(PointerMoveInput input) => _bodies[input.pointer]?.move(input);

  @override
  void up(PointerUpInput input) => _bodies.remove(input.pointer)?.up(input);

  @override
  void cancel(PointerCancelInput input) =>
      _bodies.remove(input.pointer)?.cancel(input);
}

// From the screen to [box]'s plane, as a hit test takes a touch there: on a
// turned card the way back of the whole transform ends off the plane. Null
// where [box] shows as a line.
Matrix4? _fromScreen(RenderBox box) => Matrix4.tryInvert(
  PointerEvent.removePerspectiveTransform(box.getTransformTo(null)),
);

// The press of one body, which every region that touches the body feeds:
// it follows one pointer at a time, FollowInteraction's rule where regions
// merge, the touch moved from the screen into the box [_place] gives as the
// pointer touches down.
final class _BodyPress(
  final GlassPressMotion _press,
  final (Matrix4, Size)? Function() _place,
) extends PointerFollower {
  int? _pointer;
  late Matrix4 _toBox;

  Offset _at(Offset global) => MatrixUtils.transformPoint(_toBox, global);

  @override
  void down(PointerDownInput input) {
    if (_pointer != null) return;
    final place = _place();
    if (place == null) return;
    final (toBox, size) = place;
    _pointer = input.pointer;
    _toBox = toBox;
    _press
      ..size = size
      ..pointerDown(input.time, _at(input.globalPosition));
  }

  @override
  void move(PointerMoveInput input) {
    if (input.pointer != _pointer) return;
    _press.pointerMove(input.time, _at(input.globalPosition));
  }

  @override
  void up(PointerUpInput input) {
    if (input.pointer != _pointer) return;
    _pointer = null;
    _press.pointerUp(input.time, _at(input.globalPosition));
  }

  @override
  void cancel(PointerCancelInput input) {
    if (input.pointer != _pointer) return;
    _pointer = null;
    _press.pointerCancel(input.time);
  }
}

/// An island's content drawn where [frame] places it in the island's box:
/// a union member's, which has no body of its own, or one on its own body
/// as it grows out of a neighbour or shrinks into one.
class const _PlacedContent({
  required final ValueListenable<GlassFrame> frame,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPlacedContent(frame)..following = followsMotion(context);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPlacedContent renderObject,
  ) {
    renderObject
      ..frame = frame
      ..following = followsMotion(context);
  }
}

class _RenderPlacedContent(var ValueListenable<GlassFrame> _frame)
    extends RenderProxyBox
    with RenderMotionFollowMixin, RenderGlassBodyContent {
  this {
    _hear();
  }

  ValueListenable<GlassFrame> get frame => _frame;
  set frame(ValueListenable<GlassFrame> value) {
    if (identical(value, _frame)) return;
    _frame = value;
    _hear();
    _framed();
  }

  @override
  GlassFrame get bodyFrame => _frame.value;

  void _hear() => motionFollow.hear([(_frame, _framed)]);

  void _framed() {
    markNeedsPaint();
    bodyFramed();
  }

  late final _content = GlassContentLayers(this);
  late final PaintingContextCallback _movedPainter = _paintMoved;
  late final PaintingContextCallback _childPainter = _paintChild;

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) => _content.paintFaded(
    context,
    offset,
    _frame.value.opacity,
    _movedPainter,
  );

  // The content blurs as it comes into its union or leaves it.
  void _paintMoved(PaintingContext context, Offset offset) =>
      _content.paintContent(
        context,
        offset,
        GlassBody.of(_frame.value, size),
        _childPainter,
      );

  void _paintChild(PaintingContext context, Offset offset) {
    if (child case final child?) context.paintChild(child, offset);
  }
}

/// An island's content, drawn in a layer of its own so the island can keep
/// an image of it as it leaves.
class const _IslandContent({
  required final _ContentHandle handle,
  required super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      handle.box = _RenderIslandContent();
}

// Holds the island's content box past the build it left the tree in.
final class _ContentHandle() {
  _RenderIslandContent? box;
}

class _RenderIslandContent() extends RenderProxyBox {
  @override
  bool get isRepaintBoundary => true;

  // The layer of its last paint, which outlives the island until the
  // frame it left in ends; or, for content its glass never showed, as an
  // island held for its stagger from its first frame, the content painted
  // now, as it would show at full presence.
  // Only what it draws in [of], where its body stands, if given.
  ui.Image? snapshot(double pixelRatio, {Rect? of}) {
    if (!hasSize || size.isEmpty) return null;
    final bounds = of ?? Offset.zero & size;
    if (bounds.isEmpty) return null;
    final drawn = layer;
    final child = this.child;
    final OffsetLayer source;
    if (drawn is OffsetLayer) {
      source = drawn;
    } else if (child != null) {
      source = OffsetLayer();
      _ContentPainting(source, bounds).paintAll(child);
    } else {
      return null;
    }
    // Reads past the renderer: a leaving island keeps an image of its own
    // content's layer, not the backdrop, once as it leaves.
    final image = source.toImageSync(bounds, pixelRatio: pixelRatio);
    if (!identical(source, drawn)) source.dispose();
    return image;
  }
}

// Paints content that never painted into a layer of its own.
class _ContentPainting(super.containerLayer, super.estimatedBounds)
    extends PaintingContext {
  void paintAll(RenderObject child) {
    paintChild(child, Offset.zero);
    stopRecordingIfNeeded();
  }
}
