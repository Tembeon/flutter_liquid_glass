import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/src/motion/animation/frame_cadence.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_input.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_session.dart';
import 'package:apple_liquid_glass/src/motion/input/port.dart';
import 'package:apple_liquid_glass/src/motion/widgets/contest_scope.dart';
import 'package:apple_liquid_glass/src/motion/widgets/follow.dart';
import 'package:apple_liquid_glass/src/motion/widgets/haptics.dart';
import 'package:apple_liquid_glass/src/motion/widgets/input_target.dart';
import 'package:apple_liquid_glass/src/motion/widgets/keep_touch.dart';
import 'package:apple_liquid_glass/src/motion/widgets/leaving_page.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scope.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scroll_handoff.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scroll_through.dart';
import 'package:apple_liquid_glass/src/motion/widgets/transformed.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:flutter/widgets.dart';

// Where a touch began, which decides how its later events reach the line.
sealed class _Origin() {}

// A touch whose velocity the line tracks from its own events.
sealed class _Tracked(final PanVelocityTracker tracker) extends _Origin {}

// On the box and on [inside] in it, with the gesture arena and the scroll views
// around it.
final class _Landed(
  final Iterable<HitTestTarget> inside,
  super.tracker, {

  // Whether a scroll view inside moved as the touch landed on it.
  required final bool stopsScroll,
}) extends _Tracked;

// Outside any box, on a screen of [screen], with no scroll view, host or
// arena around it.
final class _Captured(final Size screen, super.tracker) extends _Tracked {}

// Handed on by another region: [toLocal] maps its later global events into
// the coordinates of its down, and its release brings its own velocity.
final class _HandedOn(final Matrix4 toLocal) extends _Origin {}

final class _Touch<P extends InputTarget>(
  // In the coordinates of the line's box.
  final PointerDownInput down,
  final _Origin origin,
) {
  // Null while only observers hear a landed touch, and for any other.
  _ArenaMember? member;

  // Whether a target claimed the touch in the arena.
  bool claimed = false;

  // Where a trackpad's pan has come to, in the line's box and on the screen:
  // its end does not say.
  late ({Offset local, Offset global}) panned = (
    local: down.position,
    global: down.globalPosition,
  );

  // The input the pointer's route hands the targets for the event being
  // dispatched, made as the event reached the box.
  InteractionInput? routed;

  _Seat<InputTarget>? baseSeat;
  _Seat<P>? partSeat;

  // Whether the finger moves the touch from part to part, and the part it
  // is over, which may have turned the touch down.
  bool slides = false;
  P? over;

  // Whether the page goes with the finger on what it pressed.
  bool leaves = false;

  int get pointer => down.pointer;

  InputTarget? get base => baseSeat?.target;
  P? get part => partSeat?.target;

  bool get competing =>
      (baseSeat?.competes ?? false) || (partSeat?.competes ?? false);

  Iterable<InputTarget> get targets => [?base, ?part];

  bool competes(InputTarget target) => _seatOf(target)?.competes ?? false;

  // Whether target competed until now.
  bool gaveUp(InputTarget target) {
    final seat = _seatOf(target);
    if (seat == null || !seat.competes) return false;
    seat.competes = false;
    return true;
  }

  _Seat<InputTarget>? _seatOf(InputTarget target) {
    if (baseSeat case final seat? when identical(seat.target, target)) {
      return seat;
    }
    if (partSeat case final seat? when identical(seat.target, target)) {
      return seat;
    }
    return null;
  }
}

// A target on a touch, and whether it still competes for the touch in the
// gesture arena; one that no longer does may still observe it.
final class _Seat<T extends InputTarget>(
  final T target, {
  var bool competes = false,
});

/// The pointers of one render box: turns its pointer events into stamped
/// inputs, keeps the box in the gesture arena, and hands every input to the
/// targets on the touch.
///
/// A touch has up to two targets: the [base], which hears every touch on
/// the box, and the part of type [P] under the finger ([partAt]).
/// `InputRegion` has only a base; in an `InputZones` the parts are the
/// zones and the base is the host's own interactions.
///
/// An interaction of the observer role hears an event as it reaches the
/// box, as a `Listener` does. The others hear it on the pointer's route,
/// where Flutter's recognizers hear it, after the recognizers inside the
/// box: a scroll view inside that passes its slop on the same event takes
/// the touch first, as it would from a recognizer around it. The box stays
/// in the arena for a pointer while a target competes for it, and takes it
/// when one claims.
///
/// A two-finger pan of a trackpad is a touch too, for the targets that take
/// it (`InputKind.trackpadPan`): its down lies at the mouse pointer, its moves
/// at the pointer moved by the pan, and its lift where the pan came to. One
/// that turns into a pinch before a target claims it is no pan: the targets
/// give it up, but for an interaction that takes a pinch
/// (`InputKind.pinch`).
///
/// The line and its targets do not own each other: the host's state holds
/// both, and each finds the other through it, a target its line through
/// `InputTarget.line` and the line its targets through [base] and
/// [partAt]. While a touch lasts, the line keeps the targets it found at
/// the down on that touch. The host hands every pointer event to the line
/// ([pointer]); the line asks each target's session and gives the answer
/// back to the target (`InputTarget.answer`), which plays the haptics and
/// writes the states. A target calls into the line only to end its touches
/// ([drop]) and to deliver a timed reaction that came due ([due]); keys,
/// hover and accessibility reach a target without the line.
///
/// ```text
/// down: host -> pointer -> line: partAt, then for base and part
///         session.observe + session.track, the arena if one competes,
///         target.answer
/// move: host -> pointer -> line: observers hear it (session.observe)
///       arena route -> line: session.track, a sliding finger handed
///         over to the part under it, target.answer
/// up:   as a move, then the touch leaves the route and the line
/// timer or disable: target -> line.due / line.drop -> target.answer
/// ```
@internal
abstract class PointerLine<P extends InputTarget>() {
  final Map<int, _Touch<P>> _touches = {};
  final _PointerSpeed _speed = _PointerSpeed();
  InputPort? _port;
  MotionClock? _heldClock;

