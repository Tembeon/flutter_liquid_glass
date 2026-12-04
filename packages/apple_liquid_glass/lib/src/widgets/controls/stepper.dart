import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/surfaces/highlight.dart';
import 'package:apple_liquid_glass/src/widgets/controls/state_colors.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/widgets/controls/stepper.style.g.dart';

/// The look of a [GlassStepper], like Flutter's `ButtonStyle`.
///
/// Every field but [builder] is resolved against the stepper's states. A
/// stepper looks a field up in its own style, then in the theme's, then in
/// its defaults, state by state. [merge] combines two styles the same way.
///
/// See also:
///
///  * [GlassStepper], the stepper it styles.
///  * [GlassStepperMetrics], its geometry.
@immutable
class GlassStepperStyle extends GlassStyle<GlassStepperStyle>
    with _$GlassStepperStyle {
  /// Creates a style.
  const GlassStepperStyle({
    this.backgroundColor,
    this.foregroundColor,
    this.dividerColor,
    this.focusColor,
    this.hoverColor,
    this.metrics,
    this.builder,
  });

  /// The theme's [GlassStepperStyle] at [context], or null without one: the
  /// look between a widget's own style and its defaults.
  static GlassStepperStyle? maybeOf(BuildContext context) =>
      GlassTheme.styleOf<GlassStepperStyle>(context);

  /// The fill of each half; by default UIStepper's.
  ///
  /// Measured on an iPhone 16 Pro (stepper passport, "Device").
  final WidgetStateProperty<Color?>? backgroundColor;

  /// The minus and plus glyphs; label by default.
  ///
  /// A half that cannot step further draws its glyph in tertiaryLabel.
  final WidgetStateProperty<Color?>? foregroundColor;

  /// The line between the halves; tertiaryLabel by default.
  ///
  /// Measured on an iPhone 16 Pro (stepper passport, "Device").
  final Color? dividerColor;

  /// The ring around a stepper focused from the keyboard; null derives it
  /// from systemBlue as Flutter's Cupertino controls do, and a transparent
  /// color draws none.
  final Color? focusColor;

  /// What a mouse over the stepper fills under its halves; null for half
  /// the darkening of a held half, and a transparent color shows none.
  final Color? hoverColor;

  /// The stepper's geometry: its box, its divider and its signs; null leaves it
  /// to the theme, then iOS's ([GlassStepperMetrics.ios]).
  ///
  /// A [builder] lays out by it too.
  ///
  /// Fidelity. Only iOS's metrics are measured; others draw iOS's look
  /// scaled to their box.
  final GlassStepperMetrics? metrics;

  /// Builds the stepper's look in place of the default one; the stepper then
  /// ignores the colors.
  ///
  /// Null leaves it to the theme's builder, then the default look.
  final GlassStepperBuilder? builder;
}

/// An iOS 27 stepper: a capsule of minus and plus halves that step a value
/// between [min] and [max].
///
/// UIKit: `UIStepper`. SwiftUI: `Stepper`. Flutter: none.
///
/// The app holds the value: pass it as [value] and set it again in
/// [onChanged], called with the value one [step] away; a null
/// [onChanged] disables the stepper. A held half repeats. The stepper
/// shows no number, so the app shows [value] beside it;
/// [semanticFormatterCallback] formats the value screen readers announce.
///
/// ```dart
/// GlassStepper(
///   value: copies,
///   min: 1,
///   max: 10,
///   onChanged: (value) => setState(() => copies = value),
/// )
/// ```
///
/// It draws no glass on any renderer, as iOS draws none: a plain capsule
/// that looks the same under the liquid, fake and flat renderers and with
/// no `GlassScope` above.
///
/// Its touch, repeat, keys and semantics are [RawGlassStepper]'s. A
/// disabled stepper looks like an enabled one. Focused from the keyboard
/// it draws Flutter's Cupertino focus ring around its capsule, and a mouse
/// over it darkens the capsule by half the overlay of a held half.
///
/// Fidelity. Measured on an iPhone 16 Pro with iOS 27.0.1: the disabled look,
/// which changes nothing (stepper passport, "Disabled"). The focus ring and the
/// hover response are approximations of the platform, not measured.
///
/// See also:
///
///  * [RawGlassStepper], the core it is built on.
///  * [GlassStepperStyle], its look.
///  * `GlassSlider`, which drags a value instead.
class GlassStepper extends StatelessWidget {
  /// Creates a stepper showing [value] between [min] and [max].
  const GlassStepper({
    required this.value,
    required this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.min = 0,
    this.max = 100,
    this.step = 1,
    this.wraps = false,
    this.autorepeat = true,
    this.style,
    this.decrementIcon,
    this.incrementIcon,
    this.decrementLabel,
    this.incrementLabel,
    this.semanticFormatterCallback,
    this.semanticLabel,
    this.statesController,
    this.focusNode,
    this.autofocus = false,
    super.key,
  }) : onIncrement = null,
       onDecrement = null,
       _custom = false;

