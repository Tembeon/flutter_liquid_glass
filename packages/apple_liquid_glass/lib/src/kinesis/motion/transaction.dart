import 'dart:math' as math;

import 'package:apple_liquid_glass/src/kinesis/motion/animation.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/clock.dart';
import 'package:flutter/foundation.dart';

/// The motion preferences a motion honors.
///
/// UIKit: `UIAccessibility.isReduceMotionEnabled` and
/// `prefersCrossFadeTransitions`. A motion reads the traits of the
/// `MotionScope` that holds it, which reads `MotionTraitsOverride` or the
/// platform, with what a `MotionPlatformTraits` reports; a value outside a
/// scope reads [MotionTraits.platform].
///
/// See also:
///
///  * [Spring.reduced], what a spring moves as under Reduce Motion.
///  * `MotionTraitsOverride`, which gives a subtree its preferences.
///  * `MotionScope`, which hands them to a motion.
@immutable
final class MotionTraits {
  /// Creates motion preferences; [prefersCrossFade] unset follows
  /// [reduceMotion].
  const MotionTraits({this.reduceMotion = false, this._prefersCrossFade});

  /// The platform's preferences: Reduce Motion, which animations the platform
  /// disables count as, and so do [disableAnimations] (a `MediaQuery`'s).
  ///
  /// Flutter does not report Prefer Cross-Fade Transitions, so it follows
  /// Reduce Motion.
  factory MotionTraits.platform({bool disableAnimations = false}) {
    final features = PlatformDispatcher.instance.accessibilityFeatures;
    final platform =
        (kDebugMode ? debugPlatformOverride : null) ??
        MotionTraits(
          reduceMotion: features.reduceMotion || features.disableAnimations,
        );
    if (!disableAnimations || platform.reduceMotion) return platform;
    return platform.copyWith(reduceMotion: true);
  }

  /// Whether motion values move on their springs' Reduce Motion
  /// alternatives (`Spring.reduced`): a change inside `withSpring` and a
  /// `MotionValue.retarget` alike.
  final bool reduceMotion;

  /// Prefer Cross-Fade Transitions: a transition that would move a view
  /// from one place to another, such as a page's push or a matched
  /// identity's flight, cross-fades the two instead.
  ///
  /// iOS offers it with Reduce Motion and counts it only then, on by
  /// default: it is false without [reduceMotion], and unset it follows
  /// [reduceMotion].
  bool get prefersCrossFade => reduceMotion && (_prefersCrossFade ?? true);
  final bool? _prefersCrossFade;

  /// A copy with the given fields replaced.
  MotionTraits copyWith({bool? reduceMotion, bool? prefersCrossFade}) =>
      MotionTraits(
        reduceMotion: reduceMotion ?? this.reduceMotion,
        prefersCrossFade: prefersCrossFade ?? _prefersCrossFade,
      );

  /// Replaces [MotionTraits.platform] for the whole app in debug builds,
  /// for tests.
  static MotionTraits? debugPlatformOverride;

  @override
  bool operator ==(Object other) =>
      other is MotionTraits &&
      other.reduceMotion == reduceMotion &&
      other._prefersCrossFade == _prefersCrossFade;

  @override
  int get hashCode => Object.hash(reduceMotion, _prefersCrossFade);

  @override
  String toString() =>
      'MotionTraits(reduceMotion: $reduceMotion, '
      'prefersCrossFade: ${_prefersCrossFade ?? 'unset'})';
}

/// The Prefer Cross-Fade setting [MotionTraits] were made with, or null
/// where it follows Reduce Motion.
@internal
extension MotionTraitsSettings on MotionTraits {
  bool? get prefersCrossFadeSetting => _prefersCrossFade;
}

