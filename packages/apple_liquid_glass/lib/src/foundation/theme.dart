import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/ambient.dart';
import 'package:apple_liquid_glass/src/foundation/colors.dart';
import 'package:apple_liquid_glass/src/foundation/seed.dart';
import 'package:apple_liquid_glass/src/foundation/tint_adjustment.dart';
import 'package:apple_liquid_glass/src/foundation/traits.dart';
import 'package:apple_liquid_glass/src/foundation/typography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/foundation/theme.style.g.dart';

/// The app's overrides of the iOS semantic colors.
///
/// Flutter: `ColorScheme`, as overrides: a null field keeps the native
/// color, and an app-wide color never replaces a look a control has of its
/// own (a prominent button's label is not [label] but the color that reads
/// on its tint, [GlassThemeData.primaryContrastingColor]).
///
/// See also:
///
///  * [GlassThemeData.colorScheme], where a theme holds it.
///  * [GlassColors], the native colors it overrides.
@immutable
final class const GlassColorScheme({
  /// Primary text, in place of [GlassColors.label].
  final Color? label,

  /// Secondary text, in place of [GlassColors.secondaryLabel].
  final Color? secondaryLabel,

  /// Tertiary text and disabled labels, in place of
  /// [GlassColors.tertiaryLabel].
  final Color? tertiaryLabel,

  /// Quaternary text, in place of [GlassColors.quaternaryLabel].
  final Color? quaternaryLabel,

  /// What deletes or went wrong, in place of [GlassColors.systemRed]: a
  /// destructive action of an alert, a menu or a swiped row, a destructive row
  /// of a list, the minus of one in editing and a text field's error.
  ///
  /// Text on a fill of it is white, or black on one too light for white, by
  /// the rule of [GlassThemeData.primaryContrastingColor]. A badge keeps its
  /// red: it says that something is new.
  final Color? destructive,

  /// The page under everything, in place of [GlassColors.systemBackground],
  /// and of [GlassColors.systemGroupedBackground] behind a grouped list: the
  /// ground of pages, tabs and full-screen presentations, the rows of a plain
  /// list, and what a sheet docks into.
  ///
  /// A page's or a sheet's own `backgroundColor` wins over it, except for
  /// [GlassColors.systemGroupedBackground], which gives way. The cards of a
  /// grouped list keep their own fill, `GlassListStyle.backgroundColor`.
  final Color? background,

  /// What lies over the page behind a sheet, an alert, an action sheet, a
  /// context menu's preview, a page that zooms out of its source and a sidebar
  /// over its content, at its full strength, alpha included; black at the
  /// opacity each has on iOS where it is null ([GlassColors.dimmingOpacityOf]
  /// for the first four, 0.15 and 0.2 for the other two).
  ///
  /// ```dart
  /// const GlassColorScheme(dimming: Color(0x66201040))
  /// ```
  ///
  /// A presentation's own color wins over it, such as
  /// `GlassSheetStyle.dimmingColor`. A popover and a button's menu dim nothing
  /// by default and keep to it.
  final Color? dimming,
}) with Diagnosticable, _$GlassColorScheme {
  /// Creates a scheme; every field defaults to the native color.
  this;

  /// The scheme between [a] and [b] at [t]; equal ends give [a] back.
  static GlassColorScheme? lerp(
    GlassColorScheme? a,
    GlassColorScheme? b,
    double t,
  ) => _$lerpGlassColorScheme(a, b, t);
}

/// The colors at a place: a [GlassColorScheme] over the native colors,
/// every one set and resolved for the traits there.
///
/// [GlassTheme.colorsOf] gives it. Fills and separators are not
/// in it: a component exposes them in its style, as UIKit gives an app no
/// re-theme of them either.
@immutable
final class const GlassResolvedColorScheme({
  /// Primary text: [GlassColorScheme.label], else [GlassColors.label].
  required final Color label,

  /// Secondary text: [GlassColorScheme.secondaryLabel], else
  /// [GlassColors.secondaryLabel].
  required final Color secondaryLabel,

  /// Tertiary text and disabled labels: [GlassColorScheme.tertiaryLabel],
  /// else [GlassColors.tertiaryLabel].
  required final Color tertiaryLabel,

  /// Quaternary text: [GlassColorScheme.quaternaryLabel], else
  /// [GlassColors.quaternaryLabel].
  required final Color quaternaryLabel,

  /// What deletes or went wrong: [GlassColorScheme.destructive], else
  /// [GlassColors.systemRed].
  final Color destructive = GlassColors.systemRed,

  /// The page under everything: [GlassColorScheme.background], else
  /// [GlassColors.systemBackground]. A grouped list's page is
  /// [GlassColors.systemGroupedBackground] where the app sets none.
  final Color background = GlassColors.systemBackground,

  /// The dim over the page under a presentation at its full strength, alpha
  /// included: [GlassColorScheme.dimming], else black at
  /// [GlassColors.dimmingOpacityOf].
  final Color dimming = const Color(0x33000000),
}) with Diagnosticable {
  /// Creates the colors of a place.
  this;

  @override
  bool operator ==(Object other) =>
      other is GlassResolvedColorScheme &&
      other.label == label &&
      other.secondaryLabel == secondaryLabel &&
      other.tertiaryLabel == tertiaryLabel &&
      other.quaternaryLabel == quaternaryLabel &&
      other.destructive == destructive &&
      other.background == background &&
      other.dimming == dimming;

  @override
  int get hashCode => Object.hash(
    label,
    secondaryLabel,
    tertiaryLabel,
    quaternaryLabel,
    destructive,
    background,
    dimming,
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(ColorProperty('label', label))
      ..add(ColorProperty('secondaryLabel', secondaryLabel))
      ..add(ColorProperty('tertiaryLabel', tertiaryLabel))
      ..add(ColorProperty('quaternaryLabel', quaternaryLabel))
      ..add(ColorProperty('destructive', destructive))
      ..add(ColorProperty('background', background))
      ..add(ColorProperty('dimming', dimming));
  }
}