  /// Creates a stepper that holds no value and calls [onIncrement] and
  /// [onDecrement] for its halves, as SwiftUI's
  /// `Stepper(onIncrement:onDecrement:)`, for steps through something that
  /// is not a number; see [RawGlassStepper.custom].
  const GlassStepper.custom({
    required this.onIncrement,
    required this.onDecrement,
    this.autorepeat = true,
    this.style,
    this.decrementIcon,
    this.incrementIcon,
    this.decrementLabel,
    this.incrementLabel,
    this.semanticLabel,
    this.statesController,
    this.focusNode,
    this.autofocus = false,
    super.key,
  }) : value = 0,
       onChanged = null,
       onChangeStart = null,
       onChangeEnd = null,
       min = 0,
       max = 0,
       step = 1,
       wraps = false,
       semanticFormatterCallback = null,
       _custom = true;

  /// Called for a step of the plus half of a [GlassStepper.custom].
  ///
  /// See [RawGlassStepper.onIncrement].
  final VoidCallback? onIncrement;

  /// Called for a step of the minus half of a [GlassStepper.custom].
  ///
  /// See [RawGlassStepper.onDecrement].
  final VoidCallback? onDecrement;

  final bool _custom;

  /// The value.
  ///
  /// See [RawGlassStepper.value].
  final double value;

  /// Called with the new value when the user steps; null disables the stepper.
  ///
  /// See [RawGlassStepper.onChanged].
  final ValueChanged<double>? onChanged;

  /// Called with the value when a finger comes down on a half that can step.
  ///
  /// See [RawGlassStepper.onChangeStart].
  final ValueChanged<double>? onChangeStart;

  /// Called with the value the touch left when it lifts from a half.
  ///
  /// See [RawGlassStepper.onChangeEnd].
  final ValueChanged<double>? onChangeEnd;

  /// Whether a step past one limit goes on from the other.
  ///
  /// See [RawGlassStepper.wraps].
  final bool wraps;

  /// Whether a held half repeats.
  ///
  /// See [RawGlassStepper.autorepeat].
  final bool autorepeat;

  /// The lowest value.
  ///
  /// See [RawGlassStepper.min].
  final double min;

  /// The highest value.
  ///
  /// See [RawGlassStepper.max].
  final double max;

  /// How much one step changes the value.
  ///
  /// See [RawGlassStepper.step].
  final double step;

  /// The look, over the theme's and the stepper's defaults.
  final GlassStepperStyle? style;

  /// What the decrement half shows in place of its minus, usually an
  /// [Icon], as UIKit's `setDecrementImage` sets it; it takes the glyph's
  /// color, tertiaryLabel at the limit, and the style's
  /// [GlassStepperMetrics.iconSize], 17 points on iOS.
  ///
  /// Fidelity. The icon size is not measured.
  final Widget? decrementIcon;

  /// What the increment half shows in place of its plus; see
  /// [decrementIcon].
  final Widget? incrementIcon;

  /// What screen readers announce for the minus half.
  ///
  /// See [RawGlassStepper.decrementLabel].
  final String? decrementLabel;

  /// What screen readers announce for the plus half.
  ///
  /// See [RawGlassStepper.incrementLabel].
  final String? incrementLabel;

