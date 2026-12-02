import 'dart:math' as math;

import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/widgets/controls/activity_indicator.dart';
import 'package:apple_liquid_glass/src/widgets/controls/state_colors.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';

part 'package:apple_liquid_glass/src/widgets/controls/button.style.g.dart';

/// The look of a [GlassButton], like Flutter's `ButtonStyle`.
///
/// Every field but [builder] is resolved against the button's states. A
/// button looks a field up in its own style, then in the theme's, then in
/// its defaults, state by state: a property that gives null for a state
/// leaves that state to the next one, and `WidgetStatePropertyAll(null)`
/// hands every state on. [merge] combines two styles the same way.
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
  /// `cornerStyle` and SwiftUI's `buttonBorderShape` set it; null keeps a
  /// glass button's capsule and a gray, tinted or filled button's dynamic
  /// corner. A plain button draws no body, so it shapes only its hover
  /// fill and focus ring with it.
  ///
  /// UIKit resolves its corner styles from the button's height: `capsule`
  /// is half of it, `large` a quarter, `medium` 0.175 of it and `small` an
  /// eighth (button passport); a [LiquidRoundedSuperellipse] of that radius
  /// draws each of them.
  final LiquidShape? shape;

  /// The ring around a button focused from the keyboard; null derives it
  /// from the glass's tint as Flutter's Cupertino button does, and a
  /// transparent color draws none.
  final Color? focusColor;

  /// What a mouse over the button adds to its glass; null for a pressed
  /// glass's wash at half strength, and a transparent color shows none.
  final Color? hoverColor;

  /// Builds the button's look in place of the default one; the button then
  /// ignores the other fields. Null leaves it to the theme's builder, then
  /// the default look.
  final GlassButtonBuilder? builder;
}

/// The look of prominent glass buttons, as a theme keeps it apart from
/// the regular and clear ones' [GlassButtonStyle].
///
/// A theme holds one style per type: put a [GlassButtonStyle] in
/// `GlassThemeData.styles` for `GlassButton` and `GlassButton.clear`, and
/// this one for `GlassButton.prominent` and `GlassButton.prominentClear`.
/// As a button's own `style` it acts as any [GlassButtonStyle].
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

/// A button's constructor: whether it is prominent and how it draws.
enum _Variant {
  regular(_Drawn.glass),
  prominent(_Drawn.glass, isProminent: true),
  clear(_Drawn.clearGlass),
  prominentClear(_Drawn.clearGlass, isProminent: true),
  plain(_Drawn.plain),
  gray(_Drawn.flat),
  tinted(_Drawn.flat),
  filled(_Drawn.flat);

  const _Variant(this.drawn, {this.isProminent = false});

  final _Drawn drawn;

  /// Whether the button takes the accent as its glass's tint.
  final bool isProminent;
}

/// How a button's body draws: on glass, on clear glass, as its content
/// alone, or on a flat fill.
enum _Drawn { glass, clearGlass, plain, flat }

/// The preset sizes of a button: its text, insets and corners (UIKit
/// `UIButton.Configuration.Size`, SwiftUI `controlSize`).
///
/// Measured on the iOS 27.2 simulator for every preset (button passport):
/// small is 28 tall with 15 point text 10 in from its sides and 5 from its
/// top and bottom, medium 34.33 with 17 point text 12 and 7 in, large
/// 50.33 with 17 point text 20 and 15 in. UIKit's mini is small on an
/// iPhone.
enum GlassControlSize {
  /// 28 points tall for one line of 15 point text.
  small,

  /// 34.33 points tall for one line of 17 point text.
  medium,

  /// 50.33 points tall for one line of 17 point text.
  large,
}

