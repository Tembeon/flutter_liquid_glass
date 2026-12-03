import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis/input.dart';
import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/kinesis/widgets.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/raw/swipe_actions_render.dart';

/// Builds one action of a swiped row from [details]; it runs when the row
/// builds, not when the action's states change.
typedef GlassSwipeActionBuilder = Widget Function(
  BuildContext context,
  GlassSwipeActionDetails details,
);

/// What a [GlassSwipeActionBuilder] builds an action from.
///
/// See also:
///
///  * [RawGlassSwipeActions], which describes its actions with these.
///  * `GlassSwipeAction`, an action of the iOS look.
@immutable
final class GlassSwipeActionDetails {
  /// Describes action [index] of a side.
  const GlassSwipeActionDetails({
    required this.index,
    required this.states,
    required this.fullSwiped,
    required this.compact,
    this.leading = false,
  });

  /// Which action this is: 0 is the first, outermost at the row's edge.
  final int index;

  /// Whether the action is one of the leading actions.
  final bool leading;

  /// The action's states as they change: pressed, hovered and focused.
  ///
  /// A look hands it to what draws the focus ring and the hover response, which
  /// follow it without a rebuild.
  final ValueListenable<Set<WidgetState>> states;

  /// Whether a full swipe stretches the action past the others: the first of
  /// its side, once the swipe passes the commit and while the release performs
  /// it, as long as the row stands past the side's strip.
  ///
  /// UIKit then stands a destructive action's content at its edge toward the
  /// row, 16 points in (32 for an image alone). Source not recorded.
  final ValueListenable<bool> fullSwiped;

  /// Whether the row is too narrow for the actions of this side at their own
  /// widths, so each stands as narrow as it goes: its least intrinsic width.
  ///
  /// UIKit then draws an action with an image and a title without its title. It
  /// changes as the row lays out, before the actions do, so a look that reads
  /// it in its own layout follows it in the same frame.
  final ValueListenable<bool> compact;
}

/// A row that a finger swipes sideways to show its actions, with the
/// behavior of iOS 27's swipe actions and no look of its own beyond the
/// colors it is given: [actionBuilder] draws each action.
///
/// UIKit: `trailingSwipeActionsConfigurationForRowAt` and
/// `leadingSwipeActionsConfigurationForRowAt`. SwiftUI: `swipeActions`.
/// Flutter: `Slidable` of flutter_slidable.
///
/// A swipe toward the trailing edge shows [actionLabels]' actions there, one
/// toward the leading edge [leadingActionLabels]' at the leading edge, each
/// side's first action outermost. The row follows the finger once it has gone
/// 25 points. Released faster than 50 points a second it settles open when
/// the finger moved it open and closed when it moved it back; slower, open
/// when it stands more than half its actions' width open, else closed. With
/// [fullSwipe] (or [leadingFullSwipe]) the row follows the finger past its
/// actions, and a move that takes it far enough commits with UIKit's step
/// (trailing) or resistance (leading): released there it performs the first
/// action, as UIKit's `performsFirstActionWithFullSwipe`; brought back under
/// the commit it goes by the release rule above. A release never commits, so
/// a quick flick that ends short only opens the row ([SwipeActionsMotion]).
/// Crossing into the commit plays a light impact and
/// leaving it a selection tick, the nearest Flutter has to the "confirm in"
/// and "confirm out" patterns UIKit plays there; a `MotionHapticScope` turns
/// them off.
///
/// The actions stand where UIKit's buttons do: each in a room 8 points
/// shorter than the strip under the row (44 in a 53 point row), centered
/// on it, 10 points apart and 10 from the row's edge; the whole room takes
/// the action's input, also where its look draws a shorter button. A
/// side's actions are all as wide as the widest's maximum intrinsic width
/// where the row holds them so, else each as wide as its own, and where
/// the row does not hold even that, each as narrow as its minimum
/// intrinsic width, which [GlassSwipeActionDetails.compact] tells. While a
/// finger pulls, each grows from nothing as its place opens; with a full
/// swipe the first stretches past the others; after a release they stand
/// whole and scale in on a bouncy spring, and out when the row closes.
/// While the row is moved it is drawn on [swipedColor] (UIKit's
/// systemGray5) with a round end toward the actions, and the strip behind
/// the actions shows [revealColor] (the page's background: UIKit cuts the
/// card there). In a right-to-left context the sides swap.
///
/// A tap on the open row away from its actions closes it, and the row's
/// content does not hear it; so does a scroll of the scroll view around
/// the row, or a swipe of another row of the same `SwipeGroup`.
/// Accessibility offers the actions as custom actions of the row, as UIKit
/// does, which is also how iOS's Full Keyboard Access reaches them. A
/// closed row's actions take no input and are no Tab stops; an open row's
/// actions are buttons with their labels, one Tab stop each, before the
/// row, and Space and Enter press the focused one.
///
/// Fidelity. From UIKit's code: the 25 point start, the release rule and the
/// full swipe's commit (swipe actions passport, "The swipe handler's rules").
/// Measured on the iOS 27.2 simulator: the actions' rooms, gaps and colors
/// (swipe actions passport, "Geometry" and "Look").
///
/// See also:
///
///  * `GlassSwipeActions` and `GlassSwipeAction`, the iOS actions built on it.
///  * [SwipeActionsMotion], how the row and its actions move.
///  * [SwipeGroup], which keeps one row of a list open.
class RawGlassSwipeActions extends StatefulWidget {
  /// Creates a row that shows its actions when swiped.
  const RawGlassSwipeActions({
    required this.actionLabels,
    required this.onAction,
    required this.actionBuilder,
    required this.child,
    this.leadingActionLabels = const [],
    this.onLeadingAction,
    this.fullSwipe = true,
    this.leadingFullSwipe = true,
    this.destructive = false,
    this.leadingDestructive = false,
    this.swipedColor,
    this.revealColor,
    this.statesController,
    super.key,
  }) : _openOn = null;

