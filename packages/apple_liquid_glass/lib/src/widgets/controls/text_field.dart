import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis/input.dart';
import 'package:apple_liquid_glass/kinesis/widgets.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/widgets/controls/state_colors.dart';
import 'package:apple_liquid_glass/src/widgets/controls/text_loupe.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/edit_menu.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';

part 'package:apple_liquid_glass/src/widgets/controls/text_field.style.g.dart';

/// When a [GlassTextField] shows its clear button, which shows only over
/// text.
///
/// UIKit: `UITextField.ViewMode`, set as `clearButtonMode`. Flutter:
/// `OverlayVisibilityMode`, a `CupertinoTextField`'s `clearButtonMode`.
enum GlassClearButtonMode {
  /// Never.
  never,

  /// While the field has the focus.
  whileEditing,

  /// While the field does not have the focus.
  unlessEditing,

  /// Whether the field has the focus or not.
  always,
}

/// The border of a [GlassTextField], as iOS draws each style.
///
/// UIKit: `UITextField.BorderStyle`. SwiftUI: `TextFieldStyle`, `.plain`
/// and `.roundedBorder`. Flutter: `CupertinoTextField`'s decoration.
///
/// Fidelity. Measured on the iOS 27.2 simulator: the heights, insets and colors
/// (text field passport, "Geometry" and "Look"). The space a style keeps over
/// and under the lines of a multi-line field, and around a line past the
/// default text size, is this package's for every style but [roundedRect].
enum GlassTextFieldBorderStyle {
  /// No border and no fill, UIKit's and SwiftUI's default: the text alone,
  /// 22 points tall.
  none(height: 22, textInset: 0, lineInset: 0, lineRoom: 0),

  /// A one point line in the label's black or white, 30 points tall, the
  /// text 2 points inside it.
  line(height: 30, textInset: 2, lineInset: 2, lineRoom: 8),

  /// A sunken bezel, a one point gray line outside a lighter one, 32 points
  /// tall, the text 7 points inside it.
  bezel(height: 32, textInset: 7, lineInset: 4, lineRoom: 10),

  /// A fill with a hairline and corners of 5 points, 34 points tall, the
  /// text 7 points inside it.
  roundedRect(height: 34, textInset: 7, lineInset: 6, lineRoom: 9.67),

  /// The capsule of an alert's text field: a tertiary system fill with no line,
  /// 48 points tall, the text 15 points inside it.
  ///
  /// The room around a longer line and over several lines keeps the 48 point
  /// field's, not measured.
  ///
  /// Measured on the iOS 27.2 simulator (alerts passport, "Recheck").
  filled(height: 48, textInset: 15, lineInset: 13, lineRoom: 26);

  const GlassTextFieldBorderStyle({
    required this.height,
    required this.textInset,
    required this.lineInset,
    required this.lineRoom,
  });

  /// The height of a field of one line at the default text size, in points.
  final double height;

  /// The space between the field's edges, or a side view, and its text.
  final double textInset;

  /// The space over and under the lines of a field of more than one line.
  final double lineInset;

  /// What a field of one line takes past its line where the line grows past
  /// [height]: 57.67 around a 48 point line at AX3 for [roundedRect].
  final double lineRoom;

  /// The radius of a [roundedRect] field's corners.
  static const double radius = 5;

  /// The radius of a [filled] field's corners: half its 48 point height.
  static const double filledRadius = 24;

  /// The radius of the field's corners, which its focus ring follows.
  double get cornerRadius => switch (this) {
    roundedRect => radius,
    filled => filledRadius,
    none || line || bezel => 0,
  };
}

