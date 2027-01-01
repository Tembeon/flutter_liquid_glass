import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/row_actions.dart';
import 'package:apple_liquid_glass/src/foundation/typography.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/raw/caret_fade.dart';
import 'package:apple_liquid_glass/src/raw/caret_press.dart';
import 'package:apple_liquid_glass/src/raw/caret_room.dart';
import 'package:apple_liquid_glass/src/raw/fingers_down.dart';
import 'package:apple_liquid_glass/src/raw/reveal_insets.dart';
import 'package:apple_liquid_glass/src/raw/selection_handles.dart';
import 'package:apple_liquid_glass/src/raw/tap_caret.dart';
import 'package:apple_liquid_glass/src/raw/text_history.dart';
import 'package:apple_liquid_glass/src/raw/text_loupe.dart';
import 'package:apple_liquid_glass/src/raw/text_loupe_stage.dart';
import 'package:apple_liquid_glass/src/raw/text_menu.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The editable text a field's details give its builder, in the look the
/// builder hands it: one shape for every field's `text()`.
typedef GlassEditableTextOf = Widget Function({
  required TextStyle style,
  required Color cursorColor,
  required GlassTextScale scale,
  Color? selectionColor,
  Color? handleColor,
  Color? backgroundCursorColor,
  GlassTextLoupeBuilder? loupeBuilder,
});

