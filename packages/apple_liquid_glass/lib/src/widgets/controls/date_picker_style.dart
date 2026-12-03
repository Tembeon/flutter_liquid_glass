import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/src/widgets/controls/date_picker.dart';
import 'package:apple_liquid_glass/src/widgets/controls/wheel_look.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/widgets/controls/date_picker_style.style.g.dart';

/// The look of a [GlassDatePicker], a [GlassTimePicker] and of the compact
/// picker's labels and wheels; a null field leaves it to the theme's style,
/// then the default, which follows the brightness and Increase Contrast.
///
/// Fidelity. Measured on the iOS 27.2 simulator: the default colors and text
/// sizes of the calendar and the labels (calendar passport, "Geometry" and
/// "Selection and today"; date picker passport, "Recheck").
///
/// See also:
///
///  * [GlassDatePicker] and [GlassTimePicker], which it styles.
///  * `GlassCompactDatePicker`, whose labels and wheels it styles too.
@immutable
class GlassDatePickerStyle extends GlassStyle<GlassDatePickerStyle>
    with _$GlassDatePickerStyle {
  /// Creates a style.
  const GlassDatePickerStyle({
    this.accentColor,
    this.labelColor,
    this.labelFillColor,
    this.weekdayColor,
    this.todayFillColor,
    this.selectedDayTextColor,
    this.unavailableDayTextColor,
    this.wheelBandColor,
    this.focusColor,
    this.hoverColor,
    this.titleTextStyle,
    this.weekdayTextStyle,
    this.dayTextStyle,
    this.selectedDayTextStyle,
    this.labelTextStyle,
    this.wheelTextStyle,
  });

  /// [style] over the theme's style over the measured defaults at
  /// [context], with every color but [focusColor] and [hoverColor] and
  /// every text style set.
  ///
  /// The defaults follow the ambient brightness and Increase Contrast; an
  /// accent without a [todayFillColor] of its own lends the today fill its
  /// color at the default's opacity. Dynamic colors resolve at [context];
  /// the text styles are merged, and each part resolves its own with
  /// [GlassTextScale.resolve] at the scale it draws at.
  factory GlassDatePickerStyle.resolve(
    BuildContext context,
    GlassDatePickerStyle? style,
  ) {
    final look = (style ?? const GlassDatePickerStyle()).merge(
      maybeOf(context),
    );
    Color? resolved(Color? color) =>
        GlassDynamicColor.maybeResolve(color, context);
    Color system(GlassDynamicColor color) =>
        Color(GlassDynamicColor.resolve(color, context).toARGB32());
    final accent = Color(
      GlassTheme.tintOf(context, look.accentColor).toARGB32(),
    );
    final labelColor = resolved(look.labelColor) ?? system(GlassColors.label);
    final weekdayColor =
        resolved(look.weekdayColor) ?? system(GlassColors.secondaryLabel);
    final fill = system(GlassColors.tertiarySystemFill);
    return GlassDatePickerStyle(
      labelFillColor: resolved(look.labelFillColor) ?? fill,
      labelColor: labelColor,
      accentColor: accent,
      weekdayColor: weekdayColor,
      todayFillColor:
          resolved(look.todayFillColor) ??
          accent.withValues(alpha: _todayFillAlpha),
      selectedDayTextColor:
          resolved(look.selectedDayTextColor) ??
          GlassTheme.contentColorOf(context)(labelColor),
      unavailableDayTextColor:
          resolved(look.unavailableDayTextColor) ??
          GlassDynamicColor.resolve(GlassColors.quaternaryLabel, context),
      wheelBandColor: resolved(look.wheelBandColor) ?? fill,
      focusColor: resolved(look.focusColor),
      hoverColor: resolved(look.hoverColor),
      titleTextStyle: _title.merge(look.titleTextStyle),
      weekdayTextStyle: _weekday
          .copyWith(color: weekdayColor)
          .merge(look.weekdayTextStyle),
      dayTextStyle: _day.merge(look.dayTextStyle),
      selectedDayTextStyle: _daySelected.merge(look.selectedDayTextStyle),
      labelTextStyle: _compact.merge(look.labelTextStyle),
      wheelTextStyle: TextStyle(
        fontSize: WheelLook.titleSize,
        color: labelColor,
      ).merge(look.wheelTextStyle),
    );
  }

  /// The theme's [GlassDatePickerStyle] at [context], or null without one: the
  /// look between a widget's own style and its defaults.
  static GlassDatePickerStyle? maybeOf(BuildContext context) =>
      GlassTheme.styleOf<GlassDatePickerStyle>(context);

  /// The accent: the text of an open label, the month title's chevron,
  /// today's number and, when today is the chosen day, its disc, with the
  /// number on it in the color that reads on it
  /// ([GlassThemeData.primaryContrastingColor]); the theme's primary color,
  /// then systemBlue, by default.
  final Color? accentColor;

  /// The text of a compact label, the month title, a day, the month
  /// chevrons, the wheels' rows and the disc behind the chosen day when it
  /// is not today; label by default.
  final Color? labelColor;

  /// The fill of a compact label; tertiarySystemFill by default.
  final Color? labelFillColor;

  /// The weekday initials; secondaryLabel by default.
  final Color? weekdayColor;

  /// The fill behind today when it is not selected; the accent at the
  /// default's opacity by default.
  final Color? todayFillColor;

  /// The chosen day's number on its [labelColor] disc; by default white,
  /// or black on a [labelColor] too light for white, which is the opposite
  /// of label, and the theme's [GlassThemeData.primaryContrastingColor] on
  /// its accent.
  final Color? selectedDayTextColor;

  /// The number of a day the picker does not offer, drawn with no disc, so that
  /// neither today's nor the chosen day's shows on it; quaternaryLabel by
  /// default, as UIKit draws a day its delegate cannot select.
  ///
  /// From UIKit's code (calendar passport, "Decorations, multi-date selection
  /// and unselectable days").
  final Color? unavailableDayTextColor;

  /// The band behind the wheels' selected row; tertiarySystemFill by
  /// default.
  final Color? wheelBandColor;

  /// The keyboard focus ring of a part; by default the ring Flutter's
  /// Cupertino controls derive from the accent.
  final Color? focusColor;

  /// What a part adds under the pointer; by default the wash of a glass
  /// body.
  final Color? hoverColor;

  /// The month title, over the default 17 points, semibold.
  final TextStyle? titleTextStyle;

  /// The weekday initials, over the default 13 points, semibold, in
  /// [weekdayColor].
  final TextStyle? weekdayTextStyle;

  /// A day's number, over the default 20 points.
  ///
  /// The calendar draws it in the color the day's state gives.
  final TextStyle? dayTextStyle;

  /// The chosen day's number, over the default 20 points, semibold.
  final TextStyle? selectedDayTextStyle;

  /// A compact label, over the default 17 points.
  ///
  /// The label draws it in [labelColor], or the accent while it is open.
  final TextStyle? labelTextStyle;

  /// A row of a wheel, over the default 21 points in [labelColor].
  final TextStyle? wheelTextStyle;

  // UIKit's fonts for the date picker.
  static const _title = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    height: 1.2,
  );
  static const _weekday = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 15.67 / 13,
  );
  static const _day = TextStyle(fontSize: 20, height: 1.2);
  static const _daySelected = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    height: 1.2,
  );
  static const _compact = TextStyle(fontSize: 17, height: 20.33 / 17);

  // Today's disc: the accent at 12 percent (calendar passport).
  static const double _todayFillAlpha = 0x1F / 255;
}

/// Package-internal members of [GlassDatePickerStyle].
@internal
extension GlassDatePickerStyleInternal on GlassDatePickerStyle {
  /// The colors a resolved look's parts show the keyboard focus and the
  /// pointer over them in at [context].
  GlassHighlightLook highlightsAt(BuildContext context) =>
      GlassHighlightLook.of(
        context,
        focusColor: focusColor,
        hoverColor: hoverColor,
        base: accentColor,
      );
}

/// The pickers' text: 17 points in the label color.
@internal
extension GlassDatePickerLabel on GlassDatePickerStyle {
  /// The style of the pickers' text at [scale].
  TextStyle labelStyle(GlassTextScale scale) =>
      scale.resolve(TextStyle(fontSize: 17, color: labelColor));
}