/// An iOS 27 button: a glass capsule around a text or icon label.
///
/// UIKit: `UIButton.Configuration.glass()`. SwiftUI:
/// `.buttonStyle(.glass)`. Flutter: `FilledButton`.
///
/// Pass the label as [child] and the action as [onPressed]; a null
/// [onPressed] disables the button. [GlassButton.prominent] tints the
/// glass with the theme's primary color; [GlassButton.clear] and
/// [GlassButton.prominentClear] use clear glass, for buttons over photos
/// and video, where the label needs contrast of its own;
/// [GlassButton.plain] draws no glass, only its label in the primary
/// color, for text actions in content. [style], usually
/// built with [styleFrom], changes colors, text, padding and size. The
/// button stands anywhere; a `GlassMenuAnchor` around it gives it a menu.
///
/// ```dart
/// GlassButton.prominent(
///   onPressed: () => debugPrint('saved'),
///   child: const Text('Save'),
/// )
/// ```
///
/// Its body is a [GlassSurface] drawn by the renderer above it. The liquid
/// renderer draws liquid glass that bends and lights what lies behind it
/// and glows under the finger; the fake renderer blurs and lights it, with
/// no bending and no glow; the flat renderer, which also draws when no
/// `GlassScope` is above, draws a translucent fill with a hairline rim and
/// a soft shadow, and reads nothing behind it.
///
/// A touch lifts, leans and lights the body as [RawGlassButton] does. A
/// prominent button draws its label in the color that reads on whichever
/// tint its style gives it ([GlassThemeData.primaryContrastingColor]). A
/// disabled regular button keeps its glass, a disabled prominent one is
/// tinted systemGray4, and every disabled button draws its label in
/// tertiaryLabel. Its menu form, UIKit's `UIButton.menu`, is a
/// `GlassMenuAnchor` around it: the button describes its glass to the
/// anchor ([GlassSource]), and the menu grows out of it and carries its
/// tint and label as it grows.
///
/// Fidelity. The press is measured on iOS 27. The disabled look matches
/// UIKit on an iPhone 16 Pro with iOS 27.0.1, in light and dark. A
/// prominent label's white or black is UIKit 27.2's, read through
/// `UIButton.Configuration` under Mac Catalyst. The label's 17 point text
/// is UIKit's title style; the icon size, the padding and the minimum size
/// are not measured.
class GlassButton extends StatelessWidget {
  /// Creates a regular glass button.
  const GlassButton({
    required this.onPressed,
    required this.child,
    this.style,
    this.statesController,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    this.loading = false,
    this.repeats = false,
    this.subtitle,
    super.key,
  }) : _variant = _Variant.regular;

  /// Creates a prominent glass button, tinted with the theme's primary
  /// color.
  ///
  /// UIKit: `UIButton.Configuration.prominentGlass()`. SwiftUI:
  /// `.buttonStyle(.glassProminent)`. A disabled one is tinted systemGray4.
  const GlassButton.prominent({
    required this.onPressed,
    required this.child,
    this.style,
    this.statesController,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    this.loading = false,
    this.repeats = false,
    this.subtitle,
    super.key,
  }) : _variant = _Variant.prominent;

  /// Creates a clear glass button, for buttons over rich media; its label
  /// needs contrast of its own.
  ///
  /// UIKit: `UIButton.Configuration.clearGlass()`.
  const GlassButton.clear({
    required this.onPressed,
    required this.child,
    this.style,
    this.statesController,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    this.loading = false,
    this.repeats = false,
    this.subtitle,
    super.key,
  }) : _variant = _Variant.clear;

  /// Creates a prominent clear glass button: clear glass under a grey, its
  /// title in the label color, as iOS 27 draws it. iOS scales the grey by
  /// the brightness of what lies under each point; this draws the grey it
  /// gives a backdrop of middle brightness, within about five levels of it
  /// over white, black and middle grey.
  ///
  /// UIKit: `UIButton.Configuration.prominentClearGlass()`.
  const GlassButton.prominentClear({
    required this.onPressed,
    required this.child,
    this.style,
    this.statesController,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    this.loading = false,
    this.repeats = false,
    this.subtitle,
    super.key,
  }) : _variant = _Variant.prominentClear;

  /// Creates a plain button: its label in the theme's primary color, with
  /// no glass and no background.
  ///
  /// UIKit: `UIButton.Configuration.plain()`. SwiftUI:
  /// `.buttonStyle(.borderless)`. Flutter: `TextButton`.
  ///
  /// It is UIKit's medium plain button: 17 point text 12 points in from
  /// its sides and 7 from its top and bottom, 34.33 points tall for one
  /// line. A press dims the label to 0.75 of its color at once and a lift
  /// brings it back at once, with no lift, lean or glow; a finger takes it
  /// within 44 by 44 points around a smaller button, and a release within
  /// 70 points of it presses it, as UIKit's. A disabled one draws its label
  /// in tertiaryLabel. Focused from the keyboard it draws Flutter's
  /// Cupertino focus ring around its capsule, and a mouse over it dims the
  /// label half as much as a press, or fills its capsule with the style's
  /// [GlassButtonStyle.hoverColor]. Its theme style is a
  /// [GlassPlainButtonStyle].
  ///
  /// Fidelity. The size, insets, text and press are measured on the iOS
  /// 27.2 simulator (button passport). Not measured: the disabled plain
  /// button (borrowed from the other presets), the focus ring and the
  /// hover.
  const GlassButton.plain({
    required this.onPressed,
    required this.child,
    this.style,
    this.statesController,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    this.loading = false,
    this.repeats = false,
    this.subtitle,
    super.key,
  }) : _variant = _Variant.plain;

