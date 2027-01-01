import 'dart:math' as math;

import 'package:apple_liquid_glass/src/motion/input/interaction_event.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_input.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_values.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/painting.dart';

part 'package:apple_liquid_glass/src/motion/input/interaction_relations.dart';

/// A kind of input an [Interaction] takes ([Interaction.takes]).
enum InputKind() {
  /// Touches, the mouse and the stylus: [PointerDownInput] and the inputs
  /// of its touch.
  pointer,

  /// Two-finger pans of a trackpad, as the inputs of a touch whose down is
  /// one ([PointerDownInput.isTrackpadPan]): a drag follows them, a press
  /// does not.
  trackpadPan,

  /// The scroll wheel, as [PointerScrollInput]s.
  wheel,

  /// Every finger on the region at once, as the inputs of several touches:
  /// any other interaction hears one touch at a time.
  ///
  /// Once such an interaction recognizes its gesture, the region holds every
  /// finger it hears, and a finger that lands later and it recognizes too.
  ///
  /// The fingers come only to an interaction that takes [pointer] beside it.
  fingers,

  /// Every finger on the region at once, as [fingers], and with them the pinch
  /// and the turn of a trackpad ([PointerMoveInput.scale]) and the wheel that
  /// zooms ([PointerScaleInput]).
  pinch,

  /// Space, Enter and the accessibility tap, as [ActivateInput]s.
  activation,

  /// The value keys of `AdjustValueIntent.defaultShortcuts` and the
  /// accessibility increase and decrease, as [AdjustInput]s.
  adjustment,

  /// A request for the context menu that comes without a pointer (the keys
  /// of `ContextMenuIntent.defaultShortcuts`), as a [ContextMenuInput].
  contextMenu,

  /// The accessibility long press, as a [LongPressInput].
  longPress,

  /// The accessibility dismiss (`SemanticsAction.dismiss`, the escape
  /// gesture of VoiceOver), as a [DismissInput].
  dismiss,
}