  /// Formats the value each half announces.
  ///
  /// See [RawGlassStepper.semanticFormatterCallback].
  final String Function(double value)? semanticFormatterCallback;

  /// What accessibility reads for the stepper.
  ///
  /// See [RawGlassStepper.semanticLabel].
  final String? semanticLabel;

  /// Where the stepper publishes its states, or null for its own.
  ///
  /// See [RawGlassStepper.statesController].
  final WidgetStatesController? statesController;

  /// The stepper's focus node, or null for its own.
  ///
  /// See [RawGlassStepper.focusNode].
  final FocusNode? focusNode;

  /// Whether the stepper takes focus when it first appears.
  ///
  /// See [RawGlassStepper.autofocus].
  final bool autofocus;

  /// A style from plain colors and metrics; a null value leaves the field
  /// to the theme, then the default.
  static GlassStepperStyle styleFrom({
    Color? backgroundColor,
    Color? foregroundColor,
    Color? dividerColor,
    Color? focusColor,
    Color? hoverColor,
    GlassStepperMetrics? metrics,
    GlassStepperBuilder? builder,
  }) => GlassStepperStyle(
    backgroundColor: GlassStyle.allOrNull(backgroundColor),
    foregroundColor: GlassStyle.allOrNull(foregroundColor),
    dividerColor: dividerColor,
    focusColor: focusColor,
    hoverColor: hoverColor,
    metrics: metrics,
    builder: builder,
  );

  // The halves' fill (dark mode passport): 0.086 / 0.078, under Increase
  // Contrast 0.40 / 0.2.
  static const _background = GlassDynamicColor.withBrightnessAndContrast(
    color: Color(0x163C3C43),
    darkColor: Color(0x14EBEBF5),
    highContrastColor: Color(0x663C3C43),
    darkHighContrastColor: Color(0x33EBEBF5),
  );

  @override
  Widget build(BuildContext context) {
    final look = (style ?? const GlassStepperStyle()).merge(
      GlassStepperStyle.maybeOf(context),
    );
    GlassStepperBuilder builder() =>
        look.builder ??
        (context, details) => _StepperLook(
          details: details,
          look: look,
          decrementIcon: decrementIcon,
          incrementIcon: incrementIcon,
        );
    if (_custom) {
      return RawGlassStepper.custom(
        onIncrement: onIncrement,
        onDecrement: onDecrement,
        autorepeat: autorepeat,
        decrementLabel: decrementLabel,
        incrementLabel: incrementLabel,
        semanticLabel: semanticLabel,
        statesController: statesController,
        focusNode: focusNode,
        autofocus: autofocus,
        metrics: look.metrics ?? GlassStepperMetrics.ios,
        builder: builder(),
      );
    }
    return RawGlassStepper(
      value: value,
      onChanged: onChanged,
      onChangeStart: onChangeStart,
      onChangeEnd: onChangeEnd,
      min: min,
      max: max,
      step: step,
      wraps: wraps,
      autorepeat: autorepeat,
      decrementLabel: decrementLabel,
      incrementLabel: incrementLabel,
      semanticFormatterCallback: semanticFormatterCallback,
      semanticLabel: semanticLabel,
      statesController: statesController,
      focusNode: focusNode,
      autofocus: autofocus,
      metrics: look.metrics ?? GlassStepperMetrics.ios,
      builder: builder(),
    );
  }
}

class _StepperLook extends StatelessWidget {
  const _StepperLook({
    required this.details,
    required this.look,
    required this.decrementIcon,
    required this.incrementIcon,
  });

  final GlassStepperDetails details;
  final GlassStepperStyle look;
  final Widget? decrementIcon;
  final Widget? incrementIcon;

