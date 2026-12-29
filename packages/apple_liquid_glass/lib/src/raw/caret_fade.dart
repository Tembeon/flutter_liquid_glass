import 'dart:async';

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

/// Draws the caret of a field through the dark half of Flutter's blink, in
/// the steps of iOS's ([CaretBlinkMotion]).
///
/// Flutter's `EditableText` shows its caret for half a second and hides it
/// for the next, and starts over solid at every change. That solid half is
/// iOS's, so this painter, set beside Flutter's own
/// ([RenderEditable.painter]), draws nothing in it, nor while a floating
/// cursor moves; it takes the caret where Flutter hides it, fades it out and
/// in again, and gives it back. It wakes at the steps alone, on a timer of its
/// own as Flutter's blink does, so a focused field counts as at rest.
///
/// `EditableText.cursorOpacityAnimates` draws the same steps with a ticker
/// that runs for as long as the field is focused.
final class CaretFade({
  /// Whether the field's caret blinks now: Flutter hides it as well when the
  /// field loses the focus, selects a range or stands where nothing moves.
  required final bool Function() blinks,
}) extends RenderEditablePainter {
  /// Creates the fade of a field's caret.
  this;

  final _blink = CaretBlinkMotion();
  final _paint = Paint();
  RenderEditable? _text;
  ValueListenable<bool>? _solid;
  Timer? _step;
  bool _fades = false;

  /// The color of the caret.
  Color get color => _color;
  Color _color = const Color(0x00000000);
  set color(Color value) {
    if (value == _color) return;
    _color = value;
    if (_fades) notifyListeners();
  }

  /// Draws the caret of [text], a field's once it is laid out.
  void attach(RenderEditable text) {
    if (!identical(text, _text)) {
      _text = text..painter = this;
    }
    if (identical(text.showCursor, _solid)) return;
    _solid?.removeListener(_solidChanged);
    _solid = text.showCursor..addListener(_solidChanged);
  }

  /// Lets the caret go where it no longer [blinks]: Flutter tells no change
  /// when that comes in its dark half.
  void check() {
    if (!_fades || blinks()) return;
    _stop();
    notifyListeners();
  }

  /// Shows the caret solid as its text or selection changes, until Flutter's
  /// own takes over: Flutter starts its blink over for the user's changes, and
  /// lets it run through the app's.
  void changed() {
    check();
    if (!_fades) return;
    _step?.cancel();
    _blink.reset(_blink.now);
    notifyListeners();
  }

  // Flutter's own caret repaints this one with it.
  void _solidChanged() {
    _stop();
    // Flutter's blink runs on in an app off the screen.
    if (!SchedulerBinding.instance.framesEnabled) return;
    if (_solid!.value || !blinks()) return;
    _fades = true;
    final from = _blink.now;
    _blink
      ..show(from)
      ..advance(from + CaretBlinkMotion.cycleDuration / 2);
    _await();
  }

  void _await() {
    final step = _blink.wakeTime;
    if (step == null) return;
    // Past the step, or a time rounded to just before it finds it again.
    final next = step + 1e-6;
    _step = Timer(
      Duration(microseconds: ((next - _blink.now) * 1e6).round()),
      () {
        final was = _blink.opacity;
        _blink.advance(next);
        final opacity = _blink.opacity;
        // Solid again, until Flutter's caret or a change takes over.
        if (opacity < 1) _await();
        if (opacity != was) notifyListeners();
      },
    );
  }

  void _stop() {
    _fades = false;
    _step?.cancel();
    _step = null;
  }

  @override
  void paint(Canvas canvas, Size size, RenderEditable renderEditable) {
    final caret = renderEditable.selection;
    if (!_fades ||
        renderEditable.floatingCursorOn ||
        caret == null ||
        !caret.isValid ||
        !caret.isCollapsed) {
      return;
    }
    final opacity = _blink.opacity;
    if (opacity <= 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        renderEditable.getLocalRectForCaret(caret.extent),
        renderEditable.cursorRadius ?? Radius.zero,
      ),
      _paint..color = _color.withValues(alpha: _color.a * opacity),
    );
  }

  @override
  bool shouldRepaint(RenderEditablePainter? oldDelegate) => _fades;

  @override
  void dispose() {
    _stop();
    _solid?.removeListener(_solidChanged);
    super.dispose();
  }
}
