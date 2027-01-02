import 'dart:math' as math;
import 'dart:ui';

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/flex_interaction.dart';
import 'package:apple_liquid_glass/src/motion_laws/followed.dart';
import 'package:apple_liquid_glass/src/motion_laws/glass_press_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/lens_tuning.dart';
import 'package:apple_liquid_glass/src/motion_laws/lens_values.dart';
import 'package:apple_liquid_glass/src/motion_laws/loupe_deformation.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:meta/meta.dart';

/// The motion of a liquid selection lens: a pure function of the touches
/// it is fed and the time it is advanced to.
///
/// The lens frame rides three motion values on two springs: the travel
/// spring for the center, and the lift spring for the lift and for width
/// changes between slots.
/// On top of that runs UIKit's closed deformation loop: every frame the
/// visible center is filtered three times, the rate of change of its
/// speed becomes a drift of the lens's trailing edge plus a matching
/// stretch, and both follow their targets on a presentation spring. The
/// leading edge therefore rides the travel spring exactly. The loop steps
/// once per frame of the clock that steps the lens, in motion time.
///
/// A control that flexes ([LensTuning.chromeFlexes]) carries its own
/// flex of [chromeSize] under the finger, read as [chrome].
///
/// Feed pointer events with their timestamps and read [center], [size],
/// [scaleX] and [scaleY] at [now]: on screen the clock advances the motion,
/// in a test [advance] does. All lengths are pixels along the track, all
/// times seconds.
///
/// Every part rests within [MotionRest]: a scale over the lens's extent on
/// its own axis (the lifted width along the track, which holds while it
/// lands, and the current height across it), the lift over its largest
/// growth. The deformation loop sleeps once the lens is undeformed and
/// still. A finger held still counts: the lens rests lifted under it until
/// the finger moves or lifts. Each selection goes to [onEvent] as the
/// command that makes it runs.
///
/// Measured: the deformation loop and the flex (lens-and-flex passport,
/// "Spec").
///
/// See also:
///
///  * [LensTuning], the springs and delays it runs.
///  * [LensEvent], what it tells its host.
///  * `SmallLensMotion`, the lens of a switch's or slider's thumb.
final class LensMotion._({
  required final LensTuning _tuning,
  required List<LensSlot> slots,
  required int selected,

  required double height,
  Size chromeSize = Size.zero,
  double? startDelay,

  /// Hears each selection the lens makes.
  final void Function(LensEvent event)? onEvent,
  super.clock,
}) extends Motion {
  /// Creates a lens motion; the package's controls build one.
  this
    : startDelay = startDelay ?? _tuning.startDelay,
      _slots = List.unmodifiable(slots),
      _selected = _index(selected, slots.length),
      _restWidth = slots.isEmpty
          ? 0
          : slots[_index(selected, slots.length)].width {
    final slot = _slot;
    _travel = own(
      MotionValue<double>(
        slot.center,
        spring: _tuning.travelSpring,
        converter: MotionConverter.length,
      ),
    );
    _width = own(
      MotionValue<double>(
        slot.width,
        spring: _tuning.liftSpring,
        converter: MotionConverter.length,
      ),
    );
    _height = own(
      MotionValue<double>(
        height,
        spring: _tuning.liftSpring,
        converter: MotionConverter.length,
      ),
    );
    _lift = own(
      MotionValue<double>(
        0,
        spring: _tuning.liftSpring,
        restDistance: _liftRest,
      ),
    );
    _chrome = own(
      GlassPressMotion(
        size: _tuning.chromeFlexes ? chromeSize : Size.zero,
        law: FlexLaw(activationDelay: _tuning.chromeLag),
      ),
    );
    _deformation = LoupeDeformation(
      drift: own(
        MotionValue<double>(
          0,
          spring: _tuning.presentationSpring,
          converter: MotionConverter.length,
        ),
      ),
      scaleX: own(
        MotionValue<double>(
          1,
          spring: _tuning.presentationSpring,
          restDistance: _scaleXRest,
        ),
      ),
      scaleY: own(
        MotionValue<double>(
          1,
          spring: _tuning.presentationSpring,
          restDistance: _scaleYRest,
        ),
      ),
    );
    _loop = own(
      LensDeformationLoop(
        onStep: (t) {
          _frame(t);
          return !_still(t);
        },
        onRest: () => _restDeformation(now),
      ),
    );
    _previousVisible = slot.center;
  }

  /// Creates the lens of a UISegmentedControl resting in [selected]
  /// among [slots].
  ///
  /// Empty slots have selection -1 and ignore input; other indices clamp
  /// to the available slots. [startDelay] overrides the tuning's delay
  /// between a selecting touch and the start of the motion. [chromeSize] is
  /// the size of the whole control, which flexes when the tuning says so.
  LensMotion.segmented({
    required List<LensSlot> slots,
    required int selected,
    required double height,
    Size chromeSize = Size.zero,
    double? startDelay,
    void Function(LensEvent event)? onEvent,
    MotionClock? clock,
  }) : this._(
         tuning: LensTuning.segmented,
         slots: slots,
         selected: selected,
         height: height,
         chromeSize: chromeSize,
         startDelay: startDelay,
         onEvent: onEvent,
         clock: clock,
       );

  /// Creates the lens of a floating UITabBar resting in [selected] among
  /// [slots]; the other parameters are those of [LensMotion.segmented].
  LensMotion.tabBar({
    required List<LensSlot> slots,
    required int selected,
    required double height,
    Size chromeSize = Size.zero,
    double? startDelay,
    void Function(LensEvent event)? onEvent,
    MotionClock? clock,
  }) : this._(
         tuning: LensTuning.tabBar,
         slots: slots,
         selected: selected,
         height: height,
         chromeSize: chromeSize,
         startDelay: startDelay,
         onEvent: onEvent,
         clock: clock,
       );

  /// The flex of a control that no finger touches: [chrome] of a lens
  /// while it rests.
  static const FlexValues chromeAtRest = FlexInteraction.rest;

  /// Seconds between a selecting touch and the start of the motion.
  final double startDelay;

  // Under Reduce Motion (the motion's traits) the lens never lifts, as UIKit's
  // lens does not, and travels on the reduced form of the tuning's travel
  // spring. Its deformation and the control's flex staying off are
  // approximations, not recorded.
  bool get _reduced => traits.reduceMotion;

  bool get _slides =>
      !_tuning.travelSpring.resolve(reduceMotion: _reduced).isImmediate;

  // How far a lens that does not travel has come in on the slot it went to,
  // on the time and the curve a pressed label comes back on. Fitted to the iOS
  // 27.3 simulator.
  late final _arrival = own(MotionValue<double>(1));
  static const _arrives = TimingCurve(duration: 0.2, curve: Curves.ease);

  void _travelTo(double t, LensSlot slot) {
    if (_slides) {
      _travel.retarget(t, slot.center, spring: _tuning.travelSpring);
      _width.retarget(t, slot.width, spring: _tuning.liftSpring);
    } else {
      if (slot.center != _travel.target) {
        _arrival
          ..snap(t, 0)
          ..animate(t, 1, animation: _arrives);
      }
      _travel.snap(t, slot.center);
      _width.snap(t, slot.width);
    }
    _loop.wake(t);
  }

  double _liftRest() =>
      MotionRest.scale(math.max(_tuning.liftWidth, _tuning.liftHeight));

  double _scaleXRest() => MotionRest.scale(_restWidth + _tuning.liftWidth);

  double _scaleYRest() => MotionRest.scale(size.height);

  List<LensSlot> _slots;
  int _selected;
  late final MotionValue<double> _travel;
  late final MotionValue<double> _width;
  late final MotionValue<double> _height;
  late final MotionValue<double> _lift;
  late final GlassPressMotion _chrome;
  _Pointer? _chromePointer;
  late final LoupeDeformation _deformation;
  late final LensDeformationLoop _loop;
  double _restWidth;

  double? _previousVisible;
  bool _flag = false;

  // Whether the lens stretches with its speed: a touch sends it, not the app.
  bool _flexes = false;

  _Pointer? _pointer;

  // The press or the tap that lifted the lens last, which alone lands it: one
  // that comes before the lens has landed from another keeps it up.
  Object? _lifter;

  /// Whether the slot at an index can be selected; null makes every slot
  /// selectable.
  ///
  /// A touch landing on a slot that cannot be selected neither selects
  /// nor lifts the lens, but still swells the control, as a disabled
  /// UITabBarItem does: the bar grows under the finger and the lens
  /// stays. A drag released over such a slot
  /// returns to the selected one; with [LensTuning.stopsAtUnselectable] the
  /// dragged lens stops at it, and a release beyond it returns too.
  bool Function(int index)? isSelectable;

  bool _selectable(int index) => isSelectable?.call(index) ?? true;

  (int, int) _reachableSlots() {
    var low = 0;
    var high = _slots.length - 1;
    if (_tuning.stopsAtUnselectable) {
      low = _selected;
      while (low > 0 && _selectable(low - 1)) {
        low--;
      }
      high = _selected;
      while (high < _slots.length - 1 && _selectable(high + 1)) {
        high++;
      }
    }
    return (low, high);
  }

  double _heldAtBoundary(double x, {required int from, required int toward}) {
    final slot = _slots[from];
    final next = _slots[toward];
    final side = (next.center - slot.center).sign;
    final edge = slot.center + side * slot.width / 2;
    final nextEdge = next.center - side * next.width / 2;
    final wall = (edge + nextEdge) / 2;
    return side > 0 ? math.min(x, wall) : math.max(x, wall);
  }

  /// The index of the selected slot, or -1 when there are no slots.
  int get selected => followed(_selected);

  static int _index(int index, int count) =>
      count == 0 ? -1 : index.clamp(0, count - 1);

  LensSlot get _slot =>
      _slots.isEmpty ? const LensSlot(center: 0, width: 0) : _slots[_selected];

  /// The slots the lens can rest in.
  List<LensSlot> get slots => followed(_slots);

  /// Replaces the slots, snapping the lens to the selected one.
  set slots(List<LensSlot> value) {
    _slots = List.unmodifiable(value);
    _selected = _index(_selected, _slots.length);
    final slot = _slot;
    _travel.snap(now, slot.center);
    _width.snap(now, slot.width);
    _restWidth = slot.width;
    if (_slots.isEmpty) {
      unscheduleAll();
      _pointer = null;
      _flag = false;
      _lift.retarget(now, 0);
      _chrome.release(now);
    }
    _previousVisible = slot.center;
    _deformation.reset(now, slot.center);
  }

  /// Replaces the slots after a change of the items around the lens, with
  /// [selected] its slot among them, at time [t].
  ///
  /// [shift] is how far the lens's coordinates moved under it along the
  /// track: the lens keeps its place on screen through it. On [animation]
  /// it then moves to its slot and takes the slot's width, as the items
  /// that stay do. With no animation or an immediate one it moves as the slot
  /// it is on its way to did, and goes on from there. With other slots, another
  /// one selected or a finger on the control, it snaps there as [slots] does.
  void reslot(
    double t,
    List<LensSlot> slots,
    int selected, {
    MotionAnimation? animation,
    double shift = 0,
  }) {
    advance(t);
    if ((animation == null || animation.isImmediate) &&
        _pointer == null &&
        selected == _selected &&
        slots.isNotEmpty &&
        slots.length == _slots.length) {
      final heading = slotAt(_travel.target);
      final from = _slots[heading];
      final to = slots[heading];
      _slots = List.unmodifiable(slots);
      _restWidth = _slot.width;
      if (to != from) {
        _moveBy(t, to.center - from.center, wider: to.width - from.width);
      }
      return;
    }
    _selected = _index(selected, slots.length);
    if (animation == null ||
        animation.isImmediate ||
        _pointer != null ||
        slots.isEmpty ||
        _slots.isEmpty) {
      this.slots = slots;
      return;
    }
    _slots = List.unmodifiable(slots);
    final slot = _slot;
    _restWidth = slot.width;
    if (shift != 0) {
      _moveBy(t, shift);
      _previousVisible = _visible(t);
      _deformation.prime(_visible(t));
    }
    _flexes = false;
    _travel.animate(t, slot.center, animation: animation);
    _width.animate(t, slot.width, animation: animation);
    _loop.wake(t);
  }

  // Moves the lens [by] with the way it is on, [wider] by as much.
  void _moveBy(double t, double by, {double wider = 0}) {
    if (by != 0) _shift(t, _travel, by);
    if (wider != 0) _shift(t, _width, wider);
    if (_previousVisible case final previous?) _previousVisible = previous + by;
    _deformation.shift(by);
  }

  // A spring goes on alike from its value and velocity.
  static void _shift(double t, MotionValue<double> value, double by) {
    final target = value.target + by;
    if (value.restsAt(t)) return value.snap(t, target);
    value
      ..setPresentation(
        t,
        value.valueAt(t) + by,
        velocity: value.velocityAt(t),
      )
      ..retarget(t, target);
  }

  /// The resting height of the lens; a control laid out again by other
  /// metrics sets it again.
  double get height => _height.valueAt(now);

  set height(double value) => _height.snap(now, value);

  /// The center the travel spring carries, before the deformation drift.
  double get travelCenter => _travel.valueAt(now);

  /// The visible center along the track, drift included.
  ///
  /// The lens shows its drift as it is, not times its scale as a pressed
  /// surface and the small lens do, which fits the recorded segmented
  /// control taps better.
  double get center => _visible(now);

  double _visible(double t) =>
      _travel.valueAt(t) + _deformation.drift.valueAt(t);

  /// The lens bounds before the deformation scale: rest size plus lift.
  Size get size {
    final lift = _lift.valueAt(now);
    return Size(
      _width.valueAt(now) + _tuning.liftWidth * lift,
      height + _tuning.liftHeight * lift,
    );
  }

  /// The deformation scale along the track.
  double get scaleX => _deformation.scaleX.valueAt(now);

  /// The deformation scale across the track.
  double get scaleY => _deformation.scaleY.valueAt(now);

  /// The lift progress, 0 resting and 1 fully lifted.
  double get lift => _lift.valueAt(now);

  /// The size of the whole control, which flexes under a finger when the
  /// tuning says so ([LensTuning.chromeFlexes]).
  Size get chromeSize => _chrome.size;

  set chromeSize(Size value) {
    if (_tuning.chromeFlexes) _chrome.size = value;
  }

  /// The flex of the whole control now: its scales about its center and its
  /// drift along and across the track, [chromeAtRest] exactly while it rests.
  ///
  /// The control shows the drift times the scale ([FlexValues.lean]).
  FlexValues get chrome => _chrome.values;

  /// Whether the finger currently drags the lens.
  bool get isDragging => followed(_pointer?.dragging ?? false);

  /// The index of the slot under [x]: where slots overlap, as a tab bar's
  /// buttons do, the selected one if it is among them, else the first, as on
  /// iOS 27.
  ///
  /// Off every slot, the nearest.
  int slotAt(double x) {
    final _ = now;
    bool under(LensSlot slot) => (slot.center - x).abs() <= slot.width / 2;
    if (_selected >= 0 &&
        _selected < _slots.length &&
        under(_slots[_selected])) {
      return _selected;
    }
    for (var i = 0; i < _slots.length; i++) {
      if (under(_slots[i])) return i;
    }
    var best = -1;
    var bestDistance = double.infinity;
    for (var i = 0; i < _slots.length; i++) {
      final distance = (_slots[i].center - x).abs();
      if (distance < bestDistance) {
        best = i;
        bestDistance = distance;
      }
    }
    return best;
  }

  /// A finger touched the track at [x], [y] across it; only the
  /// control's flex reads [y], in the control's own coordinates.
  void pointerDown(double t, double x, {double y = 0}) {
    advance(t);
    if (_slots.isEmpty || _pointer != null) return;
    final index = slotAt(x);
    if (!_selectable(index)) {
      final inert = _Pointer(offset: 0, pressedSelected: false, x: x);
      inert.inert = true;
      _pointer = inert;
      _pressChrome(t, inert, Offset(x, y));
      return;
    }
    final onSelected = index == _selected && _slides;
    final pointer = _Pointer(
      offset: center - x,
      pressedSelected: onSelected,
      x: x,
    )..fromSelected = index == _selected;
    _pointer = pointer;
    _pressChrome(t, pointer, Offset(x, y));
    if (onSelected) {
      if (!_tuning.liftsOnTouch) return;
      _flagOn(t);
      final liftAt = t + _tuning.pressDelay;
      pointer.unliftNotBefore = t + _tuning.pressHang;
      _lifter = pointer;
      at(liftAt, (s) => _raise(s, pointer));
    } else if (_tuning.selectsOnPointerDown) {
      pointer.pressedSelected = true;
      pointer.fromSelected = true;
      pointer.offset = 0;
      _selectWithLift(t, index, holder: pointer);
    }
  }

  /// A finger already on the control at [x], [y] across it takes the lens
  /// from where it rests and starts to drag it, selecting nothing until it
  /// lifts: a finger that slides off a tab bar's minimized circle.
  void pointerDrag(double t, double x, {double y = 0}) {
    advance(t);
    if (_slots.isEmpty || _pointer != null) return;
    final pointer = _Pointer(offset: 0, pressedSelected: true, x: x)
      ..fromSelected = true;
    pointer.dragging = true;
    pointer.unfollowed = true;
    _pointer = pointer;
    _pressChrome(t, pointer, Offset(x, y));
    _flagOn(t);
    pointer.unliftNotBefore = t + _tuning.pressHang;
    _lifter = pointer;
    at(t + _tuning.pressDelay, (s) => _raise(s, pointer));
    _loop.wake(t);
  }

  /// The finger moved to [x], [y] across the track.
  void pointerMove(double t, double x, {double y = 0}) {
    advance(t);
    final pointer = _pointer;
    if (pointer != null && _tuning.chromeFlexes) {
      _chrome.pointerMove(t, Offset(x, y));
    }
    if (pointer == null || !pointer.pressedSelected) return;
    if (!_tuning.liftsOnTouch && !pointer.grips) return;
    pointer.dragging = true;
    _flexes = true;
    pointer.x = x + pointer.moved;
    pointer.unfollowed = true;
    _loop.wake(t);
  }

  /// The finger left the track at [x], [y] across it; the slot nearest the
  /// finger wins.
  void pointerUp(double t, double x, {double y = 0}) {
    advance(t);
    final pointer = _pointer;
    _pointer = null;
    if (pointer == null) return;
    if (_tuning.chromeFlexes) _chrome.pointerMove(t, Offset(x, y));
    final lands =
        pointer.pressedSelected &&
        !pointer.inert &&
        pointer.unliftNotBefore <= t + _tuning.releaseDelay;
    _releaseChrome(
      t,
      pointer,
      lag: lands ? _tuning.chromeLandingLag : _tuning.chromeReleaseLag,
    );
    if (pointer.inert) return;
    final under = slotAt(x + pointer.moved);
    final (low, high) = _reachableSlots();
    final reached = !pointer.fromSelected || (under >= low && under <= high);
    final index = _selectable(under) && reached ? under : _selected;
    if (pointer.pressedSelected) {
      if (index != _selected) _setSelected(index);
      final slot = _slots[_selected];
      _restWidth = slot.width;
      at(t + _tuning.releaseDelay, (s) => _travelTo(s, _slot));
      final unliftAt = math.max(
        t + _tuning.releaseDelay,
        pointer.unliftNotBefore,
      );
      _landAt(unliftAt, pointer);
    } else {
      _selectWithLift(t, index);
    }
  }

  /// The touch was cancelled; the lens returns to the selected slot.
  void pointerCancel(double t) {
    advance(t);
    final pointer = _pointer;
    _pointer = null;
    if (pointer == null) return;
    _releaseChrome(t, pointer, lag: _tuning.chromeReleaseLag);
    if (!pointer.pressedSelected) return;
    _lifter = null;
    final slot = _slots[_selected];
    _travelTo(t, slot);
    _restWidth = slot.width;
    _flag = false;
    _lift.retarget(t, 0);
  }

  /// Selects the clamped [index] without a touch: the lens travels at the size
  /// it rests in, neither lifted nor stretched by its speed.
  ///
  /// Measured on the iOS 27.3 simulator: a tab bar of three and of five tabs,
  /// one tab away and across all of it, and a segmented control. NEAR: a lens
  /// that a touch still stretches springs back to its size on the way.
  ///
  /// With [notify] false, reconciles the parent's selection and cancels pending
  /// touch reactions without raising [LensSelected].
  void select(double t, int index, {bool notify = true}) {
    advance(t);
    if (_slots.isEmpty) return;
    final selected = _index(index, _slots.length);
    if (selected == _selected) return;
    if (!notify) {
      unscheduleAll();
      _flag = false;
      _lift.retarget(t, 0);
      if (_pointer == null) _chrome.release(t);
    }
    _selected = selected;
    if (notify) onEvent?.call(LensSelected(selected));
    final slot = _slots[selected];
    _flexes = false;
    _travelTo(t, slot);
    _restWidth = slot.width;
  }

  /// Puts the lens at rest on the clamped [index] at once, without travel, lift
  /// or [LensSelected]: where a control that showed no selection shows one
  /// appear.
  ///
  /// Cancels a touch and pending reactions.
  void place(double t, int index) {
    advance(t);
    if (_slots.isEmpty) return;
    unscheduleAll();
    _pointer = null;
    _chrome.release(t);
    _flag = false;
    _selected = _index(index, _slots.length);
    _lift.snap(t, 0);
    _arrival.snap(t, 1);
    slots = _slots;
  }

  void _frame(double t) {
    final pointer = _pointer;
    if (pointer != null && pointer.dragging) {
      _follow(t, pointer);
      pointer.unfollowed = false;
    }
    final visible = _visible(t);
    final previous = _previousVisible ?? visible;
    if (_deformation.primed) {
      _deformation.step(previous, _loop.framePeriod);
      _retargetFlex(t);
    }
    _previousVisible = visible;
  }

  // Whether the deformation is still at [t] with nothing to follow:
  // undeformed, its targets at rest, the travel at rest and no move of the
  // finger waiting for the next frame.
  bool _still(double t) {
    if (_pointer?.unfollowed ?? false) return false;
    return _travel.restsAt(t) && _deformation.restsUndeformedAt(t);
  }

  void _restDeformation(double t) {
    _previousVisible = _travel.target;
    _deformation.reset(t, _travel.target);
  }

  void _retargetFlex(double t) {
    final width = _restWidth;
    final height = _height.target;
    if (width <= 0 && !_reduced && _flexes) return;
    _deformation.retarget(
      t,
      size: _flag
          ? Size(width + _tuning.liftWidth, height + _tuning.liftHeight)
          : Size(width, height),
      reduced: _reduced || !_flexes,
    );
  }

  void _follow(double t, _Pointer pointer) {
    final first = _slots.first.center;
    final last = _slots.last.center;
    final u = pointer.x + pointer.offset;
    final (:dimension, :coefficient) = _tuning.rubberBand;
    final (low, high) = _reachableSlots();
    var target = RubberBand(
      first,
      last,
      dimension: dimension,
      coefficient: coefficient,
    ).apply(u);
    if (low > 0) {
      target = _heldAtBoundary(target, from: low, toward: low - 1);
    }
    if (high < _slots.length - 1) {
      target = _heldAtBoundary(target, from: high, toward: high + 1);
    }
    _travel.retarget(t, target, spring: _tuning.followSpring);
    final under = slotAt(_travel.valueAt(t)).clamp(low, high);
    if (_slots[under].width != _width.target) {
      _width.retarget(t, _slots[under].width, spring: _tuning.liftSpring);
      _restWidth = _slots[under].width;
    }
  }

  void _selectWithLift(double t, int index, {_Pointer? holder}) {
    final from = _slots[_selected].center;
    if (index != _selected) _setSelected(index);
    final slot = _slots[index];
    final lifts = _tuning.liftsOnTouch;
    if (lifts) {
      _flagOn(t);
    } else {
      _primeFlex();
    }
    final start = t + startDelay;
    final distance = (slot.center - from).abs();
    final hang =
        _tuning.hangTime +
        _tuning.hangTimePerPixel *
            math.max(0, distance - _tuning.hangReferenceDistance);
    _restWidth = slot.width;
    final lifter = _lifter = holder ?? Object();
    at(start, (s) {
      _travelTo(s, _slot);
      if (lifts) _raise(s, lifter);
    });
    final landing = (_tuning.hangFromTouch ? t : start) + hang;
    if (holder != null) {
      holder.unliftNotBefore = landing;
    } else {
      _landAt(landing, lifter);
    }
  }

  void _flagOn(double t) {
    _flag = true;
    _primeFlex();
  }

  void _primeFlex() {
    _flexes = true;
    _deformation.prime(_previousVisible ?? center);
  }

  void _pressChrome(double t, _Pointer pointer, Offset at) {
    if (!_tuning.chromeFlexes) return;
    _chromePointer = pointer;
    pointer.swellsAt = t + _tuning.chromeLag;
    _chrome.pointerDown(t, at);
  }

  void _releaseChrome(double t, _Pointer pointer, {required double lag}) {
    if (!_tuning.chromeFlexes) return;
    at(math.max(t + lag, pointer.swellsAt), (s) {
      if (identical(_chromePointer, pointer)) _chrome.release(s);
    });
  }

  void _raise(double t, Object lifter) {
    if (identical(_lifter, lifter)) _lift.retarget(t, _reduced ? 0 : 1);
  }

  void _landAt(double t, Object lifter) {
    at(t - _tuning.flagLead, (_) {
      if (identical(_lifter, lifter)) _flag = false;
    });
    at(t, (s) {
      if (identical(_lifter, lifter)) _lift.retarget(s, 0);
    });
  }

  void _setSelected(int index) {
    _selected = index;
    onEvent?.call(LensSelected(index));
  }
}

