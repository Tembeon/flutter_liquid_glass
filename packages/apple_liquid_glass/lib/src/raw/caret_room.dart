import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/widgets.dart'
    show KeyboardUse, MotionResolveHost;
import 'package:apple_liquid_glass/src/raw/reveal_glide.dart';
import 'package:apple_liquid_glass/src/raw/reveal_insets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

// What a RenderEditable leaves between its text and the caret after it.
const double _caretGap = 1;

/// How long what a text shows takes to scroll into view, as Flutter scrolls its
/// caret there.
@internal
const Duration caretRevealDuration = Duration(milliseconds: 100);

/// The curve it goes there on.
@internal
const Curve caretRevealCurve = Curves.fastOutSlowIn;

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
/// tells [onLaidOut] once the text is laid out, before it paints, and calls
/// [onPlaced] in each frame in which it is [followed], once all is laid out.
@internal
class const CaretRoom({
  /// How the text aligns.
  required final TextAlign textAlign,

  /// How wide its caret is.
  required final double cursorWidth,

  /// Called at the end of every layout of the text.
  required final VoidCallback onLaidOut,

  /// Whether something stands over the text that goes where it does.
  required final ValueGetter<bool> followed,

  /// Called where the text stands for this frame, before it paints.
  required final VoidCallback onPlaced,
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
    followed,
    onPlaced,
  );

  @override
  void updateRenderObject(BuildContext context, RenderCaretRoom renderObject) {
    renderObject
      ..room = _room(context)
      ..onLaidOut = onLaidOut
      ..followed = followed
      ..onPlaced = onPlaced;
  }
}

/// Lays out the text of a [CaretRoom].
@internal
class RenderCaretRoom(
  var double _room,
  final ValueGetter<EdgeInsets> _covered,
  final RevealGlide _glide,
  var VoidCallback onLaidOut,
  var ValueGetter<bool> followed,
  var VoidCallback onPlaced,
) extends RenderProxyBox with MotionResolveHost {
  double get room => _room;
  set room(double value) {
    if (value == _room) return;
    _room = value;
    markNeedsLayout();
  }

  @override
  bool get resolvesEveryFrame => followed();

  @override
  void resolve() => onPlaced();

  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) {
    final text = descendant ?? this;
    final shown = _covered().inflateRect(rect ?? text.paintBounds);
    var (takes, on) = (duration, curve);
    if (duration == Duration.zero) {
      // What Flutter asks for after a frame follows the keyboard, which moves
      // by itself.
      if (SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.postFrameCallbacks) {
        if (_glide.goOn(text, shown)) return;
      } else if (!KeyboardUse.inUse) {
        // Flutter brings the end of a selection that a finger drags into view
        // at once, and its caret on the way. The arrow keys go on from line to
        // line faster than the text would come.
        (takes, on) = (caretRevealDuration, caretRevealCurve);
      }
    }
    if (takes > Duration.zero) _glide.start(takes, on);
    super.showOnScreen(
      descendant: descendant,
      rect: shown,
      duration: takes,
      curve: on,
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
