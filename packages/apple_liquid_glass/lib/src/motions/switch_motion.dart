import 'dart:ui';

import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/src/motions/small_lens.dart';
import 'package:meta/meta.dart';

/// The springs of an iOS 27 switch.
@internal
abstract final class SwitchTuning {
  /// The spring that carries the knob, near critically damped.
  ///
  /// Fitted to recorded taps (switch passport, "Spec").
  static const knobSpring = Spring.response(0.3, dampingRatio: 0.99);

  /// The spring of the track color turning on, critically damped.
  ///
  /// Fitted to the simulator's track color (switch passport, "Spec").
  static const onColorSpring = Spring.response(0.68);

  /// The spring of the track color turning off, critically damped.
  ///
  /// Fitted to the simulator's track color (switch passport, "Spec").
  static const offColorSpring = Spring.response(0.4);
}

/// The geometry of a switch: its track, the knob at rest and lifted, and
/// the knob's inset; iOS's by default.
///
/// A design system of another size gives a raw switch its own: the knob
/// travels its track's width, and the drag's dead zone, flip distance and
/// rubber band scale with that travel, so the motion keeps its feel in the
/// other box. The springs are times and do not scale.
///
/// See also:
///
///  * `GlassSwitch`, the widget drawn at it.
///  * [SwitchMotion], which moves the knob over it.
@immutable
final class GlassSwitchMetrics {
  /// Describes a switch's geometry.
  const GlassSwitchMetrics({
    required this.trackSize,
    required this.inset,
    required this.knobSize,
    required this.liftedKnobSize,
  });

  /// iOS 27's `UISwitch`: a 63 x 28 track and a 37 x 24 knob 2 points in,
  /// lifted to 58 x 38.33.
  ///
  /// Measured on an iPhone 16 Pro (switch passport, "Spec").
  static const ios = GlassSwitchMetrics(
    trackSize: Size(63, 28),
    inset: 2,
    knobSize: Size(37, 24),
    liftedKnobSize: Size(58, 38.33),
  );

  /// The track, the switch's box.
  final Size trackSize;

  /// The space between the resting knob and the track's ends.
  final double inset;

  /// The resting knob.
  final Size knobSize;

  /// The knob lifted under a finger.
  final Size liftedKnobSize;

  /// How far the knob travels between off and on: the track's width less
  /// the knob's and both insets, 22 on iOS.
  double get travel => trackSize.width - knobSize.width - 2 * inset;

  /// The scale of the drag's distances against iOS's: this travel over
  /// iOS's.
  double get scale => travel / ios.travel;

  /// These metrics with the given fields replaced.
  GlassSwitchMetrics copyWith({
    Size? trackSize,
    double? inset,
    Size? knobSize,
    Size? liftedKnobSize,
  }) => GlassSwitchMetrics(
    trackSize: trackSize ?? this.trackSize,
    inset: inset ?? this.inset,
    knobSize: knobSize ?? this.knobSize,
    liftedKnobSize: liftedKnobSize ?? this.liftedKnobSize,
  );