/// One way a region answers input, such as a press, a long press, a drag,
/// a tap, a dwell or a followed pointer, without widgets, clocks or I/O.
///
/// UIKit: a `UIGestureRecognizer` or a control's tracking. SwiftUI: a
/// `Gesture`. Flutter: a `GestureRecognizer` that does not join the arena
/// by itself.
///
/// An interaction is made once by its owner, like a recognizer, and keeps
/// the state of the touch it follows. Every input carries its own time, so
/// an interaction replays recorded input exactly.
///
/// See also:
///
///  * `InteractionSession`, which decides what each interaction of a region
///    hears.
///  * [InteractionUpdate], what an interaction answers an input with.
///  * `InputRegion`, the widget that runs interactions over its box.
abstract base class Interaction({
  /// How the interaction takes part in a touch that may also scroll.
  final InteractionRole role = InteractionRole.gesture,
}) {
  /// Creates an interaction with [role].
  this;

  /// Whether the interaction takes a touch that starts with [down]: by
  /// default one of the primary button when it takes [InputKind.pointer],
  /// and a trackpad's pan ([PointerDownInput.isTrackpadPan]) when it takes
  /// [InputKind.trackpadPan].
  ///
  /// One that does not take trackpad pans is not asked about them.
  bool accepts(PointerDownInput down) => down.isTrackpadPan
      ? takes.contains(InputKind.trackpadPan)
      : takes.contains(InputKind.pointer) && down.buttons == kPrimaryButton;

  /// Whether the interaction takes [scroll]: by default any when it takes
  /// [InputKind.wheel].
  ///
  /// One it declines goes to the scroll views around the region, as a turn up
  /// or down over what the wheel moves sideways. An interaction that does not
  /// take the wheel is not asked.
  bool acceptsScroll(PointerScrollInput scroll) =>
      takes.contains(InputKind.wheel);

  /// The kinds of input that reach this interaction, the same for its
  /// life, as `ScrollBehavior.dragDevices` names the devices that drag.
  ///
  /// A region none of whose interactions takes [InputKind.pointer] is not
  /// hit, its child included, so a touch reaches what lies under it: a
  /// target that only the keyboard and accessibility reach, such as a
  /// sheet's drag handle over the sheet's content, which the sheet's own drag
  /// answers. An `InputZones` host whose interactions take none lets a
  /// touch between its zones through. An interaction that declines every
  /// touch while what its region covers stays hit (a wheel's scroll view)
  /// takes pointers and answers [accepts] with false instead.
  ///
  /// An interaction that takes [InputKind.trackpadPan] takes
  /// [InputKind.pointer] too, and names the axes it follows in [dragAxes].
  ///
  /// While an interaction of a region takes [InputKind.wheel], the region
  /// keeps the scrolls it [acceptsScroll] from the scroll views around it, and
  /// from those inside it with [goesBeforeScrolls].
  Set<InputKind> get takes => const {InputKind.pointer};

  /// Whether a touch presses the region through this interaction; the
  /// region is `WidgetState.pressed` while one does.
  bool get pressed => false;

  /// Whether this interaction drags; the region is `WidgetState.dragged`
  /// while one does.
  bool get dragged => false;

  /// Whether this interaction takes touches from the controls inside its
  /// region: below it, a control's claim waits
  /// ([PointerDownInput.contestedAxes]), so this one can take the touch once
  /// the finger travels, as a sheet's pan does from a button, or rests, as a
  /// context menu's hold does, unless the control recognizes its gesture first
  /// or the finger drags it along an axis that is not among [contestedAxes].
  bool get contendsWithControls => false;

  /// The axes along which this interaction, where it [contendsWithControls],
  /// takes a dragging finger from the controls inside its region: by default
  /// its [dragAxes].
  ///
  /// A finger that drags a control along another axis is the control's, as a
  /// sheet that goes up and down leaves a segmented control its lens. One that
  /// contends along none, the empty set, leaves every control the drags it
  /// follows ([dragAxes]): a hold, which no travel brings the touch, and the
  /// swipe of a row, which takes the finger from a button and not from a
  /// slider.
  Set<Axis> get contestedAxes => dragAxes;

  /// Whether this interaction still contends for the touch it follows once the
  /// finger makes [move]; by default as long as it [contendsWithControls].
  ///
  /// The controls below ask before they hear the move themselves, and one that
  /// has claimed the touch holds it from the first move on that leaves nothing
  /// around it to contend. So an interaction that gives the touch up on a move
  /// ([InteractionUpdate.fails]) says so here, as a `LongPressInteraction` does
  /// of a finger that strays: a swipe around it would otherwise take the touch
  /// on that very move.
  bool contendsAt(PointerMoveInput move) => contendsWithControls;

  /// Whether this interaction, before it has recognized its gesture, goes
  /// before the drags inside its region in the touch it follows now: a
  /// `DragInteraction` that may go sideways and a `PinchInteraction` below it
  /// hold a finger back while it does
  /// ([PointerDownInput.waitsForGestureAround]), and take it the moment this
  /// turns false.
  ///
  /// A page's swipe back does for a finger on the page's edge, which would
  /// lose it to a map under it otherwise: the swipe begins farther along than
  /// a drag does. A control ([InteractionRole.control]) waits for nothing.
  bool get goesBeforeDrags => false;

  /// Whether this interaction, before it has recognized its gesture, goes
  /// before the scroll views inside its region that scroll along [axis], now
  /// that a finger on them moves along it.
  ///
  /// It hears such a move before they do, and takes the touch where the move
  /// completes both gestures, as the first one of a flick does. Otherwise the
  /// scroll view takes it, as it would from a recognizer around it.
  ///
  /// A page that a swipe down closes does while no scroll view under the
  /// finger can bring on more for it
  /// ([PointerDownInput.innerScrollDirections]).
  ///
  /// One that takes [InputKind.wheel] hears a scroll along [axis] before those
  /// scroll views too, where it accepts it ([acceptsScroll]), and keeps it from
  /// them: a picker's wheel turns by rows under a mouse's wheel, where its
  /// scroll view would scroll by points.
  bool goesBeforeScrolls(Axis axis) => false;

  /// The axes along which the interaction follows a dragging finger from its
  /// first move, as a slider's thumb, a switch's knob or a segmented
  /// control's lens does; none by default.
  ///
  /// A control or content held back for a scroll view
  /// (`InteractionSession.scrollDelay`) hears the touch as soon as the finger
  /// has travelled `InteractionSession.panHysteresis` along one of them that no
  /// scroll view around scrolls, and farther along it than across: no scroll
  /// view can take that drag, so nothing waits on one. A gesture around the
  /// scroll view that takes a longer drag, such as the content swipe back of
  /// a page, then finds the touch held.
  ///
  /// UIKit: a slider's pan along its track begins at its 10 point
  /// hysteresis, before the 30 points of the navigation controller's content
  /// swipe (measured: slider passport, "Spec"; navigation pages passport,
  /// "Which recognizer drives the interactive pop"), and a scroll view holds
  /// its content's touches back only until its own pan fails (scroll API
  /// passport, "Gesture recognizers"), as a segmented control owns a touch
  /// after 0.15 s or once it drags across the list past the slop (segmented
  /// control passport, "morph"). That the drag must go farther along than
  /// across is not measured.
  ///
  /// A trackpad's pan ([InputKind.trackpadPan]) keeps to the axis it begins
  /// along: an interaction that does not name that axis here gives the pan
  /// up, and one whose axes the scroll views under the pointer scroll never
  /// hears it.
  ///
  /// A `DragInteraction` follows its axis, or both axes when it is free.
  Set<Axis> get dragAxes => const {};

  /// Whether this control or content, inside a scroll view, hears a touch only
  /// once the scroll view had its chance to take it
  /// (`InteractionSession.scrollDelay`), as a row, a button's press and a
  /// switch do; by default true.
  ///
  /// One that answers false hears the touch at contact there too, and a
  /// control's claim then holds it against the scroll whichever way the finger
  /// goes, as a slider's thumb does: for a handle so small that a finger on it
  /// means it. An [InteractionRole.gesture] hears every touch at contact and is
  /// not asked.
  ///
  /// Measured on the iOS 27.3 simulator, in a scroll view that scrolls up and
  /// down: the thumb of a slider grows 17 to 32 ms after the touch, and a swipe
  /// from it scrolls nothing; a switch and the selected segment of a segmented
  /// control wait 152 to 166 ms, and a swipe before that scrolls.
  bool get waitsForScrolls => true;

  /// Answers [input].
  ///
  /// No input comes while the tree is built. A touch whose region is disabled,
  /// given other interactions or removed under the finger ends with a
  /// [PointerCancelInput] as that frame ends, stamped with the time it ended:
  /// what an interaction calls may set a state then, once it knows that the
  /// state's widget is still mounted.
  InteractionUpdate handle(InteractionInput input);

  /// The time of its next timed reaction, or null.
  double? get nextDue => null;

  /// Runs its timed reactions due by [time].
  InteractionUpdate advance(double time) => InteractionUpdate.none;

  /// This interaction, or [other] if this one fails before it recognizes:
  /// [other] waits, across touches while this one is undecided, and then
  /// replays the pointer input it missed.
  ///
  /// Input without a touch, as Space, Enter or a screen reader's tap, goes to
  /// this interaction, and to [other] only after a touch that failed this one.
  Interaction exclusively(Interaction other) => _Exclusive(this, other);

  /// This interaction, and once it recognizes, [next] too: [next] hears the
  /// rest of the touch from a down at the moment this one recognized, where the
  /// finger is then.
  ///
  /// The down continues the touch: its [PointerDownInput.contactTime] is the
  /// touch's, so a timed reaction of [next] counts from when the finger
  /// touched. A hold that opens a menu hands the finger on to the menu's rows
  /// this way, with `InputPort.forward` as [next].
  Interaction sequenced(Interaction next) => _Sequenced(this, next);
}