  @override
  Widget build(BuildContext context) {
    final color = StateColors(context, details.states);
    final foreground = color(
      look.foregroundColor,
      GlassTheme.labelColorOf(context),
    );
    final limit = GlassDynamicColor.resolve(
      GlassTheme.tertiaryLabelColorOf(context),
      context,
    );
    Widget half(GlassStepperHalf side, Widget? icon) {
      final can = side == GlassStepperHalf.decrement
          ? details.canDecrement
          : details.canIncrement;
      return Expanded(
        child: Center(
          child: icon == null
              ? GlassStepperSign(
                  half: side,
                  details: details,
                  color: foreground,
                  limitColor: limit,
                )
              : IconTheme.merge(
                  data: IconThemeData(
                    color: can ? foreground : limit,
                    size: details.metrics.iconSize,
                  ),
                  child: icon,
                ),
        ),
      );
    }

    return GlassStepperPlatter(
      details: details,
      color: color(look.backgroundColor, GlassStepper._background),
      dividerColor: GlassDynamicColor.resolve(
        look.dividerColor ?? GlassColors.tertiaryLabel,
        context,
      ),
      focusColor: look.focusColor,
      hoverColor: look.hoverColor,
      child: Row(
        children: [
          half(GlassStepperHalf.decrement, decrementIcon),
          half(GlassStepperHalf.increment, incrementIcon),
        ],
      ),
    );
  }
}

/// The platter of a glass stepper, a part of its look a raw stepper's builder
/// may keep: a capsule of [color] split by a [dividerColor] line
/// [GlassStepperMetrics.dividerHeight] tall (24 points on iOS), the half a
/// finger holds shaded, with the stepper's focus ring and hover response, and
/// [child], the halves' content, over it.
///
/// It fills the stepper's box. The held half turns black at 8 percent, over the
/// fill in light mode and in place of it in dark.
///
/// Measured on an iPhone 16 Pro (stepper passport, "Device").
///
/// See also:
///
///  * [GlassStepperSign], the signs on it.
///  * [RawGlassStepper], whose builder may keep it.
class GlassStepperPlatter extends StatelessWidget {
  /// Draws the platter of the stepper [details] describes.
  const GlassStepperPlatter({
    required this.details,
    required this.color,
    required this.dividerColor,
    this.focusColor,
    this.hoverColor,
    this.child,
    super.key,
  });

  /// The stepper, as its raw core describes it.
  final GlassStepperDetails details;

  /// The capsule's fill, resolved.
  final Color color;

  /// The divider's color, resolved.
  final Color dividerColor;

  /// The focus ring's color, or null for the renderer's.
  final Color? focusColor;

  /// The hover response's color, or null for the held half's shade.
  final Color? hoverColor;

  /// What the halves show, laid over the platter.
  final Widget? child;

  /// The held half's shade.
  static const pressedShade = Color(0x14000000);

  @override
  Widget build(BuildContext context) {
    final painted = CustomPaint(
      painter: _PlatterPainter(
        pressed: details.pressed,
        direction: Directionality.of(context),
        fill: color,
        divider: dividerColor,
        dividerHeight: details.metrics.dividerHeight,
        replacesFill: GlassTraits.of(context).brightness == Brightness.dark,
      ),
      child: child,
    );
    final listenable = details.statesListenable;
    if (listenable == null) return painted;
    return GlassHighlightPaint.of(
      context,
      states: listenable,
      focusColor: focusColor,
      hoverColor: hoverColor ?? GlassHighlights.hoverFillOf(pressedShade),
      child: painted,
    );
  }
}

class _PlatterPainter extends CustomPainter {
  _PlatterPainter({
    required this.pressed,
    required this.direction,
    required this.fill,
    required this.divider,
    required this.dividerHeight,
    required this.replacesFill,
  });

  final GlassStepperHalf? pressed;
  final TextDirection direction;
  final Color fill;
  final Color divider;
  final double dividerHeight;
  final bool replacesFill;

  @override
  void paint(Canvas canvas, Size size) {
    final halves = {
      for (final side in GlassStepperHalf.values)
        side: side.rectIn(Offset.zero & size, direction),
    };
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(size.height / 2),
      ),
    );
    final paint = Paint();
    paint.color = fill;
    for (final MapEntry(key: side, value: rect) in halves.entries) {
      if (!(replacesFill && pressed == side)) canvas.drawRect(rect, paint);
    }
    if (pressed case final side?) {
      final shade = Paint();
      shade.color = GlassStepperPlatter.pressedShade;
      canvas.drawRect(halves[side]!, shade);
    }
    canvas.restore();
    final line = Paint();
    line.color = divider;
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2),
        width: 1,
        height: dividerHeight,
      ),
      line,
    );
  }

  @override
  bool shouldRepaint(_PlatterPainter oldDelegate) =>
      oldDelegate.pressed != pressed ||
      oldDelegate.direction != direction ||
      oldDelegate.fill != fill ||
      oldDelegate.divider != divider ||
      oldDelegate.dividerHeight != dividerHeight ||
      oldDelegate.replacesFill != replacesFill;
}