/// A typed value that a change carries to the layout it causes, as it
/// carries its spring: [withTransaction] sets it around the change, and a
/// layout host reads it with [MotionTransaction.layoutValue] in the frame
/// the change lands in.
///
/// SwiftUI: `TransactionKey`.
///
/// A key equals only itself: make it once, keep it in a final field, and
/// write and read through it.
///
/// ```dart
/// final pageTurn = MotionTransactionKey<bool>(false, debugLabel: 'turn');
///
/// withTransaction(pageTurn, true, () => setState(() => page++));
///
/// // In a layout host, in the frame the change lands in:
/// final turning = MotionTransaction.layoutValue(pageTurn);
/// ```
///
/// See also:
///
///  * [withTransaction], which gives a key its value for some changes.
///  * [MotionTransaction.layoutValue], which reads it.
final class MotionTransactionKey<T> {
  /// Creates a key that reads [defaultValue] where no transaction sets it.
  MotionTransactionKey(this.defaultValue, {this.debugLabel});

  /// What the key reads where no transaction sets it.
  final T defaultValue;

  /// A name for the key in debug output.
  final String? debugLabel;

  @override
  String toString() =>
      'MotionTransactionKey<$T>(${debugLabel ?? shortHash(this)})';
}

/// What the latest outermost transaction gave a frame's layout.
@immutable
final class _LayoutTransaction {
  const _LayoutTransaction({
    required this.spring,
    required this.values,
    required this.start,
  });

  final Spring? spring;
  final Map<MotionTransactionKey<Object?>, Object?> values;
  final double start;
}

/// What the `withAnimation`, `withSpring`, `withoutAnimation` and
/// `withTransaction` bodies leave for layout: a layout host reads
/// [layoutSpring], the spring of the frame's layout changes, to slide what
/// it lays out on the app's spring, [layoutStart], when they start, and
/// [layoutValue], what else the changes carry.
///
/// SwiftUI: `Transaction`.
///
/// The latest outermost transaction that gives layout a spring or a value
/// gives it all three, replacing what an earlier one in the frame gave.
///
/// See also:
///
///  * [withSpring], which opens one.
///  * [withTransaction], which gives it a value.
///  * `MotionLayout`, which slides on the spring left for layout.
abstract final class MotionTransaction {
  static final List<OpenTransaction> _stack = [];

  // How many transaction bodies run now, value ones included, and what the
  // ones that closed inside the outermost give the frame's layout once it
  // closes; a value with the depth it was set at, the innermost winning.
  static int _depth = 0;
  static Spring? _pendingSpring;
  static double _pendingDelay = 0;
  static final _pendingValues =
      <MotionTransactionKey<Object?>, (int, Object?)>{};

  static _LayoutTransaction? _layout;

  /// The spring of the frame's layout changes: that of the latest outermost
  /// `withSpring` or `withoutAnimation` ([Spring.immediate]) that closed after
  /// the previous frame drew, or null.
  ///
  /// Layout follows springs only: a `withAnimation` on a [TimingCurve] leaves
  /// it as it was, unless the curve takes no time and so jumps. A tracking
  /// transaction never sets it, so a finger moving one value does not slide
  /// unrelated layout. A delayed `withSpring` gives layout its delay through
  /// [layoutStart].
  ///
  /// It is kept only while a `MotionResolveHost` is attached, and forgotten
  /// once the frame it belongs to has drawn. A host jumps while it is null
  /// unless it has a spring of its own.
  static Spring? get layoutSpring => _layout?.spring;

  /// When the frame's layout changes start, in seconds on
  /// [MotionClock.instance], or null where no transaction gave the frame its
  /// layout: the time the transaction ran at, the input's own stamp inside
  /// an input callback ([MotionClock.input]), plus the delay of the
  /// `withSpring` that gave [layoutSpring].
  ///
  /// A host on another clock starts its changes at its own time
  /// ([layoutWait]).
  static double? get layoutStart => _layout?.start;

  /// How long a layout host on [clock] waits from its time now before it
  /// starts the frame's layout changes, in seconds: until [layoutStart],
  /// none where nothing starts later or [clock] is not
  /// [MotionClock.instance].
  ///
  /// A `MotionLayout` and a `Matched` flight wait so, as the values the
  /// same delayed `withSpring` changes do.
  static double layoutWait(MotionClock clock) {
    final start = layoutStart;
    if (start == null || !identical(clock, MotionClock.instance)) return 0;
    return math.max(0, start - clock.now);
  }