/// The look of one component, kept in a [GlassThemeData] under its type [T].
///
/// Flutter: `ThemeExtension`. Each component's style class extends it, so
/// the theme holds a style it knows nothing about, finds it by type, layers
/// a nested theme's over the enclosing one with [merge] and moves between
/// two themes with [lerp]. A widget that reads one style through
/// [GlassTheme.styleOf] rebuilds only when that style changes, and
/// [GlassTheme.resolveStyle] gives a component its look: its own style over
/// the theme's over its defaults.
///
/// A style compares equal to another with equal fields, and a closure such
/// as a builder compares by identity: a theme holding one is built once, as
/// a constant or in a `State`, not in `build`, or each build reads as a
/// change of the style.
///
/// An app's own style, kept in the theme beside the package's:
///
/// ```dart
/// @immutable
/// final class TagStyle extends GlassStyle<TagStyle> {
///   const TagStyle({this.color, this.radius});
///
///   final Color? color;
///   final double? radius;
///
///   @override
///   TagStyle merge(TagStyle? other) => TagStyle(
///     color: color ?? other?.color,
///     radius: radius ?? other?.radius,
///   );
///
///   @override
///   TagStyle lerp(TagStyle? other, double t) {
///     if (other == null || this == other) return this;
///     return TagStyle(
///       color: GlassDynamicColor.lerp(color, other.color, t),
///       radius: GlassStyle.lerpNullable(lerpDouble)(radius, other.radius, t),
///     );
///   }
///
///   @override
///   bool operator ==(Object other) =>
///       other is TagStyle && other.color == color && other.radius == radius;
///
///   @override
///   int get hashCode => Object.hash(color, radius);
/// }
///
/// const theme = GlassThemeData(
///   styles: [TagStyle(color: GlassColors.systemRed, radius: 9)],
/// );
///
/// // Where a tag builds:
/// final style = GlassTheme.styleOf<TagStyle>(context);
/// ```
///
/// See also:
///
///  * [GlassThemeData.styles], where a theme keeps styles.
///  * [GlassTheme.styleOf], which reads one and rebuilds when it changes.
@immutable
abstract base class const GlassStyle<T extends Object>() with Diagnosticable {
  /// Creates a style.
  this;

  Type get _type => T;

  /// This style over [other]: what this style leaves null comes from [other].
  ///
  /// A state property takes [other]'s value in the states it resolves to null,
  /// and a text style or a nested style merges attribute by attribute.
  T merge(T? other);

  /// The style between this one and [other] at [t]; this style itself
  /// when [other] is null or equal to it, as `ThemeExtension.lerp` gives
  /// back a style the other theme lacks.
  ///
  /// Colors lerp as dynamic colors and state properties state by state. A
  /// value that does not lerp, such as a builder, jumps at the middle, and
  /// so does a field null at one end, since a null falls through to what
  /// lies under it. Giving back an equal end unchanged keeps the readers of
  /// a style the spring of a theme change does not touch from rebuilding.
  T lerp(T? other, double t);

  /// [value] in every state, or null when [value] is null.
  ///
  /// Flutter: `ButtonStyleButton.allOrNull`. A style author's `styleFrom`
  /// uses it to turn a plain value into the state property a style field
  /// holds.
  static WidgetStateProperty<T?>? allOrNull<T>(T? value) =>
      value == null ? null : WidgetStatePropertyAll<T?>(value);

  /// [disabled] under [WidgetState.disabled] and [enabled] in every other
  /// state, or null when both are null.
  ///
  /// Flutter: `ButtonStyleButton.defaultColor`. A style author's
  /// `styleFrom` uses it for a value with a disabled form.
  static WidgetStateProperty<T?>? enabledOrDisabled<T>(
    T? enabled,
    T? disabled,
  ) => enabled == null && disabled == null
      ? null
      : WidgetStateMapper<T?>({
          WidgetState.disabled: disabled,
          WidgetState.any: enabled,
        });

  /// [first] over [second], state by state: a state [first] resolves to
  /// null takes [second]'s value, and a state both resolve takes [merge] of
  /// the two where it is given, else [first]'s.
  ///
  /// A style's `merge` uses it for every state property field, so that a
  /// nested theme layers over the enclosing one the way the package's own
  /// styles do; a text style merges attribute by attribute
  /// ([mergeTextStyles]), as a text style field outside states does. A null
  /// side yields the other.
  static WidgetStateProperty<T?>? mergeStates<T>(
    WidgetStateProperty<T?>? first,
    WidgetStateProperty<T?>? second, {
    T Function(T over, T under)? merge,
  }) {
    if (first == null) return second;
    if (second == null) return first;
    return _MergedStates<T>(first, second, merge);
  }

  /// [over]'s attributes over [under]'s: how [mergeStates] merges text
  /// styles.
  static TextStyle mergeTextStyles(TextStyle over, TextStyle under) =>
      under.merge(over);

  /// The lerp of a text style field at [t], attribute by attribute: colors
  /// lerp as dynamic colors, numbers and weights as numbers, and an attribute
  /// null at one end, or one that does not lerp, jumps at the middle, as the
  /// style does where one end is null.
  ///
  /// `TextStyle.lerp` instead reads a dynamic color before it is resolved,
  /// which throws, and fades a color only one end sets out to nothing.
  static TextStyle? lerpTextStyle(TextStyle? a, TextStyle? b, double t) {
    if (a == b) return a;
    final near = t < 0.5 ? a : b;
    if (a == null || b == null) return near;
    double? number(double? a, double? b) => lerpNullable(lerpDouble)(a, b, t);
    Color? color(Color? a, Color? b) => GlassDynamicColor.lerp(a, b, t);
    return TextStyle(
      inherit: near!.inherit,
      color: near.foreground == null ? color(a.color, b.color) : null,
      backgroundColor: near.background == null
          ? color(a.backgroundColor, b.backgroundColor)
          : null,
      fontSize: number(a.fontSize, b.fontSize),
      fontWeight: lerpNullable(FontWeight.lerp)(a.fontWeight, b.fontWeight, t),
      fontStyle: near.fontStyle,
      letterSpacing: number(a.letterSpacing, b.letterSpacing),
      wordSpacing: number(a.wordSpacing, b.wordSpacing),
      textBaseline: near.textBaseline,
      height: number(a.height, b.height),
      leadingDistribution: near.leadingDistribution,
      locale: near.locale,
      foreground: near.foreground,
      background: near.background,
      shadows: lerpNullable(Shadow.lerpList)(a.shadows, b.shadows, t),
      fontFeatures: near.fontFeatures,
      fontVariations: lerpNullable(lerpFontVariations)(
        a.fontVariations,
        b.fontVariations,
        t,
      ),
      decoration: near.decoration,
      decorationColor: color(a.decorationColor, b.decorationColor),
      decorationStyle: near.decorationStyle,
      decorationThickness: number(a.decorationThickness, b.decorationThickness),
      fontFamily: near.fontFamily,
      fontFamilyFallback: near.fontFamilyFallback,
      overflow: near.overflow,
    );
  }

  /// The lerp of a shape field at [t]: [a] and [b] lerp when they lerp
  /// into a shape of their type, and jump at the middle otherwise or when
  /// one of them is null.
  static T? lerpShape<T extends ShapeBorder>(T? a, T? b, double t) {
    if (a == null || b == null) return t < 0.5 ? a : b;
    final shape = ShapeBorder.lerp(a, b, t);
    return shape is T ? shape : (t < 0.5 ? a : b);
  }

  /// The lerp of a field holding another style at [t]: [a] and [b] lerp by
  /// their own [GlassStyle.lerp], and a null end jumps at the middle.
  static T? lerpStyle<T extends GlassStyle<T>>(T? a, T? b, double t) =>
      a == null || b == null ? (t < 0.5 ? a : b) : a.lerp(b, t);

  /// [lerp] with a null end jumping to the other end at the middle.
  ///
  /// In a style a null value falls through to what lies under it, so it
  /// does not fade; a style's `lerp` wraps each field's own lerp with it.
  static T? Function(T?, T?, double) lerpNullable<T>(
    T? Function(T?, T?, double) lerp,
  ) =>
      (a, b, t) => a == null || b == null ? (t < 0.5 ? a : b) : lerp(a, b, t);
}