/// Package-internal members of [LensMotion].
@internal
extension LensMotionInternal on LensMotion {
  /// Creates a lens of [tuning] resting in [selected] among [slots]; the
  /// other parameters are those of [LensMotion.segmented].
  static LensMotion create({
    required LensTuning tuning,
    required List<LensSlot> slots,
    required int selected,
    required double height,
    Size chromeSize = Size.zero,
    double? startDelay,
    void Function(LensEvent event)? onEvent,
    MotionClock? clock,
  }) => LensMotion._(
    tuning: tuning,
    slots: slots,
    selected: selected,
    height: height,
    chromeSize: chromeSize,
    startDelay: startDelay,
    onEvent: onEvent,
    clock: clock,
  );

  /// The measured behavior this lens reproduces.
  LensTuning get tuning => _tuning;

  /// How far a lens that appears on the slot it goes to, as a segmented
  /// control's does under Reduce Motion, has come in there, 0 to 1.
  double get arrival => _arrival.valueAt(now);

  /// The finger on the control lifts the lens at time [t], where its touch did
  /// not ([LensTuning.liftsOnTouch]).
  void grip(double t) {
    advance(t);
    final pointer = _pointer;
    if (pointer == null || pointer.inert) return;
    pointer.grips = true;
    pointer.unliftNotBefore = t;
    if (!_deformation.primed) _deformation.prime(_previousVisible ?? center);
    _flexes = true;
    _flag = true;
    _lifter = pointer;
    _raise(t, pointer);
    _loop.wake(t);
  }