  /// The value [key] has for the frame's layout changes: the one the
  /// innermost `withTransaction` of [key] gave them, or the key's
  /// [MotionTransactionKey.defaultValue] where none did.
  ///
  /// It is kept and forgotten with [layoutSpring].
  static T layoutValue<T>(MotionTransactionKey<T> key) {
    final values = _layout?.values;
    if (values == null || !values.containsKey(key)) return key.defaultValue;
    return values[key] as T;
  }

  static OpenTransaction? get _current {
    if (_stack.isEmpty) return null;
    for (final transaction in _stack) {
      if (transaction.animation.isImmediate) return transaction;
    }
    return _stack.last;
  }

  static void _enter() {
    if (_depth == 0) {
      _pendingSpring = null;
      _pendingDelay = 0;
      _pendingValues.clear();
    }
    _depth++;
  }

  static void _run(OpenTransaction transaction, VoidCallback changes) {
    _enter();
    _stack.add(transaction);
    try {
      changes();
    } finally {
      _stack.removeLast();
      _depth--;
    }
    if (_stack.isEmpty && !transaction.tracking) {
      final spring = switch (transaction.animation) {
        final Spring spring => spring,
        final TimingCurve curve => curve.isImmediate ? Spring.immediate : null,
      };
      if (spring != null) {
        _pendingSpring = spring;
        _pendingDelay = transaction.delay;
      }
    }
    if (_depth == 0) _give();
  }

  static void _runValue(
    MotionTransactionKey<Object?> key,
    Object? value,
    VoidCallback changes,
  ) {
    _enter();
    final depth = _depth;
    try {
      changes();
    } finally {
      _depth--;
    }
    final inner = _pendingValues[key];
    if (inner == null || inner.$1 <= depth) {
      _pendingValues[key] = (depth, value);
    }
    if (_depth == 0) _give();
  }

  static void _give() {
    final notify = onLayoutTransaction;
    final spring = _pendingSpring;
    if (notify == null || (spring == null && _pendingValues.isEmpty)) return;
    _layout = _LayoutTransaction(
      spring: spring,
      values: {
        for (final MapEntry(:key, :value) in _pendingValues.entries)
          key: value.$2,
      },
      start: MotionClock.instance.now + _pendingDelay,
    );
    notify();
  }
}

/// Called when an outermost transaction closes and gives the frame its
/// layout ([MotionTransaction.layoutSpring], [MotionTransaction.layoutStart]
/// and [MotionTransaction.layoutValue]); set while a view has layout to
/// animate.
@internal
VoidCallback? onLayoutTransaction;

/// Forgets what the frame's layout was given once the frame it belongs to
/// has drawn.
@internal
void clearLayoutTransaction() => MotionTransaction._layout = null;

/// How the changes made inside one `withAnimation`, `withSpring` or
/// `withoutAnimation` body move.
@internal
@immutable
final class OpenTransaction {
  const OpenTransaction({
    required this.animation,
    this.tracking = false,
    this.delay = 0,
  });

  /// The animation the changes follow, resolved for Reduce Motion by each
  /// value from its motion's traits; [Spring.immediate] when they jump.
  final MotionAnimation animation;

  /// Whether a finger drives the changes, so values follow the spring's
  /// tracking spring.
  final bool tracking;

  /// Seconds before the values turn toward their new targets.
  final double delay;
}

/// The innermost open transaction, or null outside a transaction body.
@internal
OpenTransaction? get currentMotionTransaction => MotionTransaction._current;

