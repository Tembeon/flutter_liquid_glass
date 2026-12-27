import 'package:apple_liquid_glass/src/motion/animation/clock.dart';
import 'package:apple_liquid_glass/src/motion/animation/listen.dart';
import 'package:apple_liquid_glass/src/motion/animation/part.dart';
import 'package:apple_liquid_glass/src/motion/animation/tracker.dart';
import 'package:flutter/foundation.dart';

/// A value derived from motions, such as a card's shadow from its lift and
/// scale: what a renderer, a transition or a widget reads.
///
/// Every `MotionValue`, `KeyframeValue`, `MotionSignal` and [MotionSelection]
/// that `compute` reads is followed automatically, and so is a `Motion` whose
/// getters it reads, through `Motion.now`; a selection made with
/// `Motion.select` follows its motion instead and tracks no reads. While
/// it has listeners, a [MotionSelection] recomputes in the publish phase of
/// [clock], after the values it reads, and its listeners hear it at most
/// once per frame and only when the result differs (`equals`, `==` by
/// default): a derived boolean under a `ValueListenableBuilder` rebuilds
/// only when it flips. Render listeners ([addRenderListener]) also hear it
/// when the frame's resolve phase changes what it reads. Without listeners
/// it follows nothing and computes on every read, so it needs no dispose.
/// A listener that comes in the frame the last one left in, as a rebuilt
/// painter's does, hears the change that one was owed.
///
/// See also:
///
///  * `MotionSelect.select`, which selects from one motion.
///  * `MotionSignal`, a value written from outside.
///  * `ValueListenableBuilder`, which rebuilds on a selection.
final class MotionSelection<T> implements ValueListenable<T>, RenderListenable {
  /// Derives a value with `compute`, published on [clock]
  /// ([MotionClock.instance] when null) and heard where `equals` (`==` when
  /// null) tells it from the last one.
  MotionSelection(
    T Function() compute, {
    MotionClock? clock,
    this._equals,
  }) : _compute = compute,
       clock = clock ?? MotionClock.instance,
       _source = null,
       _settled = null;

  MotionSelection._of(
    Listenable source,
    this._compute, {
    required this.clock,
    required this._settled,
    this._equals,
  }) : _source = source;

  final T Function() _compute;

  /// The clock whose publish phase recomputes the value.
  @override
  final MotionClock clock;

  final bool Function(T a, T b)? _equals;
  final Listenable? _source;
  final bool Function()? _settled;
  final List<VoidCallback> _listeners = [];
  final List<VoidCallback> _renderListeners = [];
  late final _RestListenable _rest = _RestListenable(
    () => _rested = isSettled,
  );
  bool _rested = true;
  double? _leftAt;
  Set<Listenable> _inputs = {};
  bool _dirty = true;
  bool _hasValue = false;
  late T _value;
  final _Published<T> _toRender = _Published<T>();
  final _Published<T> _toWidgets = _Published<T>();
  late final _SelectionDerived<T> _derived = _SelectionDerived<T>(this);

  bool get _followed => _listeners.isNotEmpty || _renderListeners.isNotEmpty;

  /// Whether every motion part this selection follows is at rest now.
  ///
  /// It follows parts only while someone listens to it: without a listener this
  /// is true, unless the motion it selects from says when it is settled.
  bool get isSettled => _settled?.call() ?? _inputs.every(settledNow);

  bool _same(T a, T b) => _equals?.call(a, b) ?? a == b;

  @override
  T get value {
    ReadTracker.read(this);
    if (_dirty || !_followed) _evaluate();
    // A reader between publishes may draw this value: the next publish tells
    // the listeners even if the inputs came back by then. A layout publishes to
    // the render listeners alone, which leaves the others to it as well.
    if (!_told(_toRender)) _toRender.clear();
    if (!_told(_toWidgets)) _toWidgets.clear();
    return _value;
  }

  void _evaluate() {
    try {
      _work();
    } finally {
      for (final input in _inputs) {
        if (input is SettledListenable) input.looked();
      }
    }
  }

  void _work() {
    final source = _source;
    if (source != null) {
      _value = ReadTracker.untracked(_computed);
      _hasValue = true;
      _dirty = false;
      if (_followed && _inputs.isEmpty) {
        _inputs.add(source);
        source.addRenderListener(_onInput);
      }
      return;
    }
    final reads = <Listenable>{};
    _value = ReadTracker.track(reads, _computed);
    _hasValue = true;
    _dirty = false;
    reads.remove(this);
    if (!_followed || setEquals(reads, _inputs)) return;
    for (final input in _inputs) {
      if (!reads.contains(input)) input.removeRenderListener(_onInput);
    }
    for (final input in reads) {
      if (!_inputs.contains(input)) input.addRenderListener(_onInput);
    }
    _inputs = reads;
  }

  // Whether `compute` runs now, for the check in debug builds.
  bool _debugComputing = false;

