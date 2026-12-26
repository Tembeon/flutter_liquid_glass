import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drawn.dart';
import 'package:apple_liquid_glass/src/motion/widgets/follow.dart';
import 'package:apple_liquid_glass/src/motion/widgets/resolve.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scope.dart';
import 'package:apple_liquid_glass/src/motion/widgets/source.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/animation.dart'
    show MotionAnimation, MotionPose;
export 'package:apple_liquid_glass/src/motion/widgets/source.dart'
    show MotionSource;

/// Sends [child] from one place to another, over everything between them: a
/// cheer that flies from a button to a friend's count, a coin into a purse, a
/// thing into the bag.
///
/// ```dart
/// showMotionFlight(
///   context,
///   from: button,
///   to: count,
///   child: const Text('👏'),
///   onArrived: () => setState(() => cheers++),
/// );
/// ```
///
/// [from] and [to] are held by a `MotionSourceBox` around each place. Both stay
/// where they are: [child] is one more thing, made for the way, that starts on
/// the middle of the one and ends on the middle of the other. It goes along
/// with either when that moves, as in a list that scrolls. Any number may fly
/// at once.
///
/// The way bends up by [rise] logical pixels in its middle, down where that is
/// negative, and is straight at 0. [animation] says how [child] goes along it,
/// and [poseAt] how it looks on the way, from 0 at the start to 1 at the end;
/// it fades out over the last of it unless told otherwise.
///
/// [onArrived] is called as it arrives, the time to change what it stands for
/// and to let the place answer, with a `MotionReaction`. It is called at once
/// where one of the places is not on the screen, and not at all once the app
/// has gone.
///
/// Under Reduce Motion nothing flies: [child] shows at its end and fades.
/// Touches go through it and a screen reader does not hear of it, so say in
/// words what it means.
///
/// It is shown in the nearest root [Overlay], in the themes of [context].
///
/// See also:
///
///  * `Matched`, for a thing that itself goes from place to place.
///  * `MotionReaction`, for the place that answers.
void showMotionFlight(
  BuildContext context, {
  required MotionSource from,
  required MotionSource to,
  required Widget child,
  MotionAnimation animation = const TimingCurve(duration: 0.55),
  double rise = 80,
  MotionPose Function(double way)? poseAt,
  VoidCallback? onArrived,
}) {
  void arrive() {
    if (onArrived != null) tellApp(onArrived);
  }

  if (from.geometry == null || to.geometry == null) return arrive();
  final overlay = Overlay.of(context, rootOverlay: true);
  final themes = InheritedTheme.capture(from: context, to: overlay.context);
  final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
  final clock = MotionClockScope.of(context);
  final still = MotionTraitsOverride.of(context).reduceMotion;
  final way = MotionValue<double>(
    0,
    converter: MotionConverter.opacity,
    clock: clock,
  );
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => Positioned(
      left: 0,
      top: 0,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Directionality(
            textDirection: direction,
            child: themes.wrap(
              _Flight(
                way: way,
                from: still ? to : from,
                to: to,
                rise: still ? 0 : rise,
                poseAt: switch (poseAt) {
                  _ when still => _comesAndGoes,
                  final poseAt? => poseAt,
                  null => _landing,
                },
                child: child,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  overlay.insert(entry);
  clock.input(clock.now, () {
    withAnimation(
      animation,
      () => way.target = 1,
      onComplete: (_) {
        final gone = !overlay.mounted;
        entry
          ..remove()
          ..dispose();
        if (!gone) arrive();
      },
    );
  });
}

MotionPose _landing(double way) =>
    MotionPose(opacity: 1 - Ramp.fraction(way, 0.85, 1));

MotionPose _comesAndGoes(double way) =>
    MotionPose(opacity: (1 - (2 * way - 1).abs()).clamp(0, 1));

class const _Flight({
  required final MotionValue<double> way,
  required final MotionSource from,
  required final MotionSource to,
  required final double rise,
  required final MotionPose Function(double way) poseAt,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderFlight createRenderObject(BuildContext context) =>
      _RenderFlight(way, from: from, to: to, rise: rise, poseAt: poseAt);
}

class _RenderFlight(
  final MotionValue<double> way, {
  required final MotionSource from,
  required final MotionSource to,
  required final double rise,
  required final MotionPose Function(double way) poseAt,
}) extends RenderProxyBox
    with RenderMotionFollowMixin, RenderMotionDrawnMixin, MotionResolveHost {
  this {
    motionFollow.hear([(way, drawnChanged)]);
  }

  Offset _start = Offset.zero;
  Offset _end = Offset.zero;

  @override
  bool get isRepaintBoundary => true;

  @override
  bool get moving => true;

  // The places move under it with a scroll, or a layout of their own.
  @override
  bool get resolvesEveryFrame => true;

  @override
  void resolve() {
    // A place that has gone is where it was.
    final start = from.geometry?.rect.center;
    final end = to.geometry?.rect.center;
    final (startsAt, endsAt) = (
      start == null ? _start : globalToLocal(start),
      end == null ? _end : globalToLocal(end),
    );
    if (startsAt == _start && endsAt == _end) return;
    _start = startsAt;
    _end = endsAt;
    drawnChanged();
  }

  @override
  Matrix4? get drawnTransform {
    if (!hasSize) return null;
    final at = way.value;
    return poseTransform(
      poseAt(at),
      laidOutSize,
      shift:
          Offset.lerp(_start, _end, at)! -
          laidOutSize.center(Offset(0, 4 * rise * at * (1 - at))),
    );
  }

  @override
  double get drawnOpacity => poseAt(way.value).opacity;

  @override
  double get drawnBlur => poseAt(way.value).blur;

  @override
  Iterable<MotionClock> get drawnClocks => [way.clock];
}