/// The sign of one half of a glass stepper, a part of its look a raw
/// stepper's builder may keep: a minus for [GlassStepperHalf.decrement] and
/// a plus for [GlassStepperHalf.increment] in [color], or in [limitColor]
/// and a little longer where the half's step would pass a limit; thicker
/// under Bold Text.
///
/// On iOS its arms are 13.33 points long and 2 thick, 14 at a limit, and under
/// Bold Text 13.67 and 14.33, 2.67 thick; the details'
/// [GlassStepperMetrics.signLength] and [GlassStepperMetrics.signThickness]
/// scale them.
///
/// Measured on the iOS 27.2 simulator (stepper passport, "Recheck").
///
/// See also:
///
///  * [GlassStepperPlatter], the platter under it.
///  * [RawGlassStepper], whose builder may keep it.
class GlassStepperSign extends StatelessWidget {
  /// Draws the sign of [half] of the stepper [details] describes.
  const GlassStepperSign({
    required this.half,
    required this.details,
    required this.color,
    required this.limitColor,
    super.key,
  });

  /// The half whose sign this is.
  final GlassStepperHalf half;

  /// The stepper, as its raw core describes it.
  final GlassStepperDetails details;

  /// The sign's color, resolved.
  final Color color;

  /// The sign's color where the step would pass a limit, resolved.
  final Color limitColor;

  @override
  Widget build(BuildContext context) {
    final can = half == GlassStepperHalf.decrement
        ? details.canDecrement
        : details.canIncrement;
    final metrics = details.metrics;
    final lengthScale = metrics.signLength / GlassStepperMetrics.ios.signLength;
    return CustomPaint(
      size: Size.square(15 * lengthScale),
      painter: _SignPainter(
        plus: half == GlassStepperHalf.increment,
        atLimit: !can,
        bold: GlassTraits.of(context).boldText,
        color: can ? color : limitColor,
        lengthScale: lengthScale,
        thicknessScale:
            metrics.signThickness / GlassStepperMetrics.ios.signThickness,
      ),
    );
  }
}

class _SignPainter extends CustomPainter {
  _SignPainter({
    required this.plus,
    required this.atLimit,
    required this.bold,
    required this.color,
    required this.lengthScale,
    required this.thicknessScale,
  });

  final bool plus;
  final bool atLimit;
  final bool bold;
  final Color color;
  final double lengthScale;
  final double thicknessScale;

  @override
  void paint(Canvas canvas, Size size) {
    final thickness = (bold ? 2.67 : 2.0) * thicknessScale;
    final length =
        switch ((bold, atLimit)) {
          (false, false) => 13.33,
          (false, true) => 14.0,
          (true, false) => 13.67,
          (true, true) => 14.33,
        } *
        lengthScale;
    final arm = (length - thickness) / 2;
    final center = size.center(Offset.zero);
    final glyph = Paint();
    glyph.strokeWidth = thickness;
    glyph.strokeCap = StrokeCap.round;
    glyph.color = color;
    canvas.drawLine(center.translate(-arm, 0), center.translate(arm, 0), glyph);
    if (plus) {
      canvas.drawLine(
        center.translate(0, -arm),
        center.translate(0, arm),
        glyph,
      );
    }
  }

  @override
  bool shouldRepaint(_SignPainter oldDelegate) =>
      oldDelegate.plus != plus ||
      oldDelegate.atLimit != atLimit ||
      oldDelegate.bold != bold ||
      oldDelegate.color != color ||
      oldDelegate.lengthScale != lengthScale ||
      oldDelegate.thicknessScale != thicknessScale;
}
