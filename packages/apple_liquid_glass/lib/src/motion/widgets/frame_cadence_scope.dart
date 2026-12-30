import 'package:apple_liquid_glass/src/motion/animation/frame_cadence.dart';
import 'package:flutter/widgets.dart';

/// Runs the app's frame cadence while it is in the tree and tells it the
/// scrolls below.
///
/// On a fast display the app then draws about 60 frames a second while
/// nothing fast moves, and every vsync while a scroll below
/// this widget or a finger moves fast, or while a motion that needs the
/// full rate (`Motion.needsFullFrameRate`) moves. A scroll outside any
/// such scope stays at the lower rate. The cadence runs while any scope is
/// in the tree, and a scroll below nested scopes counts once.
///
/// How slow the device is changes none of this: a frame that takes 11 ms shows
/// about 90 times a second on a 120 Hz display. An app that would rather have
/// its motions spare the device says how often they may move with
/// [maxMotionFrameRate].
///
/// UIKit: ProMotion's adaptive refresh rate, which UIKit's scrolls and
/// animations raise (`CAFrameRateRange`). Flutter has no counterpart.
///
/// See also:
///
///  * `Motion.needsFullFrameRate`, how a motion asks for the full rate.
///  * `MotionClockScope`, which gives a subtree its clock.
class const FrameCadenceScope({
  /// The subtree whose scrolls the cadence hears.
  required final Widget child,

  /// The most times a second the motions of the app's frame clock move by
  /// themselves, or null to move them in every frame the app draws.
  ///
  /// It holds motions alone, such as a sheet that rises, a switch that springs
  /// over or a spinner: scrolls and an app's own `AnimationController`s run in
  /// the frames they ask for, and glass draws what lies under it in each of
  /// them. What a finger or a scroll moves shows in the next frame too. While
  /// nothing but motions moves, the frames between their steps are not drawn,
  /// which is what spares the GPU; in a frame drawn for others only the
  /// motions' own work is saved.
  ///
  /// A display shows a step at its next vsync, so motions move evenly at the
  /// rates that divide the display's: on 120 Hz each step of 60 or 40 stays
  /// equally long, while of 90 every third stays twice as long as the others.
  ///
  /// It holds for the whole app, as the clock does: of the scopes in the tree
  /// the lowest rate counts.
  ///
  /// UIKit: `CADisplayLink.preferredFrameRateRange`.
  final double? maxMotionFrameRate,
  super.key,
}) extends StatefulWidget {
  /// Runs the cadence for [child].
  this
    : assert(
        maxMotionFrameRate == null || maxMotionFrameRate > 0,
        'maxMotionFrameRate is in frames a second, above 0',
      );

  @override
  State<FrameCadenceScope> createState() => _FrameCadenceScopeState();
}

class _FrameCadenceScopeState() extends State<FrameCadenceScope> {
  @override
  void initState() {
    super.initState();
    FrameCadence.instance
      ..start()
      ..limitMotions(this, widget.maxMotionFrameRate);
  }

  @override
  void didUpdateWidget(FrameCadenceScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    FrameCadence.instance.limitMotions(this, widget.maxMotionFrameRate);
  }

  @override
  void dispose() {
    FrameCadence.instance
      ..limitMotions(this, null)
      ..stop();
    super.dispose();
  }

  // The outermost scope reports: a scroll bubbles through every scope.
  bool _scrolled(ScrollUpdateNotification notification) {
    if (context.getInheritedWidgetOfExactType<_Cadenced>() != null) {
      return false;
    }
    if (notification.scrollDelta case final delta?) {
      FrameCadence.instance.scrolled(
        delta,
        notification.metrics.devicePixelRatio,
      );
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => _Cadenced(
    child: NotificationListener<ScrollUpdateNotification>(
      onNotification: _scrolled,
      child: widget.child,
    ),
  );
}

class const _Cadenced({required super.child}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_Cadenced oldWidget) => false;
}