  /// Creates a gray button: its label in the label color on a gray fill,
  /// with no glass.
  ///
  /// UIKit: `UIButton.Configuration.gray()`. SwiftUI:
  /// `.buttonStyle(.bordered)`. Flutter: `FilledButton.tonal`.
  ///
  /// The fill is secondarySystemFill ((120, 120, 128) at 0.16 in light,
  /// 0.32 in dark); the shape is UIKit's dynamic corner, 17 points on a
  /// medium button (14 small, 25 large). A press dims the fill and the
  /// label to 0.75 of their alpha at once, as a [GlassButton.plain] dims
  /// its label; a disabled one draws (120, 120, 128) at 0.12 (0.24 in
  /// dark, 0.18 and 0.30 under Increase Contrast) under a tertiaryLabel
  /// label. Its theme style is a [GlassPlainButtonStyle].
  ///
  /// Fidelity. The fill, the label, the sizes and the corners are measured
  /// on the iOS 27.2 simulator (button passport), as is the press of each
  /// preset.
  const GlassButton.gray({
    required this.onPressed,
    required this.child,
    this.style,
    this.statesController,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    this.loading = false,
    this.repeats = false,
    this.subtitle,
    super.key,
  }) : _variant = _Variant.gray;

  /// Creates a tinted button: its label in the theme's primary color on a
  /// fill of that color at 0.18 (0.25 in dark), with no glass.
  ///
  /// UIKit: `UIButton.Configuration.tinted()`. SwiftUI:
  /// `.buttonStyle(.bordered)` with a tint. The shape and the disabled look
  /// are [GlassButton.gray]'s; a press dims the fill to 0.65 of its alpha
  /// and the label to 0.75.
  const GlassButton.tinted({
    required this.onPressed,
    required this.child,
    this.style,
    this.statesController,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    this.loading = false,
    this.repeats = false,
    this.subtitle,
    super.key,
  }) : _variant = _Variant.tinted;

  /// Creates a filled button: its label in white, or the color that reads
  /// on the fill, on a fill of the theme's primary color, with no glass.
  ///
  /// UIKit: `UIButton.Configuration.filled()`. SwiftUI:
  /// `.buttonStyle(.borderedProminent)`. Flutter: `FilledButton`. The
  /// shape, the press and the disabled look are [GlassButton.gray]'s.
  const GlassButton.filled({
    required this.onPressed,
    required this.child,
    this.style,
    this.statesController,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    this.loading = false,
    this.repeats = false,
    this.subtitle,
    super.key,
  }) : _variant = _Variant.filled;

  /// Called when the button is pressed; null disables it.
  final VoidCallback? onPressed;

  /// The label.
  final Widget child;

  /// The look, over the theme's and the button's defaults.
  final GlassButtonStyle? style;

  /// Where the button writes its states, or null for its own. Its pressed
  /// state is UIKit's touch events: on while a finger holds the button
  /// (`isHeld`), off as it slides away (`touchDragExit`) and on as it comes
  /// back (`touchDragEnter`), and off at a lift away from it
  /// (`touchUpOutside`) or a cancel (`touchCancel`), where [onPressed]
  /// does not run.
  final WidgetStatesController? statesController;

  /// The button's focus node, or null for its own.
  final FocusNode? focusNode;

  /// Whether the button takes focus when it first appears.
  final bool autofocus;

  /// What accessibility reads for the button; null lets its label speak.
  final String? semanticLabel;

  /// Whether a spinning [GlassActivityIndicator] shows in the label: in
  /// place of an [Icon] label, else before the label, the button growing
  /// by its width, as UIKit's `showsActivityIndicator` puts its spinner in
  /// the image's place (button passport: a 75 point medium button turns 95.33
  /// wide). The button still takes taps; set [onPressed] to null to refuse
  /// them while the work runs.
  final bool loading;

