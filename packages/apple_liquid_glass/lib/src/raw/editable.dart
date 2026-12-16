import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis/input.dart';
import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/kinesis/widgets.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/src/foundation/edit_menu.dart';
import 'package:apple_liquid_glass/src/raw/caret_drag.dart';
import 'package:apple_liquid_glass/src/raw/selection_handles.dart';
import 'package:apple_liquid_glass/src/raw/text_loupe.dart';
import 'package:flutter/foundation.dart';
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
/// and the loupe its long press and handle drags raise.
mixin GlassEditable<T extends StatefulWidget> on State<T>, RestorationMixin<T>
    implements TextSelectionGestureDetectorBuilderDelegate {
  /// The text the widget gives, or null for the state's own.
  TextEditingController? get givenController;

  /// The focus node the widget gives, or null for the state's own.
  FocusNode? get givenFocusNode;

  /// Whether the field takes input.
  bool get editable;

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
  FocusNode? _ownFocus;
  FocusNode? _listened;
  bool _handles = false;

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
  final _loupePortal = OverlayPortalController();
  GlassTextLoupeBuilder? _loupeBuilder;
  ValueNotifier<MagnifierInfo>? _loupeInfo;
  CaretDrag? _loupeDrag;
  Offset _loupeOrigin = Offset.zero;
  int _loupeSession = 0;
  bool _hearsLoupe = false;

  /// Hears the taps on the field around its text for [onTap], which the
  /// text's own gestures report on the text: an interaction of the field's
  /// input region that never holds a touch and joins none on the text.
  @protected
  late final Interaction tapReport = _TapReport(this);

  bool _onText(Offset global) {
    final box = _editableKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    return (Offset.zero & box.size).contains(box.globalToLocal(global));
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
    _listen();
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (givenController == null && _ownController == null) {
      registerForRestoration(
        _ownController = RestorableTextEditingController(),
        'text',
      );
    }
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
    if (identical(focus, _listened)) return;
    _listened?.removeListener(focusChanged);
    _listened = focus..addListener(focusChanged);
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
    _loupeInfo?.removeListener(_moveLoupe);
    _loupeInfo = info..addListener(_moveLoupe);
    if (!_hearsLoupe) {
      _hearsLoupe = true;
      _loupeShown.addListener(_loupeShownChanged);
    }
    _loupeOrigin = place.origin;
    _loupeDrag = CaretDrag(start: place.point);
    _loupe.open(
      _loupe.clock.now,
      caret: place.caret,
      point: place.point,
      bounds: place.bounds,
    );
    if (!_loupePortal.isShowing) _loupePortal.show();
    final session = ++_loupeSession;
    return LoupeRelay(() => _closeLoupe(session));
  }

  void _moveLoupe() {
    final info = _loupeInfo;
    final place = info == null ? null : _loupePlace(info.value);
    if (place == null) return;
    if (place.origin != _loupeOrigin) {
      setState(() => _loupeOrigin = place.origin);
    }
    if (_loupeDrag case final drag?) {
      drag.align(place.point);
      if (drag.dropped) {
        _loupe.close(_loupe.clock.now);
        return;
      }
    }
    _loupe.move(_loupe.clock.now, caret: place.caret, point: place.point);
  }

  void _closeLoupe(int session) {
    if (session != _loupeSession) return;
    _loupeInfo?.removeListener(_moveLoupe);
    _loupeInfo = null;
    _loupeDrag = null;
    if (mounted) _loupe.close(_loupe.clock.now);
  }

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
    return IgnorePointer(
      child: ExcludeSemantics(
        child: builder(
          context,
          GlassTextLoupeDetailsInternal.create(
            frame: _loupeFrame,
            lens: _loupeLens,
            origin: _loupeOrigin,
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _loupeInfo?.removeListener(_moveLoupe);
    if (_hearsLoupe) _loupeShown.removeListener(_loupeShownChanged);
    _listened?.removeListener(focusChanged);
    _ownController?.dispose();
    _ownFocus?.dispose();
    super.dispose();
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
  /// platform shows and others do not.
  ///
  /// The keyboard takes [keyboardAppearance], or else the traits'
  /// brightness; [maxLength] adds a formatter that keeps that many
  /// characters.
  ///
  /// A long press or a handle drag raises the loupe [loupeBuilder] builds, or
  /// none when it is null.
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
    ValueChanged<String>? onChanged,
    VoidCallback? onEditingComplete,
    ValueChanged<String>? onSubmitted,
    TapRegionCallback? onTapOutside,
    bool readOnly = false,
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
      textScaler: textScale.scaler,
      cursorColor: cursorColor,
      backgroundCursorColor: backgroundCursorColor ?? cursorColor,
      cursorWidth: cursorWidth,
      cursorRadius: cursorRadius,
      selectionColor:
          selectionColor ?? GlassColors.selectionFor(cursorColor, context),
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      keyboardAppearance:
          keyboardAppearance ?? GlassTraits.of(context).brightness,
      textCapitalization: textCapitalization,
      autocorrect: autocorrect,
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
        ...?inputFormatters,
        if (maxLength case final most?) LengthLimitingTextInputFormatter(most),
      ],
      rendererIgnoresPointer: true,
      contextMenuBuilder: !overlay
          ? null
          : contextMenuBuilder ??
                (PlatformEditMenu.isSupported(context)
                    ? (context, state) => PlatformEditMenu.editableText(
                        editableTextState: state,
                      )
                    : null),
      onChanged: onChanged,
      onEditingComplete: onEditingComplete,
      onSubmitted: onSubmitted,
      onTapOutside: onTapOutside,
      selectionControls: !editable || !overlay
          ? null
          : selectionControls ??
                (touch
                    ? LollipopControls(
                        handleColor ??
                            GlassColors.selectionHandleFor(cursorColor),
                      )
                    : null),
      showSelectionHandles: _handles,
      onSelectionChanged: (selection, cause) {
        final shows = _showsHandles(cause, readOnly: readOnly);
        if (shows != _handles) setState(() => _handles = shows);
      },
      onSelectionHandleTapped: () {
        if (controller.selection.isCollapsed) {
          _editableKey.currentState?.toggleToolbar();
        }
      },
      magnifierConfiguration: loupeBuilder == null
          ? TextMagnifierConfiguration.disabled
          : _loupeMagnifier,
    );
    return MotionScope(
      motion: _loupe,
      child: OverlayPortal(
        controller: _loupePortal,
        overlayLocation: OverlayChildLocation.rootOverlay,
        overlayChildBuilder: _loupeOverlay,
        child: Semantics(
          label: semanticLabel,
          hint: semanticHint,
          child: editable
              ? _gestures.buildGestureDetector(
                  behavior: HitTestBehavior.translucent,
                  child: text,
                )
              : IgnorePointer(child: ExcludeFocus(child: text)),
        ),
      ),
    );
  }
}

/// The text's selection gestures, which tell the field's `onTap` of the
/// first tap of a series on the text, as a `TextField`'s do.
final class _EditableGestures(final GlassEditable<StatefulWidget> _owner)
    extends TextSelectionGestureDetectorBuilder {
  this : super(delegate: _owner);

  @override
  void onUserTap() => _owner.onTap?.call();

  @override
  void onSingleLongTapStart(LongPressStartDetails details) {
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

/// A tap on the field around its text, which the text's gestures do not
/// see, for the field's `onTap`: it never holds the touch, so a button in
/// the field, such as its clear button, takes the press instead.
final class _TapReport(final GlassEditable<StatefulWidget> _owner)
    extends Interaction {
  this : super(role: InteractionRole.content);

  late final _tap = TapInteraction(onTap: (t) => _owner.onTap?.call());

  @override
  bool accepts(PointerDownInput down) =>
      super.accepts(down) &&
      _owner.onTap != null &&
      !_owner._onText(down.globalPosition);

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