/// The editable text of a field, shared by its states: the controller and
/// focus node the widget gives or the state's own, the text's selection
/// gestures, the [EditableText] with its semantics and system edit menu,
/// the loupe its long press and handle drags raise, and the region around it
/// ([fieldRegion]).
mixin GlassEditable<T extends StatefulWidget>
    on
        State<T>,
        RestorationMixin<T>,
        ControlStates<T>,
        ControlFocus<T>,
        RowActionsClaim<T>
    implements TextSelectionGestureDetectorBuilderDelegate {
  /// The text the widget gives, or null for the state's own.
  TextEditingController? get givenController;

  /// Whether the field takes input.
  bool get editable;

  /// Whether the field shows its text and takes none.
  bool get readOnly;

  /// Whether a gesture or a key selects text.
  bool get selects;

  /// Called for each change of the text the user makes; or null.
  ValueChanged<String>? get onChanged;

  /// Called when the field gains or loses the focus.
  void focusChanged();

  /// Called for a tap on the field: the first of a series on the text, and
  /// each tap around it that no button in the field takes; or null.
  VoidCallback? get onTap;

  final _editableKey = GlobalKey<EditableTextState>();
  late final TextSelectionGestureDetectorBuilder _gestures = _EditableGestures(
    this,
  );
  late final _selectionHandles = TextHandles(text: _editableKey);
  RestorableTextEditingController? _ownController;
  TextEditingController? _lastGiven;
  bool _handles = false;
  bool _mouseDown = false;

  /// Whether the press the text's gestures follow, or the last they did, is a
  /// mouse's.
  @protected
  bool get pressedByMouse => _mouseDown;

  late final TextLoupeStage _loupe = TextLoupeStage(
    this,
    text: () => _caret.render,
    // The field's own press says when the finger dropped its loupe.
    pressed: () => _caret.isHeld,
    onMoved: () => setState(() {}),
  );
  late final _caretFade = CaretFade(blinks: _caretBlinks);
  bool _blinksHere = false;
  final _text = GlobalKey();
  final _menu = TextMenu();
  final _history = TextHistory();
  late final CaretHold _caret = CaretHold(
    text: () => _editableKey.currentState,
    menu: _menu,
    onMoved: () => setState(() {}),
    onDropped: _loupe.lower,
  );
  bool _pressesCaret = false;

  /// What the field's region hears beside what every field's does, before it.
  @protected
  List<Interaction> get ownInteractions => const [];

  late final List<Interaction> _interactions = [
    ...ownInteractions,
    CaretPress(
      _caret,
      isOffered: () => _pressesCaret,
      landsOn: (down) => _pressesCaret && _onText(down.globalPosition),
    ),
    _fingers,
    _InsetTap(this),
  ];
  // The text's gestures follow one of them.
  final _fingers = FingersDown();
  final _regionFocus = FocusNode(skipTraversal: true);
  final _gesturesKey = GlobalKey();

  bool _caretBlinks() =>
      _blinksHere &&
      focusNode.hasFocus &&
      controller.selection.isValid &&
      controller.selection.isCollapsed;

  void _drawCaretFade() {
    if (_editableKey.currentState case final text?) {
      _caretFade.attach(text.renderEditable);
    }
  }

  bool _onText(Offset global) {
    final box = _editableKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    return (Offset.zero & box.size).contains(box.globalToLocal(global));
  }

  // Takes the focus, or shows a keyboard the user put away while the focus
  // stayed.
  void _requestKeyboard() => _editableKey.currentState?.requestKeyboard();

  /// Puts the caret where a tap of [touch] puts it in a text that has the
  /// focus, or by the text nearest to it, and lets go of what was selected: for
  /// a tap that gives the field the focus and that the text's own gestures do
  /// not take. A field that has the focus keeps its caret.
  ///
  /// With the focus the text would show what was selected before, which UIKit's
  /// fields let go of (measured on the iOS 27.3 simulator).
  @protected
  void placeCaret(PointerDownInput touch) {
    final text = _caret.render;
    if (text == null || !selects || focusNode.hasFocus) return;
    final at = touch.globalPosition;
    controller.selection = TextSelection.fromPosition(
      tapsWords(touch.kind)
          ? text.wordEdgeAt(at)
          : text.getPositionForPoint(at),
    );
  }

  // What the keyboard's Next and Previous do by default. Flutter's stop at
  // whatever takes the focus: at the clear button of the field they leave or
  // enter, where the keyboard closes.
  void _moveOn(TextInputAction action) {
    controller.clearComposing();
    final text = focusNode;
    final passed = <FocusNode>{};
    FocusNode? to;
    do {
      final moved = action == TextInputAction.next
          ? text.nextFocus()
          : text.previousFocus();
      if (!moved) return;
      to = text.nearestScope;
      while (to is FocusScopeNode) {
        to = to.focusedChild;
      }
    } while (to != null && _besideText(to) && passed.add(to));
  }

  // Whether [node] is a part of a field other than its text.
  static bool _besideText(FocusNode node) {
    final field = node.context
        ?.findAncestorStateOfType<GlassEditable<StatefulWidget>>();
    return field != null && !identical(node, field.focusNode);
  }

  void _onHandleTapped() {
    if (controller.selection.isCollapsed) {
      _editableKey.currentState?.toggleToolbar();
    }
  }

  /// The field's text: the widget's controller, or the state's own, which
  /// restores its text and selection under a `restorationId`, as a
  /// `TextField`'s does.
  TextEditingController get controller =>
      givenController ?? _ownController!.value;

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    if (givenController != null) return;
    registerForRestoration(
      _ownController ??= RestorableTextEditingController(),
      'text',
    );
  }

  // The controller heard, and its value as last heard.
  TextEditingController? _heardText;
  TextEditingValue _was = TextEditingValue.empty;

  // In the field's build, which takes the handles this leaves it.
  void _hearText() {
    final text = controller;
    if (identical(text, _heardText)) return;
    _heardText?.removeListener(_textChanged);
    _heardText = text..addListener(_textChanged);
    _hideReplaced();
    if (!focusNode.hasFocus || text.selection.isValid) return;
    // After the frame: the app hears its controller, and builds. Flutter puts
    // the caret of a text that takes the focus at its end, and leaves one that
    // has it without a caret under a new controller, as an app gives in
    // `onChanged`: a drag over it throws on macOS.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(controller, text)) return;
      if (!focusNode.hasFocus || text.selection.isValid) return;
      text.selection = TextSelection.collapsed(offset: text.text.length);
    });
  }

  void _textChanged() {
    _caretFade.changed();
    _caret.edited();
    final run = _handleRun;
    _hideReplaced();
    if (_handleRun != run || _hidesRange) setState(() {});
  }

  // Only a field with the focus shows what is selected, as UIKit's.
  bool get _hidesRange =>
      !focusNode.hasFocus && !controller.selection.isCollapsed;

  // Text put in place of what is selected, by the app or by an edit, takes the
  // edit menu and the handles with it, as UIKit's fields do: Flutter's handle
  // drag goes on from the selection it began at, and asserts or throws a
  // RangeError where that is past the end of the new text.
  void _hideReplaced() {
    final was = _was;
    final now = _was = controller.value;
    final selected = was.selection;
    if (now.text == was.text || !selected.isValid) return;
    if (now.selection == selected &&
        selected.end <= now.text.length &&
        selected.textInside(now.text) == selected.textInside(was.text)) {
      return;
    }
    // A range's handles may be under a finger, and a caret's is while the
    // loupe is up.
    final held = !selected.isCollapsed || _loupe.isRaised;
    if (held) _handleRun++;
    // Flutter keeps handles that do not show in the overlay: taken out, they
    // would be put back as the key's selection is told, and the overlay built
    // again with them, on every key.
    _editableKey.currentState?.hideToolbar(held || _handles);
  }

  // The run of handles the field wears ([LollipopControls.run]).
  int _handleRun = 0;

  // As a TextField: the field goes on with the text and selection of a
  // controller taken away, and its own controller leaves for a given one.
  void _followController() {
    final last = _lastGiven;
    final given = _lastGiven = givenController;
    if (given == null && last != null) {
      final own = _ownController = RestorableTextEditingController.fromValue(
        last.value,
      );
      if (!restorePending) registerForRestoration(own, 'text');
    } else if (_ownController case final own? when given != null) {
      unregisterFromRestoration(own);
      own.dispose();
      _ownController = null;
    }
  }

  @override
  GlobalKey<EditableTextState> get editableTextKey => _editableKey;

  @override
  bool get forcePressEnabled => false;

  @override
  bool get selectionEnabled => editable && selects;

  @override
  void initState() {
    super.initState();
    _lastGiven = givenController;
    _listen();
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    _followController();
    if (!editable && focusNode.hasFocus) focusNode.unfocus();
  }

  // As a text field shows them: after a touch that would show the menu,
  // on text or after a long press, never from the keys or a pointer.
  bool _showsHandles(SelectionChangedCause? cause, {required bool readOnly}) {
    if (!_gestures.shouldShowSelectionToolbar ||
        !_gestures.shouldShowSelectionHandles) {
      return false;
    }
    if (!editable || !selects || cause == SelectionChangedCause.keyboard) {
      return false;
    }
    if (readOnly && controller.selection.isCollapsed) return false;
    if (cause == SelectionChangedCause.longPress ||
        cause == SelectionChangedCause.stylusHandwriting) {
      return true;
    }
    return controller.text.isNotEmpty;
  }

  void _listen() {
    final focus = focusNode
      ..addListener(_focusChanged)
      ..addListener(focusChanged)
      ..addListener(_caretFade.check);
    if (focus.hasFocus) _history.hearSystem(focus);
  }

  void _stopListening(FocusNode focus) => focus
    ..removeListener(_focusChanged)
    ..removeListener(focusChanged)
    ..removeListener(_caretFade.check);

  @override
  void focusNodeChanged(FocusNode last) {
    _stopListening(last);
    _listen();
    if (last.hasFocus) _handFocus(last);
  }

  void _focusChanged() {
    if (!focusNode.hasFocus) return _caret.drop();
    _history.hearSystem(focusNode);
  }

  // A field edited as the app swaps its focus node goes on under the new one,
  // or under the old one in the field it went to where that takes the focus:
  // Flutter's text would keep the keyboard and the edit menu with no caret.
  // The text takes the focus by asking for the keyboard, which on macOS leaves
  // its selection as it is.
  void _handFocus(FocusNode last) {
    // After the frame: it says where the old node went, and a focus asked for
    // in it is drawn no later than one its end asks for.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final left = last.parent == null || !last.canRequestFocus;
      if (left && (!mounted || !editable)) return _letInputGo();
      final text = left
          ? _editableKey.currentState
          : last.context?.findAncestorStateOfType<EditableTextState>();
      text == null ? last.requestFocus() : text.requestKeyboard();
    });
  }

  // On macOS and the web a text that takes no input keeps the platform's while
  // it has the focus, and never hears that a node taken from it lost it: keys
  // would go on to a field without focus.
  void _letInputGo() {
    if (!kIsWeb && defaultTargetPlatform != TargetPlatform.macOS) return;
    if (_editableKey.currentState case final text?) {
      TextInput.attach(text, text.textInputConfiguration).close();
    }
  }

  @override
  void dispose() {
    _heardText?.removeListener(_textChanged);
    _loupe.dispose();
    _history.dispose();
    _stopListening(focusNode);
    _caretFade.dispose();
    _ownController?.dispose();
    _regionFocus.dispose();
    super.dispose();
  }

  /// Empties the field, as its clear button does, and tells the app; null while
  /// the user may not change the text.
  @protected
  VoidCallback? get clear => editable && !readOnly ? empty : null;

  /// Empties the field and tells the app.
  @protected
  void empty() {
    controller.clear();
    // A search that ends lets go of the focus after it.
    tellApp(() => onChanged?.call(''));
  }

  /// The field: the region around what [builder] draws, and the one node of all
  /// of it, and of nothing beside it, for assistive technologies. A label over
  /// the field names it and a helper is read with it, while a text beside the
  /// field would else join it, and the page around both read as the field.
  @protected
  Widget fieldRegion({
    required MouseCursor? mouseCursor,
    required Widget Function(BuildContext context, Set<WidgetState> states)
    builder,
    Set<WidgetState> states = const {},
    double? height,
  }) {
    // Around the field's own surface, which cuts what it holds to its shape: a
    // line of a search field leaves less room than a handle's dot takes.
    final content = HandlesWithText(
      handles: _selectionHandles,
      child: withStates(builder),
    );
    return Semantics(
      container: true,
      onLongPress: onRowLongPress,
      customSemanticsActions: rowActions,
      child: TextFieldTapRegion(
        child: InputRegion(
          interactions: _interactions,
          enabled: editable,
          states: states,
          isFocused: focusNode.hasFocus,
          statesController: widgetStates,
          focusNode: _regionFocus,
          mouseCursor:
              mouseCursor ??
              (editable ? SystemMouseCursors.text : SystemMouseCursors.basic),
          child: height == null
              ? content
              : SizedBox(height: height, child: content),
        ),
      ),
    );
  }

  /// The editable text in [style], with its selection gestures while the field
  /// takes input, read by accessibility as [semanticLabel] with [semanticHint];
  /// its edit menu is [contextMenuBuilder]'s, or the platform's own where
  /// one can show when that is null ([TextMenu]).
  ///
  /// The cursor is [cursorColor], and its resting ghost while a force press
  /// moves it [backgroundCursorColor], or else the cursor's color. The
  /// selection is drawn in [selectionColor] and a touch's handles in
  /// [handleColor], each by default as UIKit draws them for [cursorColor]
  /// ([GlassColors.selectionFor], [GlassColors.selectionHandleFor]);
  /// [selectionControls] replaces the handles, which by default a touch
  /// platform shows and others do not; give controls that compare equal at
  /// every build, as Flutter's own are, since new ones rebuild the selection
  /// overlay and close the loupe with it.
  ///
  /// The caret is [cursorWidth] wide with corners of [cursorRadius], 1 by
  /// default, and blinks in iOS's steps ([CaretFade]).
  ///
  /// The keyboard takes [keyboardAppearance], or else the traits'
  /// brightness; [maxLength] adds a formatter that keeps that many
  /// characters.
  ///
  /// On iOS a press on the text of a field that takes input grabs the caret
  /// or places it under the finger and moves it as UIKit's does
  /// ([CaretPress]); it and a handle drag raise the loupe [loupeBuilder]
  /// builds, or none when it is null. Elsewhere, and on read-only text,
  /// Flutter's long press does.
  Widget editableText({
    required TextStyle style,
    required GlassTextScale textScale,
    required Color cursorColor,
    required String? semanticLabel,
    Color? backgroundCursorColor,
    String? semanticHint,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    TextCapitalization textCapitalization = TextCapitalization.none,
    bool autocorrect = true,
    bool enableSuggestions = true,
    bool obscureText = false,
    int? maxLines = 1,
    int? minLines,
    int? maxLength,
    bool autofocus = false,
    Iterable<String>? autofillHints,
    List<TextInputFormatter>? inputFormatters,
    VoidCallback? onEditingComplete,
    ValueChanged<String>? onSubmitted,
    TapRegionCallback? onTapOutside,
    TextAlign textAlign = TextAlign.start,
    ScrollPhysics? scrollPhysics,
    ScrollController? scrollController,
    bool expands = false,
    Brightness? keyboardAppearance,
    SmartDashesType? smartDashesType,
    SmartQuotesType? smartQuotesType,
    SpellCheckConfiguration? spellCheckConfiguration,
    UndoHistoryController? undoController,
    String obscuringCharacter = '•',
    MaxLengthEnforcement? maxLengthEnforcement,
    ContentInsertionConfiguration? contentInsertionConfiguration,
    bool enableIMEPersonalizedLearning = true,
    List<Locale>? hintLocales,
    bool? showCursor,
    EdgeInsets scrollPadding = const EdgeInsets.all(20),
    TextSelectionControls? selectionControls,
    double cursorWidth = 2,
    Radius? cursorRadius,
    Color? selectionColor,
    Color? handleColor,
    EditableTextContextMenuBuilder? contextMenuBuilder,
    GlassTextLoupeBuilder? loupeBuilder,
  }) {
    _loupe.look = loupeBuilder;
    final pressesCaret =
        editable &&
        selects &&
        !readOnly &&
        defaultTargetPlatform == TargetPlatform.iOS;
    // The space bar moves the caret of a text no finger selects too.
    if (!editable || readOnly || (!selects && _caret.isHeld)) _caret.drop();
    if (pressesCaret && !_pressesCaret) {
      // Flutter's long press leaves the gestures of a read-only text that
      // takes input again, under the finger too, and never tells its end.
      _editableKey.currentState?.hideMagnifier();
    }
    _pressesCaret = pressesCaret;
    final touch = switch (defaultTargetPlatform) {
      TargetPlatform.iOS ||
      TargetPlatform.android ||
      TargetPlatform.fuchsia => true,
      TargetPlatform.macOS ||
      TargetPlatform.linux ||
      TargetPlatform.windows => false,
    };
    // The handles stand in an overlay: a field without one shows none.
    final overlay = Overlay.maybeOf(context) != null;
    // A desktop's screen reader moves the focus with its cursor, as Flutter's
    // text fields take it.
    final followsReader = editable && !touch;
    _hearText();
    final showsCursor = showCursor ?? (editable && !readOnly);
    _blinksHere = editable && showsCursor && followsMotion(context);
    _caretFade
      ..color = cursorColor
      ..check();
    final controls = !editable || !selects || !overlay
        ? null
        : selectionControls ??
              (touch
                  ? LollipopControls(
                      handleColor ??
                          GlassColors.selectionHandleFor(cursorColor),
                      handles: _selectionHandles,
                      textDirection: Directionality.of(context),
                      run: _handleRun,
                    )
                  : PointerSelectionControls.instance);
    final selected =
        selectionColor ?? GlassColors.selectionFor(cursorColor, context);
    final text = EditableText(
      key: _editableKey,
      controller: controller,
      focusNode: focusNode,
      readOnly: readOnly || !editable,
      textAlign: textAlign,
      scrollPhysics: scrollPhysics,
      scrollController: scrollController,
      expands: expands,
      autofocus: autofocus,
      style: style,
      // Lines of several grow with a script taller than the field's font; a
      // field of one line keeps its height.
      strutStyle:
          textScale.strutOf(style) ??
          (maxLines == 1 ? null : const StrutStyle()),
      textScaler: textScale.scaler,
      textHeightBehavior: textScale.lineBehavior,
      cursorColor: cursorColor,
      backgroundCursorColor: _caret.isAway
          ? const Color(0x00000000)
          : backgroundCursorColor ?? cursorColor,
      cursorWidth: cursorWidth,
      cursorRadius: cursorRadius ?? const Radius.circular(_caretRadius),
      // The word the keyboard is about to correct is marked as a selection is.
      autocorrectionTextRectColor: selected,
      selectionColor: _hidesRange ? null : selected,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      keyboardAppearance:
          keyboardAppearance ?? GlassTraits.of(context).brightness,
      textCapitalization: textCapitalization,
      // Null infers it: on iOS a field for a user name or a password corrects
      // nothing, or the keyboard's password bar flashes.
      autocorrect: autocorrect ? null : false,
      enableSuggestions: enableSuggestions,
      smartDashesType: smartDashesType,
      smartQuotesType: smartQuotesType,
      spellCheckConfiguration: spellCheckConfiguration,
      undoController: undoController,
      obscuringCharacter: obscuringCharacter,
      contentInsertionConfiguration: contentInsertionConfiguration,
      enableIMEPersonalizedLearning: enableIMEPersonalizedLearning,
      hintLocales: hintLocales,
      // Null leaves Flutter its rule for a read-only password.
      enableInteractiveSelection: selects ? null : false,
      showCursor: showsCursor,
      scrollPadding: scrollPadding,
      obscureText: obscureText,
      maxLines: maxLines,
      minLines: minLines,
      autofillHints: autofillHints,
      inputFormatters: _history.around(controller: undoController, [
        if (maxLines == 1) _oneLine,
        ...?inputFormatters,
        if (maxLength case final most?)
          LengthLimitingTextInputFormatter(
            most,
            maxLengthEnforcement: maxLengthEnforcement,
          ),
      ]),
      rendererIgnoresPointer: true,
      // The field's input region says the cursor, over the text too.
      mouseCursor: MouseCursor.defer,
      contextMenuBuilder: !selects
          ? null
          : _menu.builderOf(
              context,
              given: contextMenuBuilder,
              readOnly: readOnly || !editable,
              obscured: obscureText,
            ),
      onChanged: onChanged,
      onEditingComplete:
          onEditingComplete ??
          switch (textInputAction) {
            final action? &&
                (TextInputAction.next || TextInputAction.previous) =>
              () => _moveOn(action),
            _ => null,
          },
      onSubmitted: onSubmitted,
      onTapOutside: onTapOutside,
      selectionControls: controls,
      // Handles that draw nothing would still take a drag.
      showSelectionHandles: _handles && (touch || selectionControls != null),
      onSelectionChanged: (selection, cause) {
        if (cause == SelectionChangedCause.forcePress && !_caret.isHeld) {
          _caret.show();
        }
        final shows = _showsHandles(
          _caret.isKeyboardDue ? SelectionChangedCause.longPress : cause,
          readOnly: readOnly,
        );
        if (shows != _handles) setState(() => _handles = shows);
      },
      onSelectionHandleTapped: _onHandleTapped,
      magnifierConfiguration: _loupe.magnifier,
    );
    final aligned = CaretRoom(
      textAlign: textAlign,
      cursorWidth: cursorWidth,
      focusNode: focusNode,
      onLaidOut: _drawCaretFade,
      // The room asks for a place clear of the bars, and the scroll view of a
      // text that scrolls by itself not once more.
      child: RevealInsets(insets: EdgeInsets.zero, child: text),
    );
    // The gestures under a finger go on where the caret press comes or goes.
    final gestures = _gestures.buildGestureDetector(
      key: _gesturesKey,
      behavior: HitTestBehavior.translucent,
      child: aligned,
    );
    return _loupe.over(
      key: _text,
      // Over what a disabled field changes around its text.
      _history.heard(
        text: Semantics(
          // The web disables the element that is typed into without it.
          enabled: editable,
          label: semanticLabel,
          hint: semanticHint,
          onFocus: editable ? _requestKeyboard : null,
          onDidGainAccessibilityFocus: followsReader
              ? focusNode.requestFocus
              : null,
          onDidLoseAccessibilityFocus: followsReader ? focusNode.unfocus : null,
          child: !editable
              ? IgnorePointer(child: ExcludeFocus(child: aligned))
              : _pressesCaret
              ? gestures
              : _OneFinger(_fingers, child: gestures),
        ),
      ),
    );
  }
}