  /// Whether a held button presses again 0.5 s after the touch and on
  /// UIKit's autorepeat clock after, as SwiftUI's
  /// `buttonRepeatBehavior(.enabled)` ([RawGlassButton.repeats]).
  final bool repeats;

  /// A second line under [child], as UIKit's `UIButton.Configuration`
  /// `subtitle`: 13 point regular, 1 point under the title (its
  /// `titlePadding`), centered with it (button passport: a medium button
  /// with a subtitle is 51 tall).
  final Widget? subtitle;

  final _Variant _variant;

  bool get _prominent => _variant.isProminent;

  /// The grey prominent clear glass lays over the clear glass: (120, 120,
  /// 128) times the 0.76 iOS 27 gives it over a backdrop of middle
  /// brightness (it scales it by 0.475 of the backdrop's luma plus 0.525),
  /// at 0.16 in light, 0.32 in dark, 0.24 and 0.40 under Increase Contrast.
  static const _prominentClearGrey =
      GlassDynamicColor.withBrightnessAndContrast(
        color: Color.fromRGBO(92, 92, 98, 0.16),
        darkColor: Color.fromRGBO(92, 92, 98, 0.32),
        highContrastColor: Color.fromRGBO(92, 92, 98, 0.24),
        darkHighContrastColor: Color.fromRGBO(92, 92, 98, 0.40),
      );

  bool get _clear => _variant.drawn == _Drawn.clearGlass;

  bool get _plain => _variant.drawn == _Drawn.plain;

  bool get _flat => _variant.drawn == _Drawn.flat;

  /// A style from plain values: each `disabled` value applies to a
  /// disabled button, the other to every other state, and a null value
  /// keeps the default.
  static GlassButtonStyle styleFrom({
    Color? backgroundColor,
    Color? disabledBackgroundColor,
    Color? foregroundColor,
    Color? disabledForegroundColor,
    Color? iconColor,
    Color? disabledIconColor,
    TextStyle? textStyle,
    EdgeInsetsGeometry? padding,
    Size? minimumSize,
    double? iconSize,
    GlassControlSize? controlSize,
    LiquidShape? shape,
    Color? focusColor,
    Color? hoverColor,
  }) => GlassButtonStyle(
    backgroundColor: _enabledOrDisabled(
      backgroundColor,
      disabledBackgroundColor,
    ),
    foregroundColor: _enabledOrDisabled(
      foregroundColor,
      disabledForegroundColor,
    ),
    iconColor: _enabledOrDisabled(iconColor, disabledIconColor),
    textStyle: GlassStyle.allOrNull(textStyle ?? _textOf(controlSize)),
    padding: GlassStyle.allOrNull(padding ?? _paddingOf(controlSize)),
    minimumSize: GlassStyle.allOrNull(
      minimumSize ?? (controlSize == null ? null : Size.zero),
    ),
    iconSize: GlassStyle.allOrNull(iconSize),
    shape: shape,
    focusColor: focusColor,
    hoverColor: hoverColor,
  );

  static TextStyle? _textOf(GlassControlSize? size) => switch (size) {
    null => null,
    GlassControlSize.small => const TextStyle(fontSize: 15),
    GlassControlSize.medium || GlassControlSize.large => _labelStyle,
  };

