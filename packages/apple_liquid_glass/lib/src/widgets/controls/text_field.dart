import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/foundation/kept_child.dart';
import 'package:apple_liquid_glass/src/surfaces/highlight.dart';
import 'package:apple_liquid_glass/src/widgets/controls/clear_button.dart';
import 'package:apple_liquid_glass/src/widgets/controls/state_colors.dart';
import 'package:apple_liquid_glass/src/widgets/controls/text_empty_builder.dart';
import 'package:apple_liquid_glass/src/widgets/controls/text_form.dart';
import 'package:apple_liquid_glass/src/widgets/controls/text_loupe.dart';
import 'package:apple_liquid_glass/src/widgets/controls/text_placeholder.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/edit_menu.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/raw.dart' show GlassTextFieldDetails;

part 'package:apple_liquid_glass/src/widgets/controls/text_field.style.g.dart';

/// When a [GlassTextField] shows its clear button, which shows only over
/// text.
///
/// UIKit: `UITextField.ViewMode`, set as `clearButtonMode`. Flutter:
/// `OverlayVisibilityMode`, a `CupertinoTextField`'s `clearButtonMode`.
enum GlassClearButtonMode() {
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
enum GlassTextFieldBorderStyle({
  /// The height of a field of one line at the default text size, in points.
  required final double height,

  /// The space between the field's edges, or a side view, and its text.
  required final double textInset,

  /// The space over and under the lines of a field of more than one line.
  required final double lineInset,

  /// What a field of one line takes past its line where the line grows past
  /// [height]: 57.67 around a 48 point line at AX3 for [roundedRect].
  required final double lineRoom,
}) {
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
/// Every property but [labelTextStyle], [helperTextStyle], [errorColor],
/// [borderStyle], [padding], [focusColor], [hoverColor] and [builder] resolves
/// against the field's states (focused, hovered, disabled, error) and falls
/// through, state by state, from this style to the theme's to the field's
/// defaults: a null for a state leaves that state to the next one.
///
/// See also:
///
///  * [GlassTextField], the field it styles, and [GlassTextField.styleFrom],
///    which builds one from plain values.
///  * [RawGlassTextField], its core, in `raw.dart`.
@immutable
final class const GlassTextFieldStyle({
  /// The fill of the field; by default the [borderStyle]'s: none without a
  /// border, for a line and for a bezel, [GlassColors.systemBackground] for a
  /// rounded rect (disabled, a gray of 250 in light and 5 in dark), and
  /// [GlassColors.tertiarySystemFill] for a filled field.
  final WidgetStateProperty<Color?>? backgroundColor,

  /// The line around the field, for a [borderStyle] that draws one; by default
  /// black in light and white in dark, at a fifth for a rounded rect, a gray
  /// of 128 for a bezel's outer line, and [errorColor] with an error.
  ///
  /// A field without a border and a filled one draw no line.
  final WidgetStateProperty<Color?>? borderColor,

  /// The color of the text; the label of [GlassTheme.colorsOf] by default.
  final WidgetStateProperty<Color?>? foregroundColor,

  /// The color of the placeholder; by default UIKit's placeholderText at
  /// standard contrast, whatever the contrast.
  final WidgetStateProperty<Color?>? placeholderColor,

  /// The color of the text cursor, of the selection's grabbers, and at a fifth
  /// of its alpha (0.35 in dark) of the selection; by default the tint's,
  /// UIKit's legacy blues with the default system tint
  /// ([GlassTheme.caretColorOf]).
  ///
  /// Measured (text field passport, "Caret, selection, marked text colours").
  final WidgetStateProperty<Color?>? cursorColor,

  /// The text style of the text and the placeholder: the theme's body
  /// style, 17 points regular, by default.
  ///
  /// Its color does nothing: [foregroundColor] colors the text and
  /// [placeholderColor] the placeholder.
  ///
  /// Measured on the iOS 27.2 simulator (text field passport, "Look").
  final WidgetStateProperty<TextStyle?>? textStyle,

  /// The text style of [GlassTextField.labelText], over the theme's body style
  /// in the secondary label color.
  final TextStyle? labelTextStyle,

  /// The text style of [GlassTextField.helperText] and of the error in its
  /// place, over the theme's footnote style in the secondary label color.
  ///
  /// Its color does nothing to the error: [errorColor] colors it.
  final TextStyle? helperTextStyle,

  /// The color of the error text; the destructive color of
  /// [GlassTheme.colorsOf], systemRed, by default.
  final Color? errorColor,

  /// The field's border; [GlassTextFieldBorderStyle.none] by default, as
  /// UIKit's and SwiftUI's.
  ///
  /// A theme's sets the border of every field below it, as SwiftUI's
  /// `textFieldStyle` does.
  final GlassTextFieldBorderStyle? borderStyle,

  /// The space between the field's edges, or a side view, and its text; by
  /// default the [borderStyle]'s ([GlassTextFieldBorderStyle.textInset], and
  /// over and under several lines [GlassTextFieldBorderStyle.lineInset]).
  ///
  /// A field stays at least as tall as its [borderStyle] makes it, and the
  /// clear button keeps its own space to the text. The label and the helper
  /// start where the text does.
  final EdgeInsetsGeometry? padding,

  /// The ring around the field and its clear button focused from the
  /// keyboard; null derives it from systemBlue as every control's, and a
  /// transparent color draws none.
  final Color? focusColor,

  /// What a mouse over the field adds to it, and over the clear button to its
  /// disc; null adds nothing over the field, as over a `UITextField`, and a
  /// pressed glass's wash at half strength over the clear button, and a
  /// transparent color shows none over either.
  final Color? hoverColor,

  /// Builds the field in place of its default look, which then ignores the
  /// other fields.
  ///
  /// It may keep the default one's [GlassClearButton.textField].
  ///
  /// Null leaves it to the theme's builder, then the default look.
  final GlassTextFieldBuilder? builder,
}) extends GlassStyle<GlassTextFieldStyle> with _$GlassTextFieldStyle {
  /// Creates a style.
  this;
}

/// An iOS text field: the text, a placeholder while it is empty, and an error
/// under it, in one of iOS's borders or, by default, in none.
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
///   onChanged: (value) => setState(() => email = value),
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
/// shows UIKit's clear button ([GlassClearButton.textField]) over text,
/// before [suffix], 5.33 points from the edge with the text ending 9.67
/// points before it. [obscureText] shows
/// the text as dots, as a password field does. With [errorText] the rim
/// turns red and the error stands under the field in red footnote text,
/// where screen readers read it after the field. [labelText] stands above
/// the field in the secondary label color at the body size, and is what
/// screen readers name the field by; [helperText] stands under it in
/// secondary footnote text, the error in its place while there is one
/// (both this package's own, as the error is). Focus from a hardware
/// keyboard rings the field as it rings every control; a mouse over it
/// draws nothing, as over a `UITextField`, unless the style's
/// [GlassTextFieldStyle.hoverColor] says otherwise, and turns to the text
/// cursor.
///
/// With a [validator], an [onSaved] or an [initialValue] it is a field of the
/// [Form] above, as a `TextFormField` is. Keep one of them through the field's
/// life: a field that joins or leaves a form starts anew.
///
/// ```dart
/// GlassTextField(
///   placeholder: 'Email',
///   validator: (email) => email.contains('@') ? null : 'Enter your email.',
///   onSaved: (email) => account = email,
/// )
/// ```
///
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
///  * [RawGlassTextField], the core it is built on, in `raw.dart`.
///  * [GlassTextFieldStyle], its look.
///  * `GlassTextView`, a field for text of any length.
///  * `CupertinoTextField` and `CupertinoTextFormFieldRow`, Flutter's iOS
///    fields.
class const GlassTextField({
  /// The text, or null for the field's own.
  final TextEditingController? controller,

  /// The text the field starts with where it has no [controller], and goes
  /// back to with `Form.reset`; null for none.
  final String? initialValue,

  /// Checks the text and says what is wrong with it, or null for nothing: the
  /// [Form] above asks it in `validate`, and its answer shows as [errorText]
  /// does, as a `TextFormField`'s.
  ///
  /// It also takes a `FormFieldValidator<String>`.
  final String? Function(String text)? validator,

  /// Called with the text when the [Form] above saves.
  final ValueChanged<String>? onSaved,

  /// When [validator] checks the text unasked, or null for the mode of the
  /// [Form] above.
  final AutovalidateMode? autovalidateMode,

  /// The field's focus node, or null for its own.
  final FocusNode? focusNode,

  /// What stands above the field, naming it, and what accessibility reads
  /// for it unless [semanticLabel] says otherwise; null for nothing.
  final String? labelText,

  /// What the empty field shows, and what accessibility reads after its
  /// value; null for nothing.
  final String? placeholder,

  /// What stands under the field, saying what it takes, unless
  /// [errorText] stands there; null for nothing.
  final String? helperText,

  /// What is wrong with the text, shown under the field in place of
  /// [helperText]; null for nothing, or for what [validator] says.
  ///
  /// It wins over [validator]: a server's answer goes here. The [Form] above
  /// does not count it, as it does not count an `InputDecoration.errorText`, so
  /// the user can send the same text again.
  final String? errorText,

  /// What stands at the field's leading edge, or null for nothing.
  final Widget? prefix,

  /// What stands at the field's trailing edge, such as a button that shows
  /// a password, or null for nothing.
  final Widget? suffix,

  /// When the clear button shows, before [suffix]: a disc with a cross cut out,
  /// which clears the text and tells [onChanged].
  ///
  /// A disabled or read only field shows none.
  final GlassClearButtonMode clearButtonMode = GlassClearButtonMode.never,

  /// What accessibility reads for the clear button; the localized "Clear
  /// text" when null.
  final String? clearSemanticLabel,

  /// Whether the text shows as dots, as a password does.
  final bool obscureText = false,

  /// The most lines the text shows before it scrolls, or null for as many
  /// as it holds.
  final int? maxLines = 1,

  /// The fewest lines the field is tall, or null for [maxLines]: such a field
  /// is always [maxLines] tall, or as tall as its text without them.
  ///
  /// For a field that grows as the user types, set 1 here and the most it may
  /// grow to in [maxLines].
  final int? minLines,

  /// The most characters the user can type, or null for any number.
  final int? maxLength,

  /// How the text and the placeholder align in the field.
  final TextAlign textAlign = TextAlign.start,

  /// How the text scrolls past [maxLines], or null for the platform's.
  final ScrollPhysics? scrollPhysics,

  /// The controller of the text's own scroll past [maxLines], or null for
  /// the text's own; the field never disposes a given one.
  final ScrollController? scrollController,

  /// Whether the text fills the field's height, scrolling within it, as a
  /// text view's does; it needs [maxLines] and [minLines] null, and a field
  /// whose height its parent bounds.
  final bool expands = false,

  /// Builds the edit menu of the field's selection: by default
  /// [GlassEditMenu.editableText], the platform's own menu.
  ///
  /// Null does not turn the menu off: the field then shows the platform's own
  /// where one can show.
  final EditableTextContextMenuBuilder? contextMenuBuilder = _editMenu,

  /// The keyboard, or null for text on one line and multiline text on more.
  final TextInputType? keyboardType,

  /// The keyboard's action key, or null for the platform's default.
  final TextInputAction? textInputAction,

  /// How the keyboard capitalizes what the user types.
  final TextCapitalization textCapitalization = TextCapitalization.sentences,

  /// Whether the keyboard corrects what the user types.
  ///
  /// On iOS it never does in a field whose [autofillHints] name a user name or
  /// a password, where correction makes the keyboard's password bar flash.
  final bool autocorrect = true,

  /// Whether the keyboard suggests words.
  final bool enableSuggestions = true,

  /// What the platform's autofill may fill the field with, such as
  /// `AutofillHints.password`, or null for nothing.
  final Iterable<String>? autofillHints,

  /// What the field passes its text through as the user edits it.
  final List<TextInputFormatter>? inputFormatters,

  /// The keyboard's brightness, or null for the traits'; the field keeps its
  /// own look.
  final Brightness? keyboardAppearance,

  /// Whether the keyboard turns two hyphens into a dash, or null for yes
  /// unless the text is obscured.
  final SmartDashesType? smartDashesType,

  /// Whether the keyboard turns straight quotes into curly ones, or null for
  /// yes unless the text is obscured.
  final SmartQuotesType? smartQuotesType,

  /// How the field checks its spelling, or null for none.
  ///
  /// A configuration that turns the check on gives its
  /// [SpellCheckConfiguration.misspelledTextStyle], which marks a misspelled
  /// word: the field sets none itself, and an assertion asks for it.
  final SpellCheckConfiguration? spellCheckConfiguration,

  /// The undo and redo history of the text, or null for the field's own.
  final UndoHistoryController? undoController,

  /// The character each one shows as under [obscureText]: a dot by default.
  final String obscuringCharacter = '•',

  /// How [maxLength] holds what an input method composes, or null for the
  /// platform's way: most let the composing run over and cut it as it ends.
  final MaxLengthEnforcement? maxLengthEnforcement,

  /// Takes the pictures the user puts in from the keyboard on Android, as a
  /// chat does, or null for a field of text alone.
  final ContentInsertionConfiguration? contentInsertionConfiguration,

  /// Whether the keyboard may learn from what is typed; false for what it
  /// should not suggest later, on Android.
  final bool enableIMEPersonalizedLearning = true,

  /// The languages the keyboard should offer first, or null for the user's.
  final List<Locale>? hintLocales,

  /// Whether a gesture or a key selects text and an edit menu shows for it;
  /// false leaves the caret and typing.
  final bool enableInteractiveSelection = true,

  /// Whether the caret shows while the field has the focus, or null for yes
  /// unless it is [readOnly]: an app with a keypad of its own shows it in a
  /// read-only field.
  final bool? showCursor,

  /// The room around the caret that a scroll view brings into view with it.
  final EdgeInsets scrollPadding = const EdgeInsets.all(20),

  /// The handles of a selection, or null for UIKit's on a touch platform
  /// and none elsewhere.
  final TextSelectionControls? selectionControls,

  /// The width of the cursor.
  final double cursorWidth = 2,

  /// The radius of the cursor's corners, or null for iOS's 1 point;
  /// [Radius.zero] squares them.
  final Radius? cursorRadius,

  /// The cursor over the field, or null for the text cursor, and the arrow
  /// while it is disabled.
  final MouseCursor? mouseCursor,

  /// Called with the text as the user edits it.
  final ValueChanged<String>? onChanged,

  /// Called when the user finishes editing with the keyboard's action
  /// key, before [onSubmitted]; null lets the field submit and give up
  /// the focus.
  final VoidCallback? onEditingComplete,

  /// Called with the text when the user submits it from the keyboard.
  final ValueChanged<String>? onSubmitted,

  /// Called for a pointer down outside the field while it has the focus;
  /// null gives up the focus where the platform does.
  final TapRegionCallback? onTapOutside,

  /// Called for a tap on the field while it takes input, focused or not: on
  /// the text the first tap of a series, as `TextField.onTap` hears it, and
  /// around the text each tap that no button in the field takes; null for
  /// nothing.
  final VoidCallback? onTap,

  /// Whether the field takes input.
  final bool enabled = true,

  /// Whether the text shows unchanged by the user: it still takes the
  /// focus and a selection to copy, and the keyboard does not show.
  final bool readOnly = false,

  /// Whether the field takes focus when it first appears.
  final bool autofocus = false,

  /// The look, over the theme's and the field's defaults.
  final GlassTextFieldStyle? style,

  /// What accessibility reads for the field, or null for nothing.
  final String? semanticLabel,

  /// Restores the field's own text and selection, with no [controller],
  /// under this id, as a `TextField`'s; null restores nothing.
  final String? restorationId,

  /// The field's states, or null for its own: the field writes focused,
  /// hovered, disabled and error to it.
  final WidgetStatesController? statesController,
  super.key,
}) extends StatelessWidget {
  /// Creates a text field.
  this
    : assert(
        !obscureText || maxLines == 1,
        'A GlassTextField with obscureText shows one line: leave '
        'maxLines at 1, not $maxLines.',
      ),
      assert(
        obscuringCharacter.length == 1,
        'obscuringCharacter is the one character that stands for each of the '
        "text, not '$obscuringCharacter'.",
      ),
      assert(
        initialValue == null || controller == null,
        'A GlassTextField takes initialValue or a controller, not both: '
        'give the text to TextEditingController(text: ...).',
      );

  static Widget _editMenu(BuildContext context, EditableTextState state) =>
      GlassEditMenu.editableText(editableTextState: state);

  /// The space between the field and its label, its helper or its error.
  static const double _errorGap = 6;

  /// The space between the text and the clear button in a field with [border].
  ///
  /// Measured on the iOS 27.2 simulator (text field passport, "leftView /
  /// rightView, clear button"). Not measured: a filled field, which takes a
  /// rounded rect's.
  static double _clearButtonGapOf(GlassTextFieldBorderStyle border) =>
      switch (border) {
        GlassTextFieldBorderStyle.none => 2.67,
        GlassTextFieldBorderStyle.line => 4.67,
        GlassTextFieldBorderStyle.bezel ||
        GlassTextFieldBorderStyle.roundedRect ||
        GlassTextFieldBorderStyle.filled => 9.67,
      };

  /// The space between the clear button and the field's trailing edge.
  ///
  /// Measured on the iOS 27.2 simulator (text field passport, "leftView /
  /// rightView, clear button").
  static const double _clearButtonInset = 5.33;

  /// The rim of a rounded rect field, one pixel wide: black at a fifth in
  /// light and white at a fifth in dark.
  static const _hairline = GlassDynamicColor.withBrightness(
    color: Color(0x33000000),
    darkColor: Color(0x33FFFFFF),
  );

  /// The line of a line field: black in light, white in dark.
  static const _lineColor = GlassDynamicColor.withBrightness(
    color: Color(0xFF000000),
    darkColor: Color(0xFFFFFFFF),
  );

  /// The outer line of a bezel field: 128 in light and in dark.
  static const _bezelColor = Color(0xFF808080);

  /// The inner line of a bezel field: 170 in light, 85 in dark.
  static const _bezelInnerColor = GlassDynamicColor.withBrightness(
    color: Color(0xFFAAAAAA),
    darkColor: Color(0xFF555555),
  );

  /// The fill of a disabled field: 250 in light and 5 in dark.
  static const _disabledFill = GlassDynamicColor.withBrightness(
    color: Color(0xFFFAFAFA),
    darkColor: Color(0xFF050505),
  );

  /// A style from plain values: each `disabled` value applies to a disabled
  /// field, the other to every other state, and a null value keeps the
  /// default. [borderColor] leaves a field with an error to [errorColor].
  static GlassTextFieldStyle styleFrom({
    Color? backgroundColor,
    Color? disabledBackgroundColor,
    Color? borderColor,
    Color? disabledBorderColor,
    Color? foregroundColor,
    Color? disabledForegroundColor,
    Color? placeholderColor,
    Color? cursorColor,
    TextStyle? textStyle,
    TextStyle? labelTextStyle,
    TextStyle? helperTextStyle,
    Color? errorColor,
    GlassTextFieldBorderStyle? borderStyle,
    EdgeInsetsGeometry? padding,
    Color? focusColor,
    Color? hoverColor,
    GlassTextFieldBuilder? builder,
  }) => GlassTextFieldStyle(
    backgroundColor: GlassStyle.enabledOrDisabled(
      backgroundColor,
      disabledBackgroundColor,
    ),
    borderColor: borderColor == null && disabledBorderColor == null
        ? null
        : WidgetStateMapper<Color?>({
            WidgetState.error: null,
            WidgetState.disabled: disabledBorderColor,
            WidgetState.any: borderColor,
          }),
    foregroundColor: GlassStyle.enabledOrDisabled(
      foregroundColor,
      disabledForegroundColor,
    ),
    placeholderColor: GlassStyle.allOrNull(placeholderColor),
    cursorColor: GlassStyle.allOrNull(cursorColor),
    textStyle: GlassStyle.allOrNull(textStyle),
    labelTextStyle: labelTextStyle,
    helperTextStyle: helperTextStyle,
    errorColor: errorColor,
    borderStyle: borderStyle,
    padding: padding,
    focusColor: focusColor,
    hoverColor: hoverColor,
    builder: builder,
  );

  @override
  Widget build(BuildContext context) {
    final validator = this.validator;
    final onSaved = this.onSaved;
    if (validator == null && onSaved == null && initialValue == null) {
      return _field(
        context,
        controller: controller,
        errorText: errorText,
        onChanged: onChanged,
        restorationId: restorationId,
      );
    }
    return FormText(
      controller: controller,
      initialValue: initialValue,
      validator: validator == null ? null : (text) => validator(text ?? ''),
      onSaved: onSaved == null ? null : (text) => onSaved(text ?? ''),
      autovalidateMode: autovalidateMode,
      enabled: enabled,
      restorationId: restorationId,
      onChanged: onChanged,
      text:
          (
            context, {
            required controller,
            required errorText,
            required onChanged,
          }) => _field(
            context,
            controller: controller,
            errorText: this.errorText ?? errorText,
            onChanged: onChanged,
          ),
    );
  }

  Widget _field(
    BuildContext context, {
    required TextEditingController? controller,
    required String? errorText,
    required ValueChanged<String>? onChanged,
    String? restorationId,
  }) {
    final look = GlassTheme.resolveStyle(context, style, _defaults(context));
    return RawGlassTextField(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      onEditingComplete: onEditingComplete,
      onSubmitted: onSubmitted,
      onTapOutside: onTapOutside,
      onTap: onTap,
      enabled: enabled,
      readOnly: readOnly,
      autofocus: autofocus,
      obscureText: obscureText,
      maxLines: maxLines,
      minLines: minLines,
      maxLength: maxLength,
      textAlign: textAlign,
      scrollPhysics: scrollPhysics,
      scrollController: scrollController,
      expands: expands,
      contextMenuBuilder: contextMenuBuilder,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      autocorrect: autocorrect,
      enableSuggestions: enableSuggestions,
      autofillHints: autofillHints,
      inputFormatters: inputFormatters,
      keyboardAppearance: keyboardAppearance,
      smartDashesType: smartDashesType,
      smartQuotesType: smartQuotesType,
      spellCheckConfiguration: spellCheckConfiguration,
      undoController: undoController,
      obscuringCharacter: obscuringCharacter,
      maxLengthEnforcement: maxLengthEnforcement,
      contentInsertionConfiguration: contentInsertionConfiguration,
      enableIMEPersonalizedLearning: enableIMEPersonalizedLearning,
      hintLocales: hintLocales,
      enableInteractiveSelection: enableInteractiveSelection,
      showCursor: showCursor,
      scrollPadding: scrollPadding,
      selectionControls: selectionControls,
      cursorWidth: cursorWidth,
      cursorRadius: cursorRadius,
      mouseCursor: mouseCursor,
      semanticLabel: semanticLabel ?? labelText,
      semanticHint: placeholder,
      restorationId: restorationId,
      states: {if (errorText != null) WidgetState.error},
      statesController: statesController,
      builder:
          look.builder ??
          (context, details) => _TextFieldLook(
            details: details,
            style: look,
            labelText: labelText,
            placeholder: placeholder,
            helperText: helperText,
            errorText: errorText,
            prefix: prefix,
            suffix: suffix,
            clearButtonMode: clearButtonMode,
            clearSemanticLabel: clearSemanticLabel,
            expands: expands,
          ),
    );
  }

  GlassTextFieldStyle _defaults(BuildContext context) {
    final given = GlassTheme.givenStyle(context, style);
    final border = given?.borderStyle ?? GlassTextFieldBorderStyle.none;
    final red = given?.errorColor ?? GlassTheme.colorsOf(context).destructive;
    const clear = Color(0x00000000);
    return GlassTextFieldStyle(
      backgroundColor: switch (border) {
        GlassTextFieldBorderStyle.roundedRect =>
          const WidgetStateMapper<Color?>({
            WidgetState.disabled: GlassTextField._disabledFill,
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
          GlassTextFieldBorderStyle.line => GlassTextField._lineColor,
          GlassTextFieldBorderStyle.bezel => GlassTextField._bezelColor,
          GlassTextFieldBorderStyle.roundedRect => GlassTextField._hairline,
        },
      }),
      borderStyle: border,
      foregroundColor: WidgetStatePropertyAll(
        GlassTheme.colorsOf(context).label,
      ),
      placeholderColor: const WidgetStatePropertyAll(TextPlaceholder.color),
      cursorColor: WidgetStatePropertyAll(GlassTheme.caretColorOf(context)),
      textStyle: WidgetStatePropertyAll(
        GlassTheme.textStyleOf(context, _textRole),
      ),
      errorColor: red,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        DiagnosticsProperty<TextEditingController>(
          'controller',
          controller,
          defaultValue: null,
        ),
      )
      ..add(StringProperty('initialValue', initialValue, defaultValue: null))
      ..add(
        ObjectFlagProperty<String? Function(String text)>.has(
          'validator',
          validator,
        ),
      )
      ..add(ObjectFlagProperty<ValueChanged<String>>.has('onSaved', onSaved))
      ..add(
        EnumProperty<AutovalidateMode>(
          'autovalidateMode',
          autovalidateMode,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<FocusNode>(
          'focusNode',
          focusNode,
          defaultValue: null,
        ),
      )
      ..add(StringProperty('labelText', labelText, defaultValue: null))
      ..add(StringProperty('placeholder', placeholder, defaultValue: null))
      ..add(StringProperty('helperText', helperText, defaultValue: null))
      ..add(StringProperty('errorText', errorText, defaultValue: null))
      ..add(
        EnumProperty<GlassClearButtonMode>(
          'clearButtonMode',
          clearButtonMode,
          defaultValue: GlassClearButtonMode.never,
        ),
      )
      ..add(
        StringProperty(
          'clearSemanticLabel',
          clearSemanticLabel,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'obscureText',
          obscureText,
          defaultValue: false,
        ),
      )
      ..add(IntProperty('maxLines', maxLines, defaultValue: 1))
      ..add(IntProperty('minLines', minLines, defaultValue: null))
      ..add(IntProperty('maxLength', maxLength, defaultValue: null))
      ..add(
        EnumProperty<TextAlign>(
          'textAlign',
          textAlign,
          defaultValue: TextAlign.start,
        ),
      )
      ..add(
        DiagnosticsProperty<ScrollPhysics>(
          'scrollPhysics',
          scrollPhysics,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<ScrollController>(
          'scrollController',
          scrollController,
          defaultValue: null,
        ),
      )
      ..add(DiagnosticsProperty<bool>('expands', expands, defaultValue: false))
      ..add(
        ObjectFlagProperty<EditableTextContextMenuBuilder>.has(
          'contextMenuBuilder',
          contextMenuBuilder,
        ),
      )
      ..add(
        DiagnosticsProperty<TextInputType>(
          'keyboardType',
          keyboardType,
          defaultValue: null,
        ),
      )
      ..add(
        EnumProperty<TextInputAction>(
          'textInputAction',
          textInputAction,
          defaultValue: null,
        ),
      )
      ..add(
        EnumProperty<TextCapitalization>(
          'textCapitalization',
          textCapitalization,
          defaultValue: TextCapitalization.sentences,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'autocorrect',
          autocorrect,
          defaultValue: true,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'enableSuggestions',
          enableSuggestions,
          defaultValue: true,
        ),
      )
      ..add(
        IterableProperty<String>(
          'autofillHints',
          autofillHints,
          defaultValue: null,
        ),
      )
      ..add(
        IterableProperty<TextInputFormatter>(
          'inputFormatters',
          inputFormatters,
          defaultValue: null,
        ),
      )
      ..add(
        EnumProperty<Brightness>(
          'keyboardAppearance',
          keyboardAppearance,
          defaultValue: null,
        ),
      )
      ..add(
        EnumProperty<SmartDashesType>(
          'smartDashesType',
          smartDashesType,
          defaultValue: null,
        ),
      )
      ..add(
        EnumProperty<SmartQuotesType>(
          'smartQuotesType',
          smartQuotesType,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<SpellCheckConfiguration>(
          'spellCheckConfiguration',
          spellCheckConfiguration,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<UndoHistoryController>(
          'undoController',
          undoController,
          defaultValue: null,
        ),
      )
      ..add(
        StringProperty(
          'obscuringCharacter',
          obscuringCharacter,
          defaultValue: '•',
        ),
      )
      ..add(
        EnumProperty<MaxLengthEnforcement>(
          'maxLengthEnforcement',
          maxLengthEnforcement,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<ContentInsertionConfiguration>(
          'contentInsertionConfiguration',
          contentInsertionConfiguration,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'enableIMEPersonalizedLearning',
          enableIMEPersonalizedLearning,
          defaultValue: true,
        ),
      )
      ..add(
        IterableProperty<Locale>(
          'hintLocales',
          hintLocales,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'enableInteractiveSelection',
          enableInteractiveSelection,
          defaultValue: true,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>('showCursor', showCursor, defaultValue: null),
      )
      ..add(
        DiagnosticsProperty<EdgeInsets>(
          'scrollPadding',
          scrollPadding,
          defaultValue: const EdgeInsets.all(20),
        ),
      )
      ..add(
        DiagnosticsProperty<TextSelectionControls>(
          'selectionControls',
          selectionControls,
          defaultValue: null,
        ),
      )
      ..add(DoubleProperty('cursorWidth', cursorWidth, defaultValue: 2))
      ..add(
        DiagnosticsProperty<Radius>(
          'cursorRadius',
          cursorRadius,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<MouseCursor>(
          'mouseCursor',
          mouseCursor,
          defaultValue: null,
        ),
      )
      ..add(
        ObjectFlagProperty<ValueChanged<String>>.has('onChanged', onChanged),
      )
      ..add(
        ObjectFlagProperty<VoidCallback>.has(
          'onEditingComplete',
          onEditingComplete,
        ),
      )
      ..add(
        ObjectFlagProperty<ValueChanged<String>>.has(
          'onSubmitted',
          onSubmitted,
        ),
      )
      ..add(
        ObjectFlagProperty<TapRegionCallback>.has('onTapOutside', onTapOutside),
      )
      ..add(ObjectFlagProperty<VoidCallback>.has('onTap', onTap))
      ..add(DiagnosticsProperty<bool>('enabled', enabled, defaultValue: true))
      ..add(
        DiagnosticsProperty<bool>('readOnly', readOnly, defaultValue: false),
      )
      ..add(
        DiagnosticsProperty<bool>('autofocus', autofocus, defaultValue: false),
      )
      ..add(
        DiagnosticsProperty<GlassTextFieldStyle>(
          'style',
          style,
          defaultValue: null,
        ),
      )
      ..add(StringProperty('semanticLabel', semanticLabel, defaultValue: null))
      ..add(StringProperty('restorationId', restorationId, defaultValue: null))
      ..add(
        DiagnosticsProperty<WidgetStatesController>(
          'statesController',
          statesController,
          defaultValue: null,
        ),
      );
  }
}

class const _TextFieldLook({
  required final GlassTextFieldDetails details,
  required final GlassTextFieldStyle style,
  required final String? labelText,
  required final String? placeholder,
  required final String? helperText,
  required final String? errorText,
  required final Widget? prefix,
  required final Widget? suffix,
  required final GlassClearButtonMode clearButtonMode,
  required final String? clearSemanticLabel,
  required final bool expands,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final states = details.states;
    final resolve = StateColors(context, states);
    final scale = GlassTextScale.of(context, role: _textRole);
    final foreground = resolve(
      style.foregroundColor,
      const Color(0xFF000000),
    );
    final text = scale.resolve(
      style.textStyle!.resolve(states)!.copyWith(color: foreground),
    );
    final cursor = resolve(style.cursorColor, GlassColors.caret);
    final one = details.maxLines == 1;
    final placeholder = this.placeholder;
    final shown = Stack(
      fit: expands ? StackFit.expand : StackFit.loose,
      children: [
        if (placeholder != null)
          Positioned.fill(
            child: TextPlaceholder(
              controller: details.controller,
              text: placeholder,
              style: text.copyWith(
                color: resolve(style.placeholderColor, TextPlaceholder.color),
              ),
              scale: scale,
              textAlign: details.textAlign,
              maxLines: details.maxLines,
            ),
          ),
        details.text(
          style: text,
          cursorColor: cursor,
          scale: scale,
          loupeBuilder: GlassTextLoupe.builder,
        ),
      ],
    );
    final border = style.borderStyle ?? GlassTextFieldBorderStyle.none;
    final lineColor = resolve(style.borderColor, GlassTextField._hairline);
    final given = style.padding?.resolve(Directionality.of(context));
    final inset =
        given ??
        EdgeInsets.symmetric(
          horizontal: border.textInset,
          vertical: one ? 0 : border.lineInset,
        );
    final (start, trailing) = switch (Directionality.of(context)) {
      TextDirection.ltr => (inset.left, inset.right),
      TextDirection.rtl => (inset.right, inset.left),
    };
    final content = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: math.max(
          border.height,
          (scale.readerLineHeight(text) ??
                  _textRole.lineHeightFor(scale.scaler)) +
              border.lineRoom,
        ),
      ),
      child: _withClearButton(text, scale, (clear) {
        final end = clear == null
            ? (suffix == null || given != null ? trailing : 0.0)
            : GlassTextField._clearButtonGapOf(border);
        return Row(
          children: [
            ?prefix,
            Expanded(
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  start: start,
                  end: end,
                  top: inset.top,
                  bottom: inset.bottom,
                ),
                child: expands
                    ? SizedBox(height: double.infinity, child: shown)
                    : shown,
              ),
            ),
            ?clear,
            ?suffix,
          ],
        );
      }),
    );
    final fill = resolve(style.backgroundColor, const Color(0x00000000));
    // One pair of widgets for every border and fill, so the prefix and the
    // suffix keep their state as either changes.
    final field = CustomPaint(
      foregroundPainter: switch (border) {
        GlassTextFieldBorderStyle.line => _Lines(outer: lineColor),
        GlassTextFieldBorderStyle.bezel => _Lines(
          outer: lineColor,
          inner: GlassDynamicColor.resolve(
            GlassTextField._bezelInnerColor,
            context,
          ),
        ),
        _ => null,
      },
      child: DecoratedBox(
        decoration: switch (border) {
          GlassTextFieldBorderStyle.roundedRect => ShapeDecoration(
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
          GlassTextFieldBorderStyle.filled => BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(
              GlassTextFieldBorderStyle.filledRadius,
            ),
          ),
          _ => BoxDecoration(color: fill.a > 0 ? fill : null),
        },
        child: content,
      ),
    );
    final ringed = GlassHighlightPaint(
      statesListenable: details.statesListenable,
      focusColor: style.focusColor,
      hoverColor: style.hoverColor ?? GlassHighlightsInternal.noHover,
      shape: LiquidRoundedRectangle(radius: border.cornerRadius),
      child: field,
    );
    final label = labelText;
    final error = errorText;
    final note = error ?? helperText;
    final secondary = GlassTheme.colorsOf(context).secondaryLabel;
    // A form has the screen reader say what is wrong as it checks its fields
    // where the system takes an announcement: Android takes none.
    final spoken = error != null && !MediaQuery.supportsAnnounceOf(context);
    // The label and the note come and go around the field.
    return KeptChild(
      around: (field) => label == null && note == null
          ? field
          : Column(
              mainAxisSize: expands ? MainAxisSize.max : MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (label != null)
                  Padding(
                    padding: EdgeInsetsDirectional.only(
                      start: start,
                      end: trailing,
                      bottom: GlassTextField._errorGap,
                    ),
                    child: ExcludeSemantics(
                      child: GlassDefaultTextStyle(
                        role: GlassTextRole.body,
                        style: TextStyle(
                          color: secondary,
                        ).merge(style.labelTextStyle),
                        child: Text(label),
                      ),
                    ),
                  ),
                if (expands) Expanded(child: field) else field,
                if (note != null)
                  Padding(
                    padding: EdgeInsetsDirectional.only(
                      start: start,
                      end: trailing,
                      top: GlassTextField._errorGap,
                    ),
                    child: GlassDefaultTextStyle(
                      role: GlassTextRole.footnote,
                      style: TextStyle(color: secondary)
                          .merge(style.helperTextStyle)
                          .copyWith(
                            color: error == null
                                ? null
                                : style.errorColor ??
                                      GlassTheme.colorsOf(context).destructive,
                          ),
                      child: Semantics(
                        container: spoken,
                        liveRegion: spoken ? true : null,
                        child: Text(note),
                      ),
                    ),
                  ),
              ],
            ),
      child: ringed,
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
    final button = !shows || clear == null
        ? null
        : Padding(
            padding: const EdgeInsetsDirectional.only(
              end: GlassTextField._clearButtonInset,
            ),
            // One that shows while the text has the focus goes as it takes it,
            // and the focus falls back into the text: Tab passes it by.
            child: ExcludeFocusTraversal(
              excluding: clearButtonMode == GlassClearButtonMode.whileEditing,
              child: GlassClearButton.textField(
                onPressed: clear,
                semanticLabel: clearSemanticLabel,
                focusColor: style.focusColor,
                hoverColor: style.hoverColor,
                fontSize: scale.scaler.scale(text.fontSize ?? _textRole.size),
              ),
            ),
          );
    // The same widgets with a clear button and without.
    return TextEmptyBuilder(
      controller: details.controller,
      builder: (context, {required empty}) => row(empty ? null : button),
    );
  }
}

/// The line around a field, [outer], and a bezel's second one inside it,
/// [inner], one point each.
class _Lines({required final Color outer, final Color? inner})
    extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final box = Offset.zero & size;
    canvas.drawRect(box.deflate(0.5), stroke..color = outer);
    if (inner case final inner?) {
      canvas.drawRect(box.deflate(1.5), stroke..color = inner);
    }
  }

  @override
  bool shouldRepaint(_Lines oldDelegate) =>
      oldDelegate.outer != outer || oldDelegate.inner != inner;
}

const _textRole = GlassTextRole.body;