/// The look of a [GlassTextField], like Flutter's `ButtonStyle`.
///
/// Every property but [errorColor], [borderStyle] and [builder] resolves
/// against the
/// field's states (focused, hovered, disabled, error) and falls through,
/// state by state, from this style to the theme's to the field's defaults:
/// a null for a state leaves that state to the next one.
///
/// See also:
///
///  * [GlassTextField], the field it styles.
///  * [RawGlassTextField], its core.
@immutable
class GlassTextFieldStyle extends GlassStyle<GlassTextFieldStyle>
    with _$GlassTextFieldStyle {
  /// Creates a style.
  const GlassTextFieldStyle({
    this.backgroundColor,
    this.borderColor,
    this.foregroundColor,
    this.placeholderColor,
    this.cursorColor,
    this.textStyle,
    this.errorColor,
    this.borderStyle,
    this.builder,
  });

  /// The theme's [GlassTextFieldStyle] at [context], or null without one:
  /// the look between a widget's own style and its defaults.
  static GlassTextFieldStyle? maybeOf(BuildContext context) =>
      GlassTheme.styleOf<GlassTextFieldStyle>(context);

  /// The fill of the field; [GlassColors.systemBackground] by default and
  /// [GlassTextField.disabledFill] when disabled.
  final WidgetStateProperty<Color?>? backgroundColor;

  /// The hairline around the field; [GlassTextField.hairline] by default
  /// and [errorColor] with an error.
  final WidgetStateProperty<Color?>? borderColor;

  /// The color of the text; [GlassColors.label] by default.
  final WidgetStateProperty<Color?>? foregroundColor;

  /// The color of the placeholder; [GlassTextField.placeholderColor] by
  /// default.
  final WidgetStateProperty<Color?>? placeholderColor;

  /// The color of the text cursor, of the selection's grabbers, and at a fifth
  /// of its alpha (0.35 in dark) of the selection; by default the tint's,
  /// UIKit's legacy blues with the default system tint
  /// ([GlassTheme.caretColorOf]).
  ///
  /// From UIKit's code (text field passport, "Caret, selection, marked text
  /// colours").
  final WidgetStateProperty<Color?>? cursorColor;

  /// The text style of the text and the placeholder: 17 points, regular, by
  /// default.
  ///
  /// Measured on the iOS 27.2 simulator (text field passport, "Look").
  final WidgetStateProperty<TextStyle?>? textStyle;

  /// The color of the error text; [GlassColors.systemRed] by default.
  final Color? errorColor;

  /// The field's border; [GlassTextFieldBorderStyle.none] by default, as
  /// UIKit's and SwiftUI's.
  ///
  /// A theme's sets the border of every field below it, as SwiftUI's
  /// `textFieldStyle` does.
  final GlassTextFieldBorderStyle? borderStyle;

  /// Builds the field in place of its default look, which then ignores the
  /// other fields.
  ///
  /// Null leaves it to the theme's builder, then the default look.
  final GlassTextFieldBuilder? builder;
}

/// An iOS text field: the text on a plain rounded fill with a hairline
/// rim, a placeholder while it is empty, and an error under it.
///
/// UIKit: `UITextField` with the rounded rect border, and `UITextView` for
/// more than one line. Flutter: `CupertinoTextField`.
///
/// ```dart
/// GlassTextField(
///   placeholder: 'Email',
///   keyboardType: TextInputType.emailAddress,
///   textCapitalization: TextCapitalization.none,
///   autofillHints: const [AutofillHints.email],
///   errorText: emailError,
///   onChanged: (email) => setState(() => this.email = email),
/// )
/// ```
///
/// The field has no border by default, as UIKit's and SwiftUI's; a
/// [GlassTextFieldStyle.borderStyle], on the field or a theme, draws one of
/// iOS's: a line, a bezel, or the rounded rect most forms use:
///
/// ```dart
/// GlassTextField(
///   placeholder: 'Name',
///   style: const GlassTextFieldStyle(
///     borderStyle: GlassTextFieldBorderStyle.roundedRect,
///   ),
/// )
/// ```
///
/// A rounded rect field is 34 points tall at the default text size and,
/// at larger ones, as tall as its line and 9.67 (57.67 at AX3, as iOS
/// 27's); each style's height and text inset are its own
/// ([GlassTextFieldBorderStyle]), and a field grows with [minLines] and
/// [maxLines] past one line. Its text stands the style's inset inside its
/// edges, or after a [prefix];
/// [prefix] and [suffix] stand flush on the field's edges, centered, and
/// the text runs up to [suffix]: a glyph button there, such as one that
/// shows a password or pastes, brings its own padding. [clearButtonMode]
/// shows UIKit's clear button over text, before [suffix], 5.33 points from
/// the edge with the text ending 9.67 before it. [obscureText] shows
/// the text as dots, as a password field does. With [errorText] the rim
/// turns red and the error stands under the field in red footnote text,
/// where screen readers read it after the field. [labelText] stands above
/// the field in the secondary label color at the body size, and is what
/// screen readers name the field by; [helperText] stands under it in
/// secondary footnote text, the error in its place while there is one
/// (both this package's own, as the error is). Focus from a hardware
/// keyboard rings the field as it rings every control; a mouse over it
/// draws nothing, as over a `UITextField`, and turns to the text cursor.
/// Input, focus and the keyboard are [RawGlassTextField]'s. A long press or
/// a handle drag raises iOS 27's loupe over the caret, the line magnified
/// under a lens of clear glass (`TextLoupeMotion`).
///
/// It is not glass: iOS draws its text fields on a plain fill, and so does
/// this one on every renderer; its loupe is.
///
/// Fidelity. Measured on the iOS 27.2 simulator: each border style's height,
/// insets and lines, the rounded rect's radius, fill, rim and disabled fill,
/// the placeholder color, the side views' places and the clear button's place
/// and colors (text field passport, "Geometry", "Look" and "leftView /
/// rightView, clear button"). The error, a look UIKit does not have, the
/// multiline insets past the rounded rect's and the focus ring's fit to the
/// field are this package's.
///
/// See also:
///
///  * [RawGlassTextField], the core it is built on.
///  * [GlassTextFieldStyle], its look.
///  * `GlassTextView`, a field for text of any length.
///  * `CupertinoTextField`, Flutter's iOS field.
class GlassTextField extends StatelessWidget {
  /// Creates a text field.
  const GlassTextField({
    this.controller,
    this.focusNode,
    this.labelText,
    this.placeholder,
    this.helperText,
    this.errorText,
    this.prefix,
    this.suffix,
    this.clearButtonMode = GlassClearButtonMode.never,
    this.obscureText = false,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.textAlign = TextAlign.start,
    this.scrollPhysics,
    this.contextMenuBuilder = _editMenu,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.sentences,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.autofillHints,
    this.inputFormatters,
    this.onChanged,
    this.onEditingComplete,
    this.onSubmitted,
    this.onTapOutside,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.style,
    this.semanticLabel,
    this.restorationId,
    this.statesController,
    super.key,
  }) : assert(
         !obscureText || maxLines == 1,
         'Obscured text shows one line.',
       );