@immutable
final class const _MergedStates<T>(
  final WidgetStateProperty<T?> first,
  final WidgetStateProperty<T?> second,
  final T Function(T over, T under)? merge,
) implements WidgetStateProperty<T?> {
  @override
  T? resolve(Set<WidgetState> states) {
    final over = first.resolve(states);
    if (over == null) return second.resolve(states);
    final merge = this.merge;
    if (merge == null) return over;
    final under = second.resolve(states);
    return under == null ? over : merge(over, under);
  }

  @override
  bool operator ==(Object other) =>
      other is _MergedStates<T> &&
      other.first == first &&
      other.second == second &&
      other.merge == merge;

  @override
  int get hashCode => Object.hash(first, second, merge);
}

/// The look of the glass widgets below a [GlassTheme].
///
/// Every field is an override: null keeps the enclosing theme's value, and
/// at the root the native one. A nested theme merges into the enclosing
/// one field by field, and style by style.
///
/// The theme names no component: the look of each one is a [GlassStyle] in
/// [styles], which the component looks up by type.
///
/// Two themes compare equal when their fields and the style each keeps
/// under a type are equal, in whatever order [styles] lists them.
///
/// See also:
///
///  * [GlassTheme], which applies a theme to a subtree.
///  * `GlassScope`, an app's root, which also animates a theme change.
///  * [GlassStyle], the look of one component.
@immutable
final class const GlassThemeData({
  /// The accent, UIKit's `tintColor`; [GlassColors.systemBlue] when null.
  final Color? primaryColor,

  /// The text and glyphs on a fill of [primaryColor] (Flutter:
  /// `CupertinoThemeData.primaryContrastingColor`, `ColorScheme.onPrimary`),
  /// such as a prominent button's label, the selected row of a tab sidebar,
  /// a prominent bar item, an alert's default action and a calendar's
  /// chosen day when it is today.
  ///
  /// Null draws white, or black on a fill too light for white, by UIKit's
  /// measured rule for a prominent glass button's title: black once the
  /// fill's luma passes a threshold, a lower one under Increase Contrast.
  /// Content on any other fill keeps that rule, and a component's own
  /// foreground color wins over both. A filled button without glass keeps
  /// white on every fill, as UIKit's, but under Increase Contrast.
  final Color? primaryContrastingColor,

  /// The font of every label, or null for the system font.
  final String? fontFamily,

  /// The app's text styles, one per [GlassTextRole].
  final GlassTextTheme? textTheme,

  /// The app's semantic colors.
  final GlassColorScheme? colorScheme,

  /// The looks of the components, one per style type; of two with one
  /// type, the later wins.
  final List<GlassStyle<Object>> styles = const [],

  /// The app's named looks, each a list of styles as [styles] is: a danger
  /// that a button and a list row wear alike, a quiet row, a second card.
  ///
  /// SwiftUI: a `ButtonStyle` of the app's, `.buttonStyle(.danger)`. A
  /// component wears one as its own style, over the theme's style of its
  /// type ([GlassTheme.variantOf]):
  ///
  /// ```dart
  /// enum Look { danger, quiet }
  ///
  /// final theme = GlassThemeData(
  ///   variants: {
  ///     Look.danger: [
  ///       GlassButton.styleFrom(
  ///         backgroundColor: GlassColors.systemRed,
  ///         foregroundColor: const Color(0xFFFFFFFF),
  ///       ),
  ///       GlassListSection.styleFrom(foregroundColor: GlassColors.systemRed),
  ///     ],
  ///   },
  /// );
  ///
  /// Widget deleteButton(BuildContext context) => GlassButton.filled(
  ///   style: GlassTheme.variantOf(context, Look.danger),
  ///   onPressed: () {},
  ///   child: const Text('Delete'),
  /// );
  /// ```
  ///
  /// The name is any value with an `==` of its own; an enum of the app's
  /// catches a misspelt one.
  final Map<Object, List<GlassStyle<Object>>> variants = const {},
}) with Diagnosticable {
  /// Creates a theme.
  this;

  /// A theme in a brand's colors, worked out from [seedColor]: the accent,
  /// the text on it, the text colors and the page, each in light, in dark and
  /// for Increase Contrast.
  ///
  /// Flutter: `ColorScheme.fromSeed`. The accent is [seedColor] itself where it
  /// reads, and else goes darker in light, lighter in dark, only as far as it
  /// has to, in its own hue. The text and the page carry a trace of
  /// [neutralColor], a brand's second color, or of [seedColor] without one; a
  /// gray gives plain grays. Of a [GlassDynamicColor], such as
  /// [GlassColors.systemGreen], either takes the light one.
  ///
  /// On the page, on a white card and on iOS's dark ones the accent and the
  /// secondary text keep a contrast of 4.5, and of 7 under Increase Contrast;
  /// the label of a tinted button keeps 3. A button filled with the accent has
  /// a white label wherever that keeps 3 too, else a black one, and under
  /// Increase Contrast whichever stands out more. The red stays iOS's.
  ///
  /// ```dart
  /// final brand = GlassThemeData.fromSeed(
  ///   seedColor: const Color(0xFF0E5C4F),
  ///   neutralColor: const Color(0xFFB08D57),
  ///   colorScheme: const GlassColorScheme(
  ///     destructive: GlassDynamicColor.withBrightness(
  ///       color: Color(0xFF9C3B1B),
  ///       darkColor: Color(0xFFFFB59B),
  ///     ),
  ///   ),
  ///   fontFamily: 'Inter',
  /// );
  /// ```
  ///
  /// A color of [colorScheme] replaces the derived one, and with a background
  /// in it the others are worked out for that page. The other
  /// parameters are the theme's own fields. It computes the colors anew each
  /// time: keep the theme in a `final`, not in `build`.
  factory GlassThemeData.fromSeed({
    required Color seedColor,
    Color? neutralColor,
    GlassColorScheme? colorScheme,
    String? fontFamily,
    GlassTextTheme? textTheme,
    List<GlassStyle<Object>> styles = const [],
    Map<Object, List<GlassStyle<Object>>> variants = const {},
  }) {
    final colors = seedColors(
      seedColor,
      neutral: neutralColor ?? seedColor,
      background: colorScheme?.background,
    );
    final derived = GlassColorScheme(
      label: colors.label,
      secondaryLabel: colors.secondaryLabel,
      tertiaryLabel: colors.tertiaryLabel,
      quaternaryLabel: colors.quaternaryLabel,
      background: colors.background,
    );
    return GlassThemeData(
      primaryColor: colors.primary,
      primaryContrastingColor: colors.onPrimary,
      colorScheme: colorScheme?.merge(derived) ?? derived,
      fontFamily: fontFamily,
      textTheme: textTheme,
      styles: styles,
      variants: variants,
    );
  }

  /// The theme between [a] and [b] at [t]: colors and styles interpolate;
  /// the font takes [b]'s at once, and a style only one of the
  /// two has switches at the middle. Equal ends give [a] back, and so does
  /// each color, scheme and style the two share, so a reader of what does
  /// not change sees an equal value on every frame of a spring.
  static GlassThemeData lerp(GlassThemeData a, GlassThemeData b, double t) =>
      _lerpTheme(a, b, t);

  /// The style of type [T] in [styles], or null when there is none.
  ///
  /// Flutter: `ThemeData.extension`.
  T? style<T extends GlassStyle<Object>>() => _style(T) as T?;

  /// The style of type [T] of the look [name] in [variants], or null when
  /// there is none.
  T? variant<T extends GlassStyle<Object>>(Object name) =>
      _variant(name, T) as T?;

  GlassStyle<Object>? _style(Type type) => _lastOf(styles, type);

  GlassStyle<Object>? _variant(Object name, Type type) =>
      _lastOf(variants[name] ?? const [], type);

  static GlassStyle<Object>? _lastOf(
    List<GlassStyle<Object>> styles,
    Type type,
  ) {
    for (final style in styles.reversed) {
      if (style._type == type) return style;
    }
    return null;
  }

  bool get _setsPlace =>
      fontFamily != null ||
      textTheme?.body != null ||
      textTheme?.base != null ||
      colorScheme?.label != null;

  /// This theme with the fields given replaced.
  GlassThemeData copyWith({
    Color? primaryColor,
    Color? primaryContrastingColor,
    String? fontFamily,
    GlassTextTheme? textTheme,
    GlassColorScheme? colorScheme,
    List<GlassStyle<Object>>? styles,
    Map<Object, List<GlassStyle<Object>>>? variants,
  }) => GlassThemeData(
    primaryColor: primaryColor ?? this.primaryColor,
    primaryContrastingColor:
        primaryContrastingColor ?? this.primaryContrastingColor,
    fontFamily: fontFamily ?? this.fontFamily,
    textTheme: textTheme ?? this.textTheme,
    colorScheme: colorScheme ?? this.colorScheme,
    styles: styles ?? this.styles,
    variants: variants ?? this.variants,
  );

  /// This theme over [other]: what this theme leaves null comes from
  /// [other], the text themes and the schemes merge, and each of this
  /// theme's styles, a named look's too, merges over [other]'s of its type.
  ///
  /// `ButtonStyle.merge`'s direction, the opposite of `TextTheme.merge`'s:
  /// a nested [GlassTheme] lays its data over the enclosing theme's as
  /// `data.merge(enclosing)`.
  GlassThemeData merge(GlassThemeData? other) {
    if (other == null) return this;
    return GlassThemeData(
      primaryColor: primaryColor ?? other.primaryColor,
      primaryContrastingColor:
          primaryContrastingColor ?? other.primaryContrastingColor,
      fontFamily: fontFamily ?? other.fontFamily,
      textTheme: textTheme?.merge(other.textTheme) ?? other.textTheme,
      colorScheme: colorScheme?.merge(other.colorScheme) ?? other.colorScheme,
      styles: _mergeStyles(over: styles, under: other.styles),
      variants: variants.isEmpty
          ? other.variants
          : {
              ...other.variants,
              for (final MapEntry(key: name, value: styles) in variants.entries)
                name: _mergeStyles(
                  over: styles,
                  under: other.variants[name] ?? const [],
                ),
            },
    );
  }

  static List<GlassStyle<Object>> _mergeStyles({
    required List<GlassStyle<Object>> over,
    required List<GlassStyle<Object>> under,
  }) {
    if (over.isEmpty) return under;
    if (under.isEmpty) return over;
    final byType = _byType(under);
    for (final style in over) {
      byType[style._type] =
          style.merge(byType[style._type]) as GlassStyle<Object>;
    }
    return List.unmodifiable(byType.values);
  }

  static Map<Type, GlassStyle<Object>> _byType(
    List<GlassStyle<Object>> styles,
  ) => {for (final style in styles) style._type: style};

  @override
  bool operator ==(Object other) =>
      other is GlassThemeData &&
      other.primaryColor == primaryColor &&
      other.primaryContrastingColor == primaryContrastingColor &&
      other.fontFamily == fontFamily &&
      other.textTheme == textTheme &&
      other.colorScheme == colorScheme &&
      _sameStyles(other.styles, styles) &&
      _sameVariants(other.variants, variants);

  static bool _sameStyles(
    List<GlassStyle<Object>> a,
    List<GlassStyle<Object>> b,
  ) => identical(a, b) || mapEquals(_byType(a), _byType(b));

  // What this theme sets that [from] does not.
  GlassThemeData _apart(GlassThemeData? from) {
    if (from == null) return this;
    if (identical(this, from)) return const GlassThemeData();
    T? apart<T>(T? Function(GlassThemeData) of) =>
        of(this) == of(from) ? null : of(this);
    return GlassThemeData(
      primaryColor: apart((at) => at.primaryColor),
      primaryContrastingColor: apart((at) => at.primaryContrastingColor),
      fontFamily: apart((at) => at.fontFamily),
      textTheme: apart((at) => at.textTheme),
      colorScheme: apart((at) => at.colorScheme),
      styles: [
        for (final style in styles)
          if (style != from._style(style._type)) style,
      ],
      variants: {
        for (final MapEntry(key: name, value: styles) in variants.entries)
          if (!_sameStyles(styles, from.variants[name] ?? const []))
            name: styles,
      },
    );
  }

  static bool _sameVariants(
    Map<Object, List<GlassStyle<Object>>> a,
    Map<Object, List<GlassStyle<Object>>> b,
  ) =>
      identical(a, b) ||
      a.length == b.length &&
          a.keys.every(
            (name) =>
                b.containsKey(name) &&
                mapEquals(_byType(a[name]!), _byType(b[name]!)),
          );

  @override
  int get hashCode => Object.hash(
    primaryColor,
    primaryContrastingColor,
    fontFamily,
    textTheme,
    colorScheme,
    Object.hashAllUnordered(_byType(styles).values),
    Object.hashAllUnordered(variants.keys),
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(ColorProperty('primaryColor', primaryColor, defaultValue: null))
      ..add(
        ColorProperty(
          'primaryContrastingColor',
          primaryContrastingColor,
          defaultValue: null,
        ),
      )
      ..add(StringProperty('fontFamily', fontFamily, defaultValue: null))
      ..add(
        DiagnosticsProperty<GlassTextTheme>(
          'textTheme',
          textTheme,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassColorScheme>(
          'colorScheme',
          colorScheme,
          defaultValue: null,
        ),
      )
      ..add(IterableProperty<GlassStyle<Object>>('styles', styles))
      ..add(
        IterableProperty<Object>('variants', variants.keys, ifEmpty: null),
      );
  }
}

/// Sets the look of the glass widgets below it.
///
/// Flutter: `CupertinoTheme`, except that a nested theme merges into the
/// enclosing one instead of replacing it.
///
/// A widget that reads one part of the theme ([primaryColorOf],
/// [primaryContrastingColorOf], [fontFamilyOf], [textStyleOf],
/// [colorSchemeOf] or [colorsOf], or one style with [styleOf]) rebuilds only
/// when that part changes.
///
/// It only provides: an app's root is a `GlassScope`, which also animates
/// a theme change and sets the renderer and the frame rate; a
/// [GlassTheme] gives a subtree a theme of its own, which a sheet, an alert or
/// a popover shown from there keeps, over the root's theme as it is now: a
/// change of the root's theme reaches what is presented too.
///
/// Light and dark, Increase Contrast and the other system settings are
/// traits, not theme. Three doors set them over the same carriers:
/// `MediaQuery` for Flutter's own fields, `MotionTraitsOverride` for
/// Reduce Motion, and [GlassTraitsOverride] for all of them at once.
///
/// See also:
///
///  * [GlassThemeData], what it applies.
///  * `GlassScope`, the root that also sets the renderer.
///  * [GlassTraitsOverride], which sets light or dark for a subtree.
class const GlassTheme({
  /// The theme.
  required final GlassThemeData data,

  /// The subtree the theme applies to.
  required final Widget child,
  super.key,
}) extends StatefulWidget {
  /// Applies [data] to [child].
  this;

  /// The merged theme at [context], or an empty one.
  static GlassThemeData of(BuildContext context) =>
      maybeOf(context) ?? const GlassThemeData();

  /// The merged theme at [context], or null without a theme above.
  static GlassThemeData? maybeOf(BuildContext context) =>
      InheritedModel.inheritFrom<_GlassThemeScope>(context)?.data;

  static GlassThemeData? _of(BuildContext context, Object aspect) =>
      InheritedModel.inheritFrom<_GlassThemeScope>(
        context,
        aspect: aspect,
      )?.data;

  /// The accent the app set at [context], or null where it set none.
  ///
  /// For a component that asks whether the app chose an accent; [tintOf]
  /// is the color to paint with.
  static Color? primaryColorOf(BuildContext context) =>
      _of(context, _GlassThemeAspect.primaryColor)?.primaryColor;

  static Color _accentOf(BuildContext context) =>
      primaryColorOf(context) ?? GlassColors.systemBlue;

  /// The theme's content on the accent at [context], or null for white or
  /// black by UIKit's rule.
  static Color? primaryContrastingColorOf(BuildContext context) => _of(
    context,
    _GlassThemeAspect.primaryContrastingColor,
  )?.primaryContrastingColor;

  /// The theme's font at [context], or null for the system font.
  static String? fontFamilyOf(BuildContext context) =>
      _of(context, _GlassThemeAspect.fontFamily)?.fontFamily;

  /// The style of [role]'s text at [context], at the default text size:
  /// the role's own, with the app's override of it
  /// ([GlassThemeData.textTheme]) merged over it, in the theme's font
  /// ([fontFamilyOf]) where the override names none.
  ///
  /// Resolve and draw it at the role's scale (`GlassTextScale.of` with the
  /// role) so it grows on the role's own curve; a [GlassDefaultTextStyle]
  /// of the role does both.
  static TextStyle textStyleOf(BuildContext context, GlassTextRole role) {
    final theme = _of(context, _GlassThemeAspect.textTheme)?.textTheme;
    final own = theme?.base?.merge(role.style) ?? role.style;
    final style = own.merge(theme?[role]);
    if (style.fontFamily != null) return style;
    final family = fontFamilyOf(context);
    return family == null ? style : style.copyWith(fontFamily: family);
  }

  /// The color scheme the app set at [context], or null where it set none.
  ///
  /// For a component that keeps a measured color of its own unless the app
  /// sets one, such as a menu's title; [colorsOf] gives the colors to paint
  /// with.
  static GlassColorScheme? colorSchemeOf(BuildContext context) =>
      _of(context, _GlassThemeAspect.colorScheme)?.colorScheme;

  /// The tint at [context]: [color], else the theme's accent, else
  /// [fallback], resolved, and dimmed where the tint adjustment there says
  /// so, as under an alert, an action sheet or a popover
  /// ([GlassTintAdjustment]).
  static Color tintOf(
    BuildContext context, {
    Color? color,
    Color fallback = GlassColors.systemBlue,
  }) {
    final tint = GlassDynamicColor.resolve(
      color ?? primaryColorOf(context) ?? fallback,
      context,
    );
    return switch (GlassTintAdjustment.of(context)) {
      GlassTintAdjustmentMode.normal => tint,
      GlassTintAdjustmentMode.dimmed => GlassTintAdjustment.dim(tint),
    };
  }

  /// The caret of a text input at [context] that sets none of its own, as UIKit
  /// draws it in the tint there: [GlassColors.caret] while the tint is the
  /// default system tint, the system blue in its normal contrast, light or
  /// dark; any other tint, the theme's accent or the system blue's Increase
  /// Contrast form, itself.
  ///
  /// The selection's grabbers and highlight follow it
  /// ([GlassColors.selectionHandleFor], [GlassColors.selectionFor]). The
  /// window's grey under an alert does not reach it.
  static Color caretColorOf(BuildContext context) {
    final tint = GlassDynamicColor.resolve(
      _accentOf(context),
      context,
    );
    const blue = GlassColors.systemBlue;
    final argb = tint.toARGB32();
    return argb == blue.color.toARGB32() || argb == blue.darkColor.toARGB32()
        ? GlassColors.caret
        : tint;
  }

  /// The colors at [context]: the app's [GlassColorScheme] over the
  /// native colors, resolved for the traits there.
  ///
  /// Flutter: `CupertinoTheme.of`, which gives its colors resolved. The
  /// widget at [context] rebuilds when the scheme or the traits change.
  static GlassResolvedColorScheme colorsOf(BuildContext context) =>
      _resolvedColors(context, GlassTraitsInternal.appearanceAt(context));

  /// The text and glyphs on a fill at [context], read once for every fill it is
  /// asked about: [GlassThemeData.primaryContrastingColor] on the accent, else
  /// white, or black where white would not read, by the rule that property
  /// gives.
  static Color Function(Color fill) contentColorOf(BuildContext context) {
    final traits = GlassTraitsInternal.appearanceAt(context);
    final contrasting = primaryContrastingColorOf(context);
    final accent = contrasting == null
        ? null
        : GlassDynamicColor.resolveWith(
            _accentOf(context),
            traits,
          ).toARGB32();
    return (fill) {
      final drawn = GlassDynamicColor.resolveWith(fill, traits);
      if (drawn.toARGB32() == accent) {
        return GlassDynamicColor.resolveWith(contrasting!, traits);
      }
      return GlassColorsInternal.legibleOn(drawn, traits);
    };
  }

  /// The theme's style of type [T] at [context]; null when the theme has
  /// none.
  ///
  /// The widget at [context] rebuilds when that style changes, and not when
  /// another one does.
  static T? styleOf<T extends GlassStyle<Object>>(BuildContext context) =>
      _of(context, T)?.style<T>();

  /// The style of type [T] of the look the theme at [context] names [name]
  /// ([GlassThemeData.variants]); null when it has none, so a component given
  /// it draws its plain look.
  ///
  /// The type comes from where the style goes:
  /// `style: GlassTheme.variantOf(context, Look.danger)`. Change one place
  /// further with [GlassStyle.merge]. The widget at [context] rebuilds when
  /// this look's style changes, and not when another does.
  static T? variantOf<T extends GlassStyle<Object>>(
    BuildContext context,
    Object name,
  ) => _of(context, _Variant(name, T))?.variant<T>(name);

  /// The look of a component at [context]: its [own] style over the theme's
  /// style of its type over its [defaults], field by field and state by
  /// state, each layer filling what the one above leaves null.
  ///
  /// Flutter: `ButtonStyleButton` resolving a button's `style`, its theme's
  /// and its `defaultStyleOf`. The widget at [context] rebuilds when the
  /// theme's style changes.
  ///
  /// [defaults] holds every field the component draws with when nothing is
  /// set (a `static const` style where nothing reads the context, else one
  /// built from it), so the component resolves once per build and reads
  /// each field as it comes. Three reads stay outside the defaults: the
  /// builder, whose default body closes over the resolved look; a value
  /// derived from another resolved field or from a phase the style does not
  /// name, such as a hover fill from the fill, or a refresh control's ticks,
  /// the label's while pulled and the secondary label's while spinning; and
  /// what the app itself set, which [givenStyle] answers.
  static T resolveStyle<T extends GlassStyle<T>>(
    BuildContext context,
    T? own,
    T defaults,
  ) => givenStyle(context, own)?.merge(defaults) ?? defaults;

  /// What the app gives a component at [context]: its [own] style over the
  /// theme's style of its type, field by field and state by state, or null
  /// where neither is set. [resolveStyle] lays the component's defaults
  /// under it; a component reads it alone where the app's choice changes
  /// more than the field, as a switch's On/Off bar turns black on a track
  /// the app colors.
  static T? givenStyle<T extends GlassStyle<T>>(
    BuildContext context,
    T? own,
  ) {
    final theme = styleOf<T>(context);
    return own?.merge(theme) ?? theme;
  }

  @override
  State<GlassTheme> createState() => _GlassThemeState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      DiagnosticsProperty<GlassThemeData>('data', data, showName: false),
    );
  }
}