  const RawGlassSwipeActions._internal({
    required this.actionLabels,
    required this.onAction,
    required this.actionBuilder,
    required this.child,
    this.leadingActionLabels = const [],
    this.onLeadingAction,
    this.fullSwipe = true,
    this.leadingFullSwipe = true,
    this.destructive = false,
    this.leadingDestructive = false,
    this.swipedColor,
    this.revealColor,
    this.statesController,
    this._openOn,
    super.key,
  });

  /// What each trailing action is called, for accessibility; their count is
  /// the count of trailing actions.
  final List<String> actionLabels;

  /// Called with the index of the trailing action pressed, or performed by
  /// a full swipe or accessibility.
  final ValueChanged<int> onAction;

  /// What each leading action is called; their count is the count of
  /// leading actions.
  final List<String> leadingActionLabels;

  /// Called with the index of the leading action pressed, or performed by
  /// a full swipe or accessibility.
  final ValueChanged<int>? onLeadingAction;

  /// Builds each action, of either side, at the size the row gives it: the
  /// action's room, as wide as the action stands at the moment.
  final GlassSwipeActionBuilder actionBuilder;

  /// Whether a full swipe performs the first trailing action.
  final bool fullSwipe;

  /// Whether a full swipe performs the first leading action.
  final bool leadingFullSwipe;

  /// Whether the first trailing action destroys, as a delete does: a full
  /// swipe of it commits nearer the row's far edge
  /// (`SwipeActionsMotion.commitDistance`).
  final bool destructive;

  /// Whether the first leading action destroys.
  final bool leadingDestructive;

  /// What the moved row is drawn on, or null for nothing.
  final Color? swipedColor;

  /// What shows behind the open strip, or null for what lies under the
  /// row.
  final Color? revealColor;

  /// Where the row publishes its states (dragged), or null.
  ///
  /// The row is its only writer: what else writes to it is written over.
  final WidgetStatesController? statesController;

  /// The row.
  final Widget child;

  final Listenable? _openOn;

  @override
  State<RawGlassSwipeActions> createState() => _RawGlassSwipeActionsState();
}