  /// The text, or null for the field's own.
  final TextEditingController? controller;

  /// The field's focus node, or null for its own.
  final FocusNode? focusNode;

  /// What stands above the field, naming it, and what accessibility reads
  /// for it unless [semanticLabel] says otherwise; null for nothing.
  final String? labelText;

  /// What the empty field shows, and what accessibility reads after its
  /// value; null for nothing.
  final String? placeholder;

  /// What stands under the field, saying what it takes, unless
  /// [errorText] stands there; null for nothing.
  final String? helperText;

  /// What is wrong with the text, shown under the field in place of
  /// [helperText]; null for nothing.
  final String? errorText;

  /// What stands at the field's leading edge, or null for nothing.
  final Widget? prefix;

  /// What stands at the field's trailing edge, such as a button that shows
  /// a password, or null for nothing.
  final Widget? suffix;

  /// When the clear button shows, before [suffix]: a disc with a cross cut out,
  /// which clears the text and tells [onChanged].
  ///
  /// A disabled or read only field shows none.
  final GlassClearButtonMode clearButtonMode;

  /// Whether the text shows as dots, as a password does.
  final bool obscureText;

  /// The most lines the text shows before it scrolls, or null for as many
  /// as it holds.
  final int? maxLines;

  /// The fewest lines the field is tall, or null for one.
  final int? minLines;

  /// The most characters the user can type, or null for any number.
  final int? maxLength;

  /// How the text and the placeholder align in the field.
  final TextAlign textAlign;

  /// How the text scrolls past [maxLines], or null for the platform's.
  final ScrollPhysics? scrollPhysics;

  /// Builds the edit menu of the field's selection: by default
  /// [GlassEditMenu.editableText], UIKit's own menu where Flutter can show
  /// it, on iOS, and none elsewhere.
  final EditableTextContextMenuBuilder? contextMenuBuilder;

  static Widget _editMenu(BuildContext context, EditableTextState state) =>
      GlassEditMenu.editableText(editableTextState: state);

  /// The keyboard, or null for text on one line and multiline text on more.
  final TextInputType? keyboardType;

  /// The keyboard's action key, or null for the platform's default.
  final TextInputAction? textInputAction;

  /// How the keyboard capitalizes what the user types.
  final TextCapitalization textCapitalization;

  /// Whether the keyboard corrects what the user types.
  final bool autocorrect;

  /// Whether the keyboard suggests words.
  final bool enableSuggestions;