  static EdgeInsetsGeometry? _paddingOf(GlassControlSize? size) =>
      switch (size) {
        null => null,
        GlassControlSize.small => const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 5,
        ),
        GlassControlSize.medium => _plainPadding,
        GlassControlSize.large => const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 15,
        ),
      };

  static WidgetStateProperty<Color?>? _enabledOrDisabled(
    Color? enabled,
    Color? disabled,
  ) => enabled == null && disabled == null
      ? null
      : WidgetStateMapper<Color?>({
          WidgetState.disabled: disabled,
          WidgetState.any: enabled,
        });

  // UIKit's title style, 17 regular (typography passport). The glyph size,
  // insets and minimum size are not measured (glass-button passport).
  // A subtitle's type and its distance under the title (button passport).
  static const _subtitleStyle = TextStyle(fontSize: 13);
  static const double _titlePadding = 1;

  static const _labelStyle = TextStyle(fontSize: 17);
  static const _iconSize = 22.0;
  static const _padding = EdgeInsets.symmetric(horizontal: 20, vertical: 11);

  // UIKit's medium plain button (button passport, iOS 27.2 simulator).
  static const _plainPadding = EdgeInsets.symmetric(
    horizontal: 12,
    vertical: 7,
  );

  // A pressed plain button's title alpha, and a pressed gray or filled
  // button's fill and title alpha (button passport).
  static const double _pressedPlain = 0.75;

  // A pressed tinted button's fill alpha; its title takes [_pressedPlain]
  // (button passport).
  static const double _pressedTintedFill = 0.65;

  // A disabled gray, tinted or filled button's fill: (120, 120, 128) at
  // 0.12 and 0.24 in dark, 0.18 and 0.30 under Increase Contrast (dark mode
  // passport).
  static const _disabledFill = GlassDynamicColor.withBrightnessAndContrast(
    color: Color(0x1F787880),
    darkColor: Color(0x3D787880),
    highContrastColor: Color(0x2E787880),
    darkHighContrastColor: Color(0x4D787880),
  );

  // A tinted button's fill: the tint at 0.18 in light and 0.25 in dark
  // (button passport), read from this color's alpha.
  static const _tintedAlpha = GlassDynamicColor.withBrightness(
    color: Color(0x2E000000),
    darkColor: Color(0x40000000),
  );

  static const _transparent = Color(0x00000000);

  /// The button's own look at [context]: every field but
  /// [GlassButtonStyle.iconColor], [GlassButtonStyle.shape] and
  /// [GlassButtonStyle.builder] is set,
  /// and [GlassButtonStyle.backgroundColor] only on a prominent button.
  @internal
  GlassButtonStyle defaultStyleOf(BuildContext context) {
    final disabledLabel = GlassTheme.tertiaryLabelColorOf(context);
    if (_plain) {
      return GlassButtonStyle(
        foregroundColor: WidgetStateMapper<Color?>({
          WidgetState.disabled: disabledLabel,
          WidgetState.any: GlassTheme.tintOf(context),
        }),
        textStyle: const WidgetStatePropertyAll(_labelStyle),
        padding: const WidgetStatePropertyAll(_plainPadding),
        minimumSize: const WidgetStatePropertyAll(Size.zero),
        iconSize: const WidgetStatePropertyAll(_iconSize),
      );
    }
    final label = GlassTheme.labelColorOf(context);
    if (_flat) {
      final tint = GlassTheme.tintOf(context);
      final tintedFill = tint.withValues(
        alpha: GlassDynamicColor.resolve(_tintedAlpha, context).a * tint.a,
      );
      final content = GlassTheme.contentColorOf(context);
      return GlassButtonStyle(
        backgroundColor: WidgetStateMapper<Color?>({
          WidgetState.disabled: _disabledFill,
          WidgetState.any: switch (_variant) {
            _Variant.tinted => tintedFill,
            _Variant.filled => tint,
            _ => GlassColors.secondarySystemFill,
          },
        }),
        foregroundColor: WidgetStateMapper<Color?>({
          WidgetState.disabled: disabledLabel,
          WidgetState.any: switch (_variant) {
            _Variant.tinted => tint,
            _Variant.filled => content(tint),
            _ => label,
          },
        }),
        textStyle: const WidgetStatePropertyAll(_labelStyle),
        padding: const WidgetStatePropertyAll(_plainPadding),
        minimumSize: const WidgetStatePropertyAll(Size.zero),
        iconSize: const WidgetStatePropertyAll(_iconSize),
      );
    }
    // Prominent clear glass lays a grey over the clear glass, under a title
    // of the label color, where prominent glass takes the tint.
    final fill = _prominent
        ? WidgetStateMapper<Color?>({
            WidgetState.disabled: GlassColors.systemGray4,
            WidgetState.any: _clear
                ? _prominentClearGrey
                : GlassTheme.tintOf(context),
          })
        : null;
    final ownFill = _givenOf(context).backgroundColor != null;
    final drawnFill = fill == null
        ? null
        : GlassStyle.mergeStates(_givenOf(context).backgroundColor, fill);
    final content = GlassTheme.contentColorOf(context);
    return GlassButtonStyle(
      backgroundColor: fill,
      foregroundColor: WidgetStateProperty.resolveWith<Color?>(
        (states) => states.contains(WidgetState.disabled)
            ? disabledLabel
            : drawnFill == null || (_clear && !ownFill)
            ? label
            : content(drawnFill.resolve(states)!),
      ),
      textStyle: const WidgetStatePropertyAll(_labelStyle),
      padding: const WidgetStatePropertyAll(_padding),
      minimumSize: const WidgetStatePropertyAll(glassMinimumTarget),
      iconSize: const WidgetStatePropertyAll(_iconSize),
    );
  }

  GlassButtonStyle? _themeStyleOf(BuildContext context) => switch (_variant) {
    _Variant(isProminent: true) => GlassProminentButtonStyle.maybeOf(context),
    _Variant(drawn: _Drawn.plain || _Drawn.flat) =>
      GlassPlainButtonStyle.maybeOf(context),
    _ => GlassButtonStyle.maybeOf(context),
  };

  @override
  Widget build(BuildContext context) {
    final button = RawGlassButton(
      onPressed: onPressed,
      shape: _lookOf(context).shape ?? LiquidRoundedSuperellipse.capsule,
      statesController: statesController,
      focusNode: focusNode,
      autofocus: autofocus,
      semanticLabel: semanticLabel,
      repeats: repeats,
      builder:
          style?.builder ??
          _themeStyleOf(context)?.builder ??
          (_plain || _flat ? _plainBody : _defaultBody),
      child: switch (subtitle) {
        null => child,
        final subtitle => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            child,
            const SizedBox(height: _titlePadding),
            DefaultTextStyle.merge(
              style: GlassTextScale.of(context).resolve(_subtitleStyle),
              child: subtitle,
            ),
          ],
        ),
      },
    );
    if (!GlassSource.isSourceAt(context)) return button;
    final states = {if (onPressed == null) WidgetState.disabled};
    return GlassSource(
      description: GlassSourceDescription(
        tint: StateColors(
          context,
          states,
        ).maybe(_lookOf(context).backgroundColor),
        semanticLabel: semanticLabel,
      ),
      child: button,
    );
  }

  GlassButtonStyle _givenOf(BuildContext context) =>
      (style ?? const GlassButtonStyle()).merge(_themeStyleOf(context));

  GlassButtonStyle _lookOf(BuildContext context) =>
      _givenOf(context).merge(defaultStyleOf(context));

  Widget _defaultBody(BuildContext context, GlassButtonDetails details) {
    final states = details.states;
    final look = _lookOf(context);
    final tint = look.backgroundColor?.resolve(states);
    return GlassSurface.live(
      frame: details.body,
      glass: _clear ? Glass.clear(tint: tint) : Glass.regular(tint: tint),
      states: details.statesListenable,
      focusColor: look.focusColor,
      hoverColor: look.hoverColor,
      child: _label(context, look, states, details.label),
    );
  }

  Widget _plainBody(BuildContext context, GlassButtonDetails details) {
    final states = details.states;
    final look = _lookOf(context);
    final hover = look.hoverColor;
    double dimTo(double pressed) => states.contains(WidgetState.pressed)
        ? pressed
        : hover == null && states.contains(WidgetState.hovered)
        ? GlassHighlights.hoverDimOf(pressed)
        : 1.0;
    final dim = dimTo(_pressedPlain);
    final fillDim = _variant == _Variant.tinted
        ? dimTo(_pressedTintedFill)
        : dim;
    final label = _label(context, look, states, details.label, dim: dim);
    return GlassHighlightPaint.of(
      context,
      states: details.statesListenable,
      shape: look.shape ?? LiquidRoundedSuperellipse.capsule,
      focusColor: look.focusColor,
      hoverColor: hover ?? _transparent,
      base: StateColors(context, states)(look.foregroundColor),
      child: !_flat
          ? label
          : CustomPaint(
              painter: _FillPainter(
                StateColors(context, states).maybe(look.backgroundColor),
                fillDim,
                look.shape,
              ),
              child: label,
            ),
    );
  }

  Widget _label(
    BuildContext context,
    GlassButtonStyle look,
    Set<WidgetState> states,
    Widget label, {
    double dim = 1,
  }) {
    T resolve<T>(WidgetStateProperty<T?>? property) =>
        property!.resolve(states) as T;
    Color dimmed(Color color) =>
        dim == 1 ? color : color.withValues(alpha: color.a * dim);
    final color = StateColors(context, states);
    final foreground = dimmed(color(look.foregroundColor));
    final icon = dimmed(color(look.iconColor, color(look.foregroundColor)));
    return GlassButtonLabel(
      foregroundColor: foreground,
      iconColor: icon,
      textStyle: resolve<TextStyle>(look.textStyle),
      iconSize: resolve<double>(look.iconSize),
      padding: resolve<EdgeInsetsGeometry>(look.padding),
      minimumSize: resolve<Size>(look.minimumSize),
      loading: loading,
      child: label,
    );
  }
}

