part of 'alert.dart';

/// Draws what an alert stands on from [GlassAlertBackgroundDetails].
///
/// See also:
///
///  * [GlassAlertStyle.backgroundBuilder], which takes one.
typedef GlassAlertBackgroundBuilder = Widget Function(
  BuildContext context,
  GlassAlertBackgroundDetails details,
);

/// Draws the button of an action from [GlassAlertActionDetails].
///
/// See also:
///
///  * [GlassAlertStyle.actionBuilder], which takes one.
typedef GlassAlertActionBuilder = Widget Function(
  BuildContext context,
  GlassAlertActionDetails details,
);

/// What an alert or an action sheet gives [GlassAlertStyle.backgroundBuilder].
///
/// See also:
///
///  * [GlassAlertBackground], the glass drawn from them by default.
@immutable
final class const GlassAlertBackgroundDetails({
  /// How present the alert is, from 0 before it shows and once it has gone to
  /// 1, as it changes.
  required final MotionSelection<double> opacity,

  /// The look the alert draws with: its own style over the theme's and the
  /// defaults, every field but the builders and the colors without a default
  /// set.
  ///
  /// The parts draw with it unless they are given a style of their own, so a
  /// builder set on the theme keeps each alert's colors.
  required final GlassAlertStyle style,

  /// The outline of the popover and its arrow as one body, in the background's
  /// box, for an action sheet that shows as a popover; null for an alert, whose
  /// background is its whole box in the corners of
  /// [GlassAlertMetrics.cornerRadius].
  final PopoverShape? popoverShape,
}) {
  /// Details of a background.
  this;
}

/// What an alert or an action sheet gives [GlassAlertStyle.actionBuilder].
///
/// See also:
///
///  * [GlassAlertActionButton], the button drawn from them by default.
@immutable
final class const GlassAlertActionDetails({
  /// The action the button chooses, with its label,
  /// [GlassAlertAction.child], and whether it can be chosen now,
  /// [GlassAlertAction.isEnabled].
  ///
  /// The details of every alert are of one type, so an action's
  /// [GlassAlertAction.value] is an [Object] here.
  required final GlassAlertAction<Object> action,

  /// The button's states as they change: pressed, hovered, focused, disabled.
  ///
  /// The alert does not build the button again as they change, but for
  /// disabled, so what follows them listens to them.
  required final ValueListenable<Set<WidgetState>> statesListenable,

  /// The look the alert draws with: its own style over the theme's and the
  /// defaults.
  ///
  /// [GlassAlertActionButton] draws with it unless it is given a style of its
  /// own, so a builder set on the theme keeps each alert's colors.
  required final GlassAlertStyle style,
}) {
  /// Describes the button of [action].
  this;
}

/// The glass of an alert or an action sheet, the default background and a part
/// a [GlassAlertStyle.backgroundBuilder] may keep: a platter in the corners of
/// [GlassAlertMetrics.cornerRadius], or a popover with its arrow.
///
/// See also:
///
///  * [GlassAlertBackgroundDetails], what it draws.
class const GlassAlertBackground({
  /// The alert, and the look it draws with.
  required final GlassAlertBackgroundDetails details,

  /// The look in place of the alert's ([GlassAlertBackgroundDetails.style]),
  /// over the theme's alert style and the defaults; null draws the alert's.
  final GlassAlertStyle? style,
  super.key,
}) extends StatefulWidget {
  /// Draws the glass of an alert.
  this;

  @override
  State<GlassAlertBackground> createState() => _GlassAlertBackgroundState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      DiagnosticsProperty<GlassAlertStyle>('style', style, defaultValue: null),
    );
  }
}

class _GlassAlertBackgroundState() extends State<GlassAlertBackground> {
  late GlassAlertStyle _look;
  MotionSelection<GlassFrame>? _frame;
  double? _radius;
  MotionSelection<double>? _opacity;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _deriveFrame();
  }

  @override
  void didUpdateWidget(GlassAlertBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    _deriveFrame();
  }

  // The glass follows the opacity in the corners of the metrics.
  void _deriveFrame() {
    _look = _lookOf(context, widget.style ?? widget.details.style);
    final radius = _look.metrics!.cornerRadius;
    final opacity = widget.details.opacity;
    if (_frame != null && radius == _radius && identical(opacity, _opacity)) {
      return;
    }
    _radius = radius;
    _opacity = opacity;
    final shape = LiquidRoundedSuperellipse(radius: radius);
    _frame = MotionSelection(
      () => GlassFrame(shape: shape, opacity: opacity.value),
      clock: opacity.clock,
    );
  }

  @override
  Widget build(BuildContext context) => switch (widget.details) {
    GlassAlertBackgroundDetails(:final opacity, popoverShape: final shape?) =>
      GlassPopoverBackground(
        details: GlassPopoverDetails(shape: shape, opacity: opacity),
        color: _look.backgroundColor,
      ),
    _ => GlassSurface.live(
      role: GlassRole.panel,
      glass: Glass.regular(tint: _look.backgroundColor),
      frame: _frame!,
      child: const SizedBox.expand(),
    ),
  };
}