  /// What the platform's autofill may fill the field with, such as
  /// `AutofillHints.password`, or null for nothing.
  final Iterable<String>? autofillHints;

  /// What the field passes its text through as the user edits it.
  final List<TextInputFormatter>? inputFormatters;

  /// Called with the text as the user edits it.
  final ValueChanged<String>? onChanged;

  /// Called when the user finishes editing with the keyboard's action
  /// key, before [onSubmitted]; null lets the field submit and give up
  /// the focus.
  final VoidCallback? onEditingComplete;

  /// Called with the text when the user submits it from the keyboard.
  final ValueChanged<String>? onSubmitted;

  /// Called for a pointer down outside the field while it has the focus;
  /// null gives up the focus where the platform does.
  final TapRegionCallback? onTapOutside;

  /// Whether the field takes input.
  final bool enabled;

  /// Whether the text shows unchanged by the user: it still takes the
  /// focus and a selection to copy, and the keyboard does not show.
  final bool readOnly;

  /// Whether the field takes focus when it first appears.
  final bool autofocus;

  /// The look, over the theme's and the field's defaults.
  final GlassTextFieldStyle? style;

  /// What accessibility reads for the field, or null for nothing.
  final String? semanticLabel;

  /// Restores the field's own text and selection, with no [controller],
  /// under this id, as a `TextField`'s; null restores nothing.
  final String? restorationId;

  /// The field's states, or null for its own: the field writes focused,
  /// hovered, disabled and error to it.
  final WidgetStatesController? statesController;

  /// The space between the field and its label, its helper or its error.
  static const double errorGap = 6;

  /// The rim of a rounded rect field, one pixel wide: black at a fifth in
  /// light and white at a fifth in dark.
  static const hairline = GlassDynamicColor.withBrightness(
    color: Color(0x33000000),
    darkColor: Color(0x33FFFFFF),
  );

  /// The line of a line field: black in light, white in dark.
  static const lineColor = GlassDynamicColor.withBrightness(
    color: Color(0xFF000000),
    darkColor: Color(0xFFFFFFFF),
  );

  /// The outer line of a bezel field: 128 in light and in dark.
  static const bezelColor = Color(0xFF808080);

  /// The inner line of a bezel field: 170 in light, 85 in dark.
  static const bezelInnerColor = GlassDynamicColor.withBrightness(
    color: Color(0xFFAAAAAA),
    darkColor: Color(0xFF555555),
  );

  /// The fill of a disabled field: 250 in light and 5 in dark.
  static const disabledFill = GlassDynamicColor.withBrightness(
    color: Color(0xFFFAFAFA),
    darkColor: Color(0xFF050505),
  );

  /// The placeholder: 60, 60, 67 at 0.298 in light (UIKit's
  /// placeholderText), whatever the contrast.
  static const placeholderColor = GlassDynamicColor.withBrightness(
    color: Color(0x4C3C3C43),
    darkColor: Color(0x4CEBEBF5),
  );

  static const _text = TextStyle(fontSize: 17);

  @override
  Widget build(BuildContext context) {
    final look = (style ?? const GlassTextFieldStyle()).merge(
      GlassTextFieldStyle.maybeOf(context),
    );
    return RawGlassTextField(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      onEditingComplete: onEditingComplete,
      onSubmitted: onSubmitted,
      onTapOutside: onTapOutside,
      enabled: enabled,
      readOnly: readOnly,
      autofocus: autofocus,
      obscureText: obscureText,
      maxLines: maxLines,
      minLines: minLines,
      maxLength: maxLength,
      textAlign: textAlign,
      scrollPhysics: scrollPhysics,
      contextMenuBuilder: contextMenuBuilder,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      autocorrect: autocorrect,
      enableSuggestions: enableSuggestions,
      autofillHints: autofillHints,
      inputFormatters: inputFormatters,
      semanticLabel: semanticLabel ?? labelText,
      semanticHint: placeholder,
      restorationId: restorationId,
      states: {if (errorText != null) WidgetState.error},
      statesController: statesController,
      builder:
          look.builder ??
          (context, details) => _TextFieldLook(
            details: details,
            style: look.merge(
              _defaults(
                context,
                look.errorColor,
                look.borderStyle ?? GlassTextFieldBorderStyle.none,
              ),
            ),
            labelText: labelText,
            placeholder: placeholder,
            helperText: helperText,
            errorText: errorText,
            prefix: prefix,
            suffix: suffix,
            clearButtonMode: clearButtonMode,
          ),
    );
  }