// A gray, tinted or filled button's fill: the style's shape, else UIKit's
// dynamic corner, 14 on a small button, 17 on a medium one and 25 on a
// large one, at most half the height (button passport).
class _FillPainter extends CustomPainter {
  _FillPainter(this.color, this.dim, this.shape);

  final Color? color;
  final double dim;
  final LiquidShape? shape;

  @override
  void paint(Canvas canvas, Size size) {
    final color = this.color;
    if (color == null) return;
    final corner = size.height < 31
        ? 14.0
        : size.height < 42
        ? 17.0
        : 25.0;
    (shape ??
            LiquidRoundedSuperellipse(
              radius: math.min(corner, size.height / 2),
            ))
        .paintInterior(
          canvas,
          Offset.zero & size,
          Paint()..color = color.withValues(alpha: color.a * dim),
        );
  }

  @override
  bool shouldRepaint(_FillPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.dim != dim ||
      oldDelegate.shape != shape;
}

/// The label of a glass button, a part of its look a raw button's builder
/// may keep: [child] centered in [padding], at least [minimumSize], its text
/// in [textStyle] at the text size around it and [foregroundColor], its
/// icons [iconSize] in [iconColor]; while [loading], an activity indicator
/// before it, in place of an icon.
///
/// By default iOS 27's medium glass button: 17 point text and 22 point
/// icons, 20 points of padding at the sides and 11 above and below, at
/// least 44 by 44 (typography and glass-button passports; the icon size,
/// padding and minimum size are not measured).
class GlassButtonLabel extends StatelessWidget {
  /// Lays out [child] as a glass button's label.
  const GlassButtonLabel({
    required this.foregroundColor,
    required this.child,
    this.iconColor,
    this.textStyle = GlassButton._labelStyle,
    this.iconSize = GlassButton._iconSize,
    this.padding = GlassButton._padding,
    this.minimumSize = glassMinimumTarget,
    this.loading = false,
    super.key,
  });

