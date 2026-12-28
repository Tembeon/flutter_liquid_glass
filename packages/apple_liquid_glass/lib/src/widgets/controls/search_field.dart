import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/foundation/direction.dart';
import 'package:apple_liquid_glass/src/foundation/typography.dart';
import 'package:apple_liquid_glass/src/surfaces/highlight.dart';
import 'package:apple_liquid_glass/src/widgets/controls/clear_button.dart';
import 'package:apple_liquid_glass/src/widgets/controls/search_glyphs.dart';
import 'package:apple_liquid_glass/src/widgets/controls/state_colors.dart';
import 'package:apple_liquid_glass/src/widgets/controls/text_empty_builder.dart';
import 'package:apple_liquid_glass/src/widgets/controls/text_loupe.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/edit_menu.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/raw.dart' show GlassSearchFieldDetails;

part 'package:apple_liquid_glass/src/widgets/controls/search_field.style.g.dart';

/// The look of a [GlassSearchField], like Flutter's `ButtonStyle`.
///
/// Every property but [focusColor], [hoverColor] and [builder] resolves
/// against the field's states (focused, pressed, hovered, disabled) and
/// falls through, state by state, from this style to the theme's to the
/// field's defaults: a null for a state leaves that state to the next one.
///
/// See also:
///
///  * [GlassSearchField], the field it styles, and
///    [GlassSearchField.styleFrom], which builds one from plain values.
///  * [RawGlassSearchField], its core, in `raw.dart`.
@immutable
final class const GlassSearchFieldStyle({
  /// A tint over the field's glass, or, disabled, the plain fill that
  /// replaces it; by default no tint, and disabled 0x767680 at 6 percent in
  /// light and 12 percent in dark.
  final WidgetStateProperty<Color?>? backgroundColor,

  /// The color of the text; the label of [GlassTheme.colorsOf] by default.
  final WidgetStateProperty<Color?>? foregroundColor,

  /// The color of the placeholder; by default secondaryLabel while the field
  /// has the focus, and lighter on the glass without it.
  final WidgetStateProperty<Color?>? placeholderColor,

  /// The color of the magnifier and of the clear button's disc;
  /// the label of [GlassTheme.colorsOf] by default.
  final WidgetStateProperty<Color?>? iconColor,

  /// The color of the text cursor; by default the tint's, 66, 107, 242 in light
  /// and dark with the default system tint ([GlassTheme.caretColorOf]).
  ///
  /// The selection's grabbers take it, and the selection at 0.2 in light and
  /// 0.35 in dark; with the default caret they are 20, 111, 225 and 0, 84, 166
  /// instead.
  ///
  /// Measured (text field passport, "Caret, selection, marked text colours").
  final WidgetStateProperty<Color?>? cursorColor,

  /// The text style of the text and the placeholder: 17 points, medium, by
  /// default.
  ///
  /// Its color does nothing: [foregroundColor] colors the text and
  /// [placeholderColor] the placeholder.
  ///
  /// Measured on iOS 27 (search passport, "Spec - field").
  final WidgetStateProperty<TextStyle?>? textStyle,

  /// The ring around the clear button focused from the keyboard; null derives
  /// it from systemBlue as Flutter's Cupertino controls do, and a transparent
  /// color draws none.
  ///
  /// The field itself shows its focus by its cursor.
  final Color? focusColor,

  /// What a mouse over the field adds to its glass, and over the clear
  /// button to its disc; null for a pressed glass's wash at half strength,
  /// and a transparent color shows none.
  final Color? hoverColor,

  /// Builds the field in place of its default look, which then ignores the
  /// other fields.
  ///
  /// It may keep the default one's [GlassSearchIcon] and its
  /// [GlassClearButton.searchField].
  ///
  /// Null leaves it to the theme's builder, then the default look.
  final GlassSearchFieldBuilder? builder,
}) extends GlassStyle<GlassSearchFieldStyle> with _$GlassSearchFieldStyle {
  /// Creates a style.
  this;
}

