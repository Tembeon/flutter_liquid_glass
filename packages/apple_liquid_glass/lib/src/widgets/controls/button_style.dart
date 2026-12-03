import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/widgets/controls/button.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';

part 'package:apple_liquid_glass/src/widgets/controls/button_style.style.g.dart';

/// The look of a [GlassButton], like Flutter's `ButtonStyle`.
///
/// Every field but [builder] is resolved against the button's states. A
/// button looks a field up in its own style, then in the theme's, then in
/// its defaults, state by state: a property that gives null for a state
/// leaves that state to the next one, and `WidgetStatePropertyAll(null)`
/// hands every state on. [merge] combines two styles the same way.
///
/// See also:
///
///  * [GlassButton], the button it styles.
///  * [GlassProminentButtonStyle] and [GlassPlainButtonStyle], which a theme
///    keeps for the other kinds.
///  * `ButtonStyle`, Flutter's style of the same shape.
@immutable
class GlassButtonStyle extends GlassStyle<GlassButtonStyle>
    with _$GlassButtonStyle {
  /// Creates a style.
  const GlassButtonStyle({
    this.backgroundColor,
    this.foregroundColor,
    this.iconColor,
    this.textStyle,
    this.padding,
    this.minimumSize,
    this.iconSize,
    this.shape,
    this.focusColor,
    this.hoverColor,
    this.builder,
  });

  /// The theme's [GlassButtonStyle] at [context], or null without one: the
  /// look between a widget's own style and its defaults.
  static GlassButtonStyle? maybeOf(BuildContext context) =>
      GlassTheme.styleOf<GlassButtonStyle>(context);

  /// The tint of the glass; an untinted button's resolves to null.
  final WidgetStateProperty<Color?>? backgroundColor;

  /// The color of the label's text, and of its icons without [iconColor].
  final WidgetStateProperty<Color?>? foregroundColor;

  /// The color of the label's icons.
  final WidgetStateProperty<Color?>? iconColor;

  /// The style of the label's text; its color comes from [foregroundColor].
  final WidgetStateProperty<TextStyle?>? textStyle;

  /// The space around the label.
  final WidgetStateProperty<EdgeInsetsGeometry?>? padding;

  /// The smallest size of the button.
  final WidgetStateProperty<Size?>? minimumSize;

  /// The size of the label's icons.
  final WidgetStateProperty<double?>? iconSize;

  /// The outline of the button's glass, or of its fill, as UIKit's
  /// `cornerStyle` and SwiftUI's `buttonBorderShape` set it; null keeps a glass
  /// button's capsule and a gray, tinted or filled button's dynamic corner.
  ///
  /// A plain button draws no body, so it shapes only its hover fill and focus
  /// ring with it.
  ///
  /// UIKit resolves its corner styles from the button's height: `capsule` is
  /// half of it, `large` a quarter, `medium` 0.175 of it and `small` an eighth;
  /// a [LiquidRoundedSuperellipse] of that radius draws each of them.
  ///
  /// Measured on the iOS 27.2 simulator (button passport, "Corner radius").
  final LiquidShape? shape;

  /// The ring around a button focused from the keyboard; null derives it
  /// from the glass's tint as Flutter's Cupertino button does, and a
  /// transparent color draws none.
  final Color? focusColor;

  /// What a mouse over the button adds to its glass; null for a pressed
  /// glass's wash at half strength, and a transparent color shows none.
  final Color? hoverColor;

  /// Builds the button's look in place of the default one; the button then
  /// ignores the other fields.
  ///
  /// Null leaves it to the theme's builder, then the default look.
  final GlassButtonBuilder? builder;
}

/// The look of prominent glass buttons, as a theme keeps it apart from
/// the regular and clear ones' [GlassButtonStyle].
///
/// A theme holds one style per type: put a [GlassButtonStyle] in
/// `GlassThemeData.styles` for `GlassButton` and `GlassButton.clear`, and
/// this one for `GlassButton.prominent` and `GlassButton.prominentClear`.
/// As a button's own `style` it acts as any [GlassButtonStyle].
///
/// See also:
///
///  * [GlassButton.prominent], the button it styles.
///  * [GlassButtonStyle], the style it extends.
class GlassProminentButtonStyle extends GlassButtonStyle
    with _$GlassProminentButtonStyle {
  /// Creates a style.
  const GlassProminentButtonStyle({
    super.backgroundColor,
    super.foregroundColor,
    super.iconColor,
    super.textStyle,
    super.padding,
    super.minimumSize,
    super.iconSize,
    super.shape,
    super.focusColor,
    super.hoverColor,
    super.builder,
  });

  /// A prominent style with the fields of [style], as from
  /// [GlassButton.styleFrom].
  factory GlassProminentButtonStyle.from(GlassButtonStyle style) =>
      GlassProminentButtonStyle(
        backgroundColor: style.backgroundColor,
        foregroundColor: style.foregroundColor,
        iconColor: style.iconColor,
        textStyle: style.textStyle,
        padding: style.padding,
        minimumSize: style.minimumSize,
        iconSize: style.iconSize,
        shape: style.shape,
        focusColor: style.focusColor,
        hoverColor: style.hoverColor,
        builder: style.builder,
      );

  /// The theme's [GlassProminentButtonStyle] at [context], or null without
  /// one: the look between a prominent button's own style and its
  /// defaults.
  static GlassButtonStyle? maybeOf(BuildContext context) =>
      GlassTheme.styleOf<GlassButtonStyle>(context, GlassProminentButtonStyle);

  @override
  Object get type => GlassProminentButtonStyle;
}

/// The look of plain buttons, as a theme keeps it apart from the glass
/// buttons' [GlassButtonStyle].
///
/// A theme holds one style per type: put this one in
/// `GlassThemeData.styles` for `GlassButton.plain`. As a button's own
/// `style` it acts as any [GlassButtonStyle]; a plain button draws no
/// background, so it does not use [backgroundColor].
///
/// See also:
///
///  * [GlassButton.plain], a button it styles.
///  * [GlassButtonStyle], the style it extends.
class GlassPlainButtonStyle extends GlassButtonStyle
    with _$GlassPlainButtonStyle {
  /// Creates a style.
  const GlassPlainButtonStyle({
    super.backgroundColor,
    super.foregroundColor,
    super.iconColor,
    super.textStyle,
    super.padding,
    super.minimumSize,
    super.iconSize,
    super.shape,
    super.focusColor,
    super.hoverColor,
    super.builder,
  });

  /// A plain style with the fields of [style], as from
  /// [GlassButton.styleFrom].
  factory GlassPlainButtonStyle.from(GlassButtonStyle style) =>
      GlassPlainButtonStyle(
        backgroundColor: style.backgroundColor,
        foregroundColor: style.foregroundColor,
        iconColor: style.iconColor,
        textStyle: style.textStyle,
        padding: style.padding,
        minimumSize: style.minimumSize,
        iconSize: style.iconSize,
        shape: style.shape,
        focusColor: style.focusColor,
        hoverColor: style.hoverColor,
        builder: style.builder,
      );

  /// The theme's [GlassPlainButtonStyle] at [context], or null without
  /// one: the look between a plain button's own style and its defaults.
  static GlassButtonStyle? maybeOf(BuildContext context) =>
      GlassTheme.styleOf<GlassButtonStyle>(context, GlassPlainButtonStyle);

  @override
  Object get type => GlassPlainButtonStyle;
}
