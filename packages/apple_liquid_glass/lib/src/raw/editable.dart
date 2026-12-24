import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/foundation/edit_menu.dart';
import 'package:apple_liquid_glass/src/foundation/row_actions.dart';
import 'package:apple_liquid_glass/src/foundation/typography.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/raw/caret_drag.dart';
import 'package:apple_liquid_glass/src/raw/caret_fade.dart';
import 'package:apple_liquid_glass/src/raw/fingers_down.dart';
import 'package:apple_liquid_glass/src/raw/reveal_insets.dart';
import 'package:apple_liquid_glass/src/raw/selection_handles.dart';
import 'package:apple_liquid_glass/src/raw/text_loupe.dart';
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
    on State<T>, RestorationMixin<T>, ControlStates<T>, RowActionsClaim<T>
    implements TextSelectionGestureDetectorBuilderDelegate {
  /// The text the widget gives, or null for the state's own.
  TextEditingController? get givenController;

  /// The focus node the widget gives, or null for the state's own.
  FocusNode? get givenFocusNode;

  /// Whether the field takes input.
  bool get editable;

  /// Whether the field shows its text and takes none.
  bool get readOnly;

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
  RestorableTextEditingController? _ownController;
  TextEditingController? _lastGiven;
  FocusNode? _ownFocus;
  FocusNode? _listened;
  bool _handles = false;
  bool _mouseDown = false;

  /// Whether the press the text's gestures follow, or the last they did, is a
  /// mouse's.
  @protected
  bool get pressedByMouse => _mouseDown;

  late final TextLoupeMotion _loupe = TextLoupeMotion(
    clock: MotionClockScope.of(context),
  );
  late final MotionSelection<GlassFrame> _loupeFrame = _loupe.select(
    (m) => GlassFrame(
      shape: LiquidRoundedSuperellipse(radius: m.radiusAt(m.now)),
      rect: m.bodyAt(m.now),
      scaleX: m.scaleXAt(m.now),
      scaleY: m.scaleYAt(m.now),
      lift: 1,
      opacity: m.opacityAt(m.now),
    ),
  );
  late final MotionSelection<Matrix4> _loupeLens = _loupe.select((m) {
    final shown = m.zoomCenterShownAt(m.now) + _loupeOrigin;
    final focus = m.zoomCenter + _loupeOrigin;
    final zoom = m.zoomAt(m.now);
    return Matrix4.translationValues(
      shown.dx - zoom * focus.dx,
      shown.dy - zoom * focus.dy,
      0,
    )..scaleByDouble(zoom, zoom, 1, 1);
  });
  late final MotionSelection<bool> _loupeShown = _loupe.select(
    (m) => m.isShownAt(m.now),
  );
  late final _loupeMagnifier = TextMagnifierConfiguration(
    magnifierBuilder: _raiseLoupe,
  );
  late final _caretFade = CaretFade(blinks: _caretBlinks);
  bool _blinksHere = false;
  final _loupePortal = OverlayPortalController();
  final _text = GlobalKey();
  GlassTextLoupeBuilder? _loupeBuilder;
  _CaretStand _stand = const _CaretStands();
  bool _pressesCaret = false;
  // The loupe a gesture holds up now, or null.
  _RaisedLoupe? _raised;
  Offset _loupeOrigin = Offset.zero;
  bool _hearsLoupe = false;

  /// What the field's region hears beside what every field's does, before it.
  @protected
  List<Interaction> get ownInteractions => const [];

  late final List<Interaction> _interactions = [
    ...ownInteractions,
    _CaretPress(this),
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

  // What the bars cover, read as the text shows something.
  EdgeInsets _covered() => RevealInsets.of(context);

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

  RenderEditable? get _renderEditable {
    final render = _editableKey.currentState?.renderEditable;
    return render != null && render.attached && render.hasSize ? render : null;
  }

  // The caret of a collapsed selection in the text's own coordinates, where
  // [_CaretPress] measures, or null.
  Rect? _caret(RenderEditable render) {
    final selection = controller.selection;
    if (!focusNode.hasFocus || !selection.isValid || !selection.isCollapsed) {
      return null;
    }
    return render.getLocalRectForCaret(selection.extent);
  }

  bool _onSelection(Offset global) {
    final render = _renderEditable;
    final selection = controller.selection;
    if (render == null || !selection.isValid || selection.isCollapsed) {
      return false;
    }
    final local = render.globalToLocal(global);
    return render
        .getBoxesForSelection(selection)
        .any((box) => box.toRect().contains(local));
  }

  // Takes the focus, or shows a keyboard the user put away while the focus
  // stayed.
  void _requestKeyboard() => _editableKey.currentState?.requestKeyboard();

  void _pressBegan(Offset start, {required bool long}) {
    final state = _editableKey.currentState;
    final render = _renderEditable;
    if (state == null || render == null) return;
    final local = render.globalToLocal(start);
    final caret = _caret(render);
    final grab =
        caret != null &&
        _CaretPress.distanceTo(caret, local) < _CaretPress.near;
    if (!focusNode.hasFocus) {
      state.requestKeyboard();
      render.hasFocus = true;
    }
    state.hideToolbar();
    final held = _CaretHeld(
      CaretDrag(
        start: local,
        offset: grab ? local - caret.center : Offset.zero,
        startFromTop: grab ? local.dy - caret.top : 0,
      ),
      local,
    );
    setState(() => _stand = held);
    if (!grab || long) MotionHaptic.selection.play(context);
    render.selectPositionAt(
      from: start,
      cause: SelectionChangedCause.longPress,
    );
    final selection = state.textEditingValue.selection;
    state.updateFloatingCursor(
      RawFloatingCursorPoint(
        state: FloatingCursorDragState.Start,
        startLocation: (
          local,
          TextPosition(
            offset: selection.baseOffset,
            affinity: selection.affinity,
          ),
        ),
        offset: Offset.zero,
      ),
    );
    state.showMagnifier(start);
  }

  // Moves the caret and its floating cursor where the rule puts the finger at
  // [finger], and gives that point in global coordinates; null once nothing
  // holds it.
  Offset? _alignCaret(Offset finger) {
    final state = _editableKey.currentState;
    final render = _renderEditable;
    final held = _stand;
    if (state == null || render == null || held is! _CaretHeld) return null;
    final _CaretHeld(:drag, :origin) = held;
    final aligned = drag.align(
      render.globalToLocal(finger),
      bottom: render.size.height,
    );
    final point = render.localToGlobal(aligned);
    render.selectPositionAt(
      from: point,
      cause: SelectionChangedCause.longPress,
    );
    state.updateFloatingCursor(
      RawFloatingCursorPoint(
        state: FloatingCursorDragState.Update,
        offset: aligned - origin,
      ),
    );
    return point;
  }

  void _pressMoved(Offset finger) {
    final point = _alignCaret(finger);
    final state = _editableKey.currentState;
    if (point == null || state == null) return;
    if (_stand case _CaretHeld(drag: CaretDrag(dropped: false))) {
      state.showMagnifier(point);
    } else {
      state.hideMagnifier();
    }
  }

  // Whether the press held the caret to its end.
  bool _pressEnded(Offset finger) {
    _alignCaret(finger);
    return _endPress();
  }

  // Lets the caret go where the press has it, whether the finger is up or the
  // field turned from under it; false where it held none.
  bool _endPress() {
    if (_stand is! _CaretHeld) return false;
    _stand = const _CaretReturns();
    _letCaretGo();
    return true;
  }

  // The field takes no input or lost the focus under a press, which moves
  // nothing more: with the caret gone too there is none to come back.
  void _dropPress() {
    if (_stand is! _CaretHeld) return;
    _stand = const _CaretStands();
    _letCaretGo();
    if (_raised case final raised?) _closeLoupe(raised);
  }

  void _letCaretGo() {
    final state = _editableKey.currentState;
    if (state == null) return;
    state.hideMagnifier();
    state.updateFloatingCursor(
      RawFloatingCursorPoint(state: FloatingCursorDragState.End),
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

  void _showCaret() {
    if (mounted && _stand is! _CaretStands) {
      setState(() => _stand = const _CaretStands());
      // Flutter's text says whether its selection is in view as it paints, and
      // not under a floating cursor.
      _renderEditable?.markNeedsPaint();
    }
  }

  void _pressSettled({required bool menu}) {
    if (_stand is _CaretHeld) return;
    _showCaret();
    if (menu && controller.selection.isValid) {
      _editableKey.currentState?.showToolbar();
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
  }

  void _textChanged() {
    _caretFade.changed();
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
    final held = !selected.isCollapsed || _raised != null;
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

  /// The field's focus node.
  FocusNode get focusNode =>
      givenFocusNode ?? (_ownFocus ??= FocusNode(debugLabel: '$T'));

  @override
  GlobalKey<EditableTextState> get editableTextKey => _editableKey;

  @override
  bool get forcePressEnabled => false;

  @override
  bool get selectionEnabled => editable;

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
    _listen();
    if (!editable && focusNode.hasFocus) focusNode.unfocus();
  }

  // As a text field shows them: after a touch that would show the menu,
  // on text or after a long press, never from the keys or a pointer.
  bool _showsHandles(SelectionChangedCause? cause, {required bool readOnly}) {
    if (!_gestures.shouldShowSelectionToolbar ||
        !_gestures.shouldShowSelectionHandles) {
      return false;
    }
    if (!editable || cause == SelectionChangedCause.keyboard) return false;
    if (readOnly && controller.selection.isCollapsed) return false;
    if (cause == SelectionChangedCause.longPress ||
        cause == SelectionChangedCause.stylusHandwriting) {
      return true;
    }
    return controller.text.isNotEmpty;
  }

  void _listen() {
    final focus = focusNode;
    final last = _listened;
    if (identical(focus, last)) return;
    last
      ?..removeListener(_dropUnfocused)
      ..removeListener(focusChanged)
      ..removeListener(_caretFade.check);
    _listened = focus
      ..addListener(_dropUnfocused)
      ..addListener(focusChanged)
      ..addListener(_caretFade.check);
    if (last != null && last.hasFocus) _handFocus(last);
  }

  void _dropUnfocused() {
    if (!focusNode.hasFocus) _dropPress();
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

  // Flutter shows its magnifier from the text's long press and handle drags
  // and moves it through [info]; the relay it puts in its place leaves when
  // the gesture ends.
  Widget? _raiseLoupe(
    BuildContext context,
    MagnifierController controller,
    ValueNotifier<MagnifierInfo> info,
  ) {
    if (_loupeBuilder == null) return null;
    final place = _loupePlace(info.value);
    if (place == null) return null;
    _raised?.info.removeListener(_moveLoupe);
    final raised = _raised = _RaisedLoupe(
      info..addListener(_moveLoupe),
      drag: _stand is _CaretHeld ? null : CaretDrag(start: place.point),
    );
    if (!_hearsLoupe) {
      _hearsLoupe = true;
      _loupeShown.addListener(_loupeShownChanged);
    }
    _loupeOrigin = place.origin;
    _loupe.open(
      _loupe.clock.now,
      caret: place.caret,
      point: place.point,
      bounds: place.bounds,
    );
    if (!_loupePortal.isShowing) _loupePortal.show();
    // After the frame: the frame that would have built the relay says whether
    // the gesture, such as a quick tap on a handle, ended before it and took
    // the relay out unbuilt, a teardown.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (controller.overlayEntry != null) return;
      _closeLoupe(raised);
      _loupeShownChanged();
    });
    return LoupeRelay(() => _closeLoupe(raised));
  }

  void _moveLoupe() {
    final raised = _raised;
    final place = raised == null ? null : _loupePlace(raised.info.value);
    if (raised == null || place == null) return;
    if (place.origin != _loupeOrigin) {
      setState(() => _loupeOrigin = place.origin);
    }
    if (raised.drag case final drag?) {
      drag.align(place.point);
      if (drag.dropped) {
        _loupe.close(_loupe.clock.now);
        _loupeShownChanged();
        return;
      }
    }
    _loupe.move(_loupe.clock.now, caret: place.caret, point: place.point);
  }

  void _closeLoupe(_RaisedLoupe raised) {
    if (!identical(raised, _raised)) return;
    raised.info.removeListener(_moveLoupe);
    _raised = null;
    if (mounted) _loupe.close(_loupe.clock.now);
  }

  // Runs too where the loupe is told to close: one closed as it opens never
  // showed, and its selection tells no change.
  void _loupeShownChanged() {
    if (!_loupe.isShownAt(_loupe.now) && _loupePortal.isShowing) {
      _loupePortal.hide();
    }
  }

  // The loupe stands on the root overlay, where Flutter places its
  // magnifier and in whose coordinates it reports the caret: above every
  // nested navigator, and clear of any layer of an offset that would move
  // a backdrop's magnification off the view's coordinates.
  ({Rect caret, Offset point, Rect bounds, Offset origin})? _loupePlace(
    MagnifierInfo info,
  ) {
    final root = context
        .findRootAncestorStateOfType<OverlayState>()
        ?.context
        .findRenderObject();
    if (root is! RenderBox || !root.hasSize) return null;
    return (
      caret: info.caretRect,
      point: info.globalGesturePosition,
      bounds: Offset.zero & root.size,
      origin: root.localToGlobal(Offset.zero),
    );
  }

  Widget _loupeOverlay(BuildContext context) {
    final builder = _loupeBuilder;
    if (builder == null) return const SizedBox.shrink();
    final loupe = builder(
      context,
      GlassTextLoupeDetailsInternal.create(
        frame: _loupeFrame,
        lens: _loupeLens,
        origin: _loupeOrigin,
      ),
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        // A layer of its own keeps the app's ground under the overlay as it
        // was painted, but one off the view's corner would move a backdrop's
        // magnification ([_loupePlace]).
        child: _loupeOrigin == Offset.zero
            ? RepaintBoundary(child: loupe)
            : loupe,
      ),
    );
  }

  @override
  void dispose() {
    _heardText?.removeListener(_textChanged);
    _raised?.info.removeListener(_moveLoupe);
    if (_hearsLoupe) _loupeShown.removeListener(_loupeShownChanged);
    _listened
      ?..removeListener(_dropUnfocused)
      ..removeListener(focusChanged)
      ..removeListener(_caretFade.check);
    _caretFade.dispose();
    _ownController?.dispose();
    _ownFocus?.dispose();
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
    final content = withStates(builder);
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
  /// one can show when that is null (`PlatformEditMenu`).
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
  /// (`_CaretPress`); it and a handle drag raise the loupe [loupeBuilder]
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
    TextSelectionControls? selectionControls,
    double cursorWidth = 2,
    Radius? cursorRadius,
    Color? selectionColor,
    Color? handleColor,
    EditableTextContextMenuBuilder? contextMenuBuilder,
    GlassTextLoupeBuilder? loupeBuilder,
  }) {
    _loupeBuilder = loupeBuilder;
    final pressesCaret =
        editable && !readOnly && defaultTargetPlatform == TargetPlatform.iOS;
    if (!pressesCaret) _dropPress();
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
    // The handles and the menu stand in an overlay: a field without one
    // shows neither.
    final overlay = Overlay.maybeOf(context) != null;
    // A desktop's screen reader moves the focus with its cursor, as Flutter's
    // text fields take it.
    final followsReader = editable && !touch;
    _hearText();
    _blinksHere = editable && !readOnly && followsMotion(context);
    _caretFade
      ..color = cursorColor
      ..check();
    final controls = !editable || !overlay
        ? null
        : selectionControls ??
              (touch
                  ? LollipopControls(
                      handleColor ??
                          GlassColors.selectionHandleFor(cursorColor),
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
      backgroundCursorColor: _stand is! _CaretStands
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
      obscureText: obscureText,
      maxLines: maxLines,
      minLines: minLines,
      autofillHints: autofillHints,
      inputFormatters: [
        if (maxLines == 1) _oneLine,
        ...?inputFormatters,
        if (maxLength case final most?) LengthLimitingTextInputFormatter(most),
      ],
      rendererIgnoresPointer: true,
      // The field's input region says the cursor, over the text too.
      mouseCursor: MouseCursor.defer,
      contextMenuBuilder: !overlay
          ? null
          : contextMenuBuilder ??
                (PlatformEditMenu.isSupported(context)
                    ? (context, state) => PlatformEditMenu.editableText(
                        editableTextState: state,
                      )
                    : null),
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
        if (cause == SelectionChangedCause.forcePress &&
            _stand is! _CaretHeld) {
          _showCaret();
        }
        final shows = _showsHandles(cause, readOnly: readOnly);
        if (shows != _handles) setState(() => _handles = shows);
      },
      onSelectionHandleTapped: _onHandleTapped,
      magnifierConfiguration: loupeBuilder == null
          ? TextMagnifierConfiguration.disabled
          : _loupeMagnifier,
    );
    final aligned = _CaretRoom(
      room: textAlign._leansFromLeft(Directionality.of(context))
          ? _caretGap + cursorWidth
          : 0,
      covered: _covered,
      onLaidOut: _drawCaretFade,
      child: text,
    );
    // The gestures under a finger go on where the caret press comes or goes.
    final gestures = _gestures.buildGestureDetector(
      key: _gesturesKey,
      behavior: HitTestBehavior.translucent,
      child: aligned,
    );
    return MotionScope(
      key: _text,
      motion: _loupe,
      child: OverlayPortal(
        controller: _loupePortal,
        overlayLocation: OverlayChildLocation.rootOverlay,
        overlayChildBuilder: _loupeOverlay,
        child: Semantics(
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

// What a RenderEditable leaves between its text and the caret after it.
const double _caretGap = 1;

// Measured on the iOS 27.2 simulator (text field passport, "Caret").
const double _caretRadius = 1;

extension on TextAlign {
  // Whether what is left over of a line lies on its left, all or half of it.
  bool _leansFromLeft(TextDirection direction) => switch (this) {
    TextAlign.left => false,
    TextAlign.right || TextAlign.center => true,
    TextAlign.start || TextAlign.justify => direction == TextDirection.rtl,
    TextAlign.end => direction == TextDirection.ltr,
  };
}

/// Lays an [EditableText] out [room] wider than the place it takes, past its
/// right side: Flutter keeps the caret's room free at the right of every
/// line, so text that ends there or stands centered would lie that much, or
/// half of it, to the left of the placeholder and the label it lines up with.
///
/// What the text scrolls into view, as its caret on focus, typing and the arrow
/// keys, stands clear of the bars over that scroll view, [covered] by them. It
/// tells [onLaidOut] once the text is laid out, before it paints.
class const _CaretRoom({
  required final double room,
  required final ValueGetter<EdgeInsets> covered,
  required final VoidCallback onLaidOut,
  required Widget super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCaretRoom(room, covered, onLaidOut);

  @override
  void updateRenderObject(BuildContext context, _RenderCaretRoom renderObject) {
    renderObject
      ..room = room
      ..covered = covered
      ..onLaidOut = onLaidOut;
  }
}

class _RenderCaretRoom(
  var double _room,
  var ValueGetter<EdgeInsets> covered,
  var VoidCallback onLaidOut,
) extends RenderProxyBox {
  double get room => _room;
  set room(double value) {
    if (value == _room) return;
    _room = value;
    markNeedsLayout();
  }

  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) => super.showOnScreen(
    descendant: descendant,
    rect: covered().inflateRect(rect ?? (descendant ?? this).paintBounds),
    duration: duration,
    curve: curve,
  );

  BoxConstraints _wider(BoxConstraints constraints) => constraints.copyWith(
    minWidth: constraints.minWidth + room,
    maxWidth: constraints.maxWidth + room,
  );

  Size _without(BoxConstraints constraints, Size child) =>
      constraints.constrain(Size(child.width - room, child.height));

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.max(0, super.computeMinIntrinsicWidth(height) - room);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      math.max(0, super.computeMaxIntrinsicWidth(height) - room);

  @override
  double computeMinIntrinsicHeight(double width) =>
      super.computeMinIntrinsicHeight(width + room);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      super.computeMaxIntrinsicHeight(width + room);

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _without(constraints, child!.getDryLayout(_wider(constraints)));

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => child!.getDryBaseline(_wider(constraints), baseline);

  @override
  void performLayout() {
    child!.layout(_wider(constraints), parentUsesSize: true);
    size = _without(constraints, child!.size);
    onLaidOut();
  }
}

// How the caret of a field stands under its press.
sealed class const _CaretStand();

// The text draws it.
final class const _CaretStands() extends _CaretStand;

// The press moves it by [drag] from [origin], in the text's coordinates, under
// a floating cursor that shows in its place.
final class const _CaretHeld(final CaretDrag drag, final Offset origin)
    extends _CaretStand;

// Its floating cursor glides back onto it after the press.
final class const _CaretReturns() extends _CaretStand;

// A loupe a gesture holds up, which moves it through [info]: for a gesture of
// Flutter's [drag] says when the finger dropped it, as the press's own does.
final class _RaisedLoupe(
  final ValueNotifier<MagnifierInfo> info, {
  required final CaretDrag? drag,
});

/// The text's selection gestures, which tell the field's `onTap` of the
/// first tap of a series on the text, as a `TextField`'s do.
final class _EditableGestures(final GlassEditable<StatefulWidget> _owner)
    extends TextSelectionGestureDetectorBuilder {
  this : super(delegate: _owner);

  @override
  void onUserTap() => tellApp(() => _owner.onTap?.call());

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
    if (_owner._stand is! _CaretHeld) {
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
/// see: it asks for the keyboard as one on the text does, and tells the
/// field's `onTap`. It never holds the touch, so a button in the field, such
/// as its clear button, takes the press instead.
final class _InsetTap(final GlassEditable<StatefulWidget> _owner)
    extends Interaction {
  this : super(role: InteractionRole.content);

  late final _tap = TapInteraction(
    onTap: (t) {
      _owner._requestKeyboard();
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
      default:
        _tap.handle(input);
    }
    return InteractionUpdate.none;
  }
}

/// iOS's press on the text of a field that takes input: it grabs the caret
/// or places it under the finger, moves it by UIKit's line rule
/// ([CaretDrag]) under a floating cursor, and raises the loupe.
///
/// Its delay is chosen at touch-down: [nearDelay] on a focused field for a
/// finger within [near] of the caret's center that is not the second tap of
/// a double tap, [delay] otherwise, or while a gesture around the field may
/// still take the finger, as the hold that grabs a scroll indicator beside the
/// caret does. A finger that travels more than 8 points first fails it, and so
/// does a release. Recognized, it holds the touch: within [near] of the caret's
/// rect on a focused field it grabs the caret, which keeps the finger's offset
/// from then on, so a still press by the caret, a slow tap among them, leaves
/// it where it was; farther, the caret follows the finger itself. Either way
/// the caret first hops under the touch. A press away from the caret or
/// recognized after [delay] plays a selection haptic. The real caret hides
/// while the floating cursor moves, and comes back once the floating cursor has
/// glided onto it after the release; the edit menu shows [menuDelay] after the
/// release. The field's `onTap` does not hear a press, and a touch on a ranged
/// selection is not one.
///
/// Measured on the iOS 27.2 simulator (text field and text loupe passports).
/// NEAR: iOS plays its haptic twice, 7 to 31 ms apart, which the throttle of
/// [MotionHaptic.selection] keeps to one here; iOS fades the real caret out
/// over 0.15 seconds, here it hides at once; Flutter's floating cursor
/// stands a point taller than the caret and glides onto it in 0.125 seconds
/// where iOS takes about 0.23; iOS shows the menu on one branch of its
/// release whose condition is not measured, here always. Not ported: the
/// floating cursor's ease behind a grabbed caret, the tip projection and the
/// scroll of the text under a finger at its edge.
final class _CaretPress(final GlassEditable<StatefulWidget> _owner)
    extends Interaction {
  /// The delay of a press by the caret: 0.07 seconds.
  static const double nearDelay = 0.07;

  /// The delay of any other press: 0.5 seconds.
  static const double delay = 0.5;

  /// How near the caret a press grabs it, and holds for [nearDelay].
  static const double near = 40;

  /// How long after the release the edit menu shows: 0.2 seconds.
  static const double menuDelay = 0.2;

  static const _travel = TravelLimit.distance(8);

  static final double _doubleTap = kDoubleTapTimeout.inMicroseconds / 1e6;

  /// How far [point] lies from [rect]; 0 inside it.
  static double distanceTo(Rect rect, Offset point) => Offset(
    math.max(0, math.max(rect.left - point.dx, point.dx - rect.right)),
    math.max(0, math.max(rect.top - point.dy, point.dy - rect.bottom)),
  ).distance;

  PointerDownInput? _down;
  double? _due;
  bool _long = false;
  // When the caret is back for sure after a release, and whether the edit
  // menu shows then.
  double? _settleDue;
  bool _menu = false;
  // While a tap's double tap window is open, the time it closes.
  double? _tapWindow;
  bool _recognized = false;

  @override
  bool accepts(PointerDownInput down) =>
      super.accepts(down) &&
      switch (down.kind) {
        PointerDeviceKind.touch ||
        PointerDeviceKind.stylus ||
        PointerDeviceKind.invertedStylus => true,
        _ => false,
      } &&
      _owner._pressesCaret &&
      _owner._onText(down.globalPosition) &&
      !_owner._onSelection(down.globalPosition);

  @override
  double? get nextDue => [_due, _settleDue, _tapWindow].nonNulls.fold<double?>(
    null,
    (earliest, at) => earliest == null ? at : math.min(earliest, at),
  );

  bool _byCaret(PointerDownInput down) {
    final render = _owner._renderEditable;
    final caret = render == null ? null : _owner._caret(render);
    if (render == null || caret == null) return false;
    final local = render.globalToLocal(down.globalPosition);
    final window = _tapWindow;
    return (local - caret.center).distance < near &&
        (window == null || down.contactTime >= window);
  }

  @override
  InteractionUpdate handle(InteractionInput input) {
    final down = _down;
    switch (input) {
      case PointerDownInput():
        if (down != null || !accepts(input)) return InteractionUpdate.none;
        _down = input;
        _recognized = false;
        _menu = false;
        _long = !_byCaret(input);
        _due = input.contactTime + (_long ? delay : nearDelay);
        return advance(input.time);
      case PointerMoveInput()
          when down != null && input.pointer == down.pointer:
        if (_recognized) {
          _owner._pressMoved(input.globalPosition);
          return InteractionUpdate.none;
        }
        if (!_travel.strays(
          down,
          origin: down.position,
          position: input.position,
          regionBox: input.regionBox,
        )) {
          return InteractionUpdate.none;
        }
        return _fail();
      case PointerUpInput() when input.pointer == down?.pointer:
        if (!_recognized) {
          _tapWindow = input.time + _doubleTap;
          return _fail();
        }
        _reset();
        final held = _owner._pressEnded(input.globalPosition);
        _settle(input.time, menu: held);
        return InteractionUpdate.none;
      case PointerCancelInput() when input.pointer == down?.pointer:
        if (!_recognized) return _fail();
        _reset();
        _owner._endPress();
        _settle(input.time, menu: false);
        return const InteractionUpdate(fails: true);
      default:
        return InteractionUpdate.none;
    }
  }

  @override
  InteractionUpdate advance(double time) {
    if (_tapWindow case final window? when time >= window) _tapWindow = null;
    if (_settleDue case final due? when time >= due) {
      _settleDue = null;
      _owner._pressSettled(menu: _menu);
    }
    final due = _due;
    final down = _down;
    if (due == null || down == null || time < due) {
      return InteractionUpdate.none;
    }
    // A field that turned read-only under the finger has no caret to press.
    if (!_owner._pressesCaret) return _fail();
    if (!_long && down.waitsForGestureAround) {
      _long = true;
      _due = down.contactTime + delay;
      return InteractionUpdate.none;
    }
    _due = null;
    _recognized = true;
    _owner._pressBegan(down.globalPosition, long: _long);
    return const InteractionUpdate(verdict: .recognized);
  }

  void _settle(double time, {required bool menu}) {
    _settleDue = time + menuDelay;
    _menu = menu;
  }

  InteractionUpdate _fail() {
    _reset();
    return const InteractionUpdate(fails: true);
  }

  void _reset() {
    _down = null;
    _due = null;
    _recognized = false;
  }
}