/// An iOS 27 search field: a glass capsule with a magnifier, the query and
/// a clear button.
///
/// UIKit: `UISearchTextField`. SwiftUI: the field of `searchable`. Flutter:
/// `CupertinoSearchTextField`.
///
/// Read the query from [onChanged] and [onSubmitted], or from a
/// [controller] the app owns; [placeholder] replaces the localized
/// "Search". [enabled] false disables the field. It stands anywhere a text
/// field does, or under a navigation bar's large title as
/// `GlassNavigationBar.searchField`.
///
/// ```dart
/// GlassSearchField(
///   placeholder: 'Search plants',
///   onChanged: (query) => setState(() => filter = query),
/// )
/// ```
///
/// The capsule is a [GlassSurface]: liquid glass on the liquid renderer,
/// blurred and lit glass on the fake renderer, and a translucent fill with
/// a hairline rim and a soft shadow on the flat renderer, which also draws
/// when no `GlassScope` is above.
///
/// The field is 44 points tall on a page and 48 in a toolbar or a tab bar, and
/// shows the clear button while it holds text; its lift and input are
/// [RawGlassSearchField]'s. A long press or a handle drag raises iOS 27's text
/// loupe over the caret, as in a text field (`TextLoupeMotion`). Disabled, the
/// field drops its glass for a plain fill on every renderer and keeps its
/// magnifier and placeholder.
///
/// On a page the text, the magnifier and the field grow with the reader's text
/// size, to 96 points at AX3; in a bar the field keeps its height, and its text
/// stops at the extra extra large setting, 21 points, as the bar's own does.
///
/// Fidelity. Measured on iOS 27: the capsule of 48 points in a bar and of 44 on
/// a page, there of 96 at AX3 (search passport, "Spec - field"). Measured on an
/// iPhone 16 Pro with iOS 27.0.1: the disabled look (search passport, "Disabled
/// field").
///
/// See also:
///
///  * [RawGlassSearchField], the core it is built on, in `raw.dart`.
///  * [GlassSearchFieldStyle], its look.
///  * `GlassTextField`, a field that is not a search.
///  * `CupertinoSearchTextField`, Flutter's iOS search field.
class const GlassSearchField({
  /// The text, or null for the field's own.
  final TextEditingController? controller,

  /// The field's focus node, or null for its own.
  final FocusNode? focusNode,

  /// What the empty field shows, in the style's placeholder color and text
  /// style, on one line that ends in an ellipsis where the field has no room
  /// for it; the localized "Search" when null.
  ///
  /// Accessibility reads it after the field's value, where it is not the
  /// field's label.
  final String? placeholder,

  /// Called with the text as the user edits it or clears it.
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

  /// The keyboard, or null for text.
  final TextInputType? keyboardType,

  /// The keyboard's action key.
  ///
  /// See [RawGlassSearchField.textInputAction].
  final TextInputAction textInputAction = TextInputAction.search,

  /// How the keyboard capitalizes what the user types: sentences by
  /// default, as UIKit's search field does.
  final TextCapitalization textCapitalization = TextCapitalization.sentences,

  /// What the platform's autofill may fill the field with, or null for
  /// nothing.
  final Iterable<String>? autofillHints,

  /// What the field passes its text through as the user edits it.
  ///
  /// See [RawGlassSearchField.inputFormatters].
  final List<TextInputFormatter>? inputFormatters,

  /// The most characters the user can type, or null for any number.
  final int? maxLength,

  /// Whether the field takes input.
  final bool enabled = true,

  /// Whether the query shows unchanged by the user: it still takes the
  /// focus and a selection to copy, the keyboard does not show, and the
  /// clear button does nothing.
  final bool readOnly = false,

  /// Whether the field takes focus when it first appears.
  final bool autofocus = false,

  /// The keyboard's brightness, or null for the traits'; the field keeps its
  /// own look.
  final Brightness? keyboardAppearance,

  /// Whether the keyboard turns two hyphens into a dash, or null for yes.
  final SmartDashesType? smartDashesType,

  /// Whether the keyboard turns straight quotes into curly ones, or null
  /// for yes.
  final SmartQuotesType? smartQuotesType,

  /// How the field checks its spelling, or null for none.
  ///
  /// A configuration that turns the check on gives its
  /// [SpellCheckConfiguration.misspelledTextStyle], which marks a misspelled
  /// word: the field sets none itself, and an assertion asks for it.
  final SpellCheckConfiguration? spellCheckConfiguration,

  /// The undo and redo history of the query, or null for the field's own.
  final UndoHistoryController? undoController,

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

  /// The controller of the query's own scroll, or null for its own; the
  /// field never disposes a given one.
  final ScrollController? scrollController,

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

  /// The look, over the theme's and the field's defaults.
  final GlassSearchFieldStyle? style,

  /// What accessibility reads for the field; the localized "Search" when
  /// null.
  final String? semanticLabel,

  /// Restores the field's own text, with no [controller], under this id;
  /// null restores nothing.
  final String? restorationId,

  /// What accessibility reads for the clear button; the localized "Clear
  /// text" when null.
  final String? clearSemanticLabel,

  /// The field's states, or null for its own: the field writes focused,
  /// pressed, hovered and disabled to it.
  final WidgetStatesController? statesController,

  /// Builds the edit menu of the field's selection: by default
  /// [GlassEditMenu.editableText], the platform's own menu.
  ///
  /// Null does not turn the menu off: the field then shows the platform's own
  /// where one can show.
  final EditableTextContextMenuBuilder? contextMenuBuilder = _editMenu,
  super.key,
}) extends StatelessWidget {
  /// Creates a search field.
  this;

  static Widget _editMenu(BuildContext context, EditableTextState state) =>
      GlassEditMenu.editableText(editableTextState: state);

  static const _ownText = TextStyle(fontWeight: FontWeight.w500, height: 1.2);

  /// A style from plain values: each `disabled` value applies to a disabled
  /// field, the other to every other state, and a null value keeps the
  /// default. [backgroundColor] tints the glass, and
  /// [disabledBackgroundColor] is the plain fill that replaces it.
  static GlassSearchFieldStyle styleFrom({
    Color? backgroundColor,
    Color? disabledBackgroundColor,
    Color? foregroundColor,
    Color? disabledForegroundColor,
    Color? placeholderColor,
    Color? iconColor,
    Color? disabledIconColor,
    Color? cursorColor,
    TextStyle? textStyle,
    Color? focusColor,
    Color? hoverColor,
    GlassSearchFieldBuilder? builder,
  }) => GlassSearchFieldStyle(
    backgroundColor: GlassStyle.enabledOrDisabled(
      backgroundColor,
      disabledBackgroundColor,
    ),
    foregroundColor: GlassStyle.enabledOrDisabled(
      foregroundColor,
      disabledForegroundColor,
    ),
    placeholderColor: GlassStyle.allOrNull(placeholderColor),
    iconColor: GlassStyle.enabledOrDisabled(iconColor, disabledIconColor),
    cursorColor: GlassStyle.allOrNull(cursorColor),
    textStyle: GlassStyle.allOrNull(textStyle),
    focusColor: focusColor,
    hoverColor: hoverColor,
    builder: builder,
  );

  @override
  Widget build(BuildContext context) {
    final look = searchFieldLookOf(context, style);
    final label = semanticLabel ?? GlassLocalizations.of(context).searchLabel;
    return RawGlassSearchField(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      onEditingComplete: onEditingComplete,
      onSubmitted: onSubmitted,
      onTapOutside: onTapOutside,
      onTap: onTap,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      autofillHints: autofillHints,
      inputFormatters: inputFormatters,
      maxLength: maxLength,
      enabled: enabled,
      readOnly: readOnly,
      autofocus: autofocus,
      keyboardAppearance: keyboardAppearance,
      smartDashesType: smartDashesType,
      smartQuotesType: smartQuotesType,
      spellCheckConfiguration: spellCheckConfiguration,
      undoController: undoController,
      maxLengthEnforcement: maxLengthEnforcement,
      contentInsertionConfiguration: contentInsertionConfiguration,
      enableIMEPersonalizedLearning: enableIMEPersonalizedLearning,
      hintLocales: hintLocales,
      enableInteractiveSelection: enableInteractiveSelection,
      showCursor: showCursor,
      scrollPadding: scrollPadding,
      scrollController: scrollController,
      selectionControls: selectionControls,
      cursorWidth: cursorWidth,
      cursorRadius: cursorRadius,
      mouseCursor: mouseCursor,
      semanticLabel: semanticLabel,
      semanticHint: placeholder == label ? null : placeholder,
      restorationId: restorationId,
      statesController: statesController,
      contextMenuBuilder: contextMenuBuilder,
      builder:
          look.builder ??
          (context, details) => _SearchFieldLook(
            details: details,
            style: look,
            placeholder: placeholder,
            clearSemanticLabel: clearSemanticLabel,
          ),
    );
  }

  static GlassSearchFieldStyle _defaults(BuildContext context) {
    final label = GlassTheme.colorsOf(context).label;
    return GlassSearchFieldStyle(
      backgroundColor: const WidgetStateMapper<Color?>({
        WidgetState.disabled: SearchFieldTuning.disabledFill,
        WidgetState.any: null,
      }),
      foregroundColor: WidgetStatePropertyAll(label),
      placeholderColor: SearchFieldTuning.placeholderColors,
      iconColor: WidgetStatePropertyAll(label),
      cursorColor: WidgetStatePropertyAll(GlassTheme.caretColorOf(context)),
      textStyle: WidgetStatePropertyAll(
        GlassTheme.textStyleOf(
          context,
          _textRole,
        ).merge(GlassSearchField._ownText),
      ),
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
      ..add(
        DiagnosticsProperty<FocusNode>(
          'focusNode',
          focusNode,
          defaultValue: null,
        ),
      )
      ..add(StringProperty('placeholder', placeholder, defaultValue: null))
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
          defaultValue: null,
        ),
      )
      ..add(
        EnumProperty<TextInputAction>(
          'textInputAction',
          textInputAction,
          defaultValue: TextInputAction.search,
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
      ..add(IntProperty('maxLength', maxLength, defaultValue: null))
      ..add(DiagnosticsProperty<bool>('enabled', enabled, defaultValue: true))
      ..add(
        DiagnosticsProperty<bool>('readOnly', readOnly, defaultValue: false),
      )
      ..add(
        DiagnosticsProperty<bool>('autofocus', autofocus, defaultValue: false),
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
        DiagnosticsProperty<ScrollController>(
          'scrollController',
          scrollController,
          defaultValue: null,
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
        DiagnosticsProperty<GlassSearchFieldStyle>(
          'style',
          style,
          defaultValue: null,
        ),
      )
      ..add(StringProperty('semanticLabel', semanticLabel, defaultValue: null))
      ..add(StringProperty('restorationId', restorationId, defaultValue: null))
      ..add(
        StringProperty(
          'clearSemanticLabel',
          clearSemanticLabel,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<WidgetStatesController>(
          'statesController',
          statesController,
          defaultValue: null,
        ),
      )
      ..add(
        ObjectFlagProperty<EditableTextContextMenuBuilder>.has(
          'contextMenuBuilder',
          contextMenuBuilder,
        ),
      );
  }
}

/// The look at [context] of a search field of [style], that over the theme's
/// and the defaults, which a tab bar's search tab draws as it turns into one.
@internal
GlassSearchFieldStyle searchFieldLookOf(
  BuildContext context,
  GlassSearchFieldStyle? style,
) => GlassTheme.resolveStyle(
  context,
  style,
  GlassSearchField._defaults(context),
);

/// What an empty search field in [look] and [states] shows for its text:
/// [text], or the localized "Search", at [scale].
@internal
class const SearchPlaceholder({
  /// The field's look, every field set.
  required final GlassSearchFieldStyle look,

  /// The field's states.
  required final Set<WidgetState> states,

  /// The scale of the field's text.
  required final GlassTextScale scale,

  /// The field's own placeholder, or null for the localized "Search".
  required final String? text,

  /// How much wider its room comes to rest than it is laid out, or null for a
  /// room that no bar moves ([SearchFieldGrowth]).
  required final ValueGetter<double>? growth,
  super.key,
}) extends StatelessWidget {
  /// The placeholder of a field in [look].
  this;

  @override
  Widget build(BuildContext context) {
    final style = scale.resolve(
      look.textStyle!
          .resolve(states)!
          .copyWith(
            color: StateColors(context, states)(look.placeholderColor),
          ),
    );
    final text = this.text ?? GlassLocalizations.of(context).searchLabel;
    final direction = firstStrongOf(text) ?? Directionality.of(context);
    return _RestingRoom(
      growth: growth,
      rtl: direction == TextDirection.rtl,
      child: DefaultTextStyle(
        style: style,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        child: scale.apply(
          Text(
            text,
            textDirection: direction,
            // The line the typed text stands on, whatever the script.
            strutStyle: StrutStyle.fromTextStyle(style, forceStrutHeight: true),
          ),
        ),
      ),
    );
  }
}

/// Tells the search field below how much wider it comes to rest than its bar
/// lays it out, while the bar moves it from one width to another.
///
/// A placeholder with no room for it is cut by its ellipsis once, for the width
/// at rest, and the field clips it on the way there: cut for the width of each
/// frame, it would drop its letters one by one.
@internal
class const SearchFieldGrowth({
  /// The points the field has yet to widen by, negative while it narrows, read
  /// as the field is laid out.
  required final ValueGetter<double> growth,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Tells the field in [child] its [growth].
  this;

  static ValueGetter<double>? _maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SearchFieldGrowth>()?.growth;

  @override
  bool updateShouldNotify(SearchFieldGrowth oldWidget) =>
      growth != oldWidget.growth;
}

class const _RestingRoom({
  required final ValueGetter<double>? growth,
  required final bool rtl,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderRestingRoom createRenderObject(BuildContext context) =>
      _RenderRestingRoom(growth: growth, rtl: rtl);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderRestingRoom renderObject,
  ) {
    renderObject
      ..growth = growth
      ..rtl = rtl;
  }
}

/// Lays a line of text out in the room it comes to rest with and shows as much
/// of it, from its start, as the room now has.
class _RenderRestingRoom({
  required var ValueGetter<double>? _growth,
  required var bool _rtl,
}) extends RenderShiftedBox {
  this : super(null);

  ValueGetter<double>? get growth => _growth;
  set growth(ValueGetter<double>? value) {
    if (value == _growth) return;
    _growth = value;
    markNeedsLayout();
  }

  bool get rtl => _rtl;
  set rtl(bool value) {
    if (value == _rtl) return;
    _rtl = value;
    markNeedsLayout();
  }

  final _clip = LayerHandle<ClipRectLayer>();
  double? _room;

  // The width and what is left of its way add up to the same room through a
  // motion but for their rounding, which would lay the text out each frame.
  BoxConstraints _atRest(BoxConstraints constraints) {
    final room = math.max<double>(
      0,
      constraints.maxWidth + (_growth?.call() ?? 0),
    );
    return BoxConstraints(
      maxWidth: switch (_room) {
        final before? when (room - before).abs() < precisionErrorTolerance =>
          before,
        _ => room,
      },
      maxHeight: constraints.maxHeight,
    );
  }

  Offset _startOf(Size child, Size size) =>
      Offset(_rtl ? size.width - child.width : 0, 0);

  // As wide as the whole line, where it is cut too: the bar places what fits by
  // the way the app reads, and the first word, which may read the other way,
  // stands still as letters go.
  Size _sizeFor(BoxConstraints constraints, Size line) => constraints.constrain(
    Size(child!.getMaxIntrinsicWidth(double.infinity), line.height),
  );

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    return _sizeFor(constraints, child.getDryLayout(_atRest(constraints)));
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) => child?.getDryBaseline(_atRest(constraints), baseline);

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    final room = _atRest(constraints);
    _room = room.maxWidth;
    child.layout(room, parentUsesSize: true);
    size = _sizeFor(constraints, child.size);
    (child.parentData! as BoxParentData).offset = _startOf(child.size, size);
  }

  // The part of the line that shows, or null for all of it. Only the sides cut:
  // a tall script reaches past its line.
  Rect? get _shown => (child?.size.width ?? 0) <= size.width
      ? null
      : Rect.fromLTRB(0, -size.height, size.width, 2 * size.height);

  @override
  void paint(PaintingContext context, Offset offset) {
    final shown = _shown;
    if (shown == null) {
      _clip.layer = null;
      super.paint(context, offset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      shown,
      super.paint,
      oldLayer: _clip.layer,
    );
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) => _shown;

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

/// The measured insets and colors of [GlassSearchField] and the tab bar's
/// search tab.
@internal
abstract final class SearchFieldTuning() {
  /// The space between the field's leading edge and the magnifier.
  ///
  /// Measured on an iPhone 16 Pro (search passport, "Spec - field").
  static const double glyphInset = 12;

  /// The space between the field's leading edge and its text.
  ///
  /// Measured on an iPhone 16 Pro (search passport, "Spec - field").
  static const double textInset = 40.67;

  /// The space between the field's trailing edge and its clear button, or its
  /// text without one.
  static const double endInset = 13.33;

  /// The magnifier of a field on a page whose text is [fontSize] points: 38 x
  /// 36.33 at AX3, where the text is 40.
  ///
  /// Measured on the iOS 27.2 simulator (search passport, "Spec - field"). Not
  /// measured: the other sizes, on the line through that one and the default.
  static Size glyphSizeFor(double fontSize) => Size.lerp(
    GlassSearchIcon.defaultSize,
    const Size(38, 36.33),
    (fontSize - _textRole.size) / (40 - _textRole.size),
  )!;

  /// The plain fill of a disabled field: 0x767680 at 6 percent in light and 12
  /// percent in dark.
  ///
  /// Measured on an iPhone 16 Pro with iOS 27.0.1 (search passport, "Disabled
  /// field").
  static const disabledFill = GlassDynamicColor.withBrightness(
    color: Color(0x0F767680),
    darkColor: Color(0x1F767680),
  );

  /// The placeholder: secondaryLabel while the field has the focus, and lighter
  /// on the glass without it.
  ///
  /// Measured on an iPhone 16 Pro (search passport, "Spec - field").
  static final WidgetStateProperty<Color?> placeholderColors =
      WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? const GlassDynamicColor.withBrightness(
                color: Color(0x993C3C43),
                darkColor: Color(0x8AEBEBF5),
              )
            : const GlassDynamicColor.withBrightness(
                color: Color(0x69000000),
                darkColor: Color(0x59FFFFFF),
              ),
      );
}

class const _SearchFieldLook({
  required final GlassSearchFieldDetails details,
  required final GlassSearchFieldStyle style,
  required final String? placeholder,
  required final String? clearSemanticLabel,
}) extends StatefulWidget {
  @override
  State<_SearchFieldLook> createState() => _SearchFieldLookState();
}

class _SearchFieldLookState() extends State<_SearchFieldLook> {
  MotionSelection<GlassFrame>? _scaledBy;
  late MotionSelection<double> _scaleX;
  late MotionSelection<double> _scaleY;

  void _scaleOf(MotionSelection<GlassFrame> frame) {
    if (identical(frame, _scaledBy)) return;
    _scaledBy = frame;
    _scaleX = MotionSelection(() => frame.value.scaleX, clock: frame.clock);
    _scaleY = MotionSelection(() => frame.value.scaleY, clock: frame.clock);
  }

  @override
  Widget build(BuildContext context) {
    final details = widget.details;
    final look = widget.style;
    final states = details.states;
    final controller = details.controller;
    final color = StateColors(context, states);
    final background = look.backgroundColor?.resolve(states);
    final icon = color(look.iconColor);
    final placeholderColor = color(look.placeholderColor);
    final host = GlassSearchFieldHost.maybeOf(context);
    final scale =
        (host == null
                ? GlassTextScale.of(context, role: _textRole)
                : glassBarTextScaleOf(context, _textRole))
            .inRow;
    final text = scale.resolve(
      look.textStyle!
          .resolve(states)!
          .copyWith(
            color: color(look.foregroundColor),
          ),
    );
    final growth = SearchFieldGrowth._maybeOf(context);
    final placeholder = ExcludeSemantics(
      child: SearchPlaceholder(
        look: look,
        states: states,
        scale: scale,
        text: widget.placeholder,
        growth: growth,
      ),
    );
    final typed = details.text(
      style: text,
      cursorColor: color(look.cursorColor),
      backgroundCursorColor: placeholderColor,
      scale: scale,
      loupeBuilder: GlassTextLoupe.builder,
    );
    final clear = Padding(
      padding: const EdgeInsetsDirectional.only(
        start: _clearGap,
        end: SearchFieldTuning.endInset,
      ),
      // The target reaches past the glyph only inside its parents' boxes.
      child: SizedBox(
        height: glassMinimumTargetExtent,
        child: Center(
          child: GlassClearButton.searchField(
            onPressed: details.clear,
            backgroundColor: icon,
            foregroundColor: GlassDynamicColor.resolve(
              const GlassDynamicColor.withBrightness(
                color: Color(0xFFFFFFFF),
                darkColor: Color(0xFF000000),
              ),
              context,
            ),
            focusColor: look.focusColor,
            hoverColor: look.hoverColor,
            semanticLabel: widget.clearSemanticLabel,
          ),
        ),
      ),
    );
    final glyph = host == null
        ? SearchFieldTuning.glyphSizeFor(scale.scaler.scale(_textRole.size))
        : GlassSearchIcon.defaultSize;
    final content = TextEmptyBuilder(
      controller: controller,
      builder: (context, {required empty}) => _PartsRoom(
        width:
            SearchFieldTuning.glyphInset +
            glyph.width +
            _textGap +
            (empty ? 0 : _clearGap + GlassClearButtonInternal.searchBox) +
            SearchFieldTuning.endInset,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(
            start: SearchFieldTuning.glyphInset,
          ),
          child: Row(
            children: [
              GlassSearchIcon(size: glyph, color: icon),
              SizedBox(width: _textGap),
              Expanded(
                child: Stack(
                  alignment: AlignmentDirectional.centerStart,
                  children: [
                    if (empty) placeholder else const SizedBox.shrink(),
                    typed,
                  ],
                ),
              ),
              if (empty)
                const SizedBox(width: SearchFieldTuning.endInset)
              else
                clear,
            ],
          ),
        ),
      ),
    );
    final glass = Glass.regular(tint: background);
    if (states.contains(WidgetState.disabled)) {
      return GlassSurface(role: GlassRole.track, glass: glass, child: content);
    }
    if (host?.glass == null) {
      return GlassSurface.live(
        frame: details.frame,
        glass: glass,
        statesListenable: details.statesListenable,
        focusColor: GlassHighlightsInternal.noRing,
        hoverColor: look.hoverColor,
        child: content,
      );
    }
    _scaleOf(details.frame);
    // A surface fades its content with its glass, and a stacked field's
    // glyph and text stay while its glass comes and goes.
    return Stack(
      fit: StackFit.expand,
      children: [
        GlassSurface.live(
          frame: details.frame,
          glass: glass,
          statesListenable: details.statesListenable,
          focusColor: GlassHighlightsInternal.noRing,
          hoverColor: look.hoverColor,
          child: const SizedBox.expand(),
        ),
        MotionTransition(scaleX: _scaleX, scaleY: _scaleY, child: content),
      ],
    );
  }
}

/// The glyph, the gaps and the clear button of a field, at least [width] wide:
/// a bar moves a field through widths it never rests at, and there its parts
/// keep their places and the field's edge cuts them.
class const _PartsRoom({
  required final double width,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ConstraintsTransformBox(
    constraintsTransform: (constraints) => constraints.copyWith(
      maxWidth: math.max(constraints.maxWidth, width),
    ),
    alignment: AlignmentDirectional.centerStart,
    clipBehavior: Clip.hardEdge,
    child: child,
  );
}

const double _clearGap = 8;

final double _textGap =
    SearchFieldTuning.textInset -
    SearchFieldTuning.glyphInset -
    GlassSearchIcon.defaultSize.width;

// The role of the typed text and the placeholder alike.
const _textRole = GlassTextRole.body;