  /// The box whose events these are.
  RenderBox? get box;

  /// Where the box takes pointers and where a press on it holds the finger.
  PressReach get reach => PressReach.box;

  /// The target that hears every touch on the box.
  InputTarget get base;

  /// The element of the box.
  BuildContext get context => base.context;

  /// Whether [context] is still in the tree.
  bool get mounted => base.mounted;

  /// Whether the line has read its clock, as it does for all it hears: one that
  /// has not has nothing of its own to end, whatever its interactions, which an
  /// owner may keep from one region to the next, still wait for.
  bool get heard => _heldClock != null;

  /// The clock that stamps the events and the targets' inputs: the clock of
  /// the motions around the box (`MotionClockScope`), kept while the line
  /// follows a touch or a target's session is not idle, so a touch's stamps
  /// and the motions it drives share one time.
  MotionClock get clock {
    final held = _heldClock;
    if (held != null && (_busy || !context.mounted)) return held;
    return _heldClock = MotionClockScope.of(context);
  }

  bool get _busy =>
      touched ||
      !base.session.isIdle ||
      parts.any((part) => !part.session.isIdle);

  /// The part that takes input at [position], or null.
  P? partAt(Offset position) => null;

  /// Every part, whose sessions keep the [clock] while they run.
  Iterable<P> get parts => const [];

  /// Whether a finger slides from part to part: a touch that lands on a part,
  /// where [slidesFrom] says, or arrives through the [port] stays in the arena
  /// with no part under it, moves on to the part it comes over as a fresh
  /// contact there, and leaves the part it was on when it comes over none.
  ///
  /// One touch at a time slides; another one that lands meanwhile reaches no
  /// part and scrolls nothing inside the box, so the first keeps its part.
  bool get slides => false;

  /// Whether a touch that stops a scroll view inside the box reaches the part
  /// it lands on, as it does while that rests.
  bool get takesStops => false;

  /// Whether a touch that lands at [position] on no part slides.
  bool slidesFrom(Offset position) => false;

  /// A sliding finger moved onto [part].
  void slidOnto(P part, double time) {}

