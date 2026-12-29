import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/widgets.dart' show KeyboardUse;
import 'package:apple_liquid_glass/src/raw/reveal_glide.dart';
import 'package:apple_liquid_glass/src/raw/reveal_insets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

// What a RenderEditable leaves between its text and the caret after it.
const double _caretGap = 1;

extension on TextAlign {
  // Whether what is left over of a line lies on its left, all or half of it.
  bool _leansFromLeft(TextDirection direction) => switch (this) {
    TextAlign.left => false,
    TextAlign.right || TextAlign.center => true,
    TextAlign.start || TextAlign.justify => direction == TextDirection.rtl,
    TextAlign.end => direction == TextDirection.ltr,
  };
}

/// Lays an [EditableText] out wider than the place it takes, past its right
/// side: Flutter keeps the caret's room free at the right of every line, so
/// text that ends there or stands centered would lie that much, or half of it,
/// to the left of the placeholder and the label it lines up with.
///
/// What the text scrolls into view, as its caret on focus, typing and the arrow
/// keys, stands clear of the bars over that scroll view ([RevealInsets]). It
/// tells [onLaidOut] once the text is laid out, before it paints.
@internal
class const CaretRoom({
  /// How the text aligns.
  required final TextAlign textAlign,

  /// How wide its caret is.
  required final double cursorWidth,

  /// The focus of the text.
  required final FocusNode focusNode,

  /// Called at the end of every layout of the text.
  required final VoidCallback onLaidOut,
  required Widget super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  /// Lays out the text [child].
  this;

  double _room(BuildContext context) =>
      textAlign._leansFromLeft(Directionality.of(context))
      ? _caretGap + cursorWidth
      : 0;

  // What the bars cover, read as the text shows something.
  static ValueGetter<EdgeInsets> _covered(BuildContext context) =>
      () => RevealInsets.of(context);

  @override
  RenderObject createRenderObject(BuildContext context) => RenderCaretRoom(
    _room(context),
    _covered(context),
    RevealGlide(context),
    onLaidOut,
    focusNode,
  );

  @override
  void updateRenderObject(BuildContext context, RenderCaretRoom renderObject) {
    renderObject
      ..room = _room(context)
      ..onLaidOut = onLaidOut
      ..focusNode = focusNode;
  }
}

/// Lays out the text of a [CaretRoom].
@internal
class RenderCaretRoom(
  var double _room,
  final ValueGetter<EdgeInsets> _covered,
  final RevealGlide _glide,
  var VoidCallback onLaidOut,
  var FocusNode _focusNode,
) extends RenderProxyBox {
  FocusNode get focusNode => _focusNode;
  set focusNode(FocusNode value) {
    if (identical(value, _focusNode)) return;
    if (attached) {
      _focusNode.removeListener(_focusChanged);
      value.addListener(_focusChanged);
    }
    _focusNode = value;
    _focused = value.hasFocus;
  }

  bool _focused = false;

  // Whether the text took the focus and has shown nothing since.
  bool _entered = false;

  // What was last to be shown, and which part of it.
  late (RenderObject, Rect) _asked;

  void _focusChanged() {
    if (_focusNode.hasFocus == _focused) return;
    _focused = _focusNode.hasFocus;
    _entered = _focused;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _focused = _focusNode.hasFocus;
    _focusNode.addListener(_focusChanged);
  }

  @override
  void detach() {
    _focusNode.removeListener(_focusChanged);
    super.detach();
  }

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
  }) {
    final text = descendant ?? this;
    _asked = (text, rect ?? text.paintBounds);
    var (takes, on) = (duration, curve);
    if (duration == Duration.zero) {
      // Flutter asks for it after a frame as the keyboard rises.
      if (SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.postFrameCallbacks) {
        _glide.onceKeyboardStands(_keyboardStands);
        return;
      }
      if (!KeyboardUse.inUse) {
        // Flutter brings the end of a selection that a finger drags into view
        // at once, and its caret on the way. The arrow keys go on from line to
        // line faster than the text would come.
        (takes, on) = (caretRevealDuration, caretRevealCurve);
      }
    }
    if (takes > Duration.zero) {
      if (_entered) (takes, on) = (fieldRevealDuration, fieldRevealCurve);
      _entered = false;
    }
    _show(takes, on);
  }

  void _keyboardStands() {
    final (text, rect) = _asked;
    if (!attached || !text.attached || !_focusNode.hasFocus) return;
    if (_glide.goOn(text, _covered().inflateRect(rect))) return;
    _show(fieldRevealDuration, fieldRevealCurve);
  }

  void _show(Duration duration, Curve curve) {
    final (text, rect) = _asked;
    if (duration > Duration.zero) _glide.start(duration, curve);
    super.showOnScreen(
      descendant: text,
      rect: _covered().inflateRect(rect),
      duration: duration,
      curve: curve,
    );
  }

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