// The colors at [context] for [traits], which may not be those there. With
// [fixed] the colors are plain: a widget that reads a dynamic one
// resolves it anew for the traits around it.
GlassResolvedColorScheme _resolvedColors(
  BuildContext context,
  GlassTraits traits, {
  bool fixed = false,
}) {
  final scheme = GlassTheme.colorSchemeOf(context);
  Color resolved(Color? color, Color native) {
    final drawn = GlassDynamicColor.resolveWith(color ?? native, traits);
    return fixed
        ? Color.from(
            alpha: drawn.a,
            red: drawn.r,
            green: drawn.g,
            blue: drawn.b,
            colorSpace: drawn.colorSpace,
          )
        : drawn;
  }

  return GlassResolvedColorScheme(
    label: resolved(scheme?.label, GlassColors.label),
    secondaryLabel: resolved(
      scheme?.secondaryLabel,
      GlassColors.secondaryLabel,
    ),
    tertiaryLabel: resolved(scheme?.tertiaryLabel, GlassColors.tertiaryLabel),
    quaternaryLabel: resolved(
      scheme?.quaternaryLabel,
      GlassColors.quaternaryLabel,
    ),
    destructive: resolved(scheme?.destructive, GlassColors.systemRed),
    background: resolved(scheme?.background, GlassColors.systemBackground),
    dimming: resolved(
      scheme?.dimming,
      const Color(0xFF000000).withValues(
        alpha: GlassColors.dimmingOpacityOf(traits.brightness),
      ),
    ),
  );
}