  static GlassTextFieldStyle _defaults(
    BuildContext context,
    Color? error,
    GlassTextFieldBorderStyle border,
  ) {
    final red = error ?? GlassColors.systemRed;
    const clear = Color(0x00000000);
    return GlassTextFieldStyle(
      backgroundColor: switch (border) {
        GlassTextFieldBorderStyle.roundedRect =>
          const WidgetStateMapper<Color?>({
            WidgetState.disabled: GlassTextField.disabledFill,
            WidgetState.any: GlassColors.systemBackground,
          }),
        GlassTextFieldBorderStyle.filled => const WidgetStatePropertyAll(
          GlassColors.tertiarySystemFill,
        ),
        _ => const WidgetStatePropertyAll(clear),
      },
      borderColor: WidgetStateMapper<Color?>({
        WidgetState.error: red,
        WidgetState.any: switch (border) {
          GlassTextFieldBorderStyle.none ||
          GlassTextFieldBorderStyle.filled => clear,
          GlassTextFieldBorderStyle.line => GlassTextField.lineColor,
          GlassTextFieldBorderStyle.bezel => GlassTextField.bezelColor,
          GlassTextFieldBorderStyle.roundedRect => GlassTextField.hairline,
        },
      }),
      borderStyle: border,
      foregroundColor: WidgetStatePropertyAll(
        GlassTheme.labelColorOf(context),
      ),
      placeholderColor: const WidgetStatePropertyAll(
        GlassTextField.placeholderColor,
      ),
      cursorColor: WidgetStatePropertyAll(GlassTheme.caretColorOf(context)),
      textStyle: const WidgetStatePropertyAll(GlassTextField._text),
      errorColor: red,
    );
  }
}

class _TextFieldLook extends StatelessWidget {
  const _TextFieldLook({
    required this.details,
    required this.style,
    required this.labelText,
    required this.placeholder,
    required this.helperText,
    required this.errorText,
    required this.prefix,
    required this.suffix,
    required this.clearButtonMode,
  });

  final GlassTextFieldDetails details;
  final GlassTextFieldStyle style;
  final String? labelText;
  final String? placeholder;
  final String? helperText;
  final String? errorText;
  final Widget? prefix;
  final Widget? suffix;
  final GlassClearButtonMode clearButtonMode;

