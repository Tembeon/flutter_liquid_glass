import 'package:apple_liquid_glass/src/foundation/colors.dart';
import 'package:apple_liquid_glass/src/foundation/glass.dart';
import 'package:apple_liquid_glass/src/foundation/tint_occlusion.dart';
import 'package:apple_liquid_glass/src/foundation/traits.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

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
  /// The fill of flat surfaces per role; glass keeps its own material and
  /// takes a color only as its tint.
  final Map<GlassRole, Color> surfaces = const {},

  /// Primary text, in place of [GlassColors.label].
  final Color? label,

  /// Tertiary text and disabled labels, in place of
  /// [GlassColors.tertiaryLabel].
  final Color? tertiaryLabel,
}) {
  /// Creates a scheme; every field defaults to the native color.
  this;

  /// This scheme with the non-null fields of [other] over it.
  GlassColorScheme merge(GlassColorScheme? other) {
    if (other == null) return this;
    return GlassColorScheme(
      surfaces: {...surfaces, ...other.surfaces},
      label: other.label ?? label,
      tertiaryLabel: other.tertiaryLabel ?? tertiaryLabel,
    );
  }

  /// The scheme between [a] and [b] at [t].
  static GlassColorScheme? lerp(
    GlassColorScheme? a,
    GlassColorScheme? b,
    double t,
  ) {
    if (identical(a, b)) return a;
    if (a == null || b == null) return t < 0.5 ? a : b;
    return GlassColorScheme(
      surfaces: {
        for (final role in {...a.surfaces.keys, ...b.surfaces.keys})
          if (GlassDynamicColor.lerp(a.surfaces[role], b.surfaces[role], t)
              case final color?)
            role: color,
      },
      label: GlassDynamicColor.lerp(a.label, b.label, t),
      tertiaryLabel: GlassDynamicColor.lerp(
        a.tertiaryLabel,
        b.tertiaryLabel,
        t,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GlassColorScheme &&
      mapEquals(other.surfaces, surfaces) &&
      other.label == label &&
      other.tertiaryLabel == tertiaryLabel;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(surfaces.entries.map((e) => (e.key, e.value))),
    label,
    tertiaryLabel,
  );
}

/// The look of one component, kept in a [GlassThemeData] under its [type].
///
/// Flutter: `ThemeExtension`. Each component's style class extends it, so
/// the theme holds a style it knows nothing about, finds it by type, layers
/// a nested theme's over the enclosing one with [merge] and moves between
/// two themes with [lerp]. A widget that reads one style through
/// [GlassTheme.styleOf] rebuilds only when that style changes.
///
/// See also:
///
///  * [GlassThemeData.styles], where a theme keeps styles.
///  * [GlassTheme.styleOf], which reads one and rebuilds when it changes.
@immutable
abstract class const GlassStyle<T extends Object>() with Diagnosticable {
  /// Creates a style.
  this;

  /// The key the theme keeps this style under: [T], unless a component
  /// keeps two looks of one style class apart.
  Object get type => T;

  /// This style over [other]: what this style leaves null comes from [other].
  ///
  /// A state property takes [other]'s value in the states it resolves to null,
  /// and a text style or a nested style merges attribute by attribute.
  T merge(T? other);

  /// The style between this one and [other] at [t].
  ///
  /// Colors lerp as dynamic colors and state properties state by state. A
  /// value that does not lerp, such as a builder, jumps at the middle, and
  /// so does a field null at one end, since a null falls through to what
  /// lies under it.
  T lerp(T other, double t);

  /// [value] in every state, or null when [value] is null.
  ///
  /// Flutter: `ButtonStyleButton.allOrNull`. A style author's `styleFrom`
  /// uses it to turn a plain value into the state property a style field
  /// holds.
  static WidgetStateProperty<T?>? allOrNull<T>(T? value) =>
      value == null ? null : WidgetStatePropertyAll<T?>(value);

  /// [first] over [second], state by state: a state [first] resolves to
  /// null takes [second]'s value.
  ///
  /// A style's `merge` uses it for every state property field, so that a
  /// nested theme layers over the enclosing one the way the package's own
  /// styles do. A null side yields the other.
  static WidgetStateProperty<T?>? mergeStates<T>(
    WidgetStateProperty<T?>? first,
    WidgetStateProperty<T?>? second,
  ) {
    if (first == null) return second;
    if (second == null) return first;
    return _MergedStates<T>(first, second);
  }

  /// The lerp of a state-colour field at [t]: the colours of each state
  /// interpolate as dynamic colours, and a null end jumps at the middle.
  static WidgetStateProperty<Color?>? Function(
    WidgetStateProperty<Color?>?,
    WidgetStateProperty<Color?>?,
  )
  lerpStateColors(double t) =>
      (from, to) => WidgetStateProperty.lerp<Color?>(
        from,
        to,
        t,
        lerpNullable(GlassDynamicColor.lerp),
      );

  /// The lerp of a shape field at [t]: [a] and [b] lerp when they lerp
  /// into a shape of their type, and jump at the middle otherwise or when
  /// one of them is null.
  static T? lerpShape<T extends ShapeBorder>(T? a, T? b, double t) {
    if (a == null || b == null) return t < 0.5 ? a : b;
    final shape = ShapeBorder.lerp(a, b, t);
    return shape is T ? shape : (t < 0.5 ? a : b);
  }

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
) implements WidgetStateProperty<T?> {
  @override
  T? resolve(Set<WidgetState> states) =>
      first.resolve(states) ?? second.resolve(states);

  @override
  bool operator ==(Object other) =>
      other is _MergedStates<T> &&
      other.first == first &&
      other.second == second;

  @override
  int get hashCode => Object.hash(first, second);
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
/// See also:
///
///  * [GlassTheme], which applies a theme to a subtree.
///  * `GlassScope`, an app's root, which also animates a theme change.
///  * [GlassStyle], the look of one component.
@immutable
class const GlassThemeData({
  /// Light or dark, or null to follow the platform.
  final Brightness? brightness,

  /// The accent, UIKit's `tintColor`; [GlassColors.systemBlue] when null.
  final Color? primaryColor,

  /// The text and glyphs on a fill of [primaryColor] (Flutter:
  /// `CupertinoThemeData.primaryContrastingColor`, `ColorScheme.onPrimary`),
  /// such as a prominent button's label, the selected row of a tab sidebar,
  /// a prominent bar item, an alert's default action and a calendar's
  /// chosen day when it is today.
  ///
  /// Null draws white, or black on a fill too light for white, by UIKit's
  /// rule for a prominent glass button's title: black once the fill's luma
  /// (the Rec. 709 weights of its gamma-encoded channels, times its alpha)
  /// passes 195 / 255, or 120 / 255 under Increase Contrast. Content on
  /// any other fill keeps that rule, and a component's own foreground color
  /// wins over both.
  ///
  /// Measured through `UIButton.Configuration`'s public API with UIKit 27.2
  /// under Mac Catalyst (glass-button passport, "Prominent title on a light
  /// tint").
  final Color? primaryContrastingColor,

  /// The font of every label, or null for the system font.
  final String? fontFamily,

  /// The app's semantic colors.
  final GlassColorScheme? colorScheme,

  /// The looks of the components, one per [GlassStyle.type]; of two with
  /// one type, the later wins.
  final List<GlassStyle<Object>> styles = const [],
}) {
  /// Creates a theme.
  this;

  /// The theme between [a] and [b] at [t]: colors and styles interpolate;
  /// brightness and font take [b]'s at once, and a style only one of the
  /// two has switches at the middle.
  factory GlassThemeData.lerp(
    GlassThemeData a,
    GlassThemeData b,
    double t,
  ) {
    if (identical(a, b) || t == 0) return a;
    if (t == 1) return b;
    final from = {for (final style in a.styles) style.type: style};
    final to = {for (final style in b.styles) style.type: style};
    return GlassThemeData(
      brightness: b.brightness,
      primaryColor: GlassDynamicColor.lerp(a.primaryColor, b.primaryColor, t),
      primaryContrastingColor: GlassDynamicColor.lerp(
        a.primaryContrastingColor,
        b.primaryContrastingColor,
        t,
      ),
      fontFamily: b.fontFamily,
      colorScheme: GlassColorScheme.lerp(a.colorScheme, b.colorScheme, t),
      styles: [
        for (final type in {...from.keys, ...to.keys})
          if (switch ((from[type], to[type])) {
                (final a?, final b?) => a.lerp(b, t) as GlassStyle<Object>,
                (final a, final b) => t < 0.5 ? a : b,
              }
              case final style?)
            style,
      ],
    );
  }

  /// The style in [styles] kept under [type], or under [T] without one;
  /// null when there is none.
  ///
  /// Flutter: `ThemeData.extension`.
  T? style<T extends GlassStyle<Object>>([Object? type]) {
    final key = type ?? T;
    for (final style in styles.reversed) {
      if (style.type == key) return style as T;
    }
    return null;
  }

  /// This theme with the non-null fields of [other] over it; schemes merge
  /// too, and each of [other]'s styles merges over this theme's of its
  /// type.
  GlassThemeData merge(GlassThemeData? other) {
    if (other == null) return this;
    return GlassThemeData(
      brightness: other.brightness ?? brightness,
      primaryColor: other.primaryColor ?? primaryColor,
      primaryContrastingColor:
          other.primaryContrastingColor ?? primaryContrastingColor,
      fontFamily: other.fontFamily ?? fontFamily,
      colorScheme: colorScheme?.merge(other.colorScheme) ?? other.colorScheme,
      styles: _mergeStyles(styles, other.styles),
    );
  }

  static List<GlassStyle<Object>> _mergeStyles(
    List<GlassStyle<Object>> under,
    List<GlassStyle<Object>> over,
  ) {
    if (over.isEmpty) return under;
    if (under.isEmpty) return over;
    final byType = {for (final style in under) style.type: style};
    for (final style in over) {
      byType[style.type] =
          style.merge(byType[style.type]) as GlassStyle<Object>;
    }
    return List.unmodifiable(byType.values);
  }

  @override
  bool operator ==(Object other) =>
      other is GlassThemeData &&
      other.brightness == brightness &&
      other.primaryColor == primaryColor &&
      other.primaryContrastingColor == primaryContrastingColor &&
      other.fontFamily == fontFamily &&
      other.colorScheme == colorScheme &&
      listEquals(other.styles, styles);

  @override
  int get hashCode => Object.hash(
    brightness,
    primaryColor,
    primaryContrastingColor,
    fontFamily,
    colorScheme,
    Object.hashAll(styles),
  );
}

/// Sets the look of the glass widgets below it.
///
/// Flutter: `CupertinoTheme`, except that a nested theme merges into the
/// enclosing one instead of replacing it.
///
/// A widget that reads one part of the theme ([brightnessOf],
/// [primaryColorOf], [primaryContrastingColorOf], [fontFamilyOf],
/// [colorSchemeOf], or one style with
/// [styleOf]) rebuilds only when that part changes.
///
/// It only provides: an app's root is a `GlassScope`, which also animates
/// a theme change and sets the renderer and the frame rate; a
/// [GlassTheme] gives a subtree a theme of its own, which a sheet, an alert or
/// a popover shown from there keeps.
///
/// See also:
///
///  * [GlassThemeData], what it applies.
///  * `GlassScope`, the root that also sets the renderer.
///  * [GlassTraits], which reads the theme's brightness.
class const GlassTheme({
  /// The theme.
  required final GlassThemeData data,

  /// The subtree the theme applies to.
  required final Widget child,
  super.key,
}) extends StatelessWidget {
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

  /// The theme's brightness at [context], or null to follow the platform.
  static Brightness? brightnessOf(BuildContext context) =>
      _of(context, _GlassThemeAspect.brightness)?.brightness;

  /// The theme's accent at [context], or null for the native one.
  static Color? primaryColorOf(BuildContext context) =>
      _of(context, _GlassThemeAspect.primaryColor)?.primaryColor;

  /// The theme's content on the accent at [context], or null for white or
  /// black by UIKit's rule.
  static Color? primaryContrastingColorOf(BuildContext context) => _of(
    context,
    _GlassThemeAspect.primaryContrastingColor,
  )?.primaryContrastingColor;

  /// The theme's font at [context], or null for the system font.
  static String? fontFamilyOf(BuildContext context) =>
      _of(context, _GlassThemeAspect.fontFamily)?.fontFamily;

  /// The theme's color scheme at [context], or null without one.
  static GlassColorScheme? colorSchemeOf(BuildContext context) =>
      _of(context, _GlassThemeAspect.colorScheme)?.colorScheme;

  /// The tint at [context]: [color], else the theme's accent, else the
  /// system blue, resolved, and grey while an alert, an action sheet or a
  /// popover is up over it ([occlude]): the grey of its luminance, at 0.8
  /// of its alpha, as iOS dims a window's tint.
  ///
  /// Measured on the iOS 27.2 simulator: the grey and its alpha (colors
  /// passport, "Tint dimming").
  static Color tintOf(BuildContext context, [Color? color]) {
    final tint = GlassDynamicColor.resolve(
      color ?? primaryColorOf(context) ?? GlassColors.systemBlue,
      context,
    );
    return GlassTintOcclusion.occludedOf(context)
        ? GlassColorsInternal.dimmedTint(tint)
        : tint;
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
      primaryColorOf(context) ?? GlassColors.systemBlue,
      context,
    );
    const blue = GlassColors.systemBlue;
    final argb = tint.toARGB32();
    return argb == blue.color.toARGB32() || argb == blue.darkColor.toARGB32()
        ? GlassColors.caret
        : tint;
  }

  /// Registers the [progress], 0 to 1, of an alert, an action sheet or a
  /// popover over the window of [context], whose tint is grey while it is
  /// past half its way in; returns the call that forgets it.
  ///
  /// The window is the one under the nearest `GlassScope`; without one
  /// nothing greys and the returned call does nothing.
  static VoidCallback occlude(
    BuildContext context,
    ValueListenable<double> progress,
  ) => GlassTintOcclusion.occlude(context, progress);

  /// [child] with the tint undimmed: what a presentation that occludes the
  /// window draws itself.
  static Widget unoccluded({required Widget child}) =>
      GlassTintOcclusion.clear(child: child);

  /// The scheme's label at [context], or [GlassColors.label].
  static Color labelColorOf(BuildContext context) =>
      colorSchemeOf(context)?.label ?? GlassColors.label;

  /// The text and glyphs on a fill at [context], read once for every fill it is
  /// asked about: [GlassThemeData.primaryContrastingColor] on the accent, else
  /// white, or black where white would not read, by the rule that property
  /// gives.
  static Color Function(Color fill) contentColorOf(BuildContext context) {
    final traits = GlassTraits.of(context);
    final contrasting = primaryContrastingColorOf(context);
    final accent = contrasting == null
        ? null
        : GlassDynamicColor.resolveWith(
            primaryColorOf(context) ?? GlassColors.systemBlue,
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

  /// The scheme's tertiary label at [context], or
  /// [GlassColors.tertiaryLabel].
  static Color tertiaryLabelColorOf(BuildContext context) =>
      colorSchemeOf(context)?.tertiaryLabel ?? GlassColors.tertiaryLabel;

  /// The theme's style kept under [type], or under [T] without one, at
  /// [context]; null when the theme has none.
  ///
  /// The widget at [context] rebuilds when that style changes, and not when
  /// another one does.
  static T? styleOf<T extends GlassStyle<Object>>(
    BuildContext context, [
    Object? type,
  ]) {
    final key = type ?? T;
    return _of(context, key)?.style<T>(key);
  }

  @override
  Widget build(BuildContext context) {
    final merged = maybeOf(context)?.merge(data) ?? data;
    return _GlassThemeCapture(
      data: merged,
      child: _GlassThemeScope(data: merged, child: child),
    );
  }
}

/// Package-internal members of [GlassTheme].
@internal
extension GlassThemeInternal on GlassTheme {
  /// The root under which a presentation [occlude]s the tint of the window:
  /// an app's `GlassScope` puts it over [child].
  static Widget occlusion({required Widget child}) =>
      GlassTintOcclusion(child: child);
}

enum _GlassThemeAspect(
  /// The field of a theme a dependent on this aspect reads.
  final Object? Function(GlassThemeData data) read,
) {
  brightness(_brightness),
  primaryColor(_primaryColor),
  primaryContrastingColor(_primaryContrastingColor),
  fontFamily(_fontFamily),
  colorScheme(_colorScheme);

  static Object? _brightness(GlassThemeData data) => data.brightness;
  static Object? _primaryColor(GlassThemeData data) => data.primaryColor;
  static Object? _primaryContrastingColor(GlassThemeData data) =>
      data.primaryContrastingColor;
  static Object? _fontFamily(GlassThemeData data) => data.fontFamily;
  static Object? _colorScheme(GlassThemeData data) => data.colorScheme;
}

// Carries the theme into what is presented from under it
// (`showPresentation`): the scope is an InheritedModel, which an
// InheritedTheme cannot be.
class const _GlassThemeCapture({
  required final GlassThemeData data,
  required super.child,
}) extends InheritedTheme {
  @override
  Widget wrap(BuildContext context, Widget child) =>
      GlassTheme(data: data, child: child);

  @override
  bool updateShouldNotify(_GlassThemeCapture oldWidget) => false;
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
        _ =>
          data.style<GlassStyle<Object>>(aspect) !=
              old.style<GlassStyle<Object>>(aspect),
      },
    );
  }
}