  /// Where touches handed on from another region arrive, or null.
  ///
  /// The port attaches after the current frame. The line maps positions
  /// with its box, laid out in the frame that builds it, and the touches
  /// that waited run interactions that may rebuild or lay out, which that
  /// frame's layout and resolve phases do not allow; the clock's coming
  /// phases can run before that layout when the host is built outside a
  /// frame.
  InputPort? get port => _port;
  set port(InputPort? value) {
    if (identical(value, _port)) return;
    _port?.detach(_receive);
    _port = value;
    if (value == null) return;
    // After the frame: a port delivers in the box's coordinates, which the
    // frame's layout gives.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(_port, value)) value.attach(_receive);
    });
  }

  // Whether the box shows and whether its page goes, heard from the first touch
  // on: a box no finger came to has nothing to end.
  ValueListenable<TickerModeData>? _shown;
  ValueListenable<bool>? _leaves;

  void _hearPage() {
    if (!mounted) return;
    final shown = TickerMode.getValuesNotifier(context);
    final leaves = LeavingPage.around(context);
    if (identical(shown, _shown) && identical(leaves, _leaves)) return;
    _shown = shown;
    _leaves = leaves;
    (_pageFollow ??= MotionFollow.widget(following: true)..attach()).hear([
      (shown, _shownChanged),
      if (leaves != null) (leaves, _pageLeaves),
    ]);
  }

  MotionFollow? _pageFollow;

  // A navigator cancels the touches of a page as it is popped, and UIKit once
  // the page is gone: what a finger holds there stays pressed on the way out.
  // It does nothing, whenever the finger lifts.
  //
  // Measured on the iOS 27.3 simulator: a button held while another finger
  // swipes its page back. NEAR: a finger that lifts with the button still under
  // it is not measured.
  void _pageLeaves() {
    for (final touch in _touches.values.toList()) {
      final pointer = touch.pointer;
      if (touch.origin is! _Landed ||
          !touch.targets.any((target) => target.session.presses(pointer))) {
        continue;
      }
      touch.leaves = true;
      keepTouch(context, pointer);
      // Not at once: another touch may be what pops the page, in the middle of
      // its own event.
      scheduleMicrotask(() => _holdLeaving(touch));
    }
  }

  // The touch is the box's alone, as nothing else of the page hears it further.
  void _holdLeaving(_Touch<P> touch) {
    if (!identical(_touches[touch.pointer], touch)) return;
    final time = clock.now;
    clock.input(time, () {
      for (final target in touch.targets.toList()) {
        target.answer(target.session.leave(time, touch.pointer));
      }
    });
    if (!touch.claimed) {
      touch.member?.entry?.resolve(GestureDisposition.accepted);
    }
  }

  // What a touch whose page goes makes of [input]: its end is a cancel, as its
  // finger lifts or comes off the box, which goes from under it.
  InteractionInput _onTheWayOut(InteractionInput input, int pointer) =>
      switch (input) {
        PointerMoveInput(:final position, :final regionBox)
            when reach.contains(regionBox, position) =>
          input,
        _ => PointerCancelInput(
          time: input.time,
          pointer: pointer,
          reason: PointerCancelReason.platform,
        ),
      };

  // A tab left or a page covered under the finger takes its touches along, as
  // UIKit cancels the touches of a view that leaves its window: nothing
  // repeats, opens or is picked where no one sees it.
  void _shownChanged() {
    if (_shown!.value.enabled || !touched) return;
    final targets = <InputTarget>{};
    for (final touch in _touches.values.toList()) {
      // A finger between two parts has none to end, and comes onto no more.
      touch.slides = false;
      targets.addAll([?touch.base, ?touch.part]);
      if (touch.base != null || touch.part != null) continue;
      _touches.remove(touch.pointer);
      final entry = touch.member?.entry;
      _leave(touch);
      entry?.resolve(GestureDisposition.rejected);
    }
    for (final target in targets) {
      drop(target, PointerCancelReason.platform);
    }
  }

  /// Lets go of the port.
  void dispose() {
    _pageFollow?.detach();
    _pageFollow = null;
    _shown = null;
    _leaves = null;
    _port?.detach(_receive);
    _port = null;
  }

  void _receive(PortEvent event) {
    final box = this.box;
    if (box == null || !box.hasSize) return;
    if (event.handOff) {
      final handOff = screenToPlane(box);
      if (handOff == null) return;
      final origin = _HandedOn(handOff);
      clock.input(
        event.time,
        () => _begin(
          _downAt(
            origin,
            time: event.time,
            pointer: event.pointer,
            position: MatrixUtils.transformPoint(handOff, event.position),
            globalPosition: event.position,
            kind: event.kind,
            // The source decided to hand it on: the receiver takes it whatever
            // button began it.
            buttons: kPrimaryButton,
            regionSize: box.size,
          ),
          origin,
        ),
      );
      return;
    }
    final touch = _touches[event.pointer];
    if (touch == null) return;
    if (touch.origin case _HandedOn(:final toLocal)) {
      final input = event.input(toLocal, regionBox: _regionBox(toLocal, touch));
      clock.input(input.time, () {
        _observe(touch, input);
        _track(touch, input);
      });
    }
  }

  /// Takes a pointer event of the box, which came to [hit]: a down, an event
  /// of a touch the line follows, or the wheel.
  void pointer(PointerEvent event, LineHitTestEntry hit) {
    switch (event) {
      case PointerScrollEvent() when _wheelZooms && _zooms(event.localPosition):
        _zoom(
          event,
          math.exp(-event.scrollDelta.dy / kDefaultMouseScrollToScaleFactor),
        );
      case PointerScrollEvent():
        _wheel(event);
      case PointerScaleEvent(:final scale):
        _zoom(event, scale);
      case PointerDownEvent() || PointerPanZoomStartEvent():
        final time = clock.stamp(event.timeStamp);
        clock.input(
          time,
          () => _heard(
            event,
            time,
            _Landed(
              hit.inside,
              _trackerAt(time, event),
              stopsScroll: hit.stopsScroll,
            ),
          ),
        );
      case _ when _touches.containsKey(event.pointer):
        final time = clock.stamp(event.timeStamp);
        clock.input(time, () => _heard(event, time, null));
      default:
        break;
    }
  }

  // The target that takes a pinch without a touch at [position].
  InputTarget? _pinchedAt(Offset position) => switch (partAt(position)) {
    final part? when part.takes.contains(InputKind.pinch) => part,
    _ when base.enabled && base.takes.contains(InputKind.pinch) => base,
    _ => null,
  };

  static bool get _wheelZooms {
    final keys = HardwareKeyboard.instance;
    return keys.isControlPressed ||
        keys.isMetaPressed &&
            switch (defaultTargetPlatform) {
              TargetPlatform.iOS || TargetPlatform.macOS => true,
              _ => false,
            };
  }

  bool _zooms(Offset position) => _pinchedAt(position) != null;

  void _zoom(PointerSignalEvent event, double scale) {
    final target = _pinchedAt(event.localPosition);
    if (target == null) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (event) {
      if (!target.mounted) return;
      target.input(
        PointerScaleInput(
          time: clock.stamp(event.timeStamp),
          position: event.localPosition,
          scale: scale,
          globalPosition: event.position,
          kind: event.kind,
        ),
      );
    });
  }

  /// Puts into [result], ahead of what is hit inside the box next, what gives a
  /// wheel to the [base] and the [part] there before the scroll views
  /// ([Interaction.goesBeforeScrolls]).
  void hitWheel(BoxHitTestResult result, [P? part]) {
    if ([base, ?part].any((target) => target.takes.contains(InputKind.wheel))) {
      result.add(HitTestEntry(_WheelSight(this)));
    }
  }

  // The wheel is whose asks for it first: the scroll views inside the box do
  // before the box hears it, unless a target goes [beforeScrolls].
  void _wheel(PointerScrollEvent event, {bool beforeScrolls = false}) {
    final scroll = PointerScrollInput(
      time: clock.stamp(event.timeStamp),
      position: event.localPosition,
      scrollDelta: event.scrollDelta,
      globalPosition: event.position,
      kind: event.kind,
    );
    final target = switch (partAt(event.localPosition)) {
      final part? when part.hearsScroll(scroll, beforeScrolls: beforeScrolls) =>
        part,
      _ when base.hearsScroll(scroll, beforeScrolls: beforeScrolls) => base,
      _ => null,
    };
    if (target == null) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      if (target.mounted) target.input(scroll);
    });
  }

  /// Whether the line follows a touch.
  bool get touched => _touches.isNotEmpty;

  /// Whether the line follows the touch of [pointer].
  bool follows(int pointer) => _touches.containsKey(pointer);

  /// The axes along which [target] may still take the touch of [pointer] from
  /// the controls inside it, or null once it may not: it never heard the touch
  /// or gave it up, or does on the move being dispatched, which reaches the
  /// controls first.
  Set<Axis>? contest(InputTarget target, int pointer) {
    final touch = _touches[pointer];
    if (touch == null || !touch.competes(target)) return null;
    return target.session.contest(pointer, _unheard(touch, target));
  }

  // The move being dispatched, which the pointer's route has not brought
  // [target] yet.
  PointerMoveInput? _unheard(_Touch<P> touch, InputTarget target) =>
      switch (touch.routed) {
        final PointerMoveInput move => target.local(move) as PointerMoveInput,
        _ => null,
      };

  /// Takes an event of a touch that came to no box, in global coordinates
  /// on a [screen] of that size: a down starts a touch the line follows
  /// outside the gesture arena, as one handed on through a [port], and the
  /// later events of a touch it follows reach the targets as they happen.
  void captured(PointerEvent event, Size screen) {
    final time = clock.stamp(event.timeStamp);
    clock.input(
      time,
      () => _heard(
        event,
        time,
        event is PointerDownEvent || event is PointerPanZoomStartEvent
            ? _Captured(screen, _trackerAt(time, event))
            : null,
      ),
    );
  }

  static PanVelocityTracker _trackerAt(double time, PointerEvent down) =>
      PanVelocityTracker()..addPosition(time, down.localPosition);

  // A down comes with the origin of its touch.
  void _heard(PointerEvent event, double time, _Tracked? origin) {
    if (origin != null) {
      final Size size;
      switch (origin) {
        case _Captured(:final screen):
          size = screen;
        case _Landed():
          final box = this.box;
          if (box == null || !box.hasSize) return;
          size = box.size;
      }
      _speed.touched(event.timeStamp);
      _begin(
        _downAt(
          origin,
          time: time,
          pointer: event.pointer,
          position: event.localPosition,
          globalPosition: event.position,
          kind: event.kind,
          buttons: event.buttons,
          regionSize: size,
        ),
        origin,
      );
      return;
    }
    final touch = _touches[event.pointer];
    if (touch == null) return;
    InteractionInput input;
    PointerMoveInput moved(
      Offset position,
      Offset globalPosition,
      Offset by, {
      double scale = 1,
      double rotation = 0,
    }) {
      if (touch.origin case _Tracked(:final tracker)) {
        tracker.addPosition(time, position);
      }
      if (mounted) {
        _speed.moved(event.timeStamp, by, View.of(context).devicePixelRatio);
      }
      return PointerMoveInput(
        time: time,
        pointer: event.pointer,
        position: position,
        regionBox: _regionBox(event.transform, touch),
        globalPosition: globalPosition,
        scale: scale,
        rotation: rotation,
      );
    }

    switch (event) {
      case PointerMoveEvent():
        input = moved(event.localPosition, event.position, event.delta);
      case PointerPanZoomUpdateEvent(:final pan, :final panDelta):
        final global = event.position + pan;
        // Not the event's localPan, which maps the pan as if it were a
        // position.
        final local = PointerEvent.transformPosition(event.transform, global);
        touch.panned = (local: local, global: global);
        input = moved(
          local,
          global,
          panDelta,
          scale: event.scale,
          rotation: event.rotation,
        );
      case PointerUpEvent() || PointerPanZoomEndEvent():
        final (:local, :global) = event is PointerPanZoomEndEvent
            ? touch.panned
            : (local: event.localPosition, global: event.position);
        _speed.lifted();
        final (velocity, heldStill) = switch (touch.origin) {
          _Tracked(:final tracker) => (
            tracker.velocity,
            tracker.heldStillAt(time),
          ),
          _HandedOn() => (Offset.zero, false),
        };
        input = PointerUpInput(
          time: time,
          pointer: event.pointer,
          position: local,
          regionBox: _regionBox(event.transform, touch),
          velocity: velocity,
          heldStill: heldStill,
          globalPosition: global,
          globalVelocity: PointerEvent.transformDeltaViaPositions(
            untransformedEndPosition: local + velocity,
            untransformedDelta: velocity,
            transform: switch (event.transform) {
              final toLocal? => Matrix4.tryInvert(toLocal),
              null => null,
            },
          ),
        );
      case PointerCancelEvent():
        input = PointerCancelInput(
          time: time,
          pointer: event.pointer,
          reason: PointerCancelReason.platform,
        );
      default:
        return;
    }
    if (touch.leaves) input = _onTheWayOut(input, event.pointer);
    _observe(touch, input);
    if (touch.member != null) {
      if (input is PointerMoveInput && _goesBeforeScrolls(touch, input)) {
        _track(touch, input);
      } else {
        touch.routed = input;
      }
    } else if (touch.origin is _Captured) {
      _track(touch, input);
    } else if (input is! PointerMoveInput) {
      _touches.remove(touch.pointer);
    }
  }

  // A captured touch has no scroll view or host around it.
  PointerDownInput _downAt(
    _Origin origin, {
    required double time,
    required int pointer,
    required Offset position,
    required Offset globalPosition,
    required PointerDeviceKind kind,
    required int buttons,
    required Size regionSize,
  }) {
    late final scrolls = _scrollsUnder(
      context,
      _touchedBy(origin, position),
      kind,
    );
    return PointerDownInput(
      time: time,
      pointer: pointer,
      position: position,
      regionSize: regionSize,
      reach: reach,
      globalPosition: globalPosition,
      kind: kind,
      buttons: buttons,
      scrollAxes: origin is _Captured
          ? const {}
          : _scrollAxesAround(context, kind),
      innerScrollAxes: () => {
        for (final scroll in scrolls) scroll.position.axis,
      },
      innerScrollDirections: () => {
        for (final (:position, :moves) in scrolls)
          ..._scrolledBy(position, moves: moves),
      },
      selectsText: () =>
          textsUnder(context, _touchedBy(origin, position)).isNotEmpty,
      contestedAxes: origin is _Captured
          ? null
          : () => mounted
                ? ContestScope.contestAround(
                    context,
                  )?.call(pointer, landing: !follows(pointer))
                : null,
      waitsForGestureAround: origin is _Captured
          ? null
          : ContestScope.goesFirstAround(context),
      gestureSettings: MediaQuery.maybeGestureSettingsOf(context),
      textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  // What a touch from [origin] lies on in the box: one handed on landed
  // elsewhere.
  Iterable<HitTestTarget> _touchedBy(_Origin origin, Offset position) {
    switch (origin) {
      case _Landed(:final inside):
        return inside;
      case _HandedOn():
        final result = BoxHitTestResult();
        box?.hitTest(result, position: position);
        return result.path.map((entry) => entry.target);
      case _Captured():
        return const [];
    }
  }

  // The box as it is now, in the coordinates [toLocal] maps global ones
  // to, which a touch keeps from its down.
  Rect _regionBox(Matrix4? toLocal, _Touch<P> touch) {
    if (touch.origin case _Captured(:final screen)) return Offset.zero & screen;
    final box = this.box;
    if (box == null || !box.attached || !box.hasSize) {
      return Offset.zero & touch.down.regionSize;
    }
    final toScreen = planeToScreen(box);
    return MatrixUtils.transformRect(
      toLocal == null ? toScreen : toLocal.multiplied(toScreen),
      Offset.zero & box.size,
    );
  }

  void _begin(PointerDownInput down, _Origin origin) {
    final pointer = down.pointer;
    if (_touches.containsKey(pointer)) return;
    final base = this.base.enabled ? this.base : null;
    final landed = partAt(down.position);
    final touch = _Touch<P>(down, origin);
    // The parts lie in the scroll view the touch stops, whose own children
    // hear no touch while it moves.
    final onParts = switch (origin) {
      _Landed(:final stopsScroll) => !stopsScroll || takesStops,
      _HandedOn() || _Captured() => true,
    };
    final sliding = _touches.values.where((other) => other.slides);
    // A scroll view inside that took this touch would take the one that slides
    // along with it: its drag has all the fingers on it or none.
    final heldOff =
        origin is _Landed &&
        !down.isTrackpadPan &&
        sliding.any((other) => other.member != null);
    touch.slides =
        slides &&
        onParts &&
        !down.isTrackpadPan &&
        (landed != null || origin is _HandedOn || slidesFrom(down.position)) &&
        sliding.isEmpty;
    touch.over = landed;
    final part = !onParts || slides && !touch.slides ? null : landed;
    // Both hear the down before either is answered: a target that takes
    // nothing must not give up a touch the other takes.
    final baseAsked = base == null ? null : _ask(base, down);
    if (base != null && baseAsked != null) {
      final competes =
          baseAsked.tracked.disposition != GestureDisposition.rejected;
      if (competes || base.session.observes(pointer)) {
        touch.baseSeat = _Seat(base, competes: competes);
      }
    }
    final partAsked = part == null ? null : _ask(part, down);
    if (part != null && partAsked != null) {
      final competes =
          partAsked.tracked.disposition != GestureDisposition.rejected;
      if (competes || part.session.observes(pointer)) {
        touch.partSeat = _Seat(part, competes: competes);
      }
    }
    if (touch.base != null || touch.part != null || touch.slides) {
      _touches[pointer] = touch;
      _hearPage();
      final target = touch.part ?? touch.base;
      if (target != null && target.mounted && !down.isTrackpadPan) {
        touchBeganHaptics(target.context);
      }
      if (origin is _Landed && (touch.competing || touch.slides)) {
        touch.member = _enter(pointer);
        GestureBinding.instance.pointerRouter.addRoute(pointer, _route);
      }
    }
    if (heldOff) {
      final member = touch.member ?? _enter(pointer);
      member.entry?.resolve(GestureDisposition.accepted);
    }
    if (base != null && baseAsked != null) {
      base.answer(baseAsked.observed);
      _settle(touch, base, baseAsked.tracked);
    }
    if (part != null && partAsked != null) {
      part.answer(partAsked.observed);
      _settle(touch, part, partAsked.tracked);
    }
    // No arena says whose a captured touch is: nothing else has it.
    if (origin is _Captured) _tellAccepted(touch, down.time);
  }

  _ArenaMember _enter(int pointer) {
    final member = _ArenaMember(_lost, _accepted);
    member.entry = GestureBinding.instance.gestureArena.add(pointer, member);
    return member;
  }

  static ({SessionOutput observed, SessionOutput tracked}) _ask(
    InputTarget target,
    PointerDownInput down,
  ) {
    final at = target.local(down);
    return (
      observed: target.session.observe(at),
      tracked: target.session.track(at),
    );
  }

  void _observe(_Touch<P> touch, InteractionInput input) {
    final pointer = touch.pointer;
    if (touch.base case final base? when base.session.observes(pointer)) {
      base.answer(base.session.observe(base.local(input)));
    }
    if (touch.part case final part? when part.session.observes(pointer)) {
      part.answer(part.session.observe(part.local(input)));
    }
  }

  // Whether a target that competes for the touch hears [move] before the
  // recognizers of the scroll views inside the box do.
  bool _goesBeforeScrolls(_Touch<P> touch, PointerMoveInput move) {
    final travel = move.position - touch.down.position;
    final axis = travel.dy.abs() >= travel.dx.abs()
        ? Axis.vertical
        : Axis.horizontal;
    bool goes(_Seat<InputTarget>? seat) =>
        seat != null && seat.competes && seat.target.goesBeforeScrolls(axis);
    return (goes(touch.baseSeat) || goes(touch.partSeat)) &&
        touch.down.innerScrollAxes.contains(axis);
  }

  void _route(PointerEvent event) {
    final touch = _touches[event.pointer];
    final input = touch?.routed;
    if (touch == null || input == null) return;
    touch.routed = null;
    clock.input(input.time, () => _track(touch, input));
  }

  void _track(_Touch<P> touch, InteractionInput input) {
    switch (input) {
      case PointerMoveInput():
        if (touch.base case final base?) {
          _settle(touch, base, base.session.track(base.local(input)));
        }
        if (touch.slides &&
            _slide(
              touch,
              time: input.time,
              position: input.position,
              globalPosition: input.globalPosition,
            )) {
          return;
        }
        if (touch.part case final part?) {
          _settle(touch, part, part.session.track(part.local(input)));
        }
      case PointerUpInput() || PointerCancelInput():
        if (touch.base case final base?) {
          _settle(touch, base, base.session.track(base.local(input)));
        }
        if (input case PointerUpInput() when touch.slides) {
          _slide(
            touch,
            time: input.time,
            position: input.position,
            globalPosition: input.globalPosition,
          );
        }
        if (touch.part case final part?) {
          _settle(touch, part, part.session.track(part.local(input)));
        }
        if (identical(_touches[touch.pointer], touch)) {
          _touches.remove(touch.pointer);
        }
        final entry = touch.member?.entry;
        _leave(touch);
        // A lift sweeps the arena; a cancelled touch is given up, or its
        // arena stays open for the next touch of that pointer.
        if (input is PointerCancelInput) {
          entry?.resolve(GestureDisposition.rejected);
        }
      default:
    }
  }

  // Whether the finger came over another part, or off the one it was on.
  bool _slide(
    _Touch<P> touch, {
    required double time,
    required Offset position,
    required Offset globalPosition,
  }) {
    final to = partAt(position);
    if (identical(to, touch.over)) return false;
    final from = touch.part;
    touch.partSeat = null;
    touch.over = to;
    if (from != null) {
      from.answer(
        from.session.handle(
          PointerCancelInput(
            time: time,
            pointer: touch.pointer,
            reason: PointerCancelReason.taken,
          ),
        ),
      );
    }
    if (to == null) return true;
    final output = to.session.handle(
      to.local(
        touch.down.handedOver(
          time: time,
          position: position,
          globalPosition: globalPosition,
        ),
      ),
    );
    if (output.disposition == GestureDisposition.rejected) {
      to.answer(output);
      return true;
    }
    touch.partSeat = _Seat(to, competes: true);
    slidOnto(to, time);
    _settle(touch, to, output);
    return true;
  }

  // Acts on what a target made of an input of the touch: a claim takes the
  // pointer in the arena, and the box leaves the arena when the last
  // target that competed gives the touch up.
  void _settle(_Touch<P> touch, InputTarget target, SessionOutput output) {
    if (output.disposition == GestureDisposition.accepted) {
      touch.claimed = true;
      touch.member?.entry?.resolve(GestureDisposition.accepted);
    }
    if (output.disposition == GestureDisposition.rejected &&
        touch.gaveUp(target) &&
        !touch.competing &&
        !touch.slides) {
      touch.member?.entry?.resolve(GestureDisposition.rejected);
    }
    for (final MapEntry(:key, :value) in output.others.entries) {
      final other = _touches[key];
      if (other == null || identical(other, touch)) continue;
      _settle(other, target, SessionOutput(disposition: value));
    }
    target.answer(output);
  }

  // The box is out of the gesture arena for the touch.
  void _leave(_Touch<P> touch) {
    if (touch.member == null) return;
    touch.member = null;
    touch.routed = null;
    GestureBinding.instance.pointerRouter.removeRoute(touch.pointer, _route);
  }

  void _accepted(int pointer) {
    final touch = _touches[pointer];
    if (touch == null || touch.member == null) return;
    final time = clock.now;
    clock.input(time, () => _tellAccepted(touch, time));
  }

  void _tellAccepted(_Touch<P> touch, double time) {
    final input = PointerAcceptedInput(time: time, pointer: touch.pointer);
    if (touch.base case final base?) {
      _settle(touch, base, base.session.handle(input));
    }
    if (touch.part case final part?) {
      _settle(touch, part, part.session.handle(input));
    }
  }

  void _lost(int pointer) {
    final touch = _touches[pointer];
    if (touch == null || touch.member == null) return;
    final base = touch.base;
    final part = touch.part;
    final toBase = base == null ? null : _unheard(touch, base);
    final toPart = part == null ? null : _unheard(touch, part);
    _leave(touch);
    touch.baseSeat?.competes = false;
    touch.partSeat?.competes = false;
    // Observers keep hearing a touch another gesture took.
    if (base != null && !base.session.observes(pointer)) touch.baseSeat = null;
    if (part != null && !part.session.observes(pointer)) touch.partSeat = null;
    if (touch.base == null && touch.part == null) _touches.remove(pointer);
    final time = clock.now;
    // A hold whose finger strays on the move that a control inside took the
    // touch on gave it up by itself.
    if (toBase != null) base?.answer(base.session.concede(toBase));
    if (toPart != null) part?.answer(part.session.concede(toPart));
    base?.answer(base.session.lost(time, pointer));
    part?.answer(part.session.lost(time, pointer));
  }

  /// Ends every touch [target] is on, for it alone: the box leaves the arena
  /// for a touch nothing else competes for, and the target hears a cancel for
  /// [reason], stamped now.
  ///
  /// A host drops a target as it builds or goes, and the target's interactions
  /// are the app's, or tell the app: they hear it through [tellApp], never
  /// while the tree is built.
  void drop(InputTarget target, PointerCancelReason reason) {
    for (final touch in _touches.values.toList()) {
      if (identical(touch.base, target)) {
        touch.baseSeat = null;
      } else if (identical(touch.part, target)) {
        touch.partSeat = null;
        // The finger comes onto the part afresh with its next move.
        touch.over = null;
      } else {
        continue;
      }
      if (!touch.competing && !touch.slides) {
        final entry = touch.member?.entry;
        _leave(touch);
        entry?.resolve(GestureDisposition.rejected);
        if (touch.base == null && touch.part == null) {
          _touches.remove(touch.pointer);
        }
      }
      target.hearLater(
        PointerCancelInput(
          time: clock.now,
          pointer: touch.pointer,
          reason: reason,
        ),
      );
    }
  }

  /// Acts on what a timed reaction of [target] made, for the touch it
  /// competes for when there is one: a hold that comes due claims the
  /// pointer.
  void due(InputTarget target, SessionOutput output) {
    for (final touch in _touches.values) {
      if (!touch.competes(target)) continue;
      _settle(touch, target, output);
      return;
    }
    target.answer(output);
  }
}

/// A hit on the box of a [PointerLine] that says what else it hit inside it.
///
/// The box is not hit again to find that out once an event comes: what lies
/// inside heard the event first and may take no touch by then, as a text that
/// keeps to one finger does not.
@internal
final class LineHitTestEntry(
  super.target,
  super.localPosition,
  final HitTestResult _result, {

  /// Where in the result what lies inside the box begins.
  required final int _from,

  /// What heard the event before the content of a box with parts, or null.
  final ScrollSight? _sight,
}) extends BoxHitTestEntry {
  /// Hits [target] at [localPosition] after all that lies inside it, which is
  /// in `result` from its entry `from` on.
  this {
    _sight?._hit = this;
  }

  final int _to = _result.path.length;

  /// Whether a scroll view inside the box moved as the touch landed on it.
  bool get stopsScroll => _sight?._moved ?? false;

  /// What was hit inside the box, the innermost first.
  Iterable<HitTestTarget> get inside =>
      _result.path.take(_to).skip(_from).map((entry) => entry.target);
}

/// Sees whether a touch lands on a scroll view that moves: put in a hit before
/// what lies inside the box, as the scroll view stops where it hears the touch.
@internal
final class ScrollSight(final BuildContext _context) implements HitTestTarget {
  LineHitTestEntry? _hit;
  bool _moved = false;

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {
    final hit = _hit;
    if (hit == null ||
        !_context.mounted ||
        event is! PointerDownEvent && event is! PointerPanZoomStartEvent) {
      return;
    }
    _moved = scrollablesUnder(
      _context,
      hit.inside,
    ).any((scrollable) => scrollable.position.isScrollingNotifier.value);
  }
}

// Hears a wheel before the scroll views in the box of [_line] do.
final class _WheelSight(final PointerLine _line) implements HitTestTarget {
  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {
    if (event is PointerScrollEvent && !PointerLine._wheelZooms) {
      _line._wheel(event, beforeScrolls: true);
    }
  }
}

/// An input host's place in the gesture arena for one pointer: it waits for
/// the host to resolve it and tells the host when it won the pointer and
/// when another gesture took it.
final class _ArenaMember(
  /// Called with the pointer another gesture took.
  final void Function(int pointer) onRejected,

  /// Called with the pointer the arena gave the host.
  final void Function(int pointer) onAccepted,
) extends GestureArenaMember {
  /// Creates a member that calls [onRejected] when it loses its pointer and
  /// [onAccepted] when it wins it.
  this;

  /// The arena entry, once the member joined.
  GestureArenaEntry? entry;

  @override
  void acceptGesture(int pointer) => onAccepted(pointer);

  @override
  void rejectGesture(int pointer) => onRejected(pointer);
}

/// The axes of the scroll views around [context] that a [kind] of pointer
/// drags.
Set<Axis> _scrollAxesAround(BuildContext context, PointerDeviceKind kind) {
  final axes = <Axis>{};
  context.visitAncestorElements((element) {
    if (element
        case StatefulElement(
          state: final ScrollableState state,
        )
        when _draggedBy(state, kind)) {
      axes.add(state.position.axis);
    }
    return true;
  });
  return axes;
}

/// The scroll views under [context] that a drag of a [kind] of pointer on
/// [touched] scrolls: they take it along their axes first. One `moves` a
/// container under [context], or keeps its drags from it.
List<({ScrollPosition position, bool moves})> _scrollsUnder(
  BuildContext context,
  Iterable<HitTestTarget> touched,
  PointerDeviceKind kind,
) => [
  for (final scrollable in scrollablesUnder(context, [
    for (final target in touched)
      switch (target) {
        ScrollThroughTarget(:final scrolled)
            when kind == PointerDeviceKind.trackpad =>
          scrolled,
        _ => target,
      },
  ]))
    if (_scrollsWith(scrollable, kind))
      (
        position: scrollable.position,
        moves:
            scrollable.position is HandoffScrollPosition ||
            ScrollHandoffScope.around(scrollable, within: context) != null,
      ),
];

/// The ways a finger scrolls [position] from where it stands: the way its
/// offset grows while something lies before it, the other one while something
/// lies after it. One that [moves] a container goes both ways.
Iterable<AxisDirection> _scrolledBy(
  ScrollPosition position, {
  required bool moves,
}) => [
  if (moves || position.extentBefore > 0) position.axisDirection,
  if (moves || position.extentAfter > 0)
    flipAxisDirection(position.axisDirection),
];

// As the scroll view itself decides whether its gesture detector drags.
bool _scrollsWith(ScrollableState scrollable, PointerDeviceKind kind) {
  final position = scrollable.position;
  return position.hasContentDimensions &&
      position.physics.shouldAcceptUserOffset(position) &&
      _draggedBy(scrollable, kind);
}

bool _draggedBy(ScrollableState scrollable, PointerDeviceKind kind) {
  final behavior =
      scrollable.widget.scrollBehavior ??
      ScrollConfiguration.of(scrollable.context);
  return behavior.dragDevices.contains(kind);
}

/// The scroll views under [context] whose gesture detectors are among
/// [touched].
///
/// They are looked for among the elements: no viewport names its scroll view,
/// and the one of a [SingleChildScrollView] is private to Flutter.
@internal
List<ScrollableState> scrollablesUnder(
  BuildContext context,
  Iterable<HitTestTarget> touched,
) => [
  for (final element in _elementsUnder(
    context,
    touched,
    (element) => switch (element) {
      StatefulElement(state: final ScrollableState scrollable) =>
        scrollable.notificationContext?.findRenderObject(),
      _ => null,
    },
  ))
    (element as StatefulElement).state as ScrollableState,
];

/// The text under [context] that a mouse on [touched] selects as it drags, and
/// a finger as it rests: the elements of its gesture detectors.
///
/// The text itself does not say: what Flutter selects with, in a field and in a
/// `SelectionArea`, is a gesture detector that hears a tap go on into a drag. A
/// field has one too where its text cannot be selected, and says so.
@internal
List<Element> textsUnder(
  BuildContext context,
  Iterable<HitTestTarget> touched,
) =>
    touched.any(
      (target) => target is RenderEditable && !target.selectionEnabled,
    )
    ? const []
    : _elementsUnder(
        context,
        touched,
        (element) => switch (element.widget) {
          RawGestureDetector(:final gestures)
              when gestures.containsKey(TapAndPanGestureRecognizer) ||
                  gestures.containsKey(
                    TapAndHorizontalDragGestureRecognizer,
                  ) =>
            element.findRenderObject(),
          _ => null,
        },
      );

/// The elements under [context] whose [boxOf] is among [touched].
List<Element> _elementsUnder(
  BuildContext context,
  Iterable<HitTestTarget> touched,
  RenderObject? Function(Element element) boxOf,
) {
  final targets = Set<Object?>.identity()..addAll(touched);
  final top = context.findRenderObject();
  // The boxes touched and those around them, some of which, as a transform, a
  // hit test does not name.
  final way = Set<RenderObject>.identity();
  for (final target in targets) {
    var at = target is RenderObject ? target : null;
    while (at != null && way.add(at) && !identical(at, top)) {
      at = at.parent;
    }
  }
  final found = <Element>[];
  final missed = Set.of(way);
  void look(Element element, {required bool everywhere}) {
    if (element case RenderObjectElement(:final renderObject)) {
      missed.remove(renderObject);
      if (!everywhere && !way.contains(renderObject)) return;
    }
    if (boxOf(element) case final box? when targets.contains(box)) {
      found.add(element);
    }
    element.visitChildren((child) => look(child, everywhere: everywhere));
  }

  context.visitChildElements((child) => look(child, everywhere: false));
  // A box can lie elsewhere than its element, as what an [OverlayPortal]
  // shows lies in the overlay.
  if (missed.isNotEmpty) {
    found.clear();
    context.visitChildElements((child) => look(child, everywhere: true));
  }
  return found;
}

/// Tells the frame cadence how fast a followed pointer moves.
final class _PointerSpeed() {
  Duration? _movedAt;

  /// A pointer touched at [stamp].
  void touched(Duration stamp) {
    _movedAt = stamp;
    FrameCadence.instance.touched();
  }

  /// A followed pointer lifted.
  void lifted() => FrameCadence.instance.touched();

  /// A followed pointer moved by [delta] at [stamp]; [devicePixelRatio] turns
  /// its travel into device pixels.
  void moved(Duration stamp, Offset delta, double devicePixelRatio) {
    final last = _movedAt;
    _movedAt = stamp;
    if (last == null) return;
    final seconds = (stamp - last).inMicroseconds / 1e6;
    if (seconds <= 0) return;
    FrameCadence.instance.moved(delta.distance * devicePixelRatio / seconds);
  }
}