/// The button of an action of an alert or an action sheet, the default look and
/// a part a [GlassAlertStyle.actionBuilder] may keep: a capsule with the
/// action's label.
///
/// It is [GlassAlertMetrics.buttonHeight] tall, taller at larger text sizes and
/// around a label that wraps there. The default action has the tint's fill and
/// a semibold label, a destructive one a red label, and an action that is not
/// enabled a faint one. It draws what its states say; what holds it takes the
/// input, an alert or a `RawGlassAlertActions`.
///
/// See also:
///
///  * [GlassAlertActionDetails], what it draws.
///  * [GlassAlertActions], the buttons together.
class const GlassAlertActionButton({
  /// The action, its states and the look it draws with.
  required final GlassAlertActionDetails details,

  /// The look in place of the alert's ([GlassAlertActionDetails.style]), over
  /// the theme's alert style and the defaults; null draws the alert's.
  final GlassAlertStyle? style,
  super.key,
}) extends StatefulWidget {
  /// Draws the button of an action.
  this;

  @override
  State<GlassAlertActionButton> createState() => _GlassAlertActionButtonState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      DiagnosticsProperty<GlassAlertStyle>('style', style, defaultValue: null),
    );
  }
}

class _GlassAlertActionButtonState() extends State<GlassAlertActionButton> {
  late final _highlight = GlassHighlight(
    look: GlassHighlightLook.of(context),
    statesListenable: widget.details.statesListenable,
    clock: MotionClockScope.of(context),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _highlight.look = GlassHighlightLook.of(context);
  }

  @override
  void didUpdateWidget(GlassAlertActionButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _highlight.statesListenable = widget.details.statesListenable;
  }

  // The preferred action takes the tint's fill, unless it destroys: then
  // it keeps its red on the plain fill, as iOS 27 draws it.
  static (Color? label, Color? fill) _colorsOf(
    GlassAlertAction<Object> action,
    GlassAlertStyle look, {
    required Color disabled,
  }) => switch (action) {
    GlassAlertAction(isEnabled: false) => (disabled, look.actionFillColor),
    GlassAlertAction(destructive: true) => (
      look.destructiveActionColor,
      look.actionFillColor,
    ),
    GlassAlertAction(isDefaultAction: true) => (
      look.defaultActionColor,
      look.defaultActionFillColor,
    ),
    _ => (look.actionColor, look.actionFillColor),
  };

  @override
  Widget build(BuildContext context) {
    final GlassAlertActionDetails(:action, :statesListenable, :style) =
        widget.details;
    final look = _lookOf(context, widget.style ?? style);
    final metrics = look.metrics!;
    final scale = GlassTextScale.of(context, role: GlassTextRole.body);
    final (label, fill) = _colorsOf(
      action,
      look,
      disabled: GlassTheme.colorsOf(context).tertiaryLabel,
    );
    final height = _AlertLook.buttonHeight(metrics, scale);
    final wraps = scale.isAccessibilitySize;
    final line = GlassTextRole.body.lineHeightFor(scale.scaler);
    return CustomPaint(
      painter: _ButtonPainter(
        states: statesListenable,
        highlight: _highlight,
        fill: GlassDynamicColor.resolve(fill!, context),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: height,
          maxHeight: wraps ? double.infinity : height,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: metrics.buttonTextInset,
            vertical: wraps ? math.max(0, (height - line) / 2) : 0,
          ),
          child: Center(
            heightFactor: 1,
            child: scale.apply(
              DefaultTextStyle(
                style:
                    _AlertLook.labelStyle(
                      action,
                      look: look,
                      scale: scale,
                      base: GlassTheme.textStyleOf(context, GlassTextRole.body),
                    ).copyWith(
                      color: GlassDynamicColor.resolve(label!, context),
                    ),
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