/// Package-internal members of [GlassTheme].
@internal
extension GlassThemeInternal on GlassTheme {
  /// The colors at [context] ([GlassTheme.colorsOf]) for what stands on a
  /// ground that is dark whatever the appearance there.
  static GlassResolvedColorScheme colorsOnDarkAt(BuildContext context) {
    final traits = GlassTraitsInternal.appearanceAt(context);
    return _resolvedColors(
      context,
      GlassTraits(
        brightness: Brightness.dark,
        interfaceLevel: traits.interfaceLevel,
        highContrast: traits.highContrast,
      ),
      fixed: true,
    );
  }
}

class _GlassThemeState() extends State<GlassTheme> {
  // A label, a body style or a font that comes or goes adds or takes away the
  // place's text around the child, which keeps its state by the key.
  final _child = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final outer = context
        .dependOnInheritedWidgetOfExactType<_GlassThemeCapture>();
    final data = widget.data;
    final merged = data.merge(outer?.data);
    final child = KeyedSubtree(key: _child, child: widget.child);
    return _GlassThemeCapture(
      chain: InheritedThemeChain(
        owner: this,
        value: data,
        outer: outer?.chain,
      ),
      data: merged,
      child: _GlassThemeScope(
        data: merged,
        child: outer != null && data._setsPlace
            ? GlassPlaceStyle(child: child)
            : child,
      ),
    );
  }
}

