import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/foundation/clock_seconds.dart';
import 'package:apple_liquid_glass/src/foundation/direction.dart';
import 'package:apple_liquid_glass/src/foundation/held_stop.dart';
import 'package:apple_liquid_glass/src/foundation/row_actions.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion_laws/swipe_actions_motion.dart'
    show SwipeActionsMotionInternal, SwipeButton, SwipeLook, SwipeStrip;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/animation.dart' show Spring;
export 'package:apple_liquid_glass/motion_laws.dart' show GlassSwipeSide;

part 'package:apple_liquid_glass/src/raw/swipe_actions_render.dart';

/// Builds one action of a swiped row from [details]; it runs when the row
/// builds, from the first touch on the row or its first opening on, not when
/// the action's states change.
typedef GlassSwipeActionBuilder = Widget Function(
  BuildContext context,
  GlassSwipeActionDetails details,
);

/// One swipe action of a row.
///
/// UIKit: `UIContextualAction`. SwiftUI: a `Button` in `swipeActions`.
/// Flutter: `SlidableAction` of flutter_slidable.
///
/// A [RawGlassSwipeActions] reads its [title], [destructive], [onPressed]
/// and [confirm]; the rest is the look's, which `GlassSwipeActions` draws.
///
/// See also:
///
///  * [RawGlassSwipeActions], the row that shows it.
///  * `GlassSwipeActions`, the row of the iOS look.
@immutable
final class const GlassSwipeAction({
  /// What the action is called: its label, after its [icon] when it has
  /// one unless [showsTitle] is false, and what accessibility reads.
  required final String title,

  /// Called when the action is pressed, performed by a full swipe or by
  /// accessibility, once [confirm] answers true where there is one.
  required final VoidCallback onPressed,

  /// Asked before the action runs, or null to run it at once.
  ///
  /// While the answer is pending the row stands open, or, where the first
  /// trailing action is asked and is [destructive], off its place, by a tap as
  /// by a full swipe, and takes no swipe, tap or close. True runs [onPressed]:
  /// a tapped row then closes, one that a full swipe swept off stays off for
  /// the app to remove. False brings the row back closed, and so does an error,
  /// which goes to [FlutterError.reportError]. A drag another finger has in
  /// flight as it starts ends there, and the row settles as a release with no
  /// speed leaves it.
  ///
  /// Flutter: `Dismissible.confirmDismiss`. UIKit: the handler's
  /// `completionHandler(actionPerformed)`. Measured on the iOS 27.3 simulator:
  /// where a collection view list has the row wait, and how it brings the row
  /// back on `completion(false)`.
  final Future<bool> Function()? confirm,

  /// Shown before [title], usually an [Icon]: the button is then a capsule 12 +
  /// 20 + 4 + the title's width + 12 points wide, the icon centered in a 20
  /// point room, as UIKit draws an action with an image and a title.
  ///
  /// Measured on the iOS 27.2 simulator (swipe actions passport, "Geometry").
  final Widget? icon,

  /// Whether an action with an [icon] shows its [title] beside it; false draws
  /// the icon alone in a capsule 60 points wide, as UIKit draws an action with
  /// an image and no title.
  ///
  /// Measured on the iOS 27.2 simulator (swipe actions passport, "Geometry").
  final bool showsTitle = true,

  /// Whether the action destroys, as a delete does (UIKit `.destructive`), and
  /// so takes its row away.
  ///
  /// The first trailing one sweeps the row off its place, pressed or performed
  /// by a full swipe; a pressed one brings it home again unless the app removes
  /// it. A full swipe of a side whose first action destroys commits nearer the
  /// row's far edge (`SwipeActionsMotion.commitDistance`), and the iOS look
  /// fills it with systemRed.
  ///
  /// Measured on the iOS 27.3 simulator, in a collection view list; a table
  /// view has the row of a pressed action wait open. NEAR: one that destroys
  /// behind another action, or on the leading side, sweeps no row off here,
  /// which is not measured.
  final bool destructive = false,

  /// The action's fill, over the look's: systemRed for a destructive action,
  /// systemGray3 otherwise, by default.
  final Color? backgroundColor,

  /// The color of the action's label, over the look's: by default white on
  /// the system fills, as UIKit draws it, and on a [backgroundColor] of the
  /// app's white or black, whichever reads on it (the prominent glass
  /// button's rule, not measured on an action).
  final Color? foregroundColor,
}) {
  /// Creates an action titled [title].
  this;
}

/// What a [GlassSwipeActionBuilder] builds an action from.
///
/// See also:
///
///  * [RawGlassSwipeActions], which builds its actions with these.
///  * `GlassSwipeActionButton`, the action of the iOS look.
@immutable
final class const GlassSwipeActionDetails({
  /// The action to build.
  required final GlassSwipeAction action,

  /// The actions of [action]'s side, the first outermost, which a look sizes
  /// its buttons by.
  required final List<GlassSwipeAction> actions,

  /// Which of [actions] this is: 0 is the first, outermost at the row's edge.
  required final int index,

  /// The side the action stands on.
  required final GlassSwipeSide side,

  /// The action's states as they change: pressed, hovered and focused.
  ///
  /// A look hands it to what draws the focus ring and the hover response, which
  /// follow it without a rebuild.
  required final ValueListenable<Set<WidgetState>> statesListenable,

  /// How much of the action shows, in every frame: 0 gone, 1 all of it, and
  /// past 1 on the overshoot of a bouncy spring.
  ///
  /// The row already scales the whole action in and out about its middle, under
  /// a finger too, and fades it. A look follows this to do more on the way,
  /// such as turn upright.
  required final ValueListenable<double> shown,

  /// Whether a full swipe stretches the action past the others: the first of
  /// its side, once the swipe passes the commit and while the release performs
  /// it, as long as the row stands past the side's strip. A pressed action that
  /// sweeps the row off its place ([GlassSwipeAction.destructive]) stretches as
  /// one a full swipe performs.
  ///
  /// Measured: UIKit then stands a destructive action's content at its edge
  /// toward the row, 16 points in (32 for an image alone).
  required final ValueListenable<bool> fullSwiped,

  /// Whether the row is too narrow for the actions of this side at their own
  /// widths, so each stands as narrow as it goes: its least intrinsic width.
  ///
  /// UIKit then draws an action with an image and a title without its title. It
  /// changes as the row lays out, before the actions do, so a look that reads
  /// it in its own layout follows it in the same frame.
  required final ValueListenable<bool> compact,
}) {
  /// Describes the action at [index] of a side.
  this;
}

