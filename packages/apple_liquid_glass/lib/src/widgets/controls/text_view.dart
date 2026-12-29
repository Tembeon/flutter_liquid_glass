import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/surfaces/highlight.dart';
import 'package:apple_liquid_glass/src/widgets/controls/parent_scroll_behavior.dart';
import 'package:apple_liquid_glass/src/widgets/controls/scroll_indicator.dart';
import 'package:apple_liquid_glass/src/widgets/controls/state_colors.dart';
import 'package:apple_liquid_glass/src/widgets/controls/text_loupe.dart';
import 'package:apple_liquid_glass/src/widgets/controls/text_placeholder.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/edit_menu.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/raw.dart' show revealGlassText;

part 'package:apple_liquid_glass/src/widgets/controls/text_view.style.g.dart';

/// The look of a [GlassTextView], like Flutter's `ButtonStyle`.
///
/// [foregroundColor], [placeholderColor], [cursorColor] and [textStyle] resolve
/// against the view's states (focused, hovered, disabled) and fall through,
/// state by state, from this style to the theme's to the view's defaults: a
/// null for a state leaves that state to the next one, and the text styles a
/// state resolves to on more than one of them merge attribute by attribute.
///
/// See also:
///
///  * [GlassTextView], the view it styles, and [GlassTextView.styleFrom],
///    which builds one from plain values.
///  * `GlassTextFieldStyle`, the look of a text field, with the border,
///    error and fill a text view does not draw.
@immutable
final class const GlassTextViewStyle({
  /// The color of the text; the label of [GlassTheme.colorsOf] by default.
  final WidgetStateProperty<Color?>? foregroundColor,

  /// The color of [GlassTextView.placeholder]; by default UIKit's
  /// placeholderText at standard contrast, whatever the contrast, as a text
  /// field's.
  final WidgetStateProperty<Color?>? placeholderColor,

  /// The color of the text cursor, of the selection's grabbers, and at a fifth
  /// of its alpha (0.35 in dark) of the selection; by default the tint's,
  /// UIKit's legacy blues with the default system tint
  /// ([GlassTheme.caretColorOf]).
  ///
  /// Measured (text field passport, "Caret, selection, marked text colours").
  final WidgetStateProperty<Color?>? cursorColor,

  /// The text style of the text and the placeholder: the theme's body style,
  /// 17 points regular, by default.
  ///
  /// Its color does nothing: [foregroundColor] colors the text and
  /// [placeholderColor] the placeholder.
  ///
  /// Measured on the iOS 27.2 simulator (text field passport, "Text view").
  final WidgetStateProperty<TextStyle?>? textStyle,

  /// The space between the view's edges and its text; by default 8 at the
  /// top and the bottom and 5 at the sides.
  final EdgeInsetsGeometry? padding,

  /// The ring around the view focused from the keyboard; null derives it from
  /// systemBlue as every control's, and a transparent color draws none.
  final Color? focusColor,
}) extends GlassStyle<GlassTextViewStyle> with _$GlassTextViewStyle {
  /// Creates a style.
  this;
}