// The line breaks text on one line takes besides the line feed, which Flutter
// leaves out itself: a carriage return would stay in the text unseen, and the
// text after one of the others lie on a line below the field.
final _oneLine = FilteringTextInputFormatter.deny(
  RegExp(r'[\r\v\f\u0085\u2028\u2029]'),
);

// Measured on the iOS 27.2 simulator (text field passport, "Caret").
const double _caretRadius = 1;

/// The text's selection gestures, which tell the field's `onTap` of the
/// first tap of a series on the text, as a `TextField`'s do.
final class _EditableGestures(final GlassEditable<StatefulWidget> _owner)
    extends TextSelectionGestureDetectorBuilder {
  this : super(delegate: _owner);

  @override
  void onUserTap() => tellApp(() => _owner.onTap?.call());

  @override
  bool get shouldShowSelectionToolbar =>
      super.shouldShowSelectionToolbar && _owner._caret.isInView;

  // The field may take the focus from another finger while this one is down,
  // so where it landed is told whether or not the text selects yet.
  @override
  void onTapDown(TapDragDownDetails details) {
    _owner._mouseDown = details.kind == PointerDeviceKind.mouse;
    if (!delegate.selectionEnabled) {
      renderEditable.handleTapDown(
        TapDownDetails(globalPosition: details.globalPosition),
      );
    }
    super.onTapDown(details);
  }

  @override
  void onSecondaryTapDown(TapDownDetails details) {
    _owner._mouseDown = details.kind == PointerDeviceKind.mouse;
    super.onSecondaryTapDown(details);
  }

  // Flutter's tap reads where the press landed, and selects a misspelled word
  // that is there.
  @override
  void onSingleTapUp(TapDragUpDetails details) {
    final at = details.globalPosition;
    if (delegate.selectionEnabled &&
        tapsWords(details.kind) &&
        editableText.findSuggestionSpanAtCursorIndex(
              renderEditable.getPositionForPoint(at).offset,
            ) ==
            null) {
      renderEditable.handleTapDown(
        TapDownDetails(globalPosition: renderEditable.aimAtWordEdge(at)),
      );
    }
    super.onSingleTapUp(details);
  }

  // A desktop's menu opens with the items it has at the click, before the
  // clipboard is asked again, and the last answer may be from before a copy
  // elsewhere in the app: the menu offers Paste unless the clipboard says in
  // time that it holds no text.
  @override
  void onSecondaryTap() {
    if (defaultTargetPlatform
        case TargetPlatform.macOS ||
            TargetPlatform.windows ||
            TargetPlatform.linux) {
      _owner._editableKey.currentState?.clipboardStatus.value =
          ClipboardStatus.pasteable;
    }
    super.onSecondaryTap();
  }

  // Flutter's drag over the text, which raises the loupe, ends here when the
  // system takes the touch, and lowers none.
  @override
  void onSingleTapCancel() {
    if (!_owner._caret.isHeld) {
      _owner._editableKey.currentState?.hideMagnifier();
    }
  }

  // Whether the text selected as the drag over it began. A search field without
  // the focus does not, and where something else gives it the focus under the
  // finger Flutter's drag goes on from a selection it never read, which it
  // asks for with Shift down: that drag selects nothing to its end.
  bool _dragSelects = false;

  @override
  void onDragSelectionStart(TapDragStartDetails details) {
    _dragSelects = delegate.selectionEnabled;
    super.onDragSelectionStart(details);
  }

  @override
  void onDragSelectionUpdate(TapDragUpdateDetails details) {
    if (_dragSelects) super.onDragSelectionUpdate(details);
  }

  // Where the field's caret press takes the text's long press, the text
  // hears no long press of Flutter's.
  @override
  Widget buildGestureDetector({
    required Widget child,
    Key? key,
    HitTestBehavior? behavior,
  }) {
    if (!_owner._pressesCaret) {
      return super.buildGestureDetector(
        key: key,
        behavior: behavior,
        child: child,
      );
    }
    return TextSelectionGestureDetector(
      key: key,
      onTapTrackStart: onTapTrackStart,
      onTapTrackReset: onTapTrackReset,
      onTapDown: onTapDown,
      onForcePressStart: delegate.forcePressEnabled ? onForcePressStart : null,
      onForcePressEnd: delegate.forcePressEnabled ? onForcePressEnd : null,
      onSecondaryTap: onSecondaryTap,
      onSecondaryTapDown: onSecondaryTapDown,
      onSingleTapUp: onSingleTapUp,
      onSingleTapCancel: onSingleTapCancel,
      onUserTap: onUserTap,
      onDoubleTapDown: onDoubleTapDown,
      onTripleTapDown: onTripleTapDown,
      onDragSelectionStart: onDragSelectionStart,
      onDragSelectionUpdate: onDragSelectionUpdate,
      onDragSelectionEnd: onDragSelectionEnd,
      onUserTapAlwaysCalled: onUserTapAlwaysCalled,
      behavior: behavior,
      child: child,
    );
  }

  // Whether the text was read-only as the long press began, null where the
  // press selected nothing yet, as on a search field without the focus: the
  // caret Flutter moves for one that takes text starts there alone.
  bool? _longOnReadOnly;

  @override
  void onSingleLongTapMoveUpdate(LongPressMoveUpdateDetails details) {
    if (renderEditable.readOnly != _longOnReadOnly) return;
    // The hold lost its caret, with the focus or its field's input.
    if (_movesCaret && !renderEditable.readOnly && !_owner._caret.isHeld) {
      return;
    }
    super.onSingleLongTapMoveUpdate(details);
  }

  @override
  void onSingleLongTapStart(LongPressStartDetails details) {
    _longOnReadOnly = delegate.selectionEnabled
        ? renderEditable.readOnly
        : null;
    if (delegate.selectionEnabled &&
        !renderEditable.hasFocus &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      // UIKit focuses a field a long press finds unfocused and goes on as on
      // a focused one, the caret under the finger rather than Flutter's
      // selected word (text field passport). The text learns of the focus
      // only in its next build.
      editableText.requestKeyboard();
      renderEditable.hasFocus = true;
    }
    super.onSingleLongTapStart(details);
    if (_movesCaret && renderEditable.floatingCursorOn) _owner._caret.lend();
  }

  // Flutter's long press moves the caret of a Mac's field under a floating
  // cursor, as on iOS, and lets that go on iOS alone.
  bool get _movesCaret => defaultTargetPlatform == TargetPlatform.macOS;

  @override
  void onSingleLongTapEnd(LongPressEndDetails details) {
    super.onSingleLongTapEnd(details);
    if (_movesCaret) _owner._caret.release();
  }

  @override
  void onSingleLongTapCancel() {
    super.onSingleLongTapCancel();
    if (_movesCaret) _owner._caret.release();
  }
}

