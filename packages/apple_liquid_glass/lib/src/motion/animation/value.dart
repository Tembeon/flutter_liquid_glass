import 'dart:math' as math;

import 'package:apple_liquid_glass/src/motion/animation/animation.dart';
import 'package:apple_liquid_glass/src/motion/animation/clock.dart';
import 'package:apple_liquid_glass/src/motion/animation/converter.dart';
import 'package:apple_liquid_glass/src/motion/animation/listen.dart';
import 'package:apple_liquid_glass/src/motion/animation/part.dart';
import 'package:apple_liquid_glass/src/motion/animation/tracker.dart';
import 'package:apple_liquid_glass/src/motion/animation/traits.dart';
import 'package:apple_liquid_glass/src/motion/animation/transaction.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';

/// A value that moves to its target on a [Spring], a [TimingCurve] or an
/// app's [MotionSimulation]: what is on screen, where it is heading and how
/// fast it goes.
///
/// UIKit: a view property inside `UIView.animate`, with its model and
/// presentation values. SwiftUI: an animatable property.
///
/// [target] is the model: setting it inside `withAnimation` or `withSpring`
/// sends the value there on the transaction's animation, and setting it
/// anywhere else makes it jump. [value] is the presentation, what is drawn
/// now. A new target mid-flight on a spring continues from the current value
/// and velocity, so an interrupted spring never jumps in position, nor in speed
/// unless it gives a retarget [Spring.impulse]. A plain [TimingCurve] starts
/// from the current value, its velocity dropped; an additive one sums on top
/// of what runs, curves and a spring's course alike, just as Core Animation's
/// `isAdditive` animations do, so neither place nor velocity jumps.
///
/// Every operation also has a form with an explicit time in seconds
/// ([retarget], [animate], [snap], [setVelocity], [valueAt], ...): a motion
/// built from those is a pure function of its inputs and replays recorded
/// input exactly. A change never reaches back before the previous one: a time
/// earlier than the last change takes effect at that change's time. A read
/// changes nothing, so the frames to come can be asked about ahead, past a
/// change that still waits for its delay. Apps write the ambient forms
/// ([target], [value], [velocity]); a `Motion` subclass commands its parts
/// with the explicit ones.
///
/// While it has listeners and moves or waits for a delayed change, [clock]
/// steps it every frame and its listeners hear it in the publish phase;
/// once a frame passes its [restTime] it is declared at rest from that
/// time ([restFrom]), reads answer its target and they hear it once more.
/// The declaration is not a change: a command stamped before it starts from
/// the course at its own time. A change made in the frame's resolve phase
/// reaches render listeners ([addRenderListener]) in that phase and the
/// others in the next publish. A value without listeners is not stepped by
/// the clock at all; its owner reads it at the times it needs.
///
/// Every component of the value moves on the same animation ([converter]).
///
/// See also:
///
///  * [withSpring], which animates the targets set inside it.
///  * `Motion`, which owns values and moves them together.
///  * `AnimationController`, the Flutter value of a progress on a ticker.
final class MotionValue<T>._(
  T value,

  /// Maps the value to the components the animation moves.
  final MotionConverter<T> converter,
  final ValueGetter<double>? _givenRest,
  final MotionClock? _givenClock,
  var Spring _spring,
) extends MotionPart implements ValueListenable<T>, RenderListenable {
  /// Creates a value resting at [value].
  ///
  /// [converter] maps the value to the doubles the animation moves;
  /// [MotionConverter.of] gives the built-in one when it is null. A double
  /// that is a length or an opacity names [MotionConverter.length] or
  /// [MotionConverter.opacity] to rest as one.
  /// [restDistance] answers how far a component may still swing before it
  /// counts as at rest, asked each time rest is; when it is null, the
  /// converter's rest for the value's swing. Whoever asks without a
  /// tolerance of its own gets this rest: the value's own steps, its owning
  /// motion and its readers. [clock] supplies the time of the ambient
  /// [target], [value] and [velocity].
  /// [spring] is the default spring a [retarget] that names none uses until
  /// a change names another.
  factory MotionValue(
    T value, {
    MotionConverter<T>? converter,
    ValueGetter<double>? restDistance,
    MotionClock? clock,
    Spring spring = Spring.smooth,
  }) {
    final resolved = converter ?? MotionConverter.of<T>();
    return MotionValue._(value, resolved, restDistance, clock, spring);
  }

  /// Creates a value from what the public constructors resolved.
  this
    : _named = _spring,
      _n = converter.dimensions,
      _y0 = Float64List(converter.dimensions),
      _v0 = Float64List(converter.dimensions),
      _target = Float64List(converter.dimensions),
      _memoY = Float64List(converter.dimensions),
      _memoV = Float64List(converter.dimensions),
      _simulations = List<SpringSimulation?>.filled(
        converter.dimensions,
        null,
      ) {
    converter.write(value, _y0);
    assert(_y0.every(_isNumber), 'A value moves between numbers, not $value.');
    _target.setAll(0, _y0);
  }

  /// How far a component may still swing before it counts as at rest: the rest
  /// given at construction, asked now, else the converter's for the largest
  /// swing since the value last rested ([MotionConverter.restFor]).
  ///
  /// The swing is kept across retargets, so a value aimed again every frame
  /// rests when its first move would.
  double get restDistance => _givenRest?.call() ?? converter.restFor(_swing);

  /// The clock of the ambient [target], [value] and [velocity], which also
  /// steps the value and publishes it to its listeners: the clock given at
  /// construction, else the owning motion's clock, else [MotionClock.instance].
  @override
  MotionClock get clock => _givenClock ?? ownerClock;

  final int _n;
  final Float64List _y0;
  final Float64List _v0;
  final Float64List _target;
  final Float64List _memoY;
  final Float64List _memoV;
  final List<SpringSimulation?> _simulations;
  _ValuePublisher<T>? _publisher;

  Spring _named;
  bool _tracking = false;
  bool _atRest = true;
  double? _wakeTime;
  double _origin = 0;
  bool _moved = false;
  double _memoT = double.nan;
  bool _memoRates = false;
  double? _restedAt;
  double _swing = 0;
  double _restMemoTolerance = double.nan;
  double _restMemo = 0;

  _Change? _pending;
  _Composed? _composed;

  // The way the last change that waited took over from, which a time before
  // that change goes back to.
  _Way? _before;
  TransactionCompletion? _completion;

  /// The spring the value moves on, resolved for Reduce Motion; a delayed
  /// change switches to its spring when it starts.
  ///
  /// A tracking change moves the value on its [Spring.trackingSpring].
  Spring get spring => _spring;

  Spring get _motion => _tracking ? _spring.trackingSpring : _spring;

  /// Where the value is heading: the model.
  ///
  /// A delayed change reads its new target at once.
  T get target {
    ReadTracker.read(this);
    return converter.read(_pending?.target ?? _target);
  }

  /// Sends the value to [next] at the clock's time, on the animation of the
  /// enclosing `withAnimation` or `withSpring`, or makes it jump there outside
  /// one.
  ///
  /// Writing the target it already has changes nothing, not even the animation.
  set target(T next) {
    noteMotionValueSent();
    final components = _components(next);
    if (_same(components, _pending?.target ?? _target)) return;
    final t = clock.now;
    final transaction = currentMotionTransaction;
    if (transaction == null ||
        (transaction.animation.isImmediate && transaction.delay <= 0)) {
      _comeTo(t);
      _pending = null;
      _snapAt(t, components);
      _afterCommand();
      _takenOver(by: transaction?.completion);
      return;
    }
    final animation = transaction.animation;
    if (animation is Spring) _named = animation;
    final resolved = animation.resolve(
      reduceMotion: ownerTraits.reduceMotion,
    );
    _dispatchAnimation(
      t,
      components,
      resolved,
      tracking: transaction.tracking,
      delay: transaction.delay,
    );
    _takenOver(by: transaction.completion);
  }

  /// What is on screen at the clock's time: the presentation.
  @override
  T get value {
    ReadTracker.read(this);
    return valueAt(clock.now);
  }

  /// The velocity at the clock's time, per second.
  T get velocity {
    ReadTracker.read(this);
    return velocityAt(clock.now);
  }

  /// Gives the value [next] as its velocity at the clock's time, keeping
  /// its position and target: a finger's speed handed to the spring.
  set velocity(T next) => setVelocity(clock.now, next);

  bool get _needsSteps {
    assert(_composed == null || !_atRest, 'curves rest only once they end');
    return !_atRest || _pending != null;
  }

  @override
  void addListener(VoidCallback listener) {
    final publisher = _publish();
    publisher.addListener(listener);
    if (_needsSteps) publisher.stepOn(clock);
  }

  @override
  void removeListener(VoidCallback listener) =>
      _publisher?.removeListener(listener);

  @override
  void addRenderListener(VoidCallback listener) {
    final publisher = _publish();
    publisher.addRenderListener(listener);
    if (_needsSteps) publisher.stepOn(clock);
  }

  @override
  void removeRenderListener(VoidCallback listener) =>
      _publisher?.removeRenderListener(listener);

  _ValuePublisher<T> _publish() {
    final publisher = _publisher;
    if (publisher != null) return publisher;
    onUnmuted = _show;
    return _publisher = _ValuePublisher<T>(this);
  }

  void _show() {
    if (_publisher case final publisher? when publisher.hasListeners) {
      publisher.showOn(clock);
    }
  }

  void _publishAgain() {
    if (_publisher case final publisher? when publisher.hasListeners) {
      publisher.stepOn(clock);
    }
  }

  void _afterCommand() {
    changed();
    _wakeTime = null;
    _publishAgain();
  }

  /// Moves the value's whole course at once by the change from [from] to
  /// [to]: where it is, where it heads and the curves it runs, keeping its
  /// velocity, its animation and the time it has left.
  ///
  /// For a value whose frame of reference moved, as a box laid out
  /// elsewhere: its content stays drawn where it was and goes on its way,
  /// as UIKit's additive animations carry on when a layer's model value is
  /// set without one.
  void shift(T from, T to) {
    final a = _components(from);
    final by = _components(to, second: true);
    for (var i = 0; i < _n; i++) {
      by[i] -= a[i];
      _y0[i] += by[i];
      _target[i] += by[i];
    }
    _pending = _pending?.movedBy(by);
    final before = _before?.movedBy(by);
    _changed();
    _before = before;
    _afterCommand();
  }

  bool _stepTo(double time) {
    _comeTo(time);
    _before = null;
    final restAt = restTime();
    if (restAt != null && restAt <= time) {
      _wakeTime = null;
      restFrom(restAt);
      return false;
    }
    _wakeTime = wakeAt(time);
    return true;
  }

  /// The earliest time from which every component stays within
  /// [tolerance] ([restDistance] when it is null) of its target until the
  /// next change, or null while a delayed change is pending.
  ///
  /// For a [TimingCurve], returns the end of the last running curve; for a
  /// [MotionSimulation], when the last component's simulation is done.
  /// For a [Spring], found from the course, not from frames: closed form for
  /// an underdamped spring, whose remaining swing ([reach]) decays on its
  /// envelope; for a critically damped or overdamped one, the first time
  /// [reach] falls below [tolerance], sampled every 1/32 of the spring's
  /// response and refined to within a nanosecond.
  @override
  double? restTime([double? tolerance]) {
    if (_pending != null) return null;
    if (_composed case final composed?) return composed.end;
    final within = tolerance ?? restDistance;
    if (within == _restMemoTolerance) return _restMemo;
    var after = 0.0;
    for (var i = 0; i < _n; i++) {
      after = math.max(after, _settleAfter(i, within));
    }
    var restAt = _origin + after;
    final rested = _restedAt;
    if (rested != null && rested < restAt) restAt = rested;
    _restMemoTolerance = within;
    _restMemo = restAt;
    return restAt;
  }

  @override
  bool restsAt(double t, [double? tolerance]) {
    _comeTo(t);
    if (_composed case final composed?) return !composed.runsAt(t);
    _state(t);
    final within = tolerance ?? restDistance;
    // The reach is never less than the offset: a value far from its target
    // needs no more of its course.
    for (var i = 0; i < _n; i++) {
      if ((_memoY[i] - _target[i]).abs() >= within) return false;
    }
    return _reachAt(t) < within;
  }

  @override
  void restFrom(double t) {
    if (_pending != null) return;
    _before = null;
    if (_composed case final composed?) {
      if (composed.runsAfter(t)) return;
      _composed = null;
      _y0.setAll(0, _target);
      _v0.fillRange(0, _n, 0);
      _origin = math.max(t, _origin);
      _restedAt = _origin;
      _atRest = true;
      _swing = 0;
      _memoT = double.nan;
      return;
    }
    _restedAt = math.max(t, _origin);
    _atRest = true;
    _swing = 0;
    _memoT = double.nan;
  }

  @override
  double? dueAfter(double t) {
    _comeTo(t);
    final due = _pending?.due;
    final curve = _composed?.dueAfter(t);
    if (due == null || curve == null) return due ?? curve;
    return math.min(due, curve);
  }

  /// When a clock that has shown the value at [t] has something new to show:
  /// its next change of its own while it rests, and while linear curves alone
  /// move it, the time it has gone [restDistance] on, if that was given or the
  /// [converter] knows its unit. Any other course moves in every frame.
  ///
  /// So a bar that fills over minutes draws the few frames a second in which it
  /// grows, not all of the display's.
  @override
  double? wakeAt(double t) {
    _comeTo(t);
    final composed = _composed;
    final due = _pending?.due;
    if (composed == null && due == null) return null;
    if (composed == null || restsAt(t)) return super.wakeAt(t);
    final shows = _givenRest?.call() ?? converter.restFor(0);
    final at = composed.showsAfter(t, _n, shows);
    return at == null || due == null ? at : math.min(at, due);
  }

  double _settleAfter(int i, double tolerance) {
    final a = _y0[i] - _target[i];
    final v = _v0[i];
    final start = _reach(a, v);
    if (start < tolerance) return 0;
    final motion = _motion;
    final zeta = motion.dampingRatio;
    if (isUnderdamped(zeta)) {
      if (zeta <= 0) return double.infinity;
      return math.log(start / tolerance) / (zeta * motion.omega);
    }
    final step = motion.response / 32;
    var lo = 0.0;
    var hi = step;
    while (_reachAfter(i, hi) >= tolerance) {
      lo = hi;
      hi += step;
    }
    while (hi - lo > 1e-9) {
      final mid = (lo + hi) / 2;
      if (_reachAfter(i, mid) >= tolerance) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return hi;
  }

  double _reachAfter(int i, double dt) {
    final simulation = _simulation(i);
    return _reach(simulation.x(dt) - _target[i], simulation.dx(dt));
  }

  // What a command writes is read before the next command writes, so two
  // lists serve every command: a value and its velocity, or a shift's two
  // values. A command that keeps what it was given copies it.
  late final Float64List _written = Float64List(_n);
  late final Float64List _writtenToo = Float64List(_n);

  Float64List _components(T value, {bool second = false}) {
    final components = second ? _writtenToo : _written;
    components.fillRange(0, _n, 0);
    converter.write(value, components);
    assert(
      components.every(_isNumber),
      'A value moves between numbers, not $value.',
    );
    return components;
  }

  static bool _isNumber(double component) => component.isFinite;

  bool _same(List<double> a, List<double> b) {
    for (var i = 0; i < _n; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _dispatchAnimation(
    double t,
    Float64List target,
    MotionAnimation animation, {
    required bool tracking,
    required double delay,
  }) {
    switch (animation) {
      case final Spring spring:
        _change(t, target, spring, tracking: tracking, delay: delay);
      case final TimingCurve curve:
        _changeCurve(t, target, curve, delay: delay);
      case final MotionSimulation simulation:
        _changeSimulated(t, target, simulation, delay: delay);
      default:
        throw UnsupportedError('${animation.runtimeType} is not a kind');
    }
  }

  void _change(
    double t,
    Float64List target,
    Spring spring, {
    required bool tracking,
    required double delay,
  }) {
    _comeTo(t);
    if (delay > 0) {
      _defer(t, target, spring, tracking: tracking, delay: delay);
      return;
    }
    _pending = null;
    _retargetAt(t, target, spring, tracking: tracking);
    _afterCommand();
  }

  void _changeCurve(
    double t,
    Float64List target,
    TimingCurve curve, {
    required double delay,
  }) {
    _comeTo(t);
    if (_composed == null && delay > 0 && !_atRest) {
      _defer(t, target, curve, tracking: false, delay: delay);
      return;
    }
    _pending = null;
    _startCurveAt(t, target, curve, delay: delay);
    _afterCommand();
  }

  void _changeSimulated(
    double t,
    Float64List target,
    MotionSimulation simulation, {
    required double delay,
  }) {
    _comeTo(t);
    if (delay > 0) {
      _defer(t, target, simulation, tracking: false, delay: delay);
      return;
    }
    _pending = null;
    _startSimulationAt(t, target, simulation);
    _afterCommand();
  }

  void _defer(
    double t,
    Float64List target,
    MotionAnimation animation, {
    required bool tracking,
    required double delay,
  }) {
    _before = null;
    _pending = _Change(
      _notBefore(t) + delay,
      Float64List.fromList(target),
      animation,
      tracking: tracking,
    );
    _afterCommand();
  }

  void _startCurveAt(
    double t,
    Float64List target,
    TimingCurve curve, {
    required double delay,
  }) {
    if (curve.isImmediate && delay <= 0) {
      _snapAt(t, target);
      return;
    }
    final at = _since(t);
    _startSwing(at);
    final start = at + delay;
    final step = Float64List(_n);
    final span = Float64List(_n);
    final composed = _composed;
    if (composed == null) {
      _state(at);
      final course = curve.additive && !_atRest ? _springCourseAt(at) : null;
      final from = course == null ? _memoY : _target;
      for (var i = 0; i < _n; i++) {
        step[i] = target[i] - from[i];
      }
      span.setAll(0, step);
      _composed = _Composed(course)
        ..curves.add(_CurveSegment(start, curve, step, span));
    } else {
      composed.curves.removeWhere((seg) => seg.end <= at);
      for (var i = 0; i < _n; i++) {
        step[i] = target[i] - _target[i];
      }
      if (curve.additive) {
        span.setAll(0, step);
      } else {
        composed.valueAt(start, _target, span, null);
        for (var i = 0; i < _n; i++) {
          span[i] = target[i] - span[i];
        }
        composed.takeOverAt(start, step);
      }
      composed.curves.add(_CurveSegment(start, curve, step, span));
    }
    for (var i = 0; i < _n; i++) {
      _swing = math.max(_swing, math.max(step[i].abs(), span[i].abs()));
    }
    _target.setAll(0, target);
    _atRest = false;
    _restedAt = null;
    _origin = at;
    _changed();
  }

  void _retargetAt(
    double t,
    Float64List target,
    Spring spring, {
    required bool tracking,
  }) {
    final use = tracking ? spring.trackingSpring : spring;
    if (use.isImmediate) {
      _snapAt(t, target);
      return;
    }
    final at = _since(t);
    _startSwing(at);
    _rates(at);
    _composed = null;
    final push = use.stiffness * spring.impulse;
    for (var i = 0; i < _n; i++) {
      _y0[i] = _memoY[i];
      _v0[i] = _memoV[i] + push * (target[i] - _target[i]);
      _target[i] = target[i];
    }
    _spring = spring;
    _tracking = tracking;
    _measureSwing();
    _atRest = false;
    _restedAt = null;
    _origin = at;
    _changed();
  }

  void _startSimulationAt(
    double t,
    Float64List target,
    MotionSimulation simulation,
  ) {
    if (simulation.isImmediate) {
      _snapAt(t, target);
      return;
    }
    final at = _since(t);
    _startSwing(at);
    _rates(at);
    final simulations = [
      for (var i = 0; i < _n; i++)
        simulation.simulate(_memoY[i], target[i], _memoV[i]),
    ];
    final ends = Float64List(_n);
    for (var i = 0; i < _n; i++) {
      ends[i] = at + settlingTimeOf(simulations[i]);
      _swing = math.max(_swing, (_memoY[i] - target[i]).abs());
    }
    _composed = _Composed(
      _Course(
        at,
        ends,
        Float64List.fromList(target),
        simulations,
        _unbounded,
      ),
    );
    _target.setAll(0, target);
    _atRest = false;
    _restedAt = null;
    _origin = at;
    _changed();
  }

  void _snapAt(double t, Float64List value) {
    _composed = null;
    _atRest = true;
    _restedAt = null;
    _swing = 0;
    _changed();
    _origin = _since(t);
    for (var i = 0; i < _n; i++) {
      _y0[i] = value[i];
      _v0[i] = 0;
      _target[i] = value[i];
    }
  }

  void _place(double t, Float64List value, Float64List velocity) {
    _composed = null;
    _atRest = false;
    _restedAt = null;
    _changed();
    _origin = _since(t);
    _y0.setAll(0, value);
    _v0.setAll(0, velocity);
    _measureSwing();
  }

  // A start measures its swing afresh from a value that rests where it
  // starts, and widens the swing of the move it takes over otherwise.
  void _startSwing(double at) {
    if (restsAt(at)) _swing = 0;
  }

  void _measureSwing() {
    for (var i = 0; i < _n; i++) {
      _swing = math.max(_swing, _reach(_y0[i] - _target[i], _v0[i]));
    }
  }

  // A change from elsewhere takes the value over from the transaction that
  // sent it; one inside a transaction with a completion joins its wait.
  void _takenOver({TransactionCompletion? by}) {
    if (identical(_completion, by)) return;
    _completion?.interrupt(by: by);
    _completion = by;
    by?.join(this, () => settledAt(clock.now));
  }

  _Course? _springCourseAt(double t) {
    final end = restTime();
    if (end == null || end <= t) return null;
    final spring = _motion;
    return _Course(
      _origin,
      Float64List(_n)..fillRange(0, _n, end),
      Float64List.fromList(_target),
      [for (var i = 0; i < _n; i++) _simulation(i)],
      (offset, velocity) => _springReach(spring, offset, velocity),
    );
  }

  // Has the course be the one at [t]: a change that waits takes it over at its
  // own time, and gives it back for a time before that. So what the value
  // answers and where a command starts from do not depend on which times were
  // asked about before.
  void _comeTo(double t) {
    if (_before case final before? when t < before.pending!.due) {
      _go(before);
      return;
    }
    final change = _pending;
    if (change == null || t < change.due) return;
    final before = _way;
    _pending = null;
    final _Change(:due, :target, :animation, :tracking) = change;
    switch (animation) {
      case final Spring spring:
        _retargetAt(due, target, spring, tracking: tracking);
      case final TimingCurve curve:
        _startCurveAt(due, target, curve, delay: 0);
      case final MotionSimulation simulation:
        _startSimulationAt(due, target, simulation);
      default:
        throw UnsupportedError('${animation.runtimeType} is not a kind');
    }
    _before = before;
  }

  _Way get _way => _Way(
    _origin,
    Float64List.fromList(_y0),
    Float64List.fromList(_v0),
    Float64List.fromList(_target),
    spring: _spring,
    tracking: _tracking,
    composed: _composed?.copy(),
    moved: _moved,
    atRest: _atRest,
    restedAt: _restedAt,
    swing: _swing,
    pending: _pending,
  );

  void _go(_Way way) {
    _origin = way.origin;
    _y0.setAll(0, way.y0);
    _v0.setAll(0, way.v0);
    _target.setAll(0, way.target);
    _spring = way.spring;
    _tracking = way.tracking;
    _composed = way.composed?.copy();
    _moved = way.moved;
    _atRest = way.atRest;
    _restedAt = way.restedAt;
    _swing = way.swing;
    _pending = way.pending;
    _changed();
  }

  double _notBefore(double t) => _moved && t < _origin ? _origin : t;

  double _since(double t) {
    final at = _notBefore(t);
    _moved = true;
    return at;
  }

  void _changed() {
    _before = null;
    _memoT = double.nan;
    _restMemoTolerance = double.nan;
    _simulations.fillRange(0, _n);
  }

  // Whether the value stands at its target at [t], with no velocity.
  bool _standsAt(double t) => _atRest && t >= (_restedAt ?? _origin);

  // Works out the components at [t], into [_memoY].
  void _state(double t) {
    _comeTo(t);
    if (t == _memoT) return;
    _memoT = t;
    _memoRates = false;
    if (_standsAt(t)) {
      _memoY.setAll(0, _target);
      return;
    }
    if (_composed case final composed?) {
      composed.valueAt(math.max(t, _origin), _target, _memoY, null);
      return;
    }
    final dt = t - _origin;
    for (var i = 0; i < _n; i++) {
      _memoY[i] = dt <= 0 ? _y0[i] : _simulation(i).x(dt);
    }
  }

  // Works out the components at [t] and their velocities, into [_memoV]:
  // most frames draw a value and never ask how fast it goes.
  void _rates(double t) {
    _state(t);
    if (_memoRates) return;
    _memoRates = true;
    if (_standsAt(t)) {
      _memoV.fillRange(0, _n, 0);
      return;
    }
    if (_composed case final composed?) {
      composed.valueAt(math.max(t, _origin), _target, _memoY, _memoV);
      return;
    }
    final dt = t - _origin;
    for (var i = 0; i < _n; i++) {
      _memoV[i] = dt <= 0 ? _v0[i] : _simulation(i).dx(dt);
    }
  }

  SpringSimulation _simulation(int i) => _simulations[i] ??= SpringSimulation(
    _motion.description,
    _y0[i],
    _target[i],
    _v0[i],
  );

  double _reach(double a, double v) => _springReach(_motion, a, v);

  @override
  String toString() =>
      'MotionValue<$T>(${valueAt(_memoT.isNaN ? _origin : _memoT)} -> $target)';

  /// The value at time [t].
  T valueAt(double t) {
    _state(t);
    return converter.read(_memoY);
  }

  /// The velocity at time [t], per second.
  T velocityAt(double t) {
    _rates(t);
    return converter.read(_memoV);
  }

  /// Sends the value toward [target] from its state at time [t], on [spring]
  /// when one is given and otherwise on the spring the last change named (the
  /// one given at construction before any); on that spring's tracking spring
  /// when [tracking].
  ///
  /// Under Reduce Motion (the owning motion's [MotionTraits.reduceMotion]) the
  /// value moves on the spring's [Spring.reduced] form, as a change inside
  /// `withSpring` does.
  ///
  /// With a [delay] in seconds the value keeps its course until `t + delay`
  /// and turns toward [target] then; the `target` getter reads the new
  /// value at once. A change replaces a delayed change still pending.
  void retarget(
    double t,
    T target, {
    Spring? spring,
    bool tracking = false,
    double delay = 0,
  }) {
    final named = _named = spring ?? _named;
    _change(
      t,
      _components(target),
      named.resolve(reduceMotion: ownerTraits.reduceMotion),
      tracking: tracking,
      delay: delay,
    );
    _takenOver();
  }

  /// Sends the value toward [target] from its state at time [t] using
  /// [animation] (a [Spring], a [TimingCurve] or a [MotionSimulation]), or its
  /// [MotionAnimation.reduced] form under Reduce Motion, as [retarget] does.
  ///
  /// With a [delay] in seconds the value keeps its course until `t + delay`
  /// and turns toward [target] then. When [animation] is an additive
  /// [TimingCurve], the curve stacks on top of running curves. A plain one
  /// follows a delayed curve due before it, which runs until this one starts,
  /// and drops the ones due later. A finger
  /// drives a change through [retarget]'s `tracking`.
  void animate(
    double t,
    T target, {
    required MotionAnimation animation,
    double delay = 0,
  }) {
    if (animation is Spring) _named = animation;
    _dispatchAnimation(
      t,
      _components(target),
      animation.resolve(reduceMotion: ownerTraits.reduceMotion),
      tracking: false,
      delay: delay,
    );
    _takenOver();
  }

  /// Puts the value at rest on [value] at time [t].
  ///
  /// A value already resting there at [t] stays as it is, unheard.
  void snap(double t, T value) {
    final components = _components(value);
    _comeTo(t);
    if (_restsOn(t, components)) return;
    _pending = null;
    _snapAt(t, components);
    _afterCommand();
    _takenOver();
  }

  bool _restsOn(double t, List<double> components) =>
      _pending == null && _standsAt(t) && _same(components, _target);

  /// Gives the value [velocity] at time [t], keeping its position and
  /// target.
  void setVelocity(double t, T velocity) {
    _state(t);
    _place(t, _memoY, _components(velocity));
    _afterCommand();
  }

  /// Puts the value at [value] with [velocity] (none when null) at time
  /// [t], keeping its target.
  void setPresentation(double t, T value, {T? velocity}) {
    _comeTo(t);
    _place(
      t,
      _components(value),
      velocity == null
          ? (_writtenToo..fillRange(0, _n, 0))
          : _components(velocity, second: true),
    );
    _afterCommand();
  }

  /// Declares the value at rest from [t] ([restFrom]): the course is kept,
  /// reads from [t] on answer its target and its listeners hear it.
  ///
  /// [t] is no earlier than [restTime]; an earlier one jumps a spring to its
  /// target and keeps the curves and the course that still run.
  void settle(double t) {
    restFrom(t);
    _afterCommand();
  }

  /// A bound on how far any component still swings from its target at any
  /// time from [t] on, until the next change.
  ///
  /// An underdamped spring's offset stays inside its decaying envelope; a
  /// critically damped or overdamped one inside the sum of its modes. A
  /// [MotionSimulation] gives no bound: infinite until it is done.
  double reach(double t) {
    _comeTo(t);
    if (_composed case final composed?) {
      if (!composed.runsAfter(t)) return 0;
      return math.max(composed.reachAt(t, _n), restDistance);
    }
    return _reachAt(t);
  }

  double _reachAt(double t) {
    _rates(t);
    if (_standsAt(t)) return 0;
    var reach = 0.0;
    for (var i = 0; i < _n; i++) {
      reach = math.max(reach, _reach(_memoY[i] - _target[i], _memoV[i]));
    }
    return reach;
  }
}

/// What the other laws of the motion libraries ask of a value.
@internal
extension MotionValueCourse<T> on MotionValue<T> {
  /// Goes the way [other] goes from now on, as far from it at every moment as
  /// the second value of [by] is from the first: on its spring or its curves, a
  /// change that waits included. With a [share] it has only that part of the
  /// way to go, and is there as [other] is.
  void goAlong(MotionValue<T> other, {required (T, T) by, double share = 1}) {
    final shares = Float64List(_n)..fillRange(0, _n, share);
    _go(other._way.sharedBy(shares));
    _before = other._before?.sharedBy(shares);
    _named = other._named;
    final (from, to) = by;
    shift(from, to);
    _takenOver();
  }

  /// Leaves each component only its part of [shares] of the way it has to go,
  /// in the order the converter writes them: it ends where and when it was to.
  void shorten(List<double> shares) {
    final left = Float64List.fromList(shares);
    final before = _before?.sharedBy(left);
    _go(_way.sharedBy(left));
    _before = before;
    _afterCommand();
  }

  /// Whether curves or a simulation move the value, and not a spring alone.
  bool get isOnCurves => _composed != null;
}

final class _ValuePublisher<T>(final MotionValue<T> _host)
    extends ClockPublisher {
  this : super('while notifying a MotionValue listener');

  @override
  double? get wakeTime => _host._wakeTime;

  @override
  bool stepTo(double time) => _host._stepTo(time) && !_host.muted;
}

/// A change that waits until [due] to send its value to [target].
final class _Change(
  final double due,
  final Float64List target,
  final MotionAnimation animation, {
  required final bool tracking,
}) {
  _Change movedBy(Float64List by) => _Change(
    due,
    _movedBy(target, by),
    animation,
    tracking: tracking,
  );
}

/// The way a value goes from [origin] on until the next command, [pending]
/// included.
final class _Way(
  final double origin,
  final Float64List y0,
  final Float64List v0,
  final Float64List target, {
  required final Spring spring,
  required final bool tracking,
  required final _Composed? composed,
  required final bool moved,
  required final bool atRest,
  required final double? restedAt,
  required final double swing,
  required final _Change? pending,
}) {
  _Way movedBy(Float64List by) => _Way(
    origin,
    _movedBy(y0, by),
    v0,
    _movedBy(target, by),
    spring: spring,
    tracking: tracking,
    composed: composed,
    moved: moved,
    atRest: atRest,
    restedAt: restedAt,
    swing: swing,
    pending: pending?.movedBy(by),
  );

  /// The same way to where it ends, each component's as long as its part of
  /// [shares] all along.
  _Way sharedBy(Float64List shares) {
    if (shares.every((share) => share == 1)) return this;
    final end = pending?.target ?? target;
    return _Way(
      origin,
      _toward(end, y0, shares),
      _sharedBy(v0, shares),
      _toward(end, target, shares),
      spring: spring,
      tracking: tracking,
      composed: composed?.sharedBy(shares),
      moved: moved,
      atRest: atRest,
      restedAt: restedAt,
      swing: swing * shares.reduce(math.max),
      pending: pending,
    );
  }
}

Float64List _movedBy(Float64List place, Float64List by) {
  final moved = Float64List.fromList(place);
  for (var i = 0; i < moved.length; i++) {
    moved[i] += by[i];
  }
  return moved;
}

Float64List _sharedBy(Float64List way, Float64List shares) {
  final shared = Float64List.fromList(way);
  for (var i = 0; i < shared.length; i++) {
    shared[i] *= shares[i];
  }
  return shared;
}

Float64List _toward(Float64List from, Float64List to, Float64List shares) {
  final at = Float64List.fromList(from);
  for (var i = 0; i < at.length; i++) {
    at[i] += (to[i] - from[i]) * shares[i];
  }
  return at;
}

/// What a value runs while curves move it: its curves, and beside them the
/// course a spring had still to move when an additive curve took its value
/// over, or a [MotionSimulation]'s course, which runs with no curves.
final class _Composed(final _Course? course) {
  final List<_CurveSegment> curves = [];

  /// The same, for another value to go on with.
  _Composed copy() => _Composed(course?.copy())
    ..curves.addAll([
      for (final seg in curves) seg.copy(),
    ]);

  _Composed sharedBy(Float64List shares) =>
      _Composed(course?.sharedBy(shares))
        ..curves.addAll([
          for (final seg in curves) seg.sharedBy(shares),
        ]);

  /// When the last of them ends.
  double get end {
    var end = course?.until ?? double.negativeInfinity;
    for (final seg in curves) {
      end = math.max(end, seg.end);
    }
    return end;
  }

  /// Whether the course or a curve that has started moves the value at [t].
  bool runsAt(double t) {
    if (course case final course? when t < course.until) return true;
    for (final seg in curves) {
      if (t >= seg.start && t < seg.end) return true;
    }
    return false;
  }

  /// Whether anything still moves the value after [t], a curve yet to
  /// start included.
  bool runsAfter(double t) => end > t;

  /// When the next curve after [t] starts.
  double? dueAfter(double t) {
    double? due;
    for (final seg in curves) {
      if (seg.start > t && (due == null || seg.start < due)) due = seg.start;
    }
    return due;
  }

  /// When the first of the [n] components has gone [distance] on from where it
  /// is at [t], or a curve starts or ends before that; null where something
  /// but linear curves moves them.
  double? showsAfter(double t, int n, double distance) {
    if (course case final course? when t < course.until) return null;
    var until = dueAfter(t) ?? double.infinity;
    for (final seg in curves) {
      if (t < seg.start || t >= seg.end) continue;
      if (seg.timing.curve != Curves.linear) return null;
      until = math.min(until, seg.end);
    }
    for (var i = 0; i < n; i++) {
      var speed = 0.0;
      for (final seg in curves) {
        if (t < seg.start || t >= seg.end) continue;
        speed += seg.span[i] / seg.timing.duration;
      }
      until = math.min(until, t + distance / speed.abs());
    }
    return until;
  }

  /// The value at [t]: [target] less what each curve has still to cover,
  /// its step of the target until it starts, then its own course, which for
  /// a plain curve runs from where the value was when it started.
  void valueAt(
    double t,
    Float64List target,
    Float64List outY,
    Float64List? outV,
  ) {
    outY.setAll(0, target);
    outV?.fillRange(0, target.length, 0);
    if (course case final course? when t < course.until) {
      course.addAt(t, outY, outV);
    }
    for (final seg in curves) {
      if (t >= seg.cutoff) continue;
      final course = seg.courseAt(t);
      final left = 1 - seg.progressAt(t);
      final dp = outV != null ? seg.velocityAt(t) : 0.0;
      for (var i = 0; i < target.length; i++) {
        outY[i] -= course[i] * left;
        if (outV != null) outV[i] += course[i] * dp;
      }
    }
  }

  /// A plain curve that starts at [start] takes the value over: what runs
  /// before it stops there, and a curve that was to start later is dropped,
  /// its step folded into [step].
  void takeOverAt(double start, Float64List step) {
    if (course case final course?) {
      course.cutoff = math.min(course.cutoff, start);
    }
    for (final seg in curves) {
      if (seg.start < start) {
        seg.cutoff = math.min(seg.cutoff, start);
        continue;
      }
      for (var i = 0; i < step.length; i++) {
        step[i] += seg.step[i];
      }
    }
    curves.removeWhere((seg) => seg.start >= start);
  }

  /// A bound on how far any of the [n] components still swings from its
  /// target at any time from [t] on.
  double reachAt(double t, int n) {
    final course = switch (this.course) {
      final course? when t < course.until => course,
      _ => null,
    };
    var reach = 0.0;
    for (var i = 0; i < n; i++) {
      var left = course?.reachAt(t, i) ?? 0.0;
      for (final seg in curves) {
        if (t >= seg.end) continue;
        left += t >= seg.start
            ? seg.span[i].abs() * (1 - seg.progressAt(t))
            : math.max(seg.step[i].abs(), seg.span[i].abs());
      }
      reach = math.max(reach, left);
    }
    return reach;
  }
}

final class _CurveSegment(
  final double start,
  final TimingCurve timing,

  /// How far the change moved the target.
  final Float64List step,

  /// How far the curve carries the value once it starts: its [step] for an
  /// additive curve, from where the value is at [start] for a plain one.
  final Float64List span,
) {
  /// When a later plain curve takes the value over.
  double cutoff = double.infinity;

  _CurveSegment copy() => _CurveSegment(
    start,
    timing,
    Float64List.fromList(step),
    Float64List.fromList(span),
  )..cutoff = cutoff;

  _CurveSegment sharedBy(Float64List shares) => _CurveSegment(
    start,
    timing,
    _sharedBy(step, shares),
    _sharedBy(span, shares),
  )..cutoff = cutoff;

  double get end => math.min(start + timing.duration, cutoff);

  Float64List courseAt(double t) => t >= start ? span : step;

  double progressAt(double t) {
    if (t < start) return 0;
    if (timing.duration <= 0 || t >= start + timing.duration) return 1;
    return timing.progressAt(t - start);
  }

  double velocityAt(double t) =>
      t < start ? 0 : timing.progressVelocityAt(t - start);
}

double _springReach(Spring motion, double a, double v) {
  final w0 = motion.omega;
  final zeta = motion.dampingRatio;
  if (isUnderdamped(zeta)) {
    final wd = w0 * math.sqrt(1 - zeta * zeta);
    final b = (v + zeta * w0 * a) / wd;
    return math.sqrt(a * a + b * b);
  }
  if (isNearCritical(zeta)) {
    return a.abs() + (v + w0 * a).abs() / (w0 * math.e);
  }
  final s = w0 * math.sqrt(zeta * zeta - 1);
  final r1 = -zeta * w0 + s;
  final r2 = -zeta * w0 - s;
  final c2 = (v - r1 * a) / (r2 - r1);
  return (a - c2).abs() + c2.abs();
}

/// A course a value runs beside its curves: each component's simulation
/// toward its target, less that target, until it ends, the course ends or a
/// plain curve takes the value over.
final class _Course(
  final double origin,

  /// When each component's simulation is done; from then on the component
  /// stands at its target.
  final Float64List ends,
  final Float64List target,
  final List<Simulation> simulations,

  /// A bound on how far a component with this offset from its target and
  /// this velocity still swings: its spring's reach, infinite for an app's
  /// simulation.
  final double Function(double offset, double velocity) bound, {

  /// The part of its simulation's way each component goes, or null for the
  /// whole of it.
  final Float64List? shares,
}) {
  this : end = ends.reduce(math.max);

  final double end;

  /// When a later plain curve takes the value over.
  double cutoff = double.infinity;

  _Course copy() => _sharing(shares);

  _Course sharedBy(Float64List shares) => _sharing(
    switch (this.shares) {
      final before? => _sharedBy(before, shares),
      null => shares,
    },
  );

  _Course _sharing(Float64List? shares) => _Course(
    origin,
    ends,
    target,
    simulations,
    bound,
    shares: shares,
  )..cutoff = cutoff;

  double _shareOf(int i) => shares?[i] ?? 1;

  double get until => math.min(end, cutoff);

  void addAt(double t, Float64List outY, Float64List? outV) {
    final dt = t - origin;
    for (var i = 0; i < target.length; i++) {
      if (t >= ends[i]) continue;
      final share = _shareOf(i);
      outY[i] += (simulations[i].x(dt) - target[i]) * share;
      if (outV != null) outV[i] += simulations[i].dx(dt) * share;
    }
  }

  double reachAt(double t, int i) {
    final dt = t - origin;
    return bound(simulations[i].x(dt) - target[i], simulations[i].dx(dt)) *
        _shareOf(i);
  }
}

double _unbounded(double offset, double velocity) => double.infinity;
