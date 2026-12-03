part of 'date_picker.dart';

/// The month title of a glass date picker, a part of its look a raw date
/// picker's [RawGlassDatePicker.titleBuilder] may keep: the month and year in
/// [style] and [color], in [accentColor] while the wheels show, and a chevron
/// in [accentColor] 7.67 points after it that turns toward pointing down as the
/// wheels come (6.33 by 11.67 points, a 2.1 point stroke).
///
/// Measured on iOS 27 (date picker passport, "Implementation notes").
///
/// See also:
///
///  * [RawGlassDatePicker.titleBuilder], which may keep it.
///  * [GlassDatePickerArrowChevron], the arrows beside it.
///  * [GlassDatePicker], the calendar that draws it.
class GlassDatePickerTitleLabel extends StatelessWidget {
  /// Draws the title [details] describes.
  const GlassDatePickerTitleLabel({
    required this.details,
    required this.color,
    required this.accentColor,
    required this.style,
    super.key,
  });

  /// The title, as the raw date picker describes it.
  final GlassDatePickerTitle details;

  /// The title's color while the day grid shows, resolved.
  final Color color;

  /// The chevron's color, and the title's while the wheels show, resolved.
  final Color accentColor;

  /// The title's text style.
  final TextStyle style;

  static const double _chevronGap = 7.67;
  static const Size _chevron = Size(6.33, 11.67);
  static const double _chevronStroke = 2.1;

  @override
  Widget build(BuildContext context) {
    final rtl = context.isRightToLeft;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            details.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style.copyWith(
              color: details.showsYearPicker ? accentColor : color,
            ),
          ),
        ),
        const SizedBox(width: _chevronGap),
        MotionTransition(
          rotation: details.chevronAngle,
          child: CustomPaint(
            size: _chevron,
            painter: _ChevronPainter(
              color: accentColor,
              forward: !rtl,
              stroke: _chevronStroke,
            ),
          ),
        ),
      ],
    );
  }
}

/// The chevron of a month arrow of a glass date picker, a part of its look a
/// raw date picker's [RawGlassDatePicker.arrowBuilder] may keep: 10 by 17.33
/// points with a 2.6 point stroke, pointing the arrow's way and shifted as iOS
/// 27 draws it, faint where the month it turns to may not be shown.
///
/// Measured on iOS 27: the size and the stroke (date picker passport, "Spec -
/// calendar"). The faint opacity is not measured.
///
/// See also:
///
///  * [RawGlassDatePicker.arrowBuilder], which may keep it.
///  * [GlassDatePickerTitleLabel], the title beside it.
///  * [GlassDatePicker], the calendar that draws it.
class GlassDatePickerArrowChevron extends StatelessWidget {
  /// Draws the chevron of the arrow [details] describes.
  const GlassDatePickerArrowChevron({
    required this.details,
    required this.color,
    super.key,
  });

  /// The arrow, as the raw date picker describes it.
  final GlassDatePickerArrow details;

  /// The chevron's color, resolved.
  final Color color;

  static const Size _chevron = Size(10, 17.33);
  static const double _stroke = 2.6;
  static const double _shiftRight = 1;
  static const double _shiftLeft = -1.33;

  @override
  Widget build(BuildContext context) => Center(
    child: Transform.translate(
      offset: Offset(details.pointsRight ? _shiftRight : _shiftLeft, 0),
      child: Opacity(
        opacity: details.enabled ? 1 : _unavailableChevronOpacity,
        child: CustomPaint(
          size: _chevron,
          painter: _ChevronPainter(
            color: color,
            forward: details.pointsRight,
            stroke: _stroke,
          ),
        ),
      ),
    ),
  );
}

// A day is a handful of elements: the open frame builds every day of the
// month at once, and on a slow phone each element of it counts.
Widget _day(
  GlassDatePickerDay details, {
  required GlassDatePickerStyle look,
  required Color onAccent,
  required GlassHighlightLook highlights,
  required GlassTextScale scale,
  required TextStyle style,
}) {
  final selected = details.selected;
  final today = details.today;
  final color = switch ((details.enabled, selected, today)) {
    (false, _, _) => look.unavailableDayTextColor!,
    (_, true, true) => onAccent,
    (_, true, false) => look.selectedDayTextColor!,
    (_, false, true) => look.accentColor!,
    (_, false, false) => look.labelColor!,
  };
  final fill = switch ((details.enabled, selected, today)) {
    (false, _, _) => null,
    (_, true, true) => look.accentColor!,
    (_, true, false) => look.labelColor!,
    (_, false, true) => look.todayFillColor!,
    (_, false, false) => null,
  };
  return _DayCell(
    width: details.size.width,
    disc: math.min(details.size.width, details.size.height),
    fill: fill,
    states: details.states,
    highlights: highlights,
    child: Text(
      '${details.date.day}',
      textScaler: scale.scaler,
      style: style.copyWith(color: color),
    ),
  );
}

