import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart' show RenderListening;
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/row_actions.dart';
import 'package:apple_liquid_glass/src/foundation/typography.dart';
import 'package:apple_liquid_glass/src/surfaces/highlight.dart';
import 'package:apple_liquid_glass/src/foundation/lift_shadow.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/widgets.dart' show MotionDragLook;

/// The look [MotionDragScope] has under a `GlassScope`: a lifted thing grows a
/// little, and where its corners are known it lies on a platter that throws a
/// shadow; a stack says how many it is of, a place that
/// would take what is held over it fills with the tint, and what the keyboard
/// has shows the focus ring.
///
/// Its words come from [GlassLocalizations], and what a screen reader can do
/// with a thing is offered on the row or the control the thing is.
///
/// UIKit: the platter, the badge and the highlight of a drag.
///
/// Fidelity. The shadow is a lifted table row's (list API passport). The size
/// in the hand, the badge and the highlight are not measured.
///
/// ```dart
/// final class const PaperLook() extends GlassDragLook {
///   @override
///   double get scale => 1.1;
/// }
/// ```
///
/// An app gives a look of its own, such as this one, to a [MotionDragScope]
/// around the places it is for.
///
/// See also:
///
///  * [MotionDragLook], which it extends.
base class const GlassDragLook() extends MotionDragLook {
  /// Creates the look.
  this;

  static const double _highlight = 0.18;

  @override
  double get scale => 1.04;

  @override
  Widget carried(BuildContext context, MotionCarried carried, Widget child) {
    final lifted = switch (carried.borderRadius) {
      final radius? => _Platter(
        lift: carried.lift,
        radius: radius,
        color: GlassDynamicColor.resolve(
          GlassColors.secondarySystemGroupedBackground,
          context,
        ),
        child: child,
      ),
      null => child,
    };
    if (carried.count < 2) return lifted;
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.passthrough,
      children: [
        lifted,
        PositionedDirectional(
          top: -8,
          end: -8,
          child: MotionTransition(
            opacity: carried.lift,
            child: _Count(carried.count),
          ),
        ),
      ],
    );
  }

  @override
  Widget target(
    BuildContext context,
    MotionDropPhase phase,
    BorderRadius borderRadius,
    Widget child,
  ) => _TargetFill(
    color: GlassTheme.tintOf(context).withValues(alpha: _highlight),
    shown: phase == MotionDropPhase.over,
    radius: borderRadius,
    child: child,
  );

  @override
  Widget source(
    BuildContext context, {
    required Map<CustomSemanticsAction, VoidCallback> actions,
    required bool focused,
    required BorderRadius borderRadius,
    required Widget child,
  }) => RowActions(
    actions: actions,
    child: GlassHighlightPaint.held(
      heldStates: focused ? const {WidgetState.focused} : const {},
      shape: LiquidRoundedSuperellipse.vertical(
        top: borderRadius.topLeft.x,
        bottom: borderRadius.bottomLeft.x,
      ),
      inside: true,
      child: child,
    ),
  );

  @override
  String sendTo(
    BuildContext context,
    String place,
    MotionDragOperation operation,
  ) {
    final strings = GlassLocalizations.of(context);
    return switch (operation) {
      MotionDragOperation.move => strings.moveToLabel(place),
      MotionDragOperation.copy => strings.copyToLabel(place),
    };
  }

  @override
  String? tell(
    BuildContext context,
    MotionDragNews news, {
    required MotionDragOperation operation,
    String? place,
    int? at,
    int? of,
  }) {
    final strings = GlassLocalizations.of(context);
    final said = [
      switch ((news, operation)) {
        (.lifted, _) => strings.pickedUpLabel,
        (.over, _) => place,
        (.dropped, .move) => strings.movedToLabel(place),
        (.dropped, .copy) => strings.copiedToLabel(place),
        (.returned, _) => strings.putBackLabel,
      },
      if (at != null && of != null) strings.positionLabel(at, of),
    ].nonNulls;
    return said.isEmpty ? null : said.join(', ');
  }

  @override
  String moveUp(BuildContext context) =>
      GlassLocalizations.of(context).moveUpLabel;

  @override
  String moveDown(BuildContext context) =>
      GlassLocalizations.of(context).moveDownLabel;
}

// How many things a stack is of.
class const _Count(final int count) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final tint = GlassTheme.tintOf(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
      child: DecoratedBox(
        decoration: ShapeDecoration(color: tint, shape: const StadiumBorder()),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              GlassLocalizations.of(context).formatDecimal(count),
              maxLines: 1,
              style: GlassTheme.textStyleOf(context, GlassTextRole.footnote)
                  .copyWith(
                    color: GlassTheme.contentColorOf(context)(tint),
                    fontWeight: FontWeight.w600,
                  )
                  .alone,
            ),
          ),
        ),
      ),
    );
  }
}

// The platter a lifted thing lies on, with its shadow: as UIKit's, it shows
// under a thing that has no fill of its own, such as a list's row.
class const _Platter({
  required final ValueListenable<double> lift,
  required final BorderRadius radius,
  required final Color color,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderPlatter createRenderObject(BuildContext context) =>
      _RenderPlatter(lift, radius, color)..following = followsMotion(context);

  @override
  void updateRenderObject(BuildContext context, _RenderPlatter renderObject) {
    renderObject
      ..radius = radius
      ..color = color
      ..following = followsMotion(context);
  }
}

class _RenderPlatter(
  final ValueListenable<double> lift,
  var BorderRadius _radius,
  var Color _color,
) extends RenderProxyBox with RenderMotionFollowMixin {
  this {
    motionFollow.hear([(lift, markNeedsPaint)]);
  }

  BorderRadius get radius => _radius;
  set radius(BorderRadius value) {
    if (value == _radius) return;
    _radius = value;
    markNeedsPaint();
  }

  Color get color => _color;
  set color(Color value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final lift = this.lift.value.clamp(0.0, 1.0);
    if (lift > 0) {
      final box = offset & size;
      Path outline(Rect box) => RoundedSuperellipseBorder(
        borderRadius: _radius,
      ).getOuterPath(box);
      final fill = Paint();
      fill.color = _color.withValues(alpha: _color.a * lift);
      LiftShadow.carried.paint(context.canvas, box, outline, lift);
      context.canvas.drawPath(outline(box), fill);
    }
    super.paint(context, offset);
  }
}

// The tint over a place that takes what is held over it.
class const _TargetFill({
  required final Color color,
  required final bool shown,
  required final BorderRadius radius,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => MotionValueBuilder<double>(
    value: shown ? 1 : 0,
    builder: (context, shown, child) => CustomPaint(
      foregroundPainter: _FillPainter(shown, color, radius),
      child: child,
    ),
    child: child,
  );
}

class _FillPainter(
  final ValueListenable<double> shown,
  final Color color,
  final BorderRadius radius,
) extends CustomPainter {
  this : super(repaint: shown.inFrame);

  @override
  void paint(Canvas canvas, Size size) {
    final shown = this.shown.value.clamp(0.0, 1.0);
    if (shown == 0) return;
    final fill = Paint();
    fill.color = color.withValues(alpha: color.a * shown);
    canvas.drawPath(
      RoundedSuperellipseBorder(
        borderRadius: radius,
      ).getOuterPath(Offset.zero & size),
      fill,
    );
  }

  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_FillPainter oldDelegate) =>
      oldDelegate.shown != shown ||
      oldDelegate.color != color ||
      oldDelegate.radius != radius;
}
