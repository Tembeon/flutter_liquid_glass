import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/clock_seconds.dart';
import 'package:apple_liquid_glass/src/raw/caret_drag.dart';
import 'package:apple_liquid_glass/src/raw/text_menu.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The caret of a field while a press holds it: whether the text draws it, a
/// finger moves it under a floating cursor, or that cursor glides back onto it.
@internal
final class CaretHold({
  /// The field's text, or null while it is not in the tree.
  required final ValueGetter<EditableTextState?> text,

  /// The field's edit menu, which a press puts away and brings back.
  required final TextMenu menu,

  /// Called where the caret goes from the text or is back, for the field to
  /// build: never while it does.
  required final VoidCallback onMoved,

  /// Called as a press ends before its finger lifts, to lower its loupe.
  required final VoidCallback onDropped,
}) {
  /// The caret of the field that shows [text].
  this;

  _CaretStand _stand = const _CaretStands();

  // Whether the press that ended shows the edit menu once it settles.
  bool _menuDue = false;

  /// Whether the field of a press that gave it the focus shows its keyboard
  /// once that ends.
  bool get isKeyboardDue => _keyboardDue;
  bool _keyboardDue = false;

  // Flutter shows the keyboard for every change of the selection but one that
  // the keyboard makes.
  SelectionChangedCause get _cause => _keyboardDue
      ? SelectionChangedCause.keyboard
      : SelectionChangedCause.longPress;

  /// Whether a finger moves the caret.
  bool get isHeld => _stand is _CaretHeld || _stand is _CaretLent;

  /// Whether the text draws no caret, a floating cursor in its place.
  bool get isAway => _stand is _CaretHeld || _stand is _CaretReturns;

  /// The render object of [text], laid out, or null.
  RenderEditable? get render {
    final render = text()?.renderEditable;
    return render != null && render.attached && render.hasSize ? render : null;
  }

  /// Whether the text has a place on the screen, where a menu can stand: a list
  /// keeps a field that is edited or pressed as it scrolls it out of view.
  bool get isInView => render?.localToGlobal(Offset.zero).isFinite ?? false;

  /// The caret of a collapsed selection in the coordinates of [render], or
  /// null.
  Rect? get rect {
    final state = text();
    if (state == null || !state.widget.focusNode.hasFocus) return null;
    final selection = state.textEditingValue.selection;
    if (!selection.isValid || !selection.isCollapsed) return null;
    return render?.getLocalRectForCaret(selection.extent);
  }

  /// Whether [global] lies on a selected range.
  bool selectionAt(Offset global) {
    final render = this.render;
    final selection = text()?.textEditingValue.selection;
    if (render == null ||
        selection == null ||
        !selection.isValid ||
        selection.isCollapsed) {
      return false;
    }
    final local = render.globalToLocal(global);
    return render
        .getBoxesForSelection(selection)
        .any((box) => box.toRect().contains(local));
  }

  /// Takes the caret under a finger at [start]: grabs one within
  /// [CaretPress.near] of it, or places it there. [long] says that the press
  /// was due after [CaretPress.delay].
  void take(Offset start, {required bool long}) {
    final state = text();
    final render = this.render;
    if (state == null || render == null) return;
    final local = render.globalToLocal(start);
    final caret = rect;
    final grab =
        caret != null && CaretPress._distance(caret, local) < CaretPress.near;
    final focus = state.widget.focusNode;
    final enters = !focus.hasFocus;
    if (enters) {
      // One that is up for another field stays.
      _keyboardDue = View.of(state.context).viewInsets.bottom == 0;
      state.requestKeyboard();
      render.hasFocus = true;
    }
    _menuDue = false;
    final closes = grab && menu.isUp;
    state.hideToolbar();
    final held = _stand = _CaretHeld(
      CaretDrag(
        start: local,
        offset: grab ? local - caret.center : Offset.zero,
        startFromTop: grab ? local.dy - caret.top : 0,
      ),
      local,
      finger: start,
      closes: closes ? state.textEditingValue.selection.extentOffset : null,
    );
    onMoved();
    if (!grab || long) MotionHaptic.selection.play(state.context);
    render.selectPositionAt(from: start, cause: _cause);
    // What asks for the focus asks for the keyboard with it.
    if (enters && _keyboardDue) focus.consumeKeyboardToken();
    held.caret = _caretRect;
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

  /// Knows that Flutter's long press moves the caret under a floating cursor,
  /// as on macOS.
  void lend() => _stand = const _CaretLent();

  /// Moves the caret, its floating cursor and the loupe with [finger].
  void move(Offset finger) {
    final point = _align(finger);
    final state = text();
    if (point == null || state == null) return;
    if (_stand case _CaretHeld(drag: CaretDrag(dropped: false))) {
      state.showMagnifier(point);
    } else {
      state.hideMagnifier();
    }
  }

  // Moves the caret and its floating cursor where the rule puts [finger], and
  // gives that point in global coordinates; null where nothing holds it.
  Offset? _align(Offset finger) {
    final state = text();
    final render = this.render;
    final held = _stand;
    if (state == null || render == null || held is! _CaretHeld) return null;
    final _CaretHeld(:drag, :origin) = held;
    // What the field moved under the finger, by the keyboard or a scroll, is no
    // travel of the finger while the caret is on the line it was taken on. Led
    // off that line, the caret goes where the finger is in the text: so it goes
    // on as the page scrolls to show it.
    final top = rect?.top;
    if (top != null && top == (held.line ??= top)) {
      drag.carry(render.globalToLocal(held.finger) - held.at);
    }
    final local = held.at = render.globalToLocal(held.finger = finger);
    final aligned = drag.align(local, bottom: render.size.height);
    final point = render.localToGlobal(aligned);
    render.selectPositionAt(from: point, cause: _cause);
    held.caret = _caretRect;
    state.updateFloatingCursor(
      RawFloatingCursorPoint(
        state: FloatingCursorDragState.Update,
        offset: aligned - origin,
      ),
    );
    return point;
  }

  /// Lets the caret go where the press has it, under [finger] where it lifted.
  ///
  /// A finger that lifted shows the edit menu once the press settles
  /// ([settle]), but for one that closed it and left the caret where it was, as
  /// a tap on the caret does. The keyboard of a field that the press gave the
  /// focus comes now, so that it moves no page under the finger.
  void release([Offset? finger]) {
    if (finger != null && !_leftByText(finger)) _align(finger);
    switch (_stand) {
      case _CaretHeld(:final closes):
        _stand = const _CaretReturns();
        _menuDue =
            finger != null &&
            closes != text()?.textEditingValue.selection.extentOffset;
      case _CaretLent():
        _stand = const _CaretStands();
      case _CaretStands() || _CaretReturns():
        return;
    }
    _letGo();
    if (!_keyboardDue) return;
    _keyboardDue = false;
    text()?.requestKeyboard();
  }

  // Whether [finger] rests where it was while its caret went to another place
  // in the field's box, with a text laid out anew: the caret keeps its index.
  bool _leftByText(Offset finger) => switch (_stand) {
    _CaretHeld(finger: final last, :final caret) =>
      finger == last && caret != _caretRect,
    _ => false,
  };

  // Where the text has its caret, whether it has the focus or not.
  Rect? get _caretRect {
    final selection = text()?.textEditingValue.selection;
    return selection == null || !selection.isValid
        ? null
        : render?.getLocalRectForCaret(selection.extent);
  }

  /// Hears that the text or the selection changed: after a press that ended,
  /// the caret goes to where it is now, not back to where the press had it, and
  /// the menu of that press does not come.
  void edited() {
    if (isHeld) return;
    if (_stand is _CaretReturns) {
      final state = text();
      final render = this.render;
      // Flutter's own change, as the cursor is home.
      if (state == null || render == null || !render.floatingCursorOn) return;
      final to = state.textEditingValue.selection.extent;
      state.updateFloatingCursor(
        RawFloatingCursorPoint(
          state: FloatingCursorDragState.Start,
          startLocation: (render.getLocalRectForCaret(to).center, to),
          offset: Offset.zero,
        ),
      );
      _letGo();
    }
    _menuDue = false;
  }

  /// Ends a press whose field takes no input or lost the focus, and the hold on
  /// the keyboard's space bar that moves its caret: nothing moves it any more,
  /// and with the caret gone too there is none to come back.
  void drop() {
    _menuDue = _keyboardDue = false;
    final held = isHeld;
    _stand = const _CaretStands();
    _ground();
    if (!held) return;
    text()?.hideMagnifier();
    onDropped();
  }

  // Takes a floating cursor away where it is. Flutter's own glide home ends in
  // a request for the keyboard, which takes the focus back from whoever has it
  // now.
  void _ground() {
    final state = text();
    final render = this.render;
    if (state == null || render == null || !render.floatingCursorOn) return;
    final caret = state.textEditingValue.selection.extent;
    final center = render.getLocalRectForCaret(caret).center;
    // Its start is what stops a glide.
    state.updateFloatingCursor(
      RawFloatingCursorPoint(
        state: FloatingCursorDragState.Start,
        startLocation: (center, caret),
        offset: Offset.zero,
      ),
    );
    render.setFloatingCursor(FloatingCursorDragState.End, center, caret);
  }

  void _letGo() => text()
    ?..hideMagnifier()
    ..updateFloatingCursor(
      RawFloatingCursorPoint(state: FloatingCursorDragState.End),
    );

  /// Has the text draw its caret again.
  void show() {
    if (!isAway || text() == null) return;
    _stand = const _CaretStands();
    onMoved();
    // Flutter's text says whether its selection is in view as it paints, and
    // not under a floating cursor.
    render?.markNeedsPaint();
  }

  /// Has the caret back for sure [CaretPress.menuDelay] after a release, and
  /// shows the edit menu where that release does.
  void settle() {
    if (isHeld) return;
    show();
    if (!_menuDue) return;
    _menuDue = false;
    final state = text();
    if (state != null && isInView && state.textEditingValue.selection.isValid) {
      state.showToolbar();
    }
  }
}

// How the caret of a field stands under its press.
sealed class const _CaretStand();

// The text draws it.
final class const _CaretStands() extends _CaretStand;

// The press moves it by [drag] from [origin], in the text's coordinates, under
// a floating cursor that shows in its place. It closed the edit menu over the
// caret at [closes], or null.
final class _CaretHeld(
  final CaretDrag drag,
  final Offset origin, {

  // Where the finger was last on the screen.
  required var Offset finger,
  required final int? closes,
}) extends _CaretStand {
  // Where that was in the text then.
  late Offset at = origin;

  // Where the caret was in the text then.
  Rect? caret;

  // The top of the line the caret was taken on.
  double? line;
}

// Flutter's long press moves it, under a floating cursor beside it.
final class const _CaretLent() extends _CaretStand;

// Its floating cursor glides back onto it after the press.
final class const _CaretReturns() extends _CaretStand;

/// iOS's press on the text of a field that takes input: it grabs the caret
/// or places it under the finger, moves it by UIKit's line rule
/// ([CaretDrag]) under a floating cursor ([CaretHold]), and raises the loupe.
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
/// release, unless the text was edited since or a still press by the caret
/// closed it. A field without the focus takes it, and its keyboard comes up as
/// the finger lifts: nothing moves the page under the finger. Where an app
/// does, the caret keeps its place in the text, also as the finger lifts
/// without another move. The field's `onTap` does not hear a press, and a touch
/// on a ranged selection is not one.
///
/// Measured on the iOS 27.2 simulator (text field and text loupe passports);
/// the keyboard, and a field that moves under the finger, on iOS 27.3.
/// Not measured: the menu a still press closes, as a tap on the caret does.
/// NEAR: iOS plays its haptic twice, 7 to 31 ms apart, which the throttle of
/// [MotionHaptic.selection] keeps to one here; iOS fades the real caret out
/// over 0.15 seconds, here it hides at once; Flutter's floating cursor
/// stands a point taller than the caret and glides onto it in 0.125 seconds
/// where iOS takes about 0.23; iOS shows the menu on one branch of its
/// release whose condition is not measured, here always. Not ported: the
/// floating cursor's ease behind a grabbed caret, the tip projection and the
/// scroll of the text under a finger at its edge.
@internal
final class CaretPress(
  final CaretHold _caret, {

  /// Whether the field takes a press that lands so, as one on its text while it
  /// takes input.
  required final bool Function(PointerDownInput down) landsOn,

  /// Whether the field still has a caret to press.
  required final ValueGetter<bool> isOffered,
}) extends Interaction {
  /// The press of a field's caret.
  this;

  /// The delay of a press by the caret: 0.07 seconds.
  static const double nearDelay = 0.07;

  /// The delay of any other press: 0.5 seconds.
  static const double delay = 0.5;

  /// How near the caret a press grabs it, and holds for [nearDelay].
  static const double near = 40;

  /// How long after the release the edit menu shows: 0.2 seconds.
  static const double menuDelay = 0.2;

  static const _travel = TravelLimit.distance(8);

  static final double _doubleTap = kDoubleTapTimeout.inClockSeconds;

  // How far [point] lies from [rect]; 0 inside it.
  static double _distance(Rect rect, Offset point) => Offset(
    math.max(0, math.max(rect.left - point.dx, point.dx - rect.right)),
    math.max(0, math.max(rect.top - point.dy, point.dy - rect.bottom)),
  ).distance;

  PointerDownInput? _down;
  double? _due;
  bool _long = false;
  // When the caret is back for sure after a release.
  double? _settleDue;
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
      landsOn(down) &&
      !_caret.selectionAt(down.globalPosition);

  @override
  double? get nextDue => [_due, _settleDue, _tapWindow].nonNulls.fold<double?>(
    null,
    (earliest, at) => earliest == null ? at : math.min(earliest, at),
  );

  bool _byCaret(PointerDownInput down) {
    final render = _caret.render;
    final caret = _caret.rect;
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
        _long = !_byCaret(input);
        _due = input.contactTime + (_long ? delay : nearDelay);
        return advance(input.time);
      case PointerMoveInput()
          when down != null && input.pointer == down.pointer:
        if (_recognized) {
          _caret.move(input.globalPosition);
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
        _caret.release(input.globalPosition);
        _settleDue = input.time + menuDelay;
        return InteractionUpdate.none;
      case PointerCancelInput() when input.pointer == down?.pointer:
        if (!_recognized) return _fail();
        _reset();
        _caret.release();
        _settleDue = input.time + menuDelay;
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
      _caret.settle();
    }
    final due = _due;
    final down = _down;
    if (due == null || down == null || time < due) {
      return InteractionUpdate.none;
    }
    // A field that turned read-only under the finger has no caret to press.
    if (!isOffered()) return _fail();
    if (!_long && down.waitsForGestureAround) {
      _long = true;
      _due = down.contactTime + delay;
      return InteractionUpdate.none;
    }
    _due = null;
    _recognized = true;
    _caret.take(down.globalPosition, long: _long);
    return const InteractionUpdate(verdict: .recognized);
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
