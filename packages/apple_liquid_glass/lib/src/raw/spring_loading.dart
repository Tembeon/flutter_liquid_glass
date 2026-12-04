import 'package:apple_liquid_glass/kinesis/input.dart';
import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/kinesis/widgets.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Builder for [RawGlassSpringLoading], receiving the current blink overlay
/// opacity (`0` at rest, `0.2` in possible, pulsing `0.2 -> 0 -> 0.2` twice
/// while activating) without rebuilding on animation frames.
typedef GlassSpringLoadingBuilder = Widget Function(
  BuildContext context,
  ValueListenable<double> blinkOpacity,
);

/// Headless spring-loading interaction core wrapping [SpringLoadingMotion]
/// (`UISpringLoadedInteraction`; `drag-and-spring-loading` passport).
class RawGlassSpringLoading extends StatefulWidget {
  /// Creates a spring-loading target that calls [onActivate] after UIKit's
  /// `0.8 s` dwell + `0.4 s` blink sequence.
  const RawGlassSpringLoading({
    required this.onActivate,
    required this.builder,
    this.enabled = true,
    super.key,
  });

  /// Called when spring-loading activates.
  final VoidCallback? onActivate;

  /// Whether spring-loading responds to pointer dwell.
  final bool enabled;

  /// Builds the target given the blink overlay opacity listenable.
  final GlassSpringLoadingBuilder builder;

  @override
  State<RawGlassSpringLoading> createState() => _RawGlassSpringLoadingState();
}

class _RawGlassSpringLoadingState extends State<RawGlassSpringLoading>
    implements PointerFollower {
  late final _motion = SpringLoadingMotion(
    clock: MotionClockScope.of(context),
    onActivate: _activated,
  );
  late final _opacity = _motion.select(
    (m) => m.overlayOpacityAt(m.now),
  );
  late final _follow = FollowInteraction(this);
  late final List<Interaction> _interactions = [_follow];

  void _activated() {
    if (mounted && widget.enabled) widget.onActivate?.call();
  }

  @override
  void down(PointerDownInput input) {
    if (widget.enabled) _motion.sample(input.time, input.position);
  }

  @override
  void move(PointerMoveInput input) {
    if (widget.enabled) _motion.sample(input.time, input.position);
  }

  @override
  void up(PointerUpInput input) => _motion.cancel(input.time);

  @override
  void cancel(PointerCancelInput input) => _motion.cancel(input.time);

  @override
  void hover(PointerHoverInput input) {}

  @override
  Widget build(BuildContext context) => MotionScope(
    motion: _motion,
    child: InputRegion(
      enabled: widget.enabled,
      interactions: _interactions,
      child: widget.builder(context, _opacity),
    ),
  );
}