/// Package-internal members of [RawGlassSwipeActions].
@internal
extension RawGlassSwipeActionsInternal on RawGlassSwipeActions {
  /// Creates a row as [RawGlassSwipeActions.new] does that also opens to
  /// its trailing actions each time [openOn] notifies.
  static RawGlassSwipeActions create({
    required List<String> actionLabels,
    required ValueChanged<int> onAction,
    required GlassSwipeActionBuilder actionBuilder,
    required Widget child,
    List<String> leadingActionLabels = const [],
    ValueChanged<int>? onLeadingAction,
    bool fullSwipe = true,
    bool leadingFullSwipe = true,
    bool destructive = false,
    bool leadingDestructive = false,
    Color? swipedColor,
    Color? revealColor,
    WidgetStatesController? statesController,
    Listenable? openOn,
    Key? key,
  }) => RawGlassSwipeActions._internal(
    actionLabels: actionLabels,
    onAction: onAction,
    actionBuilder: actionBuilder,
    leadingActionLabels: leadingActionLabels,
    onLeadingAction: onLeadingAction,
    fullSwipe: fullSwipe,
    leadingFullSwipe: leadingFullSwipe,
    destructive: destructive,
    leadingDestructive: leadingDestructive,
    swipedColor: swipedColor,
    revealColor: revealColor,
    statesController: statesController,
    openOn: openOn,
    key: key,
    child: child,
  );

  /// Opens the row to its trailing actions each time it notifies, as a list
  /// row's delete control in editing does.
  Listenable? get openOn => _openOn;
}

/// The swiped rows of one list section, of which one is open at a time: a
/// [RawGlassSwipeActions] in [child] that starts to open closes the one
/// open before it.
///
/// `GlassListSection` and `GlassSliverListSection` group their rows this
/// way; a list of an app's own groups its rows with one.
///
/// See also:
///
///  * [RawGlassSwipeActions], the rows it groups.
///  * `GlassListSection`, which groups its rows with one.
class SwipeGroup extends StatefulWidget {
  /// Groups the swiped rows in [child].
  const SwipeGroup({required this.child, super.key});

  /// The subtree holding the rows.
  final Widget child;

  @override
  State<SwipeGroup> createState() => _SwipeGroupState();
}

class _SwipeGroupState extends State<SwipeGroup> {
  final _open = _OpenRow();

  @override
  Widget build(BuildContext context) =>
      _OpenRowScope(open: _open, child: widget.child);
}

class _OpenRowScope extends InheritedWidget {
  const _OpenRowScope({required this.open, required super.child});

  final _OpenRow open;

  static _OpenRow? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_OpenRowScope>()?.open;

  @override
  bool updateShouldNotify(_OpenRowScope oldWidget) => false;
}

final class _OpenRow {
  _RawGlassSwipeActionsState? _row;

  void opened(_RawGlassSwipeActionsState row) {
    final open = _row;
    if (open != null && !identical(open, row)) open.close();
    _row = row;
  }

  void closed(_RawGlassSwipeActionsState row) {
    if (identical(_row, row)) _row = null;
  }
}

class _RawGlassSwipeActionsState extends State<RawGlassSwipeActions> {
  late final _motion = SwipeActionsMotion(clock: MotionClockScope.of(context));
  late final _offset = _motion.select((m) => m.offset.valueAt(m.now));
  late final _appear = _motion.select((m) => m.appear.valueAt(m.now));
  late final _fullSwiped = [
    for (final leading in [false, true])
      _motion.select(
        (m) => m.fullSwipeStretches && (m.offset.valueAt(m.now) > 0) == leading,
      ),
  ];
  final _unstretched = ValueNotifier(false);
  final _compact = (
    trailing: ValueNotifier(false),
    leading: ValueNotifier(false),
  );
  late final DragInteraction _drag = DragInteraction(
    axis: Axis.horizontal,
    slop: SwipeActionsMotion.slop,
    followsTextDirection: true,
    onStart: _start,
    onUpdate: _update,
    onEnd: _end,
    onCancel: _cancel,
  );
  late final List<Interaction> _interactions = [
    _drag,
    _CloseTap(closesAt: _closesAt, onTap: close),
  ];
  final Map<_ActionId, List<Interaction>> _presses = {};
  final _swipeKey = GlobalKey(debugLabel: 'swipe');
  final _zones = InputZonesController<_ActionId>();
  _OpenRow? _group;
  ScrollPosition? _scroll;