/// Keeps a second finger from the text's gestures in [child], which follow one.
///
/// Flutter's long press tracks the second too: once the platform cancels the
/// first one it goes on counting for it, and asserts that it has no button.
class const _OneFinger(final FingersDown fingers, {required super.child})
    extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderOneFinger(fingers);
}

final class _RenderOneFinger(final FingersDown _fingers)
    extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      !_fingers.any && super.hitTest(result, position: position);
}

/// A tap on the field around its text, which the text's gestures do not
/// see: it asks for the keyboard and places the caret as one on the text does,
/// and tells the field's `onTap`. It never holds the touch, so a button in the
/// field, such as its clear button, takes the press instead.
final class _InsetTap(final GlassEditable<StatefulWidget> _owner)
    extends Interaction {
  this : super(role: InteractionRole.content);

  late PointerDownInput _touch;
  late final _tap = TapInteraction(
    onTap: (_, _) {
      _owner
        ..placeCaret(_touch)
        .._requestKeyboard();
      tellApp(() => _owner.onTap?.call());
    },
  );

  @override
  bool accepts(PointerDownInput down) =>
      super.accepts(down) && !_owner._onText(down.globalPosition);

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput() when !accepts(input):
        break;
      case PointerDownInput():
        _touch = input;
        _tap.handle(input);
      default:
        _tap.handle(input);
    }
    return InteractionUpdate.none;
  }
}
