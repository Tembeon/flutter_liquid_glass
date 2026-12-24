import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion/animation/tracker.dart';
import 'package:apple_liquid_glass/src/motion/animation/value_motion.dart';
import 'package:apple_liquid_glass/src/motion/widgets/follow.dart';
import 'package:apple_liquid_glass/src/motion/widgets/resolve.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/animation.dart'
    show MotionAnimation, MotionConverter, MotionValue;

/// Builds what a [MotionValueBuilder] shows around its moving [value], with
/// the builder's [child].
typedef MotionValueWidgetBuilder<T> = Widget Function(
  BuildContext context,
  MotionValue<T> value,
  Widget? child,
);

/// Keeps a [MotionValue] that heads for the [value] of each build, and hands
/// it to [builder] to draw.
///
/// SwiftUI: `animation(_:value:)`. Compose: `animateFloatAsState`. Flutter:
/// `TweenAnimationBuilder`, which starts over from rest at each change and
/// builds in every frame.
///
/// ```dart
/// MotionValueBuilder(
///   value: reading.level,
///   builder: (context, level, _) => MotionTransition(
///     scaleX: level,
///     alignment: AlignmentDirectional.centerStart,
///     child: const Bar(),
///   ),
/// )
/// ```
///
/// [builder] gets the moving value, not a number, and runs when the widget is
/// built, not in every frame: it gives the value to something that listens,
/// such as a `MotionTransition`, a `MotionDriven`, a `MotionText` or a
/// painter's `repaint`. One that reads the number itself, as
/// `Slider(value: level.value)` does, runs in every frame the value moves in,
/// as a `TweenAnimationBuilder`'s does, and costs those builds.
///
/// A change runs on the animation of the `withAnimation` or `withSpring` it
/// was made in, not at all inside `withoutAnimation`, and on [animation]
/// outside one, after [delay], from where the value is and, on a spring, at the
/// speed it has. With a [from] the value starts there and heads for [value]
/// from the first build. The value moves by the motion preferences of its
/// place (`MotionTraitsOverride.of`), which one kept in a `State` does not
/// hear: under Reduce Motion on the animation's [MotionAnimation.reduced] one
/// where it has it.
///
/// Name the type where a number is written whole, as in
/// `MotionValueBuilder<double>(value: 1, ...)`: Dart takes a bare 1 for an int,
/// which does not move.
///
/// See also:
///
///  * `MotionPosed`, for a child moved, scaled, turned or faded.
///  * `MotionValue`, for a value a finger drives or several widgets draw.
class const MotionValueBuilder<T>({
  /// Where the value heads.
  required final T value,

  /// Builds what shows the moving value.
  required final MotionValueWidgetBuilder<T> builder,

  /// Where the value starts, or null for one that starts at [value].
  final T? from,

  /// The [MotionAnimation] a change made outside a transaction runs on.
  final MotionAnimation animation = Spring.smooth,

  /// Seconds a change waits before it sets out, the first one included.
  final double delay = 0,

  /// Maps [T] to what the animation moves, `MotionConverter.of` when null.
  final MotionConverter<T>? converter,

  /// A widget [builder] gets back, for a part that does not depend on it.
  final Widget? child,
  super.key,
}) extends StatefulWidget {
  /// Moves a value to [value] and builds [builder] around it.
  this;

  @override
  State<MotionValueBuilder<T>> createState() => _MotionValueBuilderState<T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<T>('value', value))
      ..add(DiagnosticsProperty<T>('from', from, defaultValue: null))
      ..add(DiagnosticsProperty<MotionAnimation>('animation', animation))
      ..add(DoubleProperty('delay', delay, defaultValue: 0.0));
    properties.add(
      DiagnosticsProperty<MotionConverter<T>>(
        'converter',
        converter,
        defaultValue: null,
      ),
    );
  }
}

class _MotionValueBuilderState<T>() extends State<MotionValueBuilder<T>> {
  late final ValueMotion<T> _motion = ValueMotion(
    widget.from ?? widget.value,
    converter: widget.converter,
    clock: MotionClockScope.of(context),
  );

  @override
  Widget build(BuildContext context) => MotionScope(
    motion: _motion,
    child: _Moved(motion: _motion, host: widget),
  );
}

// Under the MotionScope, which has given the motion the preferences of its
// place by the time this moves it.
class const _Moved<T>({
  required final ValueMotion<T> motion,
  required final MotionValueBuilder<T> host,
}) extends StatefulWidget {
  @override
  State<_Moved<T>> createState() => _MovedState<T>();
}

class _MovedState<T>() extends State<_Moved<T>> {
  @override
  void initState() {
    super.initState();
    if (widget.host.from != null) _move();
  }

  @override
  void didUpdateWidget(_Moved<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.host.value != oldWidget.host.value) _move();
  }

  void _move() {
    final _Moved(:motion, :host) = widget;
    motion.value.animate(
      motion.clock.now,
      host.value,
      animation: MotionTransaction.layoutAnimation ?? host.animation,
      delay: host.delay + MotionTransaction.layoutWait(motion.clock),
    );
  }

  // Hears the value while the builder read where it is, and so has to run again
  // as it moves.
  final MotionFollow _follow = MotionFollow.widget(following: false)..attach();
  bool _read = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow.following = followsMotion(context);
  }

  void _moved() => setState(() {});

  @override
  void dispose() {
    _follow.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.motion.value;
    final reads = <Listenable>{};
    final built = ReadTracker.track(
      reads,
      () => widget.host.builder(context, value, widget.host.child),
    );
    final read = reads.contains(value);
    if (read != _read) _follow.hear([if (_read = read) (value, _moved)]);
    return TransactionReader(child: built);
  }
}