  /// Moves the slots to [slots], as many as there were, and the lens with its
  /// own to [height] on [animation] at time [t], under a finger too: a finger
  /// that is down stays on the slot it was on, as far along it as before
  /// ([fingerMoved]). The whole control is [chromeSize] large from here on.
  void spread(
    double t,
    List<LensSlot> slots, {
    required double height,
    required Size chromeSize,
    required MotionAnimation animation,
  }) {
    advance(t);
    if (_tuning.chromeFlexes) _chrome.resize(t, chromeSize);
    if (_pointer case final pointer?) {
      final under = slotAt(pointer.x);
      final from = _slots[under];
      final to = slots[under];
      final wider = to.width / from.width;
      final x = to.center + (pointer.x - from.center) * wider;
      pointer.moved += x - pointer.x;
      pointer.x = x;
      pointer.offset *= wider;
      pointer.unfollowed = pointer.dragging;
    }
    _slots = List.unmodifiable(slots);
    final slot = _slot;
    _restWidth = slot.width;
    if (!isDragging) _travel.animate(t, slot.center, animation: animation);
    _width.animate(t, slot.width, animation: animation);
    _height.animate(t, height, animation: animation);
    _loop.wake(t);
  }

  /// How far along the track the finger that is down counts from where it is,
  /// since the slots moved under it ([spread]).
  double get fingerMoved => followed(_pointer?.moved ?? 0);
}

class _Pointer({
  required var double offset,
  required var bool pressedSelected,
  required var double x,
}) {
  // Whether the finger landed on the selected slot, whose lens its slide moves
  // or, where the lens never lifts, stands for.
  bool fromSelected = false;
  bool dragging = false;
  bool inert = false;
  double unliftNotBefore = 0;
  double swellsAt = 0;

  // Whether the finger lifted a lens that no touch lifts.
  bool grips = false;

  // How far [x] is from where the finger is.
  double moved = 0;

  // A move the lens has not followed yet: the next frame follows it.
  bool unfollowed = false;
}