  @override
  Widget build(BuildContext context) {
    final states = details.states;
    final resolve = StateColors(context, states);
    final scale = GlassTextScale.of(context);
    final foreground = resolve(
      style.foregroundColor,
      const Color(0xFF000000),
    );
    final text = scale.resolve(
      (style.textStyle?.resolve(states) ?? GlassTextField._text).copyWith(
        color: foreground,
      ),
    );
    final cursor = resolve(style.cursorColor, GlassColors.caret);
    final one = details.maxLines == 1;
    final placeholder = this.placeholder;
    final shown = Stack(
      children: [
        if (placeholder != null)
          Positioned.fill(
            child: ExcludeSemantics(
              child: ListenableBuilder(
                listenable: details.controller,
                builder: (context, _) => Visibility(
                  visible: details.controller.text.isEmpty,
                  child: Text(
                    placeholder,
                    style: text.copyWith(
                      color: resolve(
                        style.placeholderColor,
                        GlassTextField.placeholderColor,
                      ),
                    ),
                    textScaler: scale.scaler,
                    textAlign: details.textAlign,
                    maxLines: details.maxLines,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ),
        details.text(
          style: text,
          cursorColor: cursor,
          selectionColor: GlassColors.selectionFor(cursor, context),
          scale: scale,
          handleColor: GlassColors.selectionHandleFor(cursor),
          loupeBuilder: glassTextLoupe,
        ),
      ],
    );
    final border = style.borderStyle ?? GlassTextFieldBorderStyle.none;
    final lineColor = resolve(style.borderColor, GlassTextField.hairline);
    final content = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: math.max(
          border.height,
          GlassTextRole.body.lineHeightFor(scale.scaler) + border.lineRoom,
        ),
      ),
      child: _withClearButton(text, scale, (clear) {
        final end = clear == null
            ? (suffix == null ? border.textInset : 0.0)
            : GlassTextFieldClearButton.gap;
        return Row(
          children: [
            ?prefix,
            Expanded(
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  start: border.textInset,
                  end: end,
                  top: one ? 0 : border.lineInset,
                  bottom: one ? 0 : border.lineInset,
                ),
                child: shown,
              ),
            ),
            ?clear,
            ?suffix,
          ],
        );
      }),
    );
    final fill = resolve(style.backgroundColor, const Color(0x00000000));
    final filled = fill.a > 0
        ? ColoredBox(color: fill, child: content)
        : content;
    final field = switch (border) {
      GlassTextFieldBorderStyle.none => filled,
      GlassTextFieldBorderStyle.line => DecoratedBox(
        decoration: BoxDecoration(border: Border.all(color: lineColor)),
        position: DecorationPosition.foreground,
        child: filled,
      ),
      GlassTextFieldBorderStyle.bezel => CustomPaint(
        foregroundPainter: _Bezel(
          outer: lineColor,
          inner: GlassDynamicColor.resolve(
            GlassTextField.bezelInnerColor,
            context,
          ),
        ),
        child: filled,
      ),
      GlassTextFieldBorderStyle.roundedRect => DecoratedBox(
        decoration: ShapeDecoration(
          color: fill,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              GlassTextFieldBorderStyle.radius,
            ),
            side: BorderSide(
              color: lineColor,
              width: 1 / GlassTraits.of(context).viewPixelRatio,
            ),
          ),
        ),
        child: content,
      ),
      GlassTextFieldBorderStyle.filled => DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(
            GlassTextFieldBorderStyle.filledRadius,
          ),
        ),
        child: content,
      ),
    };
    final ringed = GlassHighlightPaint.of(
      context,
      states: details.statesListenable,
      hoverColor: const Color(0x00000000),
      shape: LiquidRoundedRectangle(radius: border.cornerRadius),
      child: field,
    );
    final label = labelText;
    final error = errorText;
    final note = error ?? helperText;
    if (label == null && note == null) return ringed;
    final secondary = GlassDynamicColor.resolve(
      GlassColors.secondaryLabel,
      context,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null)
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: border.textInset,
              end: border.textInset,
              bottom: GlassTextField.errorGap,
            ),
            child: ExcludeSemantics(
              child: GlassDefaultTextStyle(
                role: GlassTextRole.body,
                child: Text(label, style: TextStyle(color: secondary)),
              ),
            ),
          ),
        ringed,
        if (note != null)
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: border.textInset,
              end: border.textInset,
              top: GlassTextField.errorGap,
            ),
            child: GlassDefaultTextStyle(
              role: GlassTextRole.footnote,
              child: Text(
                note,
                style: TextStyle(
                  color: error == null
                      ? secondary
                      : GlassDynamicColor.resolve(
                          style.errorColor ?? GlassColors.systemRed,
                          context,
                        ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _withClearButton(
    TextStyle text,
    GlassTextScale scale,
    Widget Function(Widget? clear) row,
  ) {
    final clear = details.clear;
    final focused = details.states.contains(WidgetState.focused);
    final shows = switch (clearButtonMode) {
      GlassClearButtonMode.never => false,
      GlassClearButtonMode.whileEditing => focused,
      GlassClearButtonMode.unlessEditing => !focused,
      GlassClearButtonMode.always => true,
    };
    if (!shows || clear == null) return row(null);
    final controller = details.controller;
    final button = GlassTextFieldClearButton(
      onPressed: clear,
      fontSize: scale.scaler.scale(
        text.fontSize ?? GlassTextField._text.fontSize!,
      ),
    );
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => row(controller.text.isEmpty ? null : button),
    );
  }
}

/// A bezel field's two lines: [outer] around the field and [inner] inside
/// it, one point each.
class _Bezel extends CustomPainter {
  _Bezel({required this.outer, required this.inner});

  final Color outer;
  final Color inner;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final box = Offset.zero & size;
    canvas.drawRect(box.deflate(0.5), stroke..color = outer);
    canvas.drawRect(box.deflate(1.5), stroke..color = inner);
  }

  @override
  bool shouldRepaint(_Bezel oldDelegate) =>
      oldDelegate.outer != outer || oldDelegate.inner != inner;
}

/// The clear button of a glass text field, a part of its look a raw text
/// field's builder may keep: the `xmark.circle.fill` glyph at the field's
/// [fontSize], a disc with a cross cut out, which calls [onPressed] (usually
/// [GlassTextFieldDetails.clear]) and reads as a button labeled
/// [GlassLocalizations.clearTextLabel].
///
/// It stands [inset] from the trailing edge it is put against; put it
/// [gap] after the text. It takes a finger in at least 44 by 44 points, and
/// the pointer over it washes it as a glass body's hover does.
///
/// Fidelity. Measured on the iOS 27.2 simulator: a 19.67 point image at the 17
/// point font, the disc 17 across inside it and the cross 7, 5.33 from the
/// field's trailing edge and 9.67 after the text (text field passport,
/// "leftView / rightView, clear button"). From AX3 iOS draws the glyph at the
/// small symbol scale, where this one keeps growing with the font; the cross's
/// stroke is the search field's clear glyph's, not measured.
///
/// See also:
///
///  * [GlassTextField], which draws it.
///  * [GlassTextFieldDetails.clear], which it usually calls.
class GlassTextFieldClearButton extends StatefulWidget {
  /// Creates a clear button for text of [fontSize] points.
  const GlassTextFieldClearButton({
    required this.onPressed,
    this.fontSize = 17,
    super.key,
  });

  /// Called when the button is tapped.
  final VoidCallback onPressed;

  /// The field's font size, drawn: the glyph follows it.
  final double fontSize;

  /// The space between the text and the button.
  static const double gap = 9.67;

  /// The space between the button and the field's trailing edge.
  static const double inset = 5.33;

  /// The image, the disc and the cross across, at a 17 point font.
  static const double _image = 19.67;
  static const double _disc = 17;
  static const double _cross = 7;
  static const double _font = 17;

  @override
  State<GlassTextFieldClearButton> createState() =>
      _GlassTextFieldClearButtonState();
}

class _GlassTextFieldClearButtonState extends State<GlassTextFieldClearButton> {
  late final List<Interaction> _interactions = [
    PressInteraction(onTap: (t) => widget.onPressed()),
  ];
  final _states = WidgetStatesController();

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = widget.fontSize / GlassTextFieldClearButton._font;
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        end: GlassTextFieldClearButton.inset,
      ),
      child: InputRegion(
        interactions: _interactions,
        statesController: _states,
        reach: glassTargetReach,
        semantics: SemanticsProperties(
          label: GlassLocalizations.of(context).clearTextLabel,
          button: true,
        ),
        child: ExcludeSemantics(
          child: SizedBox.square(
            dimension: GlassTextFieldClearButton._image * k,
            child: GlassHighlightPaint.of(
              context,
              states: _states,
              shape: const LiquidOval(),
              wash: true,
              child: CustomPaint(
                size: Size.infinite,
                painter: _ClearGlyph(
                  color: _colorOf(context),
                  disc: GlassTextFieldClearButton._disc * k,
                  cross: GlassTextFieldClearButton._cross * k,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Black or white at a fifth; under Increase Contrast or Reduce
  // Transparency a gray: the darker one in light with Increase Contrast,
  // else systemGray (text field passport, iOS 27.2 simulator).
  static Color _colorOf(BuildContext context) {
    final traits = GlassTraits.of(context);
    final dark = traits.brightness == Brightness.dark;
    if (traits.highContrast || traits.reduceTransparency) {
      if (!dark && traits.highContrast) return const Color(0xFF636366);
      return GlassDynamicColor.resolve(GlassColors.systemGray, context);
    }
    return dark ? const Color(0x33FFFFFF) : const Color(0x33000000);
  }
}

/// A disc [disc] across with a cross [cross] across cut out of it, so what
/// lies under the button shows through the cross.
class _ClearGlyph extends CustomPainter {
  const _ClearGlyph({
    required this.color,
    required this.disc,
    required this.cross,
  });

  final Color color;
  final double disc;
  final double cross;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = disc / 2;
    final stroke = r * 0.2;
    final length = math.sqrt2 * (cross - stroke) + stroke;
    final bar = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: length, height: stroke),
      Radius.circular(stroke / 2),
    );
    Path barAt(double angle) => (Path()..addRRect(bar)).transform(
      (Matrix4.translationValues(c.dx, c.dy, 0)..rotateZ(angle)).storage,
    );
    final x = Path.combine(
      PathOperation.union,
      barAt(math.pi / 4),
      barAt(-math.pi / 4),
    );
    final shape = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: c, radius: r)),
      x,
    );
    canvas.drawPath(shape, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ClearGlyph oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.disc != disc ||
      oldDelegate.cross != cross;
}
