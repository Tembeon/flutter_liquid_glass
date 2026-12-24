import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';

/// The look of a drawer; a null field is the theme's, then the default.
@immutable
final class const DrawerStyle({
  final Glass? glass,
  final LiquidShape? shape,
  final double? width,
  final double? margin,
  final double? dimOpacity,
}) extends GlassStyle<DrawerStyle> {
  @override
  DrawerStyle merge(DrawerStyle? other) => DrawerStyle(
    glass: glass ?? other?.glass,
    shape: shape ?? other?.shape,
    width: width ?? other?.width,
    margin: margin ?? other?.margin,
    dimOpacity: dimOpacity ?? other?.dimOpacity,
  );

  @override
  DrawerStyle lerp(DrawerStyle? other, double t) {
    if (other == null || this == other) return this;
    final number = GlassStyle.lerpNullable(lerpDouble);
    return DrawerStyle(
      glass: GlassStyle.lerpNullable(Glass.lerp)(glass, other.glass, t),
      shape: GlassStyle.lerpShape(shape, other.shape, t),
      width: number(width, other.width, t),
      margin: number(margin, other.margin, t),
      dimOpacity: number(dimOpacity, other.dimOpacity, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DrawerStyle &&
      other.glass == glass &&
      other.shape == shape &&
      other.width == width &&
      other.margin == margin &&
      other.dimOpacity == dimOpacity;

  @override
  int get hashCode => Object.hash(glass, shape, width, margin, dimOpacity);
}

/// A drawer on its way in or out: one presence that a finger or Android's
/// back gesture may hold.
final class DrawerMotion(final double travel, {super.clock})
    extends Motion
    with Presented, PredictiveBack {
  static const _spring = Spring(
    duration: 0.45,
    bounce: 0.12,
    reduced: Spring(duration: 0.25),
  );

  late final _shown = own(
    Presence(openAnimation: _spring, leaveAnimation: Spring.snappy),
  );
  double _held = 0;

  double get progress => _shown.progress;
  double get out => travel * (1 - progress);

  @override
  PresenceStatus get presence => _shown.status;

  @override
  void open(double t) {
    advance(t);
    _shown.open(t);
  }

  @override
  bool leave(double t) {
    advance(t);
    _shown.leave(t);
    return true;
  }

  void grab(double t) {
    advance(t);
    _held = progress;
    _shown.hold(t, _held);
  }

  void pull(double t, double by) {
    advance(t);
    final raw = _held - by / travel;
    _shown.hold(
      t,
      raw > 1
          ? 1 + const RubberBand(0, 0, dimension: 0.1).apply(raw - 1)
          : math.max(raw, 0),
    );
  }

  bool lets(double velocity) =>
      Projection.fast.landing(1 - progress, velocity / travel) > 0.5;

  void letGo(double t, double velocity) {
    advance(t);
    _shown.setVelocity(t, -velocity / travel);
  }

  @override
  void backStarted(double t) => grab(t);
  @override
  void backMoved(double t, double progress) =>
      pull(t, travel * 0.25 * progress);
  @override
  void backEnded(double t, {required bool commits, required double velocity}) {
    advance(t);
    commits ? _shown.leave(t) : _shown.open(t);
  }
}

/// Slides a glass drawer in from the reading edge and completes when it goes.
Future<T?> showGlassDrawer<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  required String semanticLabel,
  required String barrierLabel,
  DrawerStyle? style,
}) {
  final look = GlassTheme.resolveStyle(
    context,
    style,
    const DrawerStyle(
      glass: Glass.regular(),
      shape: LiquidRoundedSuperellipse(radius: 34),
      width: 300,
      margin: 8,
      dimOpacity: 0.2,
    ),
  );
  return showPresentation<T>(
    context,
    PresentationRoute<T>(
      presentation: Presentation<T, DrawerMotion>(
        motion: (environment) =>
            DrawerMotion(look.width! + look.margin!, clock: environment.clock),
        dim: (motion) => look.dimOpacity! * motion.progress.clamp(0, 1),
        semanticsLabel: semanticLabel,
        barrierLabel: barrierLabel,
        builder: (context, motion) => _Drawer(
          motion: motion,
          look: look,
          child: Builder(builder: builder),
        ),
      ),
    ),
  );
}

class const _Drawer({
  required final DrawerMotion motion,
  required final DrawerStyle look,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_Drawer> createState() => _DrawerState();
}

class _DrawerState() extends State<_Drawer> {
  bool _rtl = false;
  late final _offset = widget.motion.select((m) => _rtl ? m.out : -m.out);

  PresentationHandle get _handle => PresentationHandle.of(context);
  late final _drag = <Interaction>[
    DragInteraction(
      axis: Axis.horizontal,
      contendsWithControls: true,
      followsTextDirection: true,
      onStart: (drag) {
        _handle.beginInteraction();
        widget.motion.grab(drag.time);
      },
      onUpdate: (drag) => widget.motion.pull(drag.time, -drag.translation.dx),
      onEnd: (drag) =>
          _finish(drag.time, drag.heldStill ? 0 : -drag.velocity.dx),
      onCancel: (t) => _finish(t, 0),
    ),
  ];

  void _finish(double t, double velocity) {
    final motion = widget.motion..letGo(t, velocity);
    final leaves =
        motion.lets(velocity) && _handle.canDismiss(DismissTrigger.interaction);
    _handle.endInteraction();
    leaves ? _handle.dismiss(DismissTrigger.interaction) : motion.open(t);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rtl = Directionality.of(context) == TextDirection.rtl;
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: EdgeInsets.all(look.margin!),
        child: MotionTransition(
          translateX: _offset,
          child: InputRegion(
            interactions: _drag,
            child: SizedBox(
              width: look.width,
              height: double.infinity,
              child: GlassSurface(
                role: GlassRole.panel,
                shape: look.shape!,
                glass: look.glass!,
                child: SafeArea(child: widget.child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