/// Opens and closes a swiped row from code, and tells which of its sides is
/// open.
///
/// Flutter: `MenuController`, `ExpansibleController`. SwiftUI reports the
/// state through `swipeActions(onPresentationChanged:)`; UIKit has no door
/// that opens a row.
///
/// It notifies its listeners as [openSide] changes: when a swipe starts to
/// open the row or [open] runs, and when a close begins (a tap away, a
/// scroll, another row of its [RawGlassSwipeGroup], [close], a release that
/// closes) or a full swipe performs. A row taking the controller or letting go
/// of it changes [openSide] too; as that happens while the tree builds or
/// unmounts, the controller notifies after the frame.
///
/// The newest row given the controller holds it, and a row lets go of it
/// only while it still holds it, as `MenuController` does with its anchors;
/// its listeners stay with the controller.
///
/// See also:
///
///  * [RawGlassSwipeActions] and `GlassSwipeActions`, which take one.
base class GlassSwipeActionsController() extends ChangeNotifier {
  /// Creates a controller no row has taken yet.
  this;

  _RawGlassSwipeActionsState? _row;

  // The side the listeners last heard.
  GlassSwipeSide? _heard;

  bool _disposed = false;

  /// The side whose actions show, or null while the row is closed or
  /// closing, or while no row holds the controller.
  GlassSwipeSide? get openSide => _row?._stand.side;

  /// Opens the row on [side]'s actions, as a list row's delete control does.
  ///
  /// With the keyboard, the focus goes from the row to the side's first
  /// action, and back as the row closes, by Escape too.
  ///
  /// Nothing happens while the side has no actions, an action's confirm is
  /// pending or a full swipe has swept the row off, or once the row has left
  /// its list.
  void open([GlassSwipeSide side = GlassSwipeSide.trailing]) {
    assert(
      _row != null,
      'GlassSwipeActionsController.open needs a row: give the controller to '
      'a RawGlassSwipeActions or a GlassSwipeActions first.',
    );
    _row?._openTo(side);
  }

  /// Settles the row closed; nothing happens while no row holds the
  /// controller or an action's confirm is pending, or once the row has left
  /// its list.
  void close() => _row?._close();

  void _hold(_RawGlassSwipeActionsState row) {
    _row = row;
    _sideChanged();
  }

  void _detach(_RawGlassSwipeActionsState row) {
    if (!identical(_row, row)) return;
    _row = null;
    _sideChanged();
  }

  // Rows take and let go of the controller while the tree builds or unmounts,
  // where a listener's setState throws.
  void _sideChanged() => tellApp(() {
    if (_disposed || openSide == _heard) return;
    _heard = openSide;
    notifyListeners();
  });

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// A row that a finger swipes sideways to show its actions, with the
/// behavior of iOS 27's swipe actions and no look of its own beyond the
/// colors it is given: [actionBuilder] draws each action.
///
/// UIKit: `trailingSwipeActionsConfigurationForRowAt` and
/// `leadingSwipeActionsConfigurationForRowAt`. SwiftUI: `swipeActions`.
/// Flutter: `Slidable` of flutter_slidable.
///
/// A swipe toward the leading edge shows the [trailing] actions at the trailing
/// edge, one toward the trailing edge the [leading] actions at the leading
/// edge, each side's first action outermost; a side without actions does not
/// move. The row follows the finger once it has gone 25 points, and several
/// fingers on it by the middle between them, until the last lifts. Released
/// faster than 50 points a second it settles open when the finger moved it open
/// and closed when it moved it back; slower, open when it stands more than half
/// its actions' width open, else closed. With [trailingFullSwipe] (or
/// [leadingFullSwipe]) the row follows the finger past its actions, and a move
/// that takes it far enough commits, with UIKit's resistance past the commit.
/// One that destroys commits sooner as the finger comes near the far edge of
/// the list, which a swipe from the middle of the row reaches first, and the
/// row goes on to where the commit is. Released there the row performs the
/// first action, as UIKit's `performsFirstActionWithFullSwipe`: a destructive
/// trailing one with the row swept off, any other with the row on its way home.
/// The swept row takes no swipe and no action until it has closed. Brought back
/// under the commit it goes by the release rule above. A release never commits,
/// so a quick flick that ends short only opens the row ([SwipeActionsMotion]).
/// Crossing into the commit plays a light impact and leaving it a selection
/// tick, the nearest Flutter has to the "confirm in" and "confirm out" patterns
/// UIKit plays there; a `MotionHapticScope` turns them off. An action with a
/// [GlassSwipeAction.confirm] holds the row until the confirm answers: open, or
/// off its place where the action takes it there.
///
/// Pressed, a destructive first trailing action sweeps the row off its place as
/// a full swipe of it does, unless the app removes the row at once. Once it has
/// run, or its confirm answered no, the row comes home.
///
/// The actions stand where UIKit's buttons do: each in a room 8 points
/// shorter than the strip under the row (44 in a 53 point row), centered
/// on it, 10 points apart and 10 from the row's edge; the whole room takes
/// the action's input, also where its look draws a shorter button. A
/// side's actions are all as wide as the widest's maximum intrinsic width
/// where the row holds them so, else each as wide as its own, and where
/// the row does not hold even that, each as narrow as its minimum
/// intrinsic width, which [GlassSwipeActionDetails.compact] tells. What is
/// wider than the row then, its list cuts. An action is laid out whole from
/// the start: under a finger it scales in about its middle and fades in as its
/// place opens, and after a release it goes whole, or away as the row closes,
/// from where it stands, on a spring that overshoots a little. With a full
/// swipe the first stretches while the others fade, and covers them past the
/// commit of one that does not destroy.
/// Under a finger and on its way to a stop off its place the row is drawn on
/// [swipedColor] (UIKit's systemGray5) with round corners toward the actions,
/// 26 points at most, and the strip behind the actions shows [revealColor] (the
/// page's background: UIKit cuts the card there). As it starts home the row
/// stands on its own ground again, with no corners. In a right-to-left context
/// the sides swap.
///
/// A swipe may begin on a control in the row that only a tap answers, as a
/// button or a page control whose dots the finger does not scrub: the row takes
/// the finger, and the control hears no tap. So it does from a stepper, from a
/// momentary segmented control, which has called its segment by then, and from
/// a switch whose thumb the finger did not hold first. One that a drag moves,
/// as a slider or a segmented control, keeps the finger that drags it.
///
/// A tap on the open row away from its actions closes it, and the row's content
/// does not hear it; so does a scroll of the scroll view around the row, a
/// swipe of another row of the same [RawGlassSwipeGroup], or a drag that picks
/// the row up (`MotionDragSource`). A row that closes under the finger that
/// drags it stays closed until the next touch. A row that leaves its list
/// (`MotionLayout`) open, under a finger or swept off, or as the answer to its
/// action, goes on off its place, and the first action of its side covers it as
/// the rows below close up; one already on its way home goes on closing.
/// Neither turns round unless the row comes back into the list. A [controller]
/// opens and closes the row from code and hears which side is open.
/// Accessibility offers the actions as custom actions of the row, as UIKit
/// does, which is also how iOS's Full Keyboard Access reaches them. A closed
/// row's actions take no input and are no Tab stops; an open row's actions are
/// buttons with their labels, one Tab stop each, before the row, and Space and
/// Enter press the focused one.
///
/// The context menu key and Shift+F10 open the row the keyboard focus is in,
/// on its [trailing] actions first and on the [leading] ones with the next
/// press, and give the focus to the side's first action; Escape closes the row
/// and gives it back. A row that holds no control is a Tab stop of its own for
/// that, under its [focusDecoration]. Where a context menu takes the keys,
/// around the row or in it, they open that menu.
///
/// Fidelity. Measured: the 25 point start, the release rule and the full
/// swipe's commit (swipe actions passport, "The swipe handler's rules").
/// Measured on the iOS 27.2 simulator: the actions' rooms, gaps and colors
/// (swipe actions passport, "Geometry" and "Look"). Measured on the iOS 27.3
/// simulator: actions wider than the row keep their widths and open it past its
/// own, and which controls leave a swipe their finger, at 600 points a second
/// and after a rest. NEAR, ours: the keys that open the row and where the focus
/// goes; iOS gives these keys to no row.
///
/// See also:
///
///  * `GlassSwipeActions`, the row of the iOS look built on it.
///  * [GlassSwipeAction], one of its actions.
///  * [SwipeActionsMotion], how the row and its actions move.
///  * [RawGlassSwipeGroup], which keeps one row of a list open.
///  * [Dismissible], which asks for a key as this does in a list whose rows
///    come and go: without one the row after a removed one takes its place
///    swept off.
class const RawGlassSwipeActions({
  /// Builds each action, of either side, at the size the row gives it: the
  /// action's whole place, or, for one a full swipe stretches, as wide as it
  /// stands at the moment.
  required final GlassSwipeActionBuilder actionBuilder,

  /// The row.
  required final Widget child,

  /// The trailing actions, the first at the trailing edge.
  final List<GlassSwipeAction> trailing = const [],

  /// The leading actions, the first at the leading edge.
  final List<GlassSwipeAction> leading = const [],

  /// Whether a full swipe performs the first trailing action: a
  /// [GlassSwipeAction.destructive] one sweeps the row off, for the app to
  /// remove, and any other sends it home.
  final bool trailingFullSwipe = true,

  /// Whether a full swipe performs the first leading action.
  final bool leadingFullSwipe = true,

  /// What a swiped row is drawn on, until it starts home, or null for
  /// nothing.
  final Color? swipedColor,

  /// What shows behind the open strip, or null for what lies under the
  /// row.
  final Color? revealColor,

  /// What is drawn over the row, and moves with it, while the row is a Tab stop
  /// of its own and has the focus; null for nothing.
  final Decoration? focusDecoration,

  /// The spring the row opens, closes and settles on in place of the measured
  /// one, unless Reduce Motion is on; null for that.
  final Spring? spring,

  /// The spring the actions scale on, under a finger and as the row opens and
  /// closes, in place of the measured ones, unless Reduce Motion is on; null
  /// for those.
  final Spring? actionSpring,

  /// The time between two actions that scale in as the row opens, the
  /// outermost first, unless Reduce Motion is on; none by default, as on iOS.
  final Duration stagger = Duration.zero,

  /// Opens and closes the row from code and hears which side is open, or
  /// null.
  final GlassSwipeActionsController? controller,

  /// Where the row publishes its states, or null.
  ///
  /// The row writes the states it keeps: dragged, and disabled while it has
  /// no actions; a state another writer puts there, such as an app's
  /// selected, stays, as on Flutter's buttons.
  final WidgetStatesController? statesController,
  super.key,
}) extends StatefulWidget {
  /// Creates a row that shows [trailing] and [leading] when swiped.
  this;

  @override
  State<RawGlassSwipeActions> createState() => _RawGlassSwipeActionsState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        IterableProperty<GlassSwipeAction>(
          'trailing',
          trailing,
          defaultValue: const <GlassSwipeAction>[],
        ),
      )
      ..add(
        IterableProperty<GlassSwipeAction>(
          'leading',
          leading,
          defaultValue: const <GlassSwipeAction>[],
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'trailingFullSwipe',
          trailingFullSwipe,
          defaultValue: true,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'leadingFullSwipe',
          leadingFullSwipe,
          defaultValue: true,
        ),
      )
      ..add(ColorProperty('swipedColor', swipedColor, defaultValue: null))
      ..add(ColorProperty('revealColor', revealColor, defaultValue: null))
      ..add(
        DiagnosticsProperty<Decoration>(
          'focusDecoration',
          focusDecoration,
          defaultValue: null,
        ),
      )
      ..add(DiagnosticsProperty<Spring>('spring', spring, defaultValue: null))
      ..add(
        DiagnosticsProperty<Spring>(
          'actionSpring',
          actionSpring,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<Duration>(
          'stagger',
          stagger,
          defaultValue: Duration.zero,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassSwipeActionsController>(
          'controller',
          controller,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<WidgetStatesController>(
          'statesController',
          statesController,
          defaultValue: null,
        ),
      );
  }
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
class const RawGlassSwipeGroup({
  /// The subtree holding the rows.
  required final Widget child,
  super.key,
}) extends StatefulWidget {
  /// Groups the swiped rows in [child].
  this;

  @override
  State<RawGlassSwipeGroup> createState() => _RawGlassSwipeGroupState();
}

class _RawGlassSwipeGroupState() extends State<RawGlassSwipeGroup> {
  final _open = _OpenRow();

  @override
  void dispose() {
    _open.swiped.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _OpenRowScope(open: _open, child: widget.child);
}

class const _OpenRowScope({required final _OpenRow open, required super.child})
    extends InheritedWidget {
  static _OpenRow? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_OpenRowScope>()?.open;

  @override
  bool updateShouldNotify(_OpenRowScope oldWidget) => false;
}

/// The place of a row of a list among the rows of its [RawGlassSwipeGroup], the
/// first at 0.
@internal
class const SwipePlace({
  required final int index,

  /// What of the row's sides lies under a notch or a bar, where its actions do
  /// not stand.
  required final EdgeInsets sides,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// The [sides] of the row at [context].
  static EdgeInsets sidesOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SwipePlace>()?.sides ??
      EdgeInsets.zero;

  static _RowAt? _of(BuildContext context) {
    final row = context.getElementForInheritedWidgetOfExactType<SwipePlace>();
    if (row == null) return null;
    final place = context.dependOnInheritedElement(row) as SwipePlace;
    return (row: row, index: place.index);
  }

  @override
  bool updateShouldNotify(SwipePlace oldWidget) =>
      index != oldWidget.index || sides != oldWidget.sides;
}

/// A row at its [SwipePlace]: a row on its way out of its list keeps the index
/// that the next row already has.
typedef _RowAt = ({Element row, int index});

/// A row that is swiped, and its [SwipePlace] where it has one.
typedef _Swiped = ({_RawGlassSwipeActionsState by, _RowAt? at});

/// The line under a row of a list, which hides while that row or the next one
/// of its [RawGlassSwipeGroup] is swiped.
@internal
@immutable
final class const SwipeLine._({
  /// The swiped row of the group, which the line changes with.
  required final ValueListenable<_Swiped?> swiped,
  required final _RowAt _under,
}) {
  /// The line under the row at [context], or null for a row without a
  /// [SwipePlace] in a group.
  static SwipeLine? maybeOf(BuildContext context) =>
      switch ((_OpenRowScope.maybeOf(context), SwipePlace._of(context))) {
        (final group?, final place?) => SwipeLine._(
          swiped: group.swiped,
          under: place,
        ),
        _ => null,
      };

  /// Whether the line hides now.
  bool get hides => switch (swiped.value?.at) {
    null => false,
    (:final row, :final index) =>
      identical(row, _under.row) || index == _under.index + 1,
  };

  @override
  bool operator ==(Object other) =>
      other is SwipeLine &&
      identical(other.swiped, swiped) &&
      other._under == _under;

  @override
  int get hashCode => Object.hash(swiped, _under);
}

final class _OpenRow() {
  _RawGlassSwipeActionsState? _row;

  /// The row that is swiped, the last that started where several are.
  final swiped = ValueNotifier<_Swiped?>(null);

  void opened(_RawGlassSwipeActionsState row) {
    final open = _row;
    if (open != null && !identical(open, row)) open._close();
    _row = row;
  }

  void closed(_RawGlassSwipeActionsState row) {
    if (identical(_row, row)) _row = null;
  }

  void swipes(_RawGlassSwipeActionsState row, {required bool swiped}) {
    if (swiped) {
      this.swiped.value = (by: row, at: row._at);
    } else if (identical(this.swiped.value?.by, row)) {
      this.swiped.value = null;
    }
  }
}

/// Where a swiped row stands: all that its widget knows of it beside where its
/// motion has it.
///
/// [_RawGlassSwipeActionsState._stands] alone changes it, and tells the row's
/// group and its controller what changed.
@immutable
sealed class const _Stand({
  /// Whether an action's confirm is pending, which holds the row.
  final bool asks = false,
}) {
  /// The side whose actions show, as the controller reports it.
  GlassSwipeSide? get side => null;

  /// Whether no finger moves the row and no action of it runs.
  bool get taken => asks;

  /// The same place, with a confirm pending or answered.
  _Stand asking(bool asks);
}

/// In its place, or on its way there.
final class const _Home({
  super.asks,

  /// Whether an action ran since the last frame, so that a row that leaves its
  /// list now leaves in answer to it.
  final bool answers = false,
}) extends _Stand {
  @override
  _Home asking(bool asks) => _Home(asks: asks, answers: answers);
}

/// Off its place by its actions, the one row of its group that is.
sealed class const _Shown({
  super.asks,

  /// What a finger or an opening did before the actions were first laid out.
  /// Their widths say where the row opens and where a swipe commits, so it goes
  /// there in the layout that tells them: a finger may come down, swipe and
  /// lift between two frames.
  final List<VoidCallback> early = const [],
}) extends _Stand {
  _Shown after(List<VoidCallback> early);
}

/// Under the finger that drags it, which has lost it once an action asks.
final class const _Dragged(
  /// The side the finger showed last, or null until it showed one.
  @override final GlassSwipeSide? side, {
  super.early,
}) extends _Shown {
  @override
  _Dragged after(List<VoidCallback> early) => _Dragged(side, early: early);

  @override
  _Dragged asking(bool asks) {
    assert(!asks, 'An action takes the row from its finger before it asks.');
    return this;
  }
}

/// Open on its actions, or on its way there.
final class const _Open(
  @override final GlassSwipeSide side, {
  super.asks,
  super.early,
}) extends _Shown {
  @override
  _Open after(List<VoidCallback> early) =>
      _Open(side, asks: asks, early: early);

  @override
  _Open asking(bool asks) => _Open(side, asks: asks, early: early);
}

/// Off its place, where its first trailing action swept it, which destroys.
final class const _Swept({
  super.asks,

  /// Whether the action was pressed, and not a full swipe released: the row
  /// then closes once it ran, as any other does.
  final bool pressed = false,

  /// Whether the action ran, which leaves the row to its app.
  final bool ran = false,
}) extends _Stand {
  @override
  GlassSwipeSide? get side => ran ? null : GlassSwipeSide.trailing;

  @override
  bool get taken => true;

  @override
  _Swept asking(bool asks) => _Swept(asks: asks, pressed: pressed, ran: ran);
}

/// Out of its list, which draws it leaving.
final class const _Gone({super.asks}) extends _Stand {
  @override
  bool get taken => true;

  @override
  _Gone asking(bool asks) => _Gone(asks: asks);
}

/// How far a row is with its actions. A list has many rows, and few are swiped.
enum _Actions() {
  /// None is built, until a finger comes down on the row, a slop before it
  /// swipes, or the row is first opened.
  unbuilt,

  /// They are built, and their first layout is to come.
  built,

  /// They were laid out, so the motion knows their widths.
  laidOut,
}

/// Whether a full swipe stretches the first action of a side.
///
/// It tells a commit with the finger that makes it ([look]), so that what a
/// look moves by it sets out in the frame the row does; anything else it tells
/// in the frame that changes it.
class _FullSwiped(final MotionSelection<bool> _shown)
    extends ValueNotifier<bool> {
  this : super(_shown.value) {
    _shown.addListener(look);
  }

  void look() => value = _shown.value;

  @override
  void dispose() {
    _shown.removeListener(look);
    super.dispose();
  }
}

class _RawGlassSwipeActionsState() extends State<RawGlassSwipeActions> {
  late final _motion = SwipeActionsMotion(clock: MotionClockScope.of(context));
  late final _offset = _motion.select((m) => m.offset);
  late final _strip = _motion.select(
    (m) => m.strip,
    equals: (a, b) => a.side == b.side && listEquals(a.buttons, b.buttons),
  );
  // The group's lines only paint what they hear, so it tells them in the
  // frame that changes it.
  late final _swiped = _motion.select((m) => m.swiped)
    ..addRenderListener(_tellSwiped);
  late final _presence = _motion.select(
    (m) => (
      looks: m.looks,
      ground: m.swiped ? double.infinity : m.offset.abs(),
    ),
    equals: (a, b) => a.ground == b.ground && listEquals(a.looks, b.looks),
  );
  late final _fullSwiped = [
    for (final leading in [false, true])
      _FullSwiped(
        _motion.select(
          (m) => m.fullSwipeStretches && (m.offset > 0) == leading,
        ),
      ),
  ];
  final _unstretched = ValueNotifier(false);
  final _compact = (
    trailing: ValueNotifier(false),
    leading: ValueNotifier(false),
  );
  late final _drag = _SwipeDrag(
    onDown: _buildActions,
    joinsAt: _joinsAt,
    canStart: _canStart,
    onStart: _start,
    onUpdate: _update,
    onEnd: _end,
    onCancel: _cancel,
  );
  late final List<Interaction> _interactions = [
    _drag,
    _CloseTap(closesAt: _closesAt, onTap: _close),
  ];
  final Map<_ActionId, List<Interaction>> _presses = {};
  final Map<_ActionId, MotionSelection<double>> _shown = {};
  final _swipeKey = GlobalKey(debugLabel: 'swipe');
  final _zones = InputZonesController<_ActionId>();
  final _focus = HeldStopNode(debugLabel: 'GlassSwipeActions');
  bool _focused = false;
  _OpenRow? _group;
  _RowAt? _at;
  ScrollableState? _list;
  ScrollPosition? _scroll;

  // The row's item of its list while it leaves, and what it leaves on.
  ValueListenable<LayoutItem>? _item;
  LayoutLeave? _leaves;

  // How far a drag has lifted the row, or null where none can.
  ValueListenable<double>? _lifted;

  _Stand _stand = const _Home();
  _Actions _actions = _Actions.unbuilt;

  // The one door to [_stand].
  void _stands(_Stand next) {
    final from = _stand;
    _stand = next;
    if (next is! _Shown) {
      FocusManager.instance.removeEarlyKeyEventHandler(_keyed);
      _group?.closed(this);
    } else if (from is! _Shown) {
      FocusManager.instance.addEarlyKeyEventHandler(_keyed);
      _group?.opened(this);
    }
    if (next.side == from.side) return;
    final controller = widget.controller;
    if (controller != null && identical(controller._row, this)) {
      controller._sideChanged();
    }
  }

  // [move] moves the row and says where it stands: now, or in the first layout
  // of its actions, until which it stands at [meanwhile].
  void _move(_Shown meanwhile, VoidCallback move) =>
      _actions == _Actions.laidOut
      ? move()
      : _stands(meanwhile.after([...meanwhile.early, move]));

  List<GlassSwipeAction> _actionsOf({required bool leading}) =>
      leading ? widget.leading : widget.trailing;

  // The actions drawn: those of the row, or on the side it still stands off
  // its place by, once its app took them away, those it had there. They take no
  // input any more.
  late List<GlassSwipeAction> _trailing = widget.trailing;
  late List<GlassSwipeAction> _leading = widget.leading;

  void _draw({bool all = false}) {
    final value = all ? 0 : _offset.value;
    if (value >= 0 || widget.trailing.isNotEmpty) _trailing = widget.trailing;
    if (value <= 0 || widget.leading.isNotEmpty) _leading = widget.leading;
  }

  // Whether the row stands off its place by a side its app gives no actions.
  bool get _bare {
    final value = _offset.value;
    return value != 0 && _actionsOf(leading: value > 0).isEmpty;
  }

  @override
  void initState() {
    super.initState();
    widget.controller?._hold(this);
    _focus.addListener(_focusChanged);
    _menuKeys.add();
  }

  @override
  void didUpdateWidget(RawGlassSwipeActions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.controller, oldWidget.controller)) {
      oldWidget.controller?._detach(this);
      widget.controller?._hold(this);
    }
    _draw();
    if (_bare) _close();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final group = _OpenRowScope.maybeOf(context);
    if (!identical(group, _group)) {
      _tellSwiped(false);
      _group?.closed(this);
      _group = group;
      // A row that moves to another group open is the open one there.
      if (_stand is _Shown) group?.opened(this);
    }
    _at = SwipePlace._of(context);
    _tellSwiped();
    _list = Scrollable.maybeOf(context);
    final scroll = _list?.position;
    if (!identical(scroll, _scroll)) {
      _scroll?.isScrollingNotifier.removeListener(_scrolled);
      _scroll = scroll;
      scroll?.isScrollingNotifier.addListener(_scrolled);
    }
    _hearLift(MotionDragSource.liftOf(context));
    final leaving = MotionLayout.leavingOf(context);
    _follow(leaving ? MotionLayout.maybeItemOf(context) : null);
    if (leaving != (_stand is _Gone)) leaving ? _leave() : _return();
  }

  // Its lines are free in the frame it goes in, which has painted by the time
  // it is disposed of: a repaint asked for then waits for another frame.
  @override
  void deactivate() {
    _tellSwiped(false);
    super.deactivate();
  }

  @override
  void dispose() {
    widget.controller?._detach(this);
    _scroll?.isScrollingNotifier.removeListener(_scrolled);
    _group?.closed(this);
    _swiped.removeRenderListener(_tellSwiped);
    _follow(null);
    _hearLift(null);
    if (_awaited != null) _strip.removeListener(_giveFocus);
    FocusManager.instance.removeEarlyKeyEventHandler(_keyed);
    _menuKeys.remove();
    _focus.dispose();
    _zones.dispose();
    if (_actions != _Actions.unbuilt) {
      for (final fullSwiped in _fullSwiped) {
        fullSwiped.dispose();
      }
    }
    _unstretched.dispose();
    _compact.trailing.dispose();
    _compact.leading.dispose();
    super.dispose();
  }

  // An open row that a drag picks up closes in the hand, as one closes that
  // scrolls. Not measured.
  void _hearLift(ValueListenable<double>? lift) {
    if (identical(lift, _lifted)) return;
    _lifted?.removeListener(_pickedUp);
    _lifted = lift?..addListener(_pickedUp);
  }

  void _pickedUp() {
    if ((_lifted?.value ?? 0) > 0) _close();
  }

  // The list plans the leave of its row in the layout after the build that lets
  // it go, and tells of it in that frame.
  void _follow(ValueListenable<LayoutItem>? item) {
    if (identical(item, _item)) return;
    if (_item case final MotionSelection<LayoutItem> old) {
      old.removeRenderListener(_planned);
    }
    _item = item;
    _leaves = null;
    if (item case final MotionSelection<LayoutItem> item) {
      item.addRenderListener(_planned);
    }
  }

  void _planned() {
    final leave = _item?.value.leave;
    if (leave == null || leave == _leaves) return;
    _leaves = leave;
    _motion.leaveOn(
      _motion.clock.now,
      leave.animation,
      delay: leave.delay,
    );
  }

  void _tellSwiped([bool? swiped]) =>
      _group?.swipes(this, swiped: swiped ?? _swiped.value);

  void _scrolled() {
    if (_scroll?.isScrollingNotifier.value ?? false) _close();
  }

  // Settles the row closed from wherever it stands. A finger that drags it
  // has lost it, and takes it again only with its next touch.
  void _close() {
    if (_stand.asks || _stand is _Home || _stand is _Gone) return;
    _goHome();
  }

  void _goHome() {
    _motion.moveTo(_motion.clock.now, 0);
    _stands(_Home(asks: _stand.asks));
  }

  // A row deleted off its place, or in answer to its action, goes off under
  // its actions. One on its way home goes on closing.
  void _leave() {
    final value = _offset.value;
    final off = switch (_stand) {
      _Home(:final answers) => answers,
      _ => true,
    };
    if (off && value != 0 && _actionsOf(leading: value > 0).isNotEmpty) {
      _motion.leave(_motion.clock.now);
    } else {
      _close();
    }
    _stands(_Gone(asks: _stand.asks));
  }

  // A row that is back in its list closes. Another may have held its controller
  // meanwhile, the row its app showed in its place.
  void _return() {
    _goHome();
    widget.controller?._hold(this);
  }

  void _openTo(GlassSwipeSide side, {bool byKeys = false}) {
    if (_stand.taken || _actionsAt(side).isEmpty) return;
    final now = _motion.clock.now;
    _move(_Open(side), () {
      _motion.open(now, side: side);
      _stands(_Open(side, asks: _stand.asks));
    });
    _buildActions();
    _awaitFocus(side, byKeys: byKeys);
  }

  List<GlassSwipeAction> _actionsAt(GlassSwipeSide side) =>
      _actionsOf(leading: side == GlassSwipeSide.leading);

  // Opens the row for a key, on the trailing actions first and on the other
  // side's with the next; false for a row with no actions. NEAR, ours: iOS
  // lists a row's actions under Full Keyboard Access alone.
  bool _openByKeys() {
    if (widget.trailing.isEmpty && widget.leading.isEmpty) return false;
    if (_stand is _Dragged) return true;
    final open = _stand.side;
    final next = [
      GlassSwipeSide.trailing,
      GlassSwipeSide.leading,
    ].where((side) => side != open && _actionsAt(side).isNotEmpty).firstOrNull;
    if (next != null) _openTo(next, byKeys: true);
    return true;
  }

  void _focusChanged() {
    if (_focus.hasPrimaryFocus == _focused || !mounted) return;
    setState(() => _focused = _focus.hasPrimaryFocus);
  }

  // What had the focus as the row opened to a side, and the action that takes
  // it once it shows: the row carries off what the keyboard stood on, a list's
  // delete control among them. The focus goes back as the action goes. NEAR:
  // not measured with a keyboard.
  ({FocusNode from, _ActionId to})? _awaited;

  void _awaitFocus(GlassSwipeSide side, {required bool byKeys}) {
    final from = FocusManager.instance.primaryFocus;
    if (!byKeys && (!KeyboardUse.inUse || !_holds(from))) return;
    if (_awaited == null) _strip.addListener(_giveFocus);
    _awaited = (
      from: from!,
      to: (index: 0, leading: side == GlassSwipeSide.leading),
    );
  }

  // Escape closes the open row the keyboard is in, ahead of what lies around
  // it. A row at rest, of which a page has thousands, hears no key. NEAR: not
  // measured with a keyboard.
  KeyEventResult _keyed(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        _stand.asks ||
        !_holds(FocusManager.instance.primaryFocus)) {
      return KeyEventResult.ignored;
    }
    _close();
    return KeyEventResult.handled;
  }

  bool _holds(FocusNode? node) => identical(
    node?.context?.findAncestorStateOfType<_RawGlassSwipeActionsState>(),
    this,
  );

  void _giveFocus() {
    if (_awaited case (:final from, :final to)
        when _stand is _Open &&
            from.hasPrimaryFocus &&
            !_zones.requestFocus(to)) {
      return;
    }
    _awaited = null;
    _strip.removeListener(_giveFocus);
  }

  void _buildActions() {
    if (_actions != _Actions.unbuilt) return;
    // The next frame, the first that moves the row, builds the actions, and
    // does so as it begins: an app may open the row as it builds. It wakes the
    // clock now, so the row moves from now on, as one whose actions are built.
    _motion.clock.schedulePublish(() {
      if (!mounted || _actions != _Actions.unbuilt) return;
      setState(() => _actions = _Actions.built);
    });
  }

  void _laidOut() {
    if (_actions != _Actions.built) {
      assert(
        _motion.held == (_stand is _Dragged),
        'The motion of a row held: ${_motion.held}, which stands at $_stand.',
      );
      return;
    }
    _actions = _Actions.laidOut;
    final shown = _stand;
    if (shown is! _Shown || shown.early.isEmpty) return;
    _stands(shown.after(const []));
    for (final move in shown.early) {
      move();
    }
    _motion.advance(_motion.clock.now);
    final swipe = _swipeKey.currentContext?.findRenderObject();
    if (swipe is _RenderSwipe) swipe.follow();
    _tellSwiped();
  }

  // Toward a side with no actions a row in its place has nowhere to go, and
  // leaves the finger to the page's swipe back.
  bool _canStart(DragInteractionDetails details) =>
      _stand is! _Home ||
      _actionsOf(leading: details.translation.dx > 0).isNotEmpty;

  void _start(DragInteractionDetails details) {
    if (_stand.taken) return;
    if (_bare) setState(() => _draw(all: true));
    final early = switch (_stand) {
      _Shown(:final early) => early,
      _ => const <VoidCallback>[],
    };
    _move(_Dragged(_stand.side, early: early), () {
      if (_stand.taken) return;
      _motion.grab(details.time);
      _stands(_Dragged(_stand.side));
    });
    _update(details);
  }

  void _update(DragInteractionDetails details) {
    final dragged = _stand;
    if (dragged is! _Dragged) return;
    final list = (_list?.context ?? context).findRenderObject()! as RenderBox;
    final x = list.globalToLocal(_drag.position).dx;
    final width = list.size.width;
    final touchX = context.isRightToLeft ? width - x : x;
    final velocity = _drag.velocity;
    _move(dragged, () {
      if (_stand is! _Dragged) return;
      final committed = _motion.isCommitted;
      _motion.drag(
        details.time,
        details.translation.dx,
        touchX: touchX,
        listWidth: width,
        velocity: velocity,
      );
      if (_motion.isCommitted != committed) {
        for (final fullSwiped in _fullSwiped) {
          fullSwiped.look();
        }
        (_motion.isCommitted
                ? MotionHaptic.lightImpact
                : MotionHaptic.selection)
            .play(context);
      }
      // Where the finger has the row, which may still be on its way there.
      final value = _motion.offsetValue.target;
      if (value != 0) {
        _stands(
          _Dragged(
            value > 0 ? GlassSwipeSide.leading : GlassSwipeSide.trailing,
          ),
        );
      }
    });
  }

  void _end(DragInteractionDetails details) {
    if (_stand case final _Dragged dragged) {
      _move(dragged, () => _lift(details));
    }
  }

  void _lift(DragInteractionDetails details) {
    if (_stand is! _Dragged) return;
    final actions = _actionsOf(leading: _motion.offsetValue.target > 0);
    final release = _letGo(
      details.time,
      details.velocity.dx,
      canPerform: actions.isNotEmpty,
    );
    if (release == SwipeRelease.performs) tellApp(() => _run(actions.first));
  }

  // The finger lets go of the row, which goes where that sends it.
  SwipeRelease _letGo(double t, double velocity, {required bool canPerform}) {
    final SwipeReleaseResult(:release, :side) = _motion.release(
      t,
      velocity,
      canPerform: canPerform,
    );
    _stands(
      _motion.offsetValue.target == 0
          ? const _Home()
          : release == SwipeRelease.performs
          ? const _Swept()
          : _Open(side),
    );
    return release;
  }

  void _cancel(double t) {
    if (_stand is _Dragged) _close();
  }

  // An action is pressed, or called through accessibility.
  void _act(GlassSwipeAction action) {
    if (!_stand.taken) _run(action);
  }

  // Runs [action], asking its confirm first. A pending confirm holds the row:
  // another finger's drag in flight ends, and the row settles as a release
  // with no speed and no commit leaves it.
  void _run(GlassSwipeAction action) {
    final confirm = action.confirm;
    if (confirm == null) {
      _perform(action);
      return;
    }
    if (_stand is _Dragged) {
      final t = _motion.clock.now;
      _motion.grab(t);
      _letGo(t, 0, canPerform: false);
    }
    if (_sweeps(action)) {
      _motion.sweep(_motion.clock.now);
      _stands(const _Swept(asks: true, pressed: true));
    } else {
      _stands(_stand.asking(true));
    }
    unawaited(_confirmed(action, confirm));
  }

  // Whether [action], pressed now, takes the row off its place: the one a full
  // swipe of the trailing side would perform, if it destroys.
  bool _sweeps(GlassSwipeAction action) =>
      action.destructive &&
      _stand is _Shown &&
      _stand.side == GlassSwipeSide.trailing &&
      _actions == _Actions.laidOut &&
      identical(action, widget.trailing.firstOrNull);

  Future<void> _confirmed(
    GlassSwipeAction action,
    Future<bool> Function() confirm,
  ) async {
    var yes = false;
    try {
      yes = await confirm();
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'apple_liquid_glass',
          context: ErrorDescription(
            "while asking a GlassSwipeAction's confirm",
          ),
        ),
      );
    }
    if (!mounted) {
      if (yes) tellApp(action.onPressed);
      return;
    }
    _stands(_stand.asking(false));
    if (yes) return _perform(action);
    if (_stand is _Home || _stand is _Gone) return;
    _motion.refused(_motion.clock.now);
    _stands(const _Home());
  }

  // A row its full swipe swept off stays there for the app to remove; any
  // other closes. One that its action takes off its place goes there first, but
  // only once the app has not removed it: a removed one goes as its list does.
  void _perform(GlassSwipeAction action) {
    switch (_stand) {
      case _Gone():
        break;
      case _Swept(pressed: false) when !_bare:
        _stands(const _Swept(ran: true));
      case final stand:
        final sweeps = _sweeps(action);
        if (stand is! _Home) _motion.performed(_motion.clock.now);
        _stands(const _Home(answers: true));
        // After the frame: a row that left in it left as this action's answer,
        // a flag reset, and one that did not goes where the action sends it.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_stand case _Home(:final asks, answers: true)) {
            _stands(_Home(asks: asks));
            if (!sweeps || !mounted) return;
            final now = _motion.clock.now;
            _motion
              ..sweep(now)
              ..performed(now);
          }
        });
    }
    tellApp(action.onPressed);
  }

  bool _closesAt(Offset position) {
    final swipe = _swipeKey.currentContext?.findRenderObject();
    return swipe is _RenderSwipe && swipe.closesAt(position);
  }

  // A second finger on an action presses it. Measured on the iOS 27.3 simulator
  // where both land at once. NEAR: beside a finger that has rested or has moved
  // the row it did not there, which is to be seen on a phone first.
  bool _joinsAt(Offset position) => _stand is! _Shown || _closesAt(position);

  // A press on an action yields to the row's drag once the finger moves, and
  // does nothing as the row closes: a second tap runs no action twice.
  List<Interaction> _pressOf(_ActionId id) => _presses.putIfAbsent(
    id,
    () => [
      PressInteraction(
        role: InteractionRole.content,
        onTap: (t) {
          final actions = _actionsOf(leading: id.leading);
          if (_stand is! _Home && id.index < actions.length) {
            _act(actions[id.index]);
          }
        },
      ),
    ],
  );

  MotionSelection<double> _shownOf(_ActionId id) => _shown.putIfAbsent(
    id,
    () => _motion.select(
      (m) => m.shownOf(
        id.index,
        side: id.leading ? GlassSwipeSide.leading : GlassSwipeSide.trailing,
      ),
    ),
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
    final trailing = _trailing;
    final leading = _leading;
    final sides = SwipePlace.sidesOf(context);
    _motion
      ..trailingInset = rtl ? sides.left : sides.right
      ..leadingInset = rtl ? sides.right : sides.left
      ..trailingFullSwipe = widget.trailingFullSwipe
      ..leadingFullSwipe = widget.leadingFullSwipe
      ..trailingDestructive = trailing.firstOrNull?.destructive ?? false
      ..leadingDestructive = leading.firstOrNull?.destructive ?? false
      ..trailingCount = trailing.length
      ..leadingCount = leading.length
      ..spring = widget.spring
      ..actionSpring = widget.actionSpring
      ..stagger = widget.stagger.inClockSeconds;
    Widget action(int i, {required bool leading}) => ExcludeSemantics(
      child: widget.actionBuilder(
        context,
        GlassSwipeActionDetails(
          action: (leading ? _leading : _trailing)[i],
          actions: leading ? _leading : _trailing,
          index: i,
          side: leading ? GlassSwipeSide.leading : GlassSwipeSide.trailing,
          statesListenable: _zones.states((index: i, leading: leading)),
          shown: _shownOf((index: i, leading: leading)),
          fullSwiped: i == 0 ? _fullSwiped[leading ? 1 : 0] : _unstretched,
          compact: leading ? _compact.leading : _compact.trailing,
        ),
      ),
    );
    final swipe = _Swipe(
      key: _swipeKey,
      stop: _focus,
      region: context.findRenderObject,
      strip: _ActionStrip(
        revealColor: widget.revealColor,
        motion: _motion,
        strip: _strip,
        presence: _presence,
        rtl: rtl,
        trailingCount: trailing.length,
        compact: _compact,
        onLayout: _laidOut,
        children: [
          if (_actions != _Actions.unbuilt) ...[
            for (var i = 0; i < trailing.length; i++) action(i, leading: false),
            for (var i = 0; i < leading.length; i++) action(i, leading: true),
          ],
        ],
      ),
      row: _SwipedRow(
        offset: _offset,
        swiped: _swiped,
        rtl: rtl,
        color: widget.swipedColor,
        focus: _focused ? widget.focusDecoration : null,
        child: widget.child,
      ),
    );
    InputZone<_ActionId> zone(int i, GlassSwipeAction action, bool leading) =>
        InputZone<_ActionId>(
          id: (index: i, leading: leading),
          interactions: _pressOf((index: i, leading: leading)),
          semantics: SemanticsProperties(label: action.title, button: true),
        );
    final actions = [...widget.trailing, ...widget.leading];
    _focus.stops = actions.isNotEmpty && MotionDragScope.takesFocusAt(context);
    // The row's region neither activates nor adjusts, so the actions'
    // zones inside it keep their Space and Enter. A row with no actions
    // takes no swipe, focus or action, as UIKit's table view leaves a row
    // that returns no swipe configuration.
    return MotionScope(
      motion: _motion,
      child: InputRegion(
        enabled: actions.isNotEmpty,
        interactions: _interactions,
        statesController: widget.statesController,
        focusNode: _focus,
        child: InputZones<_ActionId>(
          zones: [
            if (_actions != _Actions.unbuilt) ...[
              for (final (i, action) in widget.trailing.indexed)
                zone(i, action, false),
              for (final (i, action) in widget.leading.indexed)
                zone(i, action, true),
            ],
          ],
          frameOf: _frameOf,
          frames: _strip,
          controller: _zones,
          excludeChildSemantics: false,
          // A touch outside the open row closes it as it comes down.
          child: TapRegion(
            onTapOutside: (_) => _close(),
            child: RowActions(
              actions: {
                for (final action in actions)
                  CustomSemanticsAction(label: action.title): () =>
                      _act(action),
              },
              child: swipe,
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the row around [context] on its actions as the context menu keys do,
/// for a list that has the focus in its rows' place; false where there is none
/// with actions.
@internal
bool openSwipedRow(BuildContext context) =>
    context
        .findAncestorStateOfType<_RawGlassSwipeActionsState>()
        ?._openByKeys() ??
    false;

/// Lets the swipe of the row around [context] take the finger of [pointer],
/// which landed on a control there that follows a drag along the row
/// ([Interaction.dragAxes]), for as long as the control [leaves] it: such a
/// control keeps the finger otherwise.
@internal
void leaveFingerToRow(
  BuildContext context,
  int pointer,
  ValueGetter<bool> leaves,
) => context.findAncestorStateOfType<_RawGlassSwipeActionsState>()?._drag.ask(
  pointer,
  leaves,
);

final _menuKeys = _MenuKeys();

/// The context menu keys for the rows, which one listener hears for all of
/// them: a row at rest, of which a page has thousands, binds none. They come
/// here once nothing around the focus has a menu to open.
class _MenuKeys() {
  int _rows = 0;

  void add() {
    if (_rows++ == 0) FocusManager.instance.addLateKeyEventHandler(_keyed);
  }

  void remove() {
    if (--_rows == 0) FocusManager.instance.removeLateKeyEventHandler(_keyed);
  }

  KeyEventResult _keyed(KeyEvent event) {
    final focus = FocusManager.instance.primaryFocus?.context;
    return event is KeyDownEvent &&
            focus != null &&
            ContextMenuIntent.isAskedBy(event) &&
            openSwipedRow(focus)
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }
}

/// The drag that swipes the row, which tells where its fingers are on the
/// screen, by the middle between them, and how fast it moves along the row.
final class _SwipeDrag({
  /// Called as a finger that may drag the row comes down.
  required final VoidCallback onDown,

  /// Whether a finger that lands at a position beside another drags the row
  /// with it.
  required final bool Function(Offset position) joinsAt,
  required super.canStart,
  required super.onStart,
  required super.onUpdate,
  required super.onEnd,
  required super.onCancel,
}) extends DragInteraction {
  this
    : super(
        axis: Axis.horizontal,
        slop: SwipeActionsMotion.slop,
        contendsWithControls: true,
        followsTextDirection: true,
        severalFingers: true,
      );

  PanVelocityTracker _speed = PanVelocityTracker();
  final Map<int, ({Offset landed, Offset at})> _fingers = {};

  Offset get position =>
      _fingers.values.fold(Offset.zero, (sum, finger) => sum + finger.at) /
      _fingers.length.toDouble();

  double get velocity => _speed.velocity.dx;

  // The control under a finger that says whether it leaves it to the row.
  ({int pointer, ValueGetter<bool> leaves})? _control;

  /// Has the control under the finger of [pointer] say whether it [leaves] it
  /// to the row.
  void ask(int pointer, ValueGetter<bool> leaves) =>
      _control = (pointer: pointer, leaves: leaves);

  // A control that a drag moves keeps the finger unless it leaves it: the row
  // takes it from those that only a tap answers, as a button.
  @override
  Set<Axis> get contestedAxes => switch (_control) {
    (:final pointer, :final leaves)
        when _fingers.containsKey(pointer) && leaves() =>
      dragAxes,
    _ => const {},
  };

  @override
  bool accepts(PointerDownInput down) =>
      super.accepts(down) && (_fingers.isEmpty || joinsAt(down.position));

  // A finger that goes up or down the list is no swipe, and the control under
  // it holds it against the scroll.
  @override
  bool contendsAt(PointerMoveInput move) {
    if (_fingers[move.pointer] case (:final landed, at: _)) {
      final travel = move.globalPosition - landed;
      final sideways =
          travel.dy.abs() < InteractionSession.panHysteresis ||
          travel.dx.abs() > travel.dy.abs();
      if (!sideways) return false;
    }
    return super.contendsAt(move);
  }

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput(:final pointer, globalPosition: final at)
          when accepts(input):
        final update = super.handle(input);
        _fingers[pointer] = (landed: at, at: at);
        _changeHands(input.time);
        if (_fingers.length == 1) onDown();
        return update;
      case PointerMoveInput(:final pointer, globalPosition: final at):
        if (_fingers[pointer] case (:final landed, at: _)) {
          _fingers[pointer] = (landed: landed, at: at);
          _speed.addPosition(input.time, position);
        }
      case PointerUpInput(:final pointer) || PointerCancelInput(:final pointer):
        if (_control?.pointer == pointer) _control = null;
        if (_fingers.remove(pointer) != null && _fingers.isNotEmpty) {
          _changeHands(input.time);
        }
      default:
    }
    final update = super.handle(input);
    if (update.fails) _fingers.clear();
    return update;
  }

  // The middle of other fingers did not move to where it is.
  void _changeHands(double time) =>
      _speed = PanVelocityTracker()..addPosition(time, position);
}

/// A tap on an open row away from its actions: it closes the row. The row
/// takes such a touch from its content, which it does not hit-test while
/// open, so the content does not hear it.
final class _CloseTap({
  required final bool Function(Offset position) closesAt,
  required final VoidCallback onTap,
}) extends Interaction {
  this : super(role: InteractionRole.content);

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