/// Animates every motion value whose target [changes] sets, using [animation]
/// (a [Spring] or a [TimingCurve]).
///
/// UIKit: `UIView.animate(withDuration:...)` and
/// `UIView.animate(springDuration:bounce:)`. SwiftUI: `withAnimation(_:_:)`.
///
/// Inside an enclosing [withoutAnimation] the changes jump. Under Reduce
/// Motion each value resolves [animation] via [MotionAnimation.resolve]
/// against its motion's [MotionTraits.reduceMotion].
///
/// Layout follows springs only ([MotionTransaction.layoutSpring]). With
/// [tracking] a finger drives the changes,
/// which takes a [Spring]; a tracking change that jumps is
/// `withSpring(Spring.immediate, tracking: true)`.
///
/// See also:
///
///  * [withSpring], for a spring.
///  * [withoutAnimation], which makes the changes jump.
///  * `MotionValue.animate`, the same change with an explicit time.
void withAnimation(
  MotionAnimation animation,
  VoidCallback changes, {
  bool tracking = false,
  double delay = 0,
}) {
  assert(!tracking || animation is Spring, 'A finger tracks on a Spring.');
  MotionTransaction._run(
    OpenTransaction(animation: animation, tracking: tracking, delay: delay),
    changes,
  );
}

/// Animates every motion value whose target [changes] sets, on [spring].
///
/// UIKit: `UIView.animate(springDuration:bounce:)`. SwiftUI:
/// `withAnimation(_:_:)`.
///
/// A value already moving continues from where it is, at the speed it has
/// plus the spring's retarget [Spring.impulse], if any. With [tracking] the
/// values follow the spring's tracking spring, as they do under a finger.
/// With a [delay] in seconds each value keeps its course for that long
/// before it heads to the new target; its target reads the new value at
/// once. Inside an enclosing [withoutAnimation] the changes jump. Under
/// Reduce Motion each value moves on [spring]'s reduced alternative
/// ([MotionTraits.reduceMotion] of its motion).
///
/// The changes start at the clock's time: inside an input callback that is
/// the input's own stamp (`MotionClock.input`).
///
/// It also animates what layout does in the frame it closes before: a
/// `MotionLayout` slides its children on [spring], after [delay] too.
///
/// See also:
///
///  * [withAnimation], which takes a curve as well.
///  * [withoutAnimation], which makes the changes jump.
///  * `MotionValue.retarget`, the same change with an explicit time.
void withSpring(
  Spring spring,
  VoidCallback changes, {
  bool tracking = false,
  double delay = 0,
}) => withAnimation(spring, changes, tracking: tracking, delay: delay);

/// Makes every motion value whose target [changes] sets jump there, even
/// inside an enclosing [withAnimation] or [withSpring].
///
/// UIKit: `UIView.performWithoutAnimation`.
///
/// A `MotionLayout` changed in the frame it closes before jumps too.
///
/// See also:
///
///  * [withSpring], which animates the changes.
///  * `MotionValue.snap`, which makes one value jump at an explicit time.
void withoutAnimation(VoidCallback changes) => MotionTransaction._run(
  const OpenTransaction(animation: Spring.immediate),
  changes,
);

/// Gives [key] the [value] for the changes [changes] makes: the layout they
/// cause reads it with [MotionTransaction.layoutValue] in the frame they
/// land in, beside the spring of an enclosing [withSpring].
///
/// SwiftUI: `withTransaction(_:_:_:)`.
///
/// It animates nothing of its own: the changes move as an enclosing
/// [withSpring], [withAnimation] or [withoutAnimation] moves them, and jump
/// outside one. Where transactions inside one another set the same key, the
/// innermost wins; [withoutAnimation] keeps the values around and inside it.
///
/// ```dart
/// withSpring(Spring.smooth, () {
///   withTransaction(pageTurn, true, () => setState(() => page++));
/// });
/// ```
///
/// See also:
///
///  * [MotionTransactionKey], which names the value.
///  * [withSpring], which gives the same layout its spring.
void withTransaction<T>(
  MotionTransactionKey<T> key,
  T value,
  VoidCallback changes,
) => MotionTransaction._runValue(key, value, changes);