/// [child] in [theme], the theme of another place, as `GlassTraitsPlace` draws
/// it in the traits of one: only what differs from the theme here is set, so
/// what is shown from under it follows the rest as that changes.
///
/// [child] keeps its place in the tree as [theme] changes.
@internal
class const GlassThemePlace({
  /// The merged theme of the other place, or null for the one here.
  required final GlassThemeData? theme,

  /// What is drawn here.
  required final Widget child,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassTheme(
    data: theme?._apart(GlassTheme.maybeOf(context)) ?? const GlassThemeData(),
    child: child,
  );
}

/// The ground a page or a sheet [given] a color stands on: iOS's gray behind
/// a grouped list gives way to the app's [GlassColorScheme.background], any
/// other color holds.
@internal
Color glassPageColorOf(BuildContext context, Color given) =>
    given == GlassColors.systemGroupedBackground
    ? GlassTheme.colorSchemeOf(context)?.background ?? given
    : given;

/// The dim over the page under a presentation at [context] at its full
/// strength, alpha included: [given], the presentation's own color, else the
/// theme's ([GlassColorScheme.dimming]), else iOS's black for the appearance
/// there.
@internal
Color glassDimmingColorOf(BuildContext context, Color? given) =>
    GlassDynamicColor.maybeResolve(given, context) ??
    GlassTheme.colorsOf(context).dimming;

/// The [GlassTextTheme.base] at [context], or null.
@internal
TextStyle? glassTextBaseOf(BuildContext context) =>
    GlassTheme._of(context, _GlassThemeAspect.textTheme)?.textTheme?.base;

enum _GlassThemeAspect(
  /// The field of a theme a dependent on this aspect reads.
  final Object? Function(GlassThemeData data) read,
) {
  primaryColor(_primaryColor),
  primaryContrastingColor(_primaryContrastingColor),
  fontFamily(_fontFamily),
  textTheme(_textTheme),
  colorScheme(_colorScheme);

  static Object? _primaryColor(GlassThemeData data) => data.primaryColor;
  static Object? _primaryContrastingColor(GlassThemeData data) =>
      data.primaryContrastingColor;
  static Object? _fontFamily(GlassThemeData data) => data.fontFamily;
  static Object? _textTheme(GlassThemeData data) => data.textTheme;
  static Object? _colorScheme(GlassThemeData data) => data.colorScheme;
}

// Carries the nested themes into what is presented from under them
// (`showPresentation`): the scope is an InheritedModel, which an
// InheritedTheme cannot be.
class const _GlassThemeCapture({
  required final InheritedThemeChain<GlassThemeData> chain,
  required final GlassThemeData data,
  required super.child,
}) extends InheritedTheme {
  @override
  Widget wrap(BuildContext context, Widget child) => chain.wrap(
    child,
    seen: context.getInheritedWidgetOfExactType<_GlassThemeCapture>()?.chain,
    builder: (data, child) => GlassTheme(data: data, child: child),
  );

  @override
  bool updateShouldNotify(_GlassThemeCapture oldWidget) =>
      data != oldWidget.data || chain != oldWidget.chain;
}

class const _GlassThemeScope({
  required final GlassThemeData data,
  required super.child,
}) extends InheritedModel<Object> {
  @override
  bool updateShouldNotify(_GlassThemeScope oldWidget) => data != oldWidget.data;

  @override
  bool updateShouldNotifyDependent(
    _GlassThemeScope oldWidget,
    Set<Object> dependencies,
  ) {
    final old = oldWidget.data;
    return dependencies.any(
      (aspect) => switch (aspect) {
        _GlassThemeAspect(:final read) => read(data) != read(old),
        final Type type => data._style(type) != old._style(type),
        _Variant(:final name, :final type) =>
          data._variant(name, type) != old._variant(name, type),
        _ => false,
      },
    );
  }
}

// The style of [type] in the look [name], as what a dependent reads.
@immutable
final class const _Variant(final Object name, final Type type) {
  @override
  bool operator ==(Object other) =>
      other is _Variant && other.name == name && other.type == type;

  @override
  int get hashCode => Object.hash(name, type);
}

// The styles between [a] and [b] at [t]: one only one of the two has
// switches at the middle.
List<GlassStyle<Object>> _lerpStyles(
  List<GlassStyle<Object>> a,
  List<GlassStyle<Object>> b,
  double t,
) {
  final from = GlassThemeData._byType(a);
  final to = GlassThemeData._byType(b);
  return [
    for (final type in {...from.keys, ...to.keys})
      if (switch ((from[type], to[type])) {
            (final a?, final b?) => a.lerp(b, t) as GlassStyle<Object>,
            (final a, final b) => t < 0.5 ? a : b,
          }
          case final style?)
        style,
  ];
}

// The theme between [a] and [b] at [t] ([GlassThemeData.lerp]).
GlassThemeData _lerpTheme(GlassThemeData a, GlassThemeData b, double t) {
  if (t == 0 || a == b) return a;
  if (t == 1) return b;
  return GlassThemeData(
    primaryColor: GlassDynamicColor.lerp(a.primaryColor, b.primaryColor, t),
    primaryContrastingColor: GlassDynamicColor.lerp(
      a.primaryContrastingColor,
      b.primaryContrastingColor,
      t,
    ),
    fontFamily: b.fontFamily,
    textTheme: GlassTextTheme.lerp(a.textTheme, b.textTheme, t),
    colorScheme: GlassColorScheme.lerp(a.colorScheme, b.colorScheme, t),
    styles: _lerpStyles(a.styles, b.styles, t),
    variants: {
      for (final name in {...a.variants.keys, ...b.variants.keys})
        name: _lerpStyles(
          a.variants[name] ?? const [],
          b.variants[name] ?? const [],
          t,
        ),
    },
  );
}