  // The leading actions, which show only with a callback to run them.
  List<String> get _leadingLabels => widget.onLeadingAction == null
      ? const <String>[]
      : widget.leadingActionLabels;

  @override
  void initState() {
    super.initState();
    widget.openOn?.addListener(_openFromCode);
  }

  @override
  void didUpdateWidget(RawGlassSwipeActions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.openOn, oldWidget.openOn)) {
      oldWidget.openOn?.removeListener(_openFromCode);
      widget.openOn?.addListener(_openFromCode);
    }
  }

  void _openFromCode() {
    _group?.opened(this);
    _motion.open(_motion.clock.now);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _group = _OpenRowScope.maybeOf(context);
    final scroll = Scrollable.maybeOf(context)?.position;
    if (!identical(scroll, _scroll)) {
      _scroll?.isScrollingNotifier.removeListener(_scrolled);
      _scroll = scroll;
      scroll?.isScrollingNotifier.addListener(_scrolled);
    }
  }

  @override
  void dispose() {
    widget.openOn?.removeListener(_openFromCode);
    _scroll?.isScrollingNotifier.removeListener(_scrolled);
    _group?.closed(this);
    _zones.dispose();
    _unstretched.dispose();
    _compact.trailing.dispose();
    _compact.leading.dispose();
    super.dispose();
  }

  void _scrolled() {
    if (_scroll?.isScrollingNotifier.value ?? false) close();
  }

  /// Settles the row closed.
  void close() {
    _group?.closed(this);
    _motion.moveTo(_motion.clock.now, 0);
  }

  void _start(DragInteractionDetails details) {
    _group?.opened(this);
    _motion.grab(details.time);
    _update(details);
  }

  void _update(DragInteractionDetails details) {
    final committed = _motion.isCommitted;
    _motion.drag(details.time, details.translation.dx);
    if (_motion.isCommitted != committed) {
      (_motion.isCommitted ? MotionHaptic.lightImpact : MotionHaptic.selection)
          .play(context);
    }
  }

  void _end(DragInteractionDetails details) {
    final leading = _motion.offset.valueAt(details.time) > 0;
    final result = _motion.release(
      details.time,
      details.velocity.dx,
      canPerform: leading
          ? widget.leadingActionLabels.isNotEmpty &&
                widget.onLeadingAction != null
          : widget.actionLabels.isNotEmpty,
    );
    switch (result.release) {
      case SwipeRelease.performs:
        _group?.closed(this);
        _run(0, leading: result.leading);
      case SwipeRelease.closes:
        _group?.closed(this);
      case SwipeRelease.opens:
    }
  }

  void _cancel(double t) => _motion.moveTo(t, 0);

  void _run(int index, {required bool leading}) {
    if (leading) {
      widget.onLeadingAction?.call(index);
    } else {
      widget.onAction(index);
    }
  }

  void _perform(int index, {required bool leading}) {
    close();
    _run(index, leading: leading);
  }

  bool _closesAt(Offset position) {
    final swipe = _swipeKey.currentContext?.findRenderObject();
    return swipe is _RenderSwipe && swipe.closesAt(position);
  }

  // A press on an action yields to the row's drag once the finger moves.
  List<Interaction> _pressOf(int index, {required bool leading}) =>
      _presses.putIfAbsent(
        (index: index, leading: leading),
        () => [
          PressInteraction(
            role: InteractionRole.content,
            onTap: (t) => _perform(index, leading: leading),
          ),
        ],
      );

  // Where an action is drawn now, cut to the row: nowhere while the row is
  // closed or the action stands on the other side, so a closed row's
  // actions take no input and no focus.
  InputZoneFrame? _frameOf(_ActionId zone) {
    final swipe = _swipeKey.currentContext?.findRenderObject();
    if (swipe is! _RenderSwipe || !swipe.hasSize) return null;
    final rect = swipe.actionRect(zone.index, leading: zone.leading);
    if (rect == null) return null;
    return InputZoneFrame(rect.intersect(Offset.zero & swipe.size));
  }

  @override
  Widget build(BuildContext context) {
    final rtl = context.isRightToLeft;
    _motion
      ..fullSwipe = widget.fullSwipe
      ..leadingFullSwipe = widget.leadingFullSwipe
      ..trailingDestructive = widget.destructive
      ..leadingDestructive = widget.leadingDestructive
      ..trailingCount = widget.actionLabels.length
      ..leadingCount = _leadingLabels.length;
    final trailing = widget.actionLabels;
    final leading = _leadingLabels;
    Widget action(int i, {required bool leading}) => ExcludeSemantics(
      child: widget.actionBuilder(
        context,
        GlassSwipeActionDetails(
          index: i,
          leading: leading,
          states: _zones.states((index: i, leading: leading)),
          fullSwiped: i == 0 ? _fullSwiped[leading ? 1 : 0] : _unstretched,
          compact: leading ? _compact.leading : _compact.trailing,
        ),
      ),
    );
    final swipe = _Swipe(
      key: _swipeKey,
      motion: _motion,
      offset: _offset,
      appear: _appear,
      rtl: rtl,
      trailingCount: trailing.length,
      compact: _compact,
      swipedColor: widget.swipedColor,
      revealColor: widget.revealColor,
      children: [
        widget.child,
        for (var i = 0; i < trailing.length; i++) action(i, leading: false),
        for (var i = 0; i < leading.length; i++) action(i, leading: true),
      ],
    );
    // The row's region neither activates nor adjusts, so the actions'
    // zones inside it keep their Space and Enter.
    return MotionScope(
      motion: _motion,
      child: InputRegion(
        interactions: _interactions,
        statesController: widget.statesController,
        semantics: SemanticsProperties(
          customSemanticsActions: {
            for (final (i, label) in trailing.indexed)
              CustomSemanticsAction(label: label): () => widget.onAction(i),
            for (final (i, label) in leading.indexed)
              CustomSemanticsAction(label: label): () =>
                  widget.onLeadingAction?.call(i),
          },
        ),
        child: InputZones<_ActionId>(
          zones: [
            for (final (i, label) in trailing.indexed)
              InputZone<_ActionId>(
                id: (index: i, leading: false),
                interactions: _pressOf(i, leading: false),
                semantics: SemanticsProperties(label: label, button: true),
              ),
            for (final (i, label) in leading.indexed)
              InputZone<_ActionId>(
                id: (index: i, leading: true),
                interactions: _pressOf(i, leading: true),
                semantics: SemanticsProperties(label: label, button: true),
              ),
          ],
          frameOf: _frameOf,
          frames: _offset,
          controller: _zones,
          excludeChildSemantics: false,
          // A touch outside the open row closes it as it comes down.
          child: TapRegion(
            onTapOutside: (_) {
              if (_offset.value != 0) close();
            },
            child: swipe,
          ),
        ),
      ),
    );
  }
}

/// A tap on an open row away from its actions: it closes the row. The row
/// takes such a touch from its content, which it does not hit-test while
/// open, so the content does not hear it.
final class _CloseTap extends Interaction {
  _CloseTap({required this.closesAt, required this.onTap})
    : super(role: InteractionRole.content);

  final bool Function(Offset position) closesAt;
  final VoidCallback onTap;

  bool _touching = false;

  @override
  bool accepts(PointerDownInput down) =>
      super.accepts(down) && closesAt(down.position);

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput() when accepts(input):
        _touching = true;
      case PointerUpInput() when _touching:
        _touching = false;
        onTap();
        return const InteractionUpdate(verdict: .recognized);
      case PointerCancelInput() when _touching:
        _touching = false;
        return const InteractionUpdate(fails: true);
      default:
    }
    return InteractionUpdate.none;
  }
}

/// A swipe action's zone: its index among the actions of its side.
typedef _ActionId = ({int index, bool leading});

/// Whether each side's actions stand as narrow as they go.
typedef _CompactSides = ({
  ValueNotifier<bool> trailing,
  ValueNotifier<bool> leading,
});
