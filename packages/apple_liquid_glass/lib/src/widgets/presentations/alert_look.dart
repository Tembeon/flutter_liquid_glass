part of 'alert.dart';

/// An action's body and label. Its zone of the alert's [InputZones]
/// takes its input and speaks for it to assistive technology, so a label
/// that is plain text is not read twice.
class const _AlertButton({
  required final GlassAlertAction<Object> action,
  required final ValueListenable<Set<WidgetState>> states,
  required final GlassHighlight highlight,
  required final TextStyle label,
  required final Color fill,
  required final double height,
  required final double textInset,
  required final GlassTextScale scale,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final wraps = scale.isAccessibilitySize;
    final line = GlassTextRole.body.lineHeightFor(scale.scaler);
    return CustomPaint(
      painter: _ButtonPainter(states: states, highlight: highlight, fill: fill),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: height,
          maxHeight: wraps ? double.infinity : height,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: textInset,
            vertical: wraps ? math.max(0, (height - line) / 2) : 0,
          ),
          child: Center(
            heightFactor: 1,
            child: ExcludeSemantics(
              excluding: glassLabelTextOf(action.child) != null,
              child: DefaultTextStyle(
                style: label,
                maxLines: wraps ? null : 1,
                overflow: wraps ? TextOverflow.clip : TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                textHeightBehavior: scale.inRow.lineBehavior,
                child: switch (action.child) {
                  final Text text when !wraps => LargeTextFit(
                    scale: scale,
                    least: _AlertLook.leastLabelScale,
                    child: text,
                  ),
                  final child => child,
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An action's body: its fill at [_AlertLook.pressedFillOpacity] of
/// itself while pressed, and at [GlassHighlights.hoverDimOf] it
/// under the pointer, and the focus ring outside it. The hover look is an
/// approximation by the rule of [GlassHighlights], not measured on the
/// platform.
class _ButtonPainter({
  required final ValueListenable<Set<WidgetState>> states,
  required final GlassHighlight highlight,
  required final Color fill,
}) extends CustomPainter {
  this : super(repaint: Listenable.merge([states.inFrame, highlight.inFrame]));

  @override
  void paint(Canvas canvas, Size size) {
    const pressed = _AlertLook.pressedFillOpacity;
    final dim = states.value.contains(WidgetState.pressed)
        ? pressed
        : 1 + (GlassHighlights.hoverDimOf(pressed) - 1) * highlight.hovered;
    final paint = Paint();
    paint.color = fill.withValues(alpha: fill.a * dim);
    final body = Offset.zero & size;
    final radius = _AlertLook.buttonRadius(size.height);
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, Radius.circular(radius)),
      paint,
    );
    highlight.paint(
      canvas,
      shape: LiquidRoundedSuperellipse(radius: radius),
      body: body,
      wash: false,
    );
  }

  @override
  bool shouldRepaint(_ButtonPainter oldDelegate) =>
      oldDelegate.fill != fill ||
      oldDelegate.highlight != highlight ||
      oldDelegate.states.value != states.value;
}

abstract final class _AlertLook() {
  /// The shade at the bottom of an alert whose content scrolls: its height,
  /// its darkest black and the scroll left over which it fades in.
  static const double scrollEdgeHeight = 2;
  static const double scrollEdgeOpacity = 0.045;
  static const double scrollEdgeFade = 6;

  /// The message line-height multiplier from the UIKit layout captures.
  static const double messageHeight = 1.2;

  /// The preferred action's semibold weight from the UIKit layout captures.
  static const FontWeight preferredWeight = FontWeight.w600;

  /// The single header's regular weight from the UIKit layout captures.
  static const FontWeight singleHeaderWeight = FontWeight.w400;

  /// The least share of its size a label too wide for its button draws at,
  /// below the accessibility text sizes; at those it wraps at its full size.
  ///
  /// Measured on the iOS 27.3 simulator, at the default size and the five
  /// accessibility ones.
  static const double leastLabelScale = 0.58;

  /// How many times wider the platter is at the accessibility text sizes: 366
  /// points for 320.
  ///
  /// Measured on an iPhone 16 Pro simulator, iOS 27.3, for an alert and an
  /// action sheet with no source. NEAR: the popover of one with a source
  /// widens as much.
  static double widthGrowth(GlassTextScale scale) =>
      scale.isAccessibilitySize ? 366 / 320 : 1;

  /// The most space between the platter and the screen's sides at the
  /// accessibility text sizes: what 366 points leave of an iPhone 16 Pro's
  /// 402. NEAR on a narrower screen.
  static const double largeTextMargin = 18;

  /// The corner radius of a button [height] tall, a capsule up to twice the
  /// largest radius.
  ///
  /// Measured on the iOS 27.2 simulator: 72 point buttons at AX3 have 32.
  static double buttonRadius(double height) => math.min(height / 2, 32);

  /// How many times taller a button of one line is where body text, its
  /// label's role, is drawn [bodySize] tall: once at 17, 72 points for 48 at
  /// 40.
  ///
  /// Measured on the iOS 27.2 simulator at those two sizes; NEAR between and
  /// past them, on the line through both, and in that a further line makes the
  /// button taller by its own height.
  static double buttonGrowth(double bodySize) =>
      1 + math.max(0, (bodySize - 17) / (40 - 17)) * (72 / 48 - 1);

  /// The opacity of a pressed button's fill, relative to its normal fill.
  static const double pressedFillOpacity = 0.4;

  // Text fields (alerts passport, 27.2; their geometry is the metrics'): the
  // text 15 in from a row's sides (the filled text field border style,
  // whose height and inset the rows take), a hairline of (60, 60, 67) at
  // 0.1765 between rows (dark not measured, the same share of the dark
  // label), the caret (66, 107, 242).
  static const fieldSeparator = GlassDynamicColor.withBrightness(
    color: Color(0x2D3C3C43),
    darkColor: Color(0x2DEBEBF5),
  );
}