  T _computed() {
    if (!kDebugMode) return _compute();
    if (_debugComputing) {
      throw FlutterError.fromParts([
        ErrorSummary('A MotionSelection reads itself while it is computed.'),
        ErrorDescription(
          'Its function reads its value again, directly or through something '
          'drawn from it. The usual way there: the function asks for the '
          'place of a box (localToGlobal, getTransformTo) that stands inside '
          'the MotionTransition the selection moves.',
        ),
        ErrorHint(
          'Read a box outside that transition instead, such as a SizedBox '
          'around it that has the place the child is laid out in.',
        ),
      ]);
    }
    _debugComputing = true;
    try {
      return _compute();
    } finally {
      _debugComputing = false;
    }
  }

  void _onInput() {
    _dirty = true;
    clock.markDirty(_derived);
  }

  void _recompute({required bool widgets}) {
    if (!_followed) return;
    if (_dirty) _evaluate();
    _publish(_toRender, _renderListeners);
    if (widgets) _publish(_toWidgets, _listeners);
    if (!_rest.isHeard) return;
    final rests = isSettled;
    if (rests && !_rested) _rest.tell();
    _rested = rests;
  }

  void _publish(_Published<T> published, List<VoidCallback> listeners) {
    if (_told(published)) return;
    published.set(_value);
    notifyGuarded(listeners, 'while notifying a MotionSelection listener');
  }

  void _start() {
    _evaluate();
    if (_rest.isHeard) _rested = isSettled;
    if (_leftAt == clock.frameTime) {
      if (!_told(_toRender) || !_told(_toWidgets)) clock.markDirty(_derived);
      return;
    }
    _toRender.set(_value);
    _toWidgets.set(_value);
  }

  bool _told(_Published<T> published) =>
      published.has && _same(published.value, _value);

  void _stopIfAlone() {
    if (_followed) return;
    for (final input in _inputs) {
      input.removeRenderListener(_onInput);
    }
    _inputs.clear();
    _dirty = true;
    _leftAt = clock.frameTime;
    clock.forget(_derived);
  }

  @override
  void addListener(VoidCallback listener) {
    final first = !_followed;
    _listeners.add(listener);
    if (first) _start();
  }

  @override
  void removeListener(VoidCallback listener) {
    _listeners.remove(listener);
    _stopIfAlone();
  }

  @override
  void addRenderListener(VoidCallback listener) {
    final first = !_followed;
    _renderListeners.add(listener);
    if (first) _start();
  }

  @override
  void removeRenderListener(VoidCallback listener) {
    _renderListeners.remove(listener);
    _stopIfAlone();
  }

  @override
  String toString() =>
      'MotionSelection<$T>(${_hasValue ? _value : 'not computed'})';
}

final class _SelectionDerived<T>(final MotionSelection<T> _host)
    implements MotionDerived {
  @override
  bool get hasWidgetFollowers => _host._listeners.isNotEmpty;

  @override
  void recompute({required bool widgets}) => _host._recompute(widgets: widgets);
}

/// Creates a [MotionSelection] bound to a single [source] listenable without
/// read-tracking allocations, settled when [settled] says so.
@internal
MotionSelection<T> createMotionSelectionOf<T>(
  Listenable source,
  T Function() compute, {
  required MotionClock clock,
  required bool Function() settled,
  bool Function(T a, T b)? equals,
}) => MotionSelection<T>._of(
  source,
  compute,
  clock: clock,
  settled: settled,
  equals: equals,
);

// Whether a selection rests takes asking all it follows, so it is worked out
// only while someone hears it: [_begin] starts from what holds then.
class _RestListenable(final VoidCallback _begin) implements Listenable {
  final List<VoidCallback> _listeners = [];

  bool get isHeard => _listeners.isNotEmpty;

  void tell() =>
      notifyGuarded(_listeners, 'while telling that a MotionSelection rests');

  @override
  void addListener(VoidCallback listener) {
    _listeners.add(listener);
    if (_listeners.length == 1) _begin();
  }

  @override
  void removeListener(VoidCallback listener) => _listeners.remove(listener);
}

/// What tells that [input] came to rest, or null where a listener of [input]
/// hears that anyway.
///
/// A motion publishes the step that brings it to rest. A selection of it
/// publishes only a value that differs, and it may have reached its last one
/// before, as a distance rounded to pixels does. It tells while something
/// listens to the selection.
@internal
Listenable? restOf(Listenable input) => switch (input) {
  MotionSelection<Object?>(:final _rest) => _rest,
  _ => null,
};

class _Published<T>() {
  bool has = false;
  late T value;

  void set(T next) {
    has = true;
    value = next;
  }

  void clear() => has = false;
}

/// What tells whether it rests: a whole motion that a selection follows.
@internal
abstract interface class SettledListenable() implements Listenable {
  /// Whether it is at rest now, with nothing due.
  bool get isSettled;

  /// Has it tell of its next change again: it tells once however often it
  /// changes, until something that follows it looks at it.
  void looked();
}

/// Whether [input] rests now: a selection when what it follows rests, a
/// motion when all of it does, a motion part a clock publishes when it rests
/// at that clock's time with nothing due, and anything else always.
@internal
bool settledNow(Listenable input) => switch (input) {
  final MotionSelection<Object?> selection => selection.isSettled,
  final SettledListenable motion => motion.isSettled,
  final MotionPart part && RenderListenable(:final clock) => part.settledAt(
    clock.now,
  ),
  _ => true,
};