/// One day of the grid: [width] wide and as tall as its row, a [disc]
/// across filled with [fill] at its center and the number centered on the
/// disc, with the focus ring inside the disc's edge and the hover's wash
/// over it. It lays out and paints as the Center, Container and Align it
/// stands for, offset for offset.
class _DayCell extends SingleChildRenderObjectWidget {
  const _DayCell({
    required this.width,
    required this.disc,
    required this.fill,
    required this.states,
    required this.highlights,
    required super.child,
  });

  final double width;
  final double disc;
  final Color? fill;
  final ValueListenable<Set<WidgetState>> states;
  final GlassHighlightLook highlights;

  @override
  _RenderDayCell createRenderObject(BuildContext context) => _RenderDayCell(
    width: width,
    disc: disc,
    fill: fill,
    highlight: GlassHighlight(
      look: highlights,
      states: states,
      clock: MotionClockScope.of(context),
    ),
    following: followsMotion(context),
  );

  @override
  void updateRenderObject(BuildContext context, _RenderDayCell renderObject) {
    if (renderObject.width != width || renderObject.disc != disc) {
      renderObject.width = width;
      renderObject.disc = disc;
      renderObject.markNeedsLayout();
    }
    if (renderObject.fill != fill) {
      renderObject.fill = fill;
      renderObject.markNeedsPaint();
    }
    renderObject.highlight.states = states;
    renderObject.highlight.look = highlights;
    renderObject.following = followsMotion(context);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DoubleProperty('disc', disc));
    properties.add(ColorProperty('fill', fill, defaultValue: null));
  }
}

class _RenderDayCell extends RenderProxyBox with RenderMotionFollowMixin {
  _RenderDayCell({
    required this.width,
    required this.disc,
    required this.fill,
    required this.highlight,
    required bool following,
  }) {
    this.following = following;
    motionFollow.hear([(highlight, markNeedsPaint)]);
  }

  double width;
  double disc;
  Color? fill;
  final GlassHighlight highlight;

  Offset _discOffset = Offset.zero;
  Offset _childOffset = Offset.zero;
  Size _discSize = Size.zero;

  @override
  void performLayout() {
    size = computeDryLayout(constraints);
    final discBox = BoxConstraints.tight(
      Size(disc, disc),
    ).enforce(BoxConstraints.loose(size));
    final discSize = discBox.constrain(Size.infinite);
    _discSize = discSize;
    _discOffset = Alignment.center.alongOffset(size - discSize as Offset);
    final child = this.child;
    if (child == null) return;
    child.layout(discBox.loosen(), parentUsesSize: true);
    _childOffset = Alignment.center.alongOffset(
      discSize - child.size as Offset,
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => BoxConstraints.tightFor(
    width: width,
  ).enforce(constraints).constrain(Size.infinite);

  @override
  void paint(PaintingContext context, Offset offset) {
    final origin = offset + _discOffset;
    final rect = origin & _discSize;
    final fill = this.fill;
    final canvas = context.canvas;
    if (fill != null) {
      final paint = Paint();
      paint.color = fill;
      canvas.drawCircle(rect.center, rect.shortestSide / 2.0, paint);
    }
    final child = this.child;
    if (child != null) context.paintChild(child, origin + _childOffset);
    highlight.paint(
      context.canvas,
      shape: const LiquidOval(),
      body: rect,
      inside: true,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.translateByDouble(_discOffset.dx, _discOffset.dy, 0, 1);
    transform.translateByDouble(_childOffset.dx, _childOffset.dy, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    return result.addWithPaintOffset(
      offset: _discOffset + _childOffset,
      position: position,
      hitTest: (BoxHitTestResult result, Offset transformed) =>
          child.hitTest(result, position: transformed),
    );
  }
}

class _ChevronPainter extends CustomPainter {
  const _ChevronPainter({
    required this.color,
    required this.forward,
    required this.stroke,
  });

  final Color color;
  final bool forward;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    paint.color = color;
    paint.style = PaintingStyle.stroke;
    paint.strokeWidth = stroke;
    paint.strokeCap = StrokeCap.round;
    paint.strokeJoin = StrokeJoin.round;
    final inset = stroke / 2;
    final path = Path();
    if (forward) {
      path.moveTo(inset, inset);
      path.lineTo(size.width - inset, size.height / 2);
      path.lineTo(inset, size.height - inset);
    } else {
      path.moveTo(size.width - inset, inset);
      path.lineTo(inset, size.height / 2);
      path.lineTo(size.width - inset, size.height - inset);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_ChevronPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.forward != forward ||
      oldDelegate.stroke != stroke;
}