  /// The metrics between [a] and [b] at [t]; a null end jumps to the other
  /// at the middle.
  static GlassSwitchMetrics? lerp(
    GlassSwitchMetrics? a,
    GlassSwitchMetrics? b,
    double t,
  ) {
    if (identical(a, b)) return a;
    if (a == null || b == null) return t < 0.5 ? a : b;
    return GlassSwitchMetrics(
      trackSize: Size.lerp(a.trackSize, b.trackSize, t)!,
      inset: lerpDouble(a.inset, b.inset, t)!,
      knobSize: Size.lerp(a.knobSize, b.knobSize, t)!,
      liftedKnobSize: Size.lerp(a.liftedKnobSize, b.liftedKnobSize, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GlassSwitchMetrics &&
      other.trackSize == trackSize &&
      other.inset == inset &&
      other.knobSize == knobSize &&
      other.liftedKnobSize == liftedKnobSize;

  @override
  int get hashCode => Object.hash(trackSize, inset, knobSize, liftedKnobSize);
}

/// The motion of an iOS 27 switch: knob, track color and knob lens.
///
/// A touch lifts the knob lens. A tap toggles on release: the knob
/// travels on a critically damped spring while the lens may still be
/// lifted, and the track color fades on its own spring, slower toward on
/// than toward off. A drag moves the knob with the finger, with a rubber
/// band past each end; a drag that starts moving within [deadZoneWindow]
/// of the touch first crosses a [deadZone]. The drag flips the state the
/// switch shows each time the finger has travelled more than
/// [flipDistance] toward the other state since the touch or the last
/// flip; the track color follows each flip after [colorDelay]. The
/// release keeps the shown state if the drag ever flipped it and toggles
/// like a tap otherwise.
///
/// Under Reduce Motion (the motion's [Motion.traits]) the knob never lifts or
/// grows and a drag holds it between the ends without the rubber band; its
/// travel and the track color move as usual. UISwitch lifts its knob only while
/// pressed without Reduce Motion, keeps the 37 x 24 knob size for a press under
/// it, and clamps a dragged knob instead of rubber-banding it.
///
/// Times are seconds and positions pixels along the track.
///
/// Every part rests within [MotionRest]: invisible, NEAR. Each event goes
/// to [onEvent] as the command that raises it runs.
///
/// From UIKit's code, with the springs fitted to device recordings: the
/// drag and release (switch passport, "Spec").
///
/// See also:
///
///  * [SwitchEvent], what it tells its host.
///  * [GlassSwitchMetrics], the geometry it moves over.
///  * `GlassSwitch`, the widget that runs it.
final class SwitchMotion extends Motion {
  /// Creates a switch resting at [value], stepped by [clock]
  /// ([MotionClock.instance] when null) on screen; its knob lens filters
  /// its motion once per frame of that clock.
  SwitchMotion({
    required bool value,
    GlassSwitchMetrics metrics = GlassSwitchMetrics.ios,
    this.onEvent,
    super.clock,
  }) : _metrics = metrics,
       _value = value {
    _knob = own(
      MotionValue<double>(
        value ? metrics.travel : 0,
        spring: SwitchTuning.knobSpring,
        restDistance: () => MotionRest.length,
      ),
    );
    _color = own(
      MotionValue<double>(
        value ? 1 : 0,
        spring: SwitchTuning.onColorSpring,
        restDistance: () => MotionRest.opacity,
      ),
    );
    lens = own(
      SmallLens(
        restSize: metrics.knobSize,
        liftedSize: metrics.liftedKnobSize,
        position: _knob.valueAt,
      ),
    );
  }

  /// Hears each event the switch raises.
  final void Function(SwitchEvent event)? onEvent;

  GlassSwitchMetrics _metrics;

  /// The switch's geometry; a new one takes effect at once, the knob at
  /// the end of its state.
  GlassSwitchMetrics get metrics => _metrics;
  set metrics(GlassSwitchMetrics value) {
    if (value == _metrics) return;
    _metrics = value;
    lens
      ..restSize = value.knobSize
      ..liftedSize = value.liftedKnobSize;
    _knob.snap(now, _value ? value.travel : 0);
    lens
      ..resetFlex(now, _knob.valueAt(now))
      ..follow(now);
    changed();
  }

  /// How far the knob travels between off and on.
  double get travel => metrics.travel;

  /// The drag distance before the knob starts to follow, for a drag that
  /// starts moving within [deadZoneWindow] of the touch.
  ///
  /// Fitted to device drags (switch passport, "Spec").
  static const double deadZone = 5;

  /// Seconds after the touch within which a starting drag crosses
  /// [deadZone] first; a finger held still that long drags the knob
  /// directly.
  ///
  /// Fitted to device drags (switch passport, "Spec").
  static const double deadZoneWindow = 0.1;

  /// Seconds between a drag's flip and the start of the track color's change.
  ///
  /// Measured on a device (switch passport, "Spec").
  static const double colorDelay = 0.09;

  /// How far, in pixels, a dragging finger travels toward the other state
  /// since the touch or the last flip before the shown state flips: UISwitch
  /// measures its pan's translation from the touch, flips past this toward the
  /// state not shown and measures again from there.
  ///
  /// From UIKit's code, confirmed by device drags (switch passport, "Spec").
  static const double flipDistance = 25;

  /// The rubber band past each end as (limit, stiffness).
  ///
  /// Fitted to device drags (switch passport, "Spec").
  static const (double, double) overdrag = (12, 0.54);

  bool _value;
  late final MotionValue<double> _knob;
  late final MotionValue<double> _color;

  /// The knob's lens; it follows the knob.
  late final SmallLens lens;

  static const _colorSlot = #color;
  double? _downX;
  double _anchor = 0;
  double _downT = 0;
  double _downKnob = 0;
  double? _slop;
  bool _committed = false;
  bool _everCommitted = false;

  /// Whether the switch is on.
  bool get value => _value;

  /// Whether a finger is on the switch.
  bool get isTouched => _downX != null;

  /// The knob position from the off end, rubber band included.
  double get knob => _knob.valueAt(now);

  /// How far the track color has turned toward on, 0 to 1.
  double get color => _color.valueAt(now).clamp(0.0, 1.0);

  /// A finger touched the switch at [x].
  void pointerDown(double t, double x) {
    advance(t);
    _downX = x;
    changed();
    _anchor = x;
    _downT = t;
    _downKnob = _knob.target;
    _slop = null;
    _committed = false;
    _everCommitted = false;
    lens.lift(t);
  }

  /// The finger moved to [x].
  void pointerMove(double t, double x) {
    advance(t);
    final downX = _downX;
    if (downX == null) return;
    final shown = _committed != _value;
    if ((shown ? _anchor - x : x - _anchor) > flipDistance * metrics.scale) {
      _anchor = x;
      _committed = !_committed;
      _everCommitted = true;
      _colorLater(t, on: !shown);
      _emit(SwitchShown(on: !shown));
    }
    final slop = _slop ??= t - _downT < deadZoneWindow
        ? deadZone * metrics.scale
        : 0;
    final dx = x - downX;
    if (dx.abs() <= slop) return;
    final position = _downKnob + dx - slop * dx.sign;
    _knobTo(
      t,
      traits.reduceMotion ? position.clamp(0.0, travel) : _band(position),
    );
  }

  /// The finger left the switch at [x].
  void pointerUp(double t, double x) {
    advance(t);
    if (_downX == null) return;
    _downX = null;
    changed();
    final shown = _committed != _value;
    final next = _everCommitted ? shown : !_value;
    unschedule(_colorSlot);
    _settle(t, next: next);
    lens.unlift(t);
    if (next != shown) _emit(SwitchShown(on: next));
  }

  /// The touch was cancelled; the switch keeps its value.
  void pointerCancel(double t) {
    advance(t);
    if (_downX == null) return;
    _downX = null;
    changed();
    unschedule(_colorSlot);
    _knobTo(t, _value ? travel : 0);
    _colorTo(t, on: _value);
    lens.unlift(t);
  }

  /// Sets the value without a touch, on a tap release's transitions; a
  /// finger dragging the knob keeps its flex and goes on from the new value.
  void setValue(double t, {required bool value}) {
    advance(t);
    if (value == _value) return;
    unschedule(_colorSlot);
    _value = value;
    _knobTo(t, value ? travel : 0);
    _colorTo(t, on: value);
  }

  void _settle(double t, {required bool next}) {
    final changed = next != _value;
    _value = next;
    _knobTo(t, next ? travel : 0);
    _colorTo(t, on: next);
    if (changed) _emit(SwitchChanged(on: next));
  }

  void _knobTo(double t, double position) {
    _knob.retarget(t, position);
    lens.follow(t);
  }

  void _emit(SwitchEvent event) => onEvent?.call(event);

  void _colorLater(double t, {required bool on}) {
    at(t + colorDelay, (s) => _colorTo(s, on: on), slot: _colorSlot);
  }

  void _colorTo(double t, {required bool on}) {
    final target = on ? 1.0 : 0.0;
    if (_color.target == target) return;
    _color.retarget(
      t,
      target,
      spring: on ? SwitchTuning.onColorSpring : SwitchTuning.offColorSpring,
    );
  }

  double _band(double position) {
    final (limit, stiffness) = overdrag;
    return RubberBand(
      0,
      travel,
      dimension: limit * metrics.scale,
      coefficient: stiffness,
    ).apply(position);
  }
}

/// What a [SwitchMotion] tells its host.
///
/// See also:
///
///  * [SwitchMotion], which raises them.
sealed class SwitchEvent {
  const SwitchEvent();
}

/// The user toggled the switch to [on].
final class SwitchChanged extends SwitchEvent {
  /// Creates the event.
  const SwitchChanged({required this.on});

  /// The new value.
  final bool on;
}

/// A touch changed the state the switch shows to [on]: a drag committing or
/// uncommitting, or a release that toggles.
///
/// This is the moment UIKit plays the switch's haptic.
final class SwitchShown extends SwitchEvent {
  /// Creates the event.
  const SwitchShown({required this.on});

  /// The state the switch shows.
  final bool on;
}