/// An iOS text view: text of any length that fills its box with no border
/// and scrolls within it, its scroll indicator showing while it scrolls.
///
/// UIKit: `UITextView`. SwiftUI: `TextEditor`. Flutter: a `TextField` with
/// `expands` and no decoration.
///
/// ```dart
/// SizedBox(
///   height: 200,
///   child: GlassTextView(controller: notes),
/// )
/// ```
///
/// [placeholder] stands where the text will while there is none, and
/// [maxLength] and [inputFormatters] hold what the user may type. A counter is
/// a [ValueListenableBuilder] on the [controller] beside the view:
///
/// ```dart
/// Column(
///   crossAxisAlignment: CrossAxisAlignment.end,
///   children: [
///     SizedBox(
///       height: 120,
///       child: GlassTextView(
///         controller: notes,
///         placeholder: 'What did you see?',
///         maxLength: 140,
///       ),
///     ),
///     ValueListenableBuilder(
///       valueListenable: notes,
///       builder: (context, value, _) =>
///           Text('${140 - value.text.characters.length}'),
///     ),
///   ],
/// )
/// ```
///
/// It fills the height it is given, so give it one. The text is the body style
/// in the label color, 8 points inside the top and the bottom and 5 inside the
/// sides, and [style] sets its text style, its colors and that space; the
/// scroll indicator is a [GlassScrollIndicator]'s, 3 points in from the
/// trailing edge, which a held finger grabs. Input, focus, the selection, the
/// loupe and the edit menu are [RawGlassTextField]'s.
///
/// Fidelity. Measured on the iOS 27.2 simulator (`UITextView`): the insets and
/// the scroll indicator (text field passport, "Text view"). The placeholder,
/// which UIKit's text view does not have, is a text field's.
///
/// See also:
///
///  * [GlassTextViewStyle], its look.
///  * `GlassTextField`, a field of a few lines, with a label, an error and a
///    place in a [Form].
///  * [RawGlassTextField], the core it is built on, in `raw.dart`.
///  * `TextField`, whose `expands` form Flutter offers.
class const GlassTextView({
  /// The text, or null for the view's own.
  final TextEditingController? controller,

  /// The view's focus node, or null for its own.
  final FocusNode? focusNode,

  /// The controller of the text's scroll, which the scroll indicator
  /// follows, or null for the view's own.
  final ScrollController? scrollController,

  /// What the empty view shows, and what accessibility reads after its
  /// value; null for nothing.
  final String? placeholder,

  /// The most characters the user can type, or null for any number.
  final int? maxLength,

  /// How the text and the placeholder align in the view.
  final TextAlign textAlign = TextAlign.start,

  /// What the view passes its text through as the user edits it.
  final List<TextInputFormatter>? inputFormatters,

  /// Builds the edit menu of the view's selection: by default
  /// [GlassEditMenu.editableText], the platform's own menu.
  ///
  /// Null does not turn the menu off: the view then shows the platform's own
  /// where one can show.
  final EditableTextContextMenuBuilder? contextMenuBuilder = _editMenu,

  /// Called with the text as the user edits it.
  final ValueChanged<String>? onChanged,

  /// Called when the user finishes editing with the keyboard's action key,
  /// where [textInputAction] gives the keyboard one, before [onSubmitted]; null
  /// lets the view submit and give up the focus.
  final VoidCallback? onEditingComplete,

  /// Called with the text when the user submits it from the keyboard, where
  /// [textInputAction] gives it a key for that.
  final ValueChanged<String>? onSubmitted,

  /// Called for a pointer down outside the view while it has the focus;
  /// null gives up the focus where the platform does.
  final TapRegionCallback? onTapOutside,

  /// Called for a tap on the view while it takes input, focused or not: the
  /// first tap of a series on the text; null for nothing.
  final VoidCallback? onTap,

  /// The keyboard the view raises: multiline by default.
  final TextInputType keyboardType = TextInputType.multiline,

  /// What the keyboard capitalizes: sentences by default.
  final TextCapitalization textCapitalization = TextCapitalization.sentences,

  /// Whether the keyboard corrects spelling.
  final bool autocorrect = true,

  /// Whether the keyboard suggests words.
  final bool enableSuggestions = true,

  /// What the platform's autofill may fill the view with, such as
  /// `AutofillHints.fullStreetAddress`, or null for nothing.
  final Iterable<String>? autofillHints,

  /// The keyboard's action key, or null for the one that starts a new line.
  final TextInputAction? textInputAction,

  /// The keyboard's brightness, or null for the traits'; the view keeps its
  /// own look.
  final Brightness? keyboardAppearance,

  /// Whether the keyboard turns two hyphens into a dash, or null for yes; a
  /// view for code turns it off.
  final SmartDashesType? smartDashesType,

  /// Whether the keyboard turns straight quotes into curly ones, or null for
  /// yes; a view for code turns it off.
  final SmartQuotesType? smartQuotesType,

  /// How the view checks its spelling, or null for none.
  ///
  /// A configuration that turns the check on gives its
  /// [SpellCheckConfiguration.misspelledTextStyle], which marks a misspelled
  /// word: the view sets none itself, and an assertion asks for it.
  final SpellCheckConfiguration? spellCheckConfiguration,

  /// The undo and redo history of the text, or null for the view's own.
  final UndoHistoryController? undoController,

  /// How [maxLength] holds what an input method composes, or null for the
  /// platform's way: most let the composing run over and cut it as it ends.
  final MaxLengthEnforcement? maxLengthEnforcement,

  /// Takes the pictures the user puts in from the keyboard on Android, as a
  /// chat does, or null for a view of text alone.
  final ContentInsertionConfiguration? contentInsertionConfiguration,

  /// Whether the keyboard may learn from what is typed; false for what it
  /// should not suggest later, on Android.
  final bool enableIMEPersonalizedLearning = true,

  /// The languages the keyboard should offer first, or null for the user's.
  final List<Locale>? hintLocales,

  /// Whether a gesture or a key selects text and an edit menu shows for it;
  /// false leaves the caret and typing.
  final bool enableInteractiveSelection = true,

  /// Whether the caret shows while the view has the focus, or null for yes
  /// unless it is [readOnly]: an app with a keypad of its own shows it in a
  /// read-only view.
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

  /// The cursor over the view, or null for the text cursor, and the arrow
  /// while it is disabled.
  final MouseCursor? mouseCursor,

  /// How the text scrolls, or null for the platform's.
  final ScrollPhysics? scrollPhysics,

  /// Whether the view takes input.
  final bool enabled = true,

  /// Whether the text can be selected and copied but not edited.
  final bool readOnly = false,

  /// Whether the view takes focus when it first appears.
  final bool autofocus = false,

  /// The look, over the theme's and the view's defaults.
  final GlassTextViewStyle? style,

  /// What accessibility reads for the view, or null for nothing.
  final String? semanticLabel,

  /// Restores the view's own text, with no [controller], under this id;
  /// null restores nothing.
  final String? restorationId,

  /// The view's states, or null for its own: the view writes focused,
  /// hovered and disabled to it.
  final WidgetStatesController? statesController,
  super.key,
}) extends StatefulWidget {
  /// Creates a text view.
  this;

  /// A style from plain values: `disabledForegroundColor` applies to a
  /// disabled view, the other values to every state, and a null value keeps the
  /// default.
  ///
  /// ```dart
  /// GlassTextView(
  ///   style: GlassTextView.styleFrom(
  ///     textStyle: const TextStyle(fontFamily: 'Menlo', fontSize: 15),
  ///     padding: const EdgeInsets.all(16),
  ///   ),
  /// )
  /// ```
  static GlassTextViewStyle styleFrom({
    Color? foregroundColor,
    Color? disabledForegroundColor,
    Color? placeholderColor,
    Color? cursorColor,
    TextStyle? textStyle,
    EdgeInsetsGeometry? padding,
    Color? focusColor,
  }) => GlassTextViewStyle(
    foregroundColor: GlassStyle.enabledOrDisabled(
      foregroundColor,
      disabledForegroundColor,
    ),
    placeholderColor: GlassStyle.allOrNull(placeholderColor),
    cursorColor: GlassStyle.allOrNull(cursorColor),
    textStyle: GlassStyle.allOrNull(textStyle),
    padding: padding,
    focusColor: focusColor,
  );

  static Widget _editMenu(BuildContext context, EditableTextState state) =>
      GlassEditMenu.editableText(editableTextState: state);

  /// The space between the view's edges and its text by default
  /// ([GlassTextViewStyle.padding]): 8 at the top and the bottom, 5 at the
  /// sides.
  static const EdgeInsets _textInset = EdgeInsets.symmetric(
    horizontal: 5,
    vertical: 8,
  );

  @override
  State<GlassTextView> createState() => _GlassTextViewState();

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
      ..add(
        DiagnosticsProperty<FocusNode>(
          'focusNode',
          focusNode,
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
      ..add(StringProperty('placeholder', placeholder, defaultValue: null))
      ..add(IntProperty('maxLength', maxLength, defaultValue: null))
      ..add(
        EnumProperty<TextAlign>(
          'textAlign',
          textAlign,
          defaultValue: TextAlign.start,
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
        ObjectFlagProperty<EditableTextContextMenuBuilder>.has(
          'contextMenuBuilder',
          contextMenuBuilder,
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
      ..add(
        DiagnosticsProperty<TextInputType>(
          'keyboardType',
          keyboardType,
          defaultValue: TextInputType.multiline,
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
        EnumProperty<TextInputAction>(
          'textInputAction',
          textInputAction,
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
        DiagnosticsProperty<ScrollPhysics>(
          'scrollPhysics',
          scrollPhysics,
          defaultValue: null,
        ),
      )
      ..add(DiagnosticsProperty<bool>('enabled', enabled, defaultValue: true))
      ..add(
        DiagnosticsProperty<bool>('readOnly', readOnly, defaultValue: false),
      )
      ..add(
        DiagnosticsProperty<bool>('autofocus', autofocus, defaultValue: false),
      )
      ..add(
        DiagnosticsProperty<GlassTextViewStyle>(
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

class _GlassTextViewState() extends State<GlassTextView> {
  ScrollController? _ownScroll;

  ScrollController get _scroll =>
      widget.scrollController ?? (_ownScroll ??= ScrollController());

  @override
  void dispose() {
    _ownScroll?.dispose();
    super.dispose();
  }

  static GlassTextViewStyle _defaults(BuildContext context) =>
      GlassTextViewStyle(
        foregroundColor: WidgetStatePropertyAll(
          GlassTheme.colorsOf(context).label,
        ),
        placeholderColor: const WidgetStatePropertyAll(TextPlaceholder.color),
        cursorColor: WidgetStatePropertyAll(GlassTheme.caretColorOf(context)),
        textStyle: WidgetStatePropertyAll(
          GlassTheme.textStyleOf(context, _textRole),
        ),
        padding: GlassTextView._textInset,
      );

  @override
  Widget build(BuildContext context) {
    final look = GlassTheme.resolveStyle(
      context,
      widget.style,
      _defaults(context),
    );
    final scroll = _scroll;
    // Around the field, whose press of the caret waits for the hold that grabs
    // the indicator.
    return GlassScrollIndicator(
      controller: scroll,
      child: _field(look, scroll),
    );
  }

  Widget _field(GlassTextViewStyle look, ScrollController scroll) =>
      RawGlassTextField(
        controller: widget.controller,
        focusNode: widget.focusNode,
        onChanged: widget.onChanged,
        onEditingComplete: widget.onEditingComplete,
        onSubmitted: widget.onSubmitted,
        onTap: widget.onTap,
        onTapOutside: widget.onTapOutside,
        maxLength: widget.maxLength,
        textAlign: widget.textAlign,
        inputFormatters: widget.inputFormatters,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        keyboardAppearance: widget.keyboardAppearance,
        autofillHints: widget.autofillHints,
        smartDashesType: widget.smartDashesType,
        smartQuotesType: widget.smartQuotesType,
        selectionControls: widget.selectionControls,
        cursorWidth: widget.cursorWidth,
        cursorRadius: widget.cursorRadius,
        mouseCursor: widget.mouseCursor,
        spellCheckConfiguration: widget.spellCheckConfiguration,
        undoController: widget.undoController,
        maxLengthEnforcement: widget.maxLengthEnforcement,
        contentInsertionConfiguration: widget.contentInsertionConfiguration,
        enableIMEPersonalizedLearning: widget.enableIMEPersonalizedLearning,
        hintLocales: widget.hintLocales,
        enableInteractiveSelection: widget.enableInteractiveSelection,
        showCursor: widget.showCursor,
        scrollPadding: widget.scrollPadding,
        scrollPhysics: widget.scrollPhysics,
        textCapitalization: widget.textCapitalization,
        autocorrect: widget.autocorrect,
        enableSuggestions: widget.enableSuggestions,
        enabled: widget.enabled,
        readOnly: widget.readOnly,
        autofocus: widget.autofocus,
        semanticLabel: widget.semanticLabel,
        semanticHint: widget.placeholder,
        restorationId: widget.restorationId,
        statesController: widget.statesController,
        maxLines: null,
        expands: true,
        scrollController: scroll,
        contextMenuBuilder: widget.contextMenuBuilder,
        builder: (context, details) => GlassHighlightPaint(
          statesListenable: details.statesListenable,
          focusColor: look.focusColor,
          hoverColor: GlassHighlightsInternal.noHover,
          shape: const LiquidRoundedRectangle(radius: 0),
          child: _text(context, details, look),
        ),
      );

  Widget _text(
    BuildContext context,
    GlassTextFieldDetails details,
    GlassTextViewStyle look,
  ) {
    final states = details.states;
    final scale = GlassTextScale.of(context, role: _textRole);
    final resolve = StateColors(context, states);
    final text = scale.resolve(
      look.textStyle!
          .resolve(states)!
          .copyWith(color: resolve(look.foregroundColor)),
    );
    final placeholder = widget.placeholder;
    return Padding(
      padding: look.padding!,
      child: ScrollConfiguration(
        behavior: _Unindicated(ScrollConfiguration.of(context)),
        // The same stack with a placeholder and without, so the text keeps
        // its state; the size the text takes by itself.
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            if (placeholder != null)
              Positioned.fill(
                child: TextPlaceholder(
                  controller: details.controller,
                  text: placeholder,
                  style: text.copyWith(
                    color: resolve(
                      look.placeholderColor,
                      TextPlaceholder.color,
                    ),
                  ),
                  scale: scale,
                  textAlign: details.textAlign,
                  maxLines: null,
                ),
              ),
            details.text(
              style: text,
              cursorColor: resolve(look.cursorColor),
              scale: scale,
              loupeBuilder: GlassTextLoupe.builder,
            ),
          ],
        ),
      ),
    );
  }
}

/// The scroll behavior of the text: its [parent]'s without a scrollbar, since
/// the view draws the indicator itself and Flutter's text asks the behavior
/// for one over its lines.
final class const _Unindicated(super.parent) extends ParentScrollBehavior {
  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}

const _textRole = GlassTextRole.body;