  /// The label: a [Text], an [Icon] or a row of both.
  final Widget child;

  /// The text's color, and the icons' without [iconColor], resolved.
  final Color foregroundColor;

  /// The icons' color, resolved, or null for [foregroundColor].
  final Color? iconColor;

  /// The text's style before the text size scales it.
  final TextStyle textStyle;

  /// The icons' size.
  final double iconSize;

  /// The space around the label.
  final EdgeInsetsGeometry padding;

  /// The least size of the label with its padding.
  final Size minimumSize;

  /// Whether an activity indicator stands before the text, in place of an
  /// icon.
  final bool loading;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      minWidth: minimumSize.width,
      minHeight: minimumSize.height,
    ),
    child: Padding(
      padding: padding,
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: IconTheme.merge(
          data: IconThemeData(
            color: iconColor ?? foregroundColor,
            size: iconSize,
          ),
          child: DefaultTextStyle.merge(
            style: GlassTextScale.of(
              context,
            ).resolve(textStyle.copyWith(color: foregroundColor)),
            child: !loading
                ? child
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GlassActivityIndicator(color: foregroundColor),
                      if (child is! Icon) child,
                    ],
                  ),
          ),
        ),
      ),
    ),
  );
}

/// The fill of a gray, tinted or filled glass button, a part of its look a
/// raw button's builder may keep: [color] at [opacity] in [shape], else in
/// iOS 27's rounded rectangle whose corner follows the button's height, 14
/// points under 31 points tall, 17 under 42 and 25 above, at most half the
/// height (button passport); [child] over it.
class GlassButtonFill extends StatelessWidget {
  /// Fills the button's box under [child].
  const GlassButtonFill({
    required this.color,
    this.opacity = 1,
    this.shape,
    this.child,
    super.key,
  });

  /// The fill, resolved.
  final Color color;

  /// How much of [color]'s alpha shows: a pressed button's dimming.
  final double opacity;

  /// The fill's shape, or null for iOS's rounded rectangle.
  final LiquidShape? shape;

  /// What stands over the fill, usually a [GlassButtonLabel].
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _FillPainter(color, opacity, shape),
    child: child,
  );
}
