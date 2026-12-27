import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/raw/reveal_insets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// UIKit's selection handles: a stem 2 wide and as tall as the line, rounded by
/// 1, with a dot 16.5 across centered on it, above the stem at the start and
/// below it at the end, overlapping it by 3.
///
/// A caret has none, but its box still takes a drag.
///
/// They stand over the page, and show where the scroll views around the text
/// show it: none lies on the bars its line scrolled under.
///
/// Measured on the iOS 27.2 simulator (text field passport, "Selection"). Not
/// measured: a field written right to left, whose handles are the same, the
/// start's at the right of its line.
///
/// NEAR: a bar cuts a handle at its edge, sharp, where its text goes on under
/// it, dissolving; UIKit's handles under a bar are not measured.
@internal
@immutable
class LollipopControls(
  /// The color of the stem and its dot.
  final Color color, {

  /// The text the handles belong to.
  required final GlobalKey<EditableTextState> text,

  /// The field's direction: Flutter calls the start's handle left or right by
  /// it.
  final TextDirection textDirection = TextDirection.ltr,

  /// Which of a field's handles these are: the field takes others where it
  /// hid some under a finger that dragged them, or Flutter's selection overlay
  /// holds that drag for one that never ended.
  final int run = 0,
}) extends TextSelectionControls with TextSelectionHandleControls {
  /// Creates handles drawn in [color].
  this;

  // Equal controls keep a field's selection overlay, its handles and loupe
  // with it, across the field's builds.
  @override
  bool operator ==(Object other) =>
      other is LollipopControls &&
      other.runtimeType == runtimeType &&
      other.color == color &&
      other.text == text &&
      other.textDirection == textDirection &&
      other.run == run;

  @override
  int get hashCode => Object.hash(color, text, textDirection, run);

  bool _starts(TextSelectionHandleType type) =>
      type ==
      switch (textDirection) {
        TextDirection.ltr => TextSelectionHandleType.left,
        TextDirection.rtl => TextSelectionHandleType.right,
      };

  static const double _dot = 16.5;
  static const double _stem = 2;
  static const double _overlap = 3;

  @override
  Size getHandleSize(double textLineHeight) =>
      Size(_dot, textLineHeight + _dot - _overlap);

  @override
  Widget buildHandle(
    BuildContext context,
    TextSelectionHandleType type,
    double textLineHeight, [
    VoidCallback? onTap,
  ]) {
    return _Handle(
      size: getHandleSize(textLineHeight),
      look: switch (type) {
        TextSelectionHandleType.collapsed => null,
        TextSelectionHandleType.left ||
        TextSelectionHandleType.right => _Lollipop(
          color: color,
          line: textLineHeight,
          dotFirst: _starts(type),
        ),
      },
      text: text,
      anchor: getHandleAnchor(type, textLineHeight),
    );
  }

  @override
  Offset getHandleAnchor(TextSelectionHandleType type, double textLineHeight) {
    final size = getHandleSize(textLineHeight);
    return switch (type) {
      TextSelectionHandleType.left || TextSelectionHandleType.right => Offset(
        size.width / 2,
        _starts(type) ? size.height : textLineHeight,
      ),
      TextSelectionHandleType.collapsed => Offset(
        size.width / 2,
        textLineHeight + (size.height - textLineHeight) / 2,
      ),
    };
  }
}

/// A handle of [size] that shows [look], or nothing at a caret.
///
/// The field's overlay fades in the handle that a selection brings; the other
/// one stood there for the caret, shown and empty, and fades in here, as fast.
class const _Handle({
  required final Size size,
  required final _Lollipop? look,
  required final GlobalKey<EditableTextState> text,

  // The point of the handle that stands on the end of the selection.
  required final Offset anchor,
}) extends StatefulWidget {
  @override
  State<_Handle> createState() => _HandleState();
}

class _HandleState() extends State<_Handle> {
  static const _fade = TimingCurve(duration: 0.15, curve: Curves.linear);

  late final _shown = MotionValue<double>(
    1,
    clock: MotionClockScope.of(context),
  );

  @override
  void didUpdateWidget(_Handle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.look != null || widget.look == null) return;
    final now = _shown.clock.now;
    _shown
      ..snap(now, 0)
      ..animate(now, 1, animation: _fade);
  }

  @override
  Widget build(BuildContext context) => MotionTransition(
    opacity: _shown,
    child: _WhereTextShows(
      text: widget.text,
      starts: widget.look?.dotFirst,
      anchor: widget.anchor,
      child: CustomPaint(size: widget.size, painter: widget.look),
    ),
  );
}

// Cuts a handle that Flutter's overlay holds over all to what the scroll views
// around its text show of it.
class const _WhereTextShows({
  required final GlobalKey<EditableTextState> text,

  // Whether it is the handle of the selection's start; null for a caret's.
  required final bool? starts,
  required final Offset anchor,
  required Widget super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderWhereTextShows createRenderObject(BuildContext context) =>
      _RenderWhereTextShows(text, starts, anchor);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderWhereTextShows renderObject,
  ) => renderObject
    ..text = text
    ..starts = starts
    ..anchor = anchor;
}

class _RenderWhereTextShows(
  var GlobalKey<EditableTextState> text,
  var bool? starts,
  var Offset anchor,
) extends RenderProxyBox with MotionResolveHost {
  // What shows, or null for all of it.
  Rect? _shown;
  final _clip = LayerHandle<ClipRectLayer>();

  // The bars and the scroll go over the text, or it goes under them, and none
  // of that lays the overlay out.
  @override
  bool get resolvesEveryFrame => true;

  @override
  void resolve() {
    final shown = _shownOf(Offset.zero & size);
    if (shown == _shown) return;
    _shown = shown;
    markNeedsPaint();
  }

  Rect? _shownOf(Rect handle) {
    final context = text.currentContext;
    final render = text.currentState?.renderEditable;
    final starts = this.starts;
    if (context == null || render == null || starts == null) return null;
    final selection = render.selection;
    if (selection == null || !render.attached || !render.hasSize) return null;
    final window = shownInScrollViews(context, render);
    if (window == null) return null;
    // Reading the ends of a long selection walks its lines: not in each frame
    // of a scroll that has no edge near them.
    final around = (Offset.zero & render.size).inflate(handle.longestSide);
    if (window.intersect(around) == around) return null;
    final ends = render.getEndpointsForSelection(selection);
    final end = (starts ? ends.first : ends.last).point;
    // Flutter links the handle to the end held inside the text's box.
    final at = Offset(
      clampDouble(end.dx, 0, render.size.width),
      clampDouble(end.dy, 0, render.size.height),
    );
    final shown = window.shift(anchor - at).intersect(handle);
    if (shown == handle) return null;
    return shown.isEmpty ? Rect.zero : shown;
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      (_shown?.contains(position) ?? true) &&
      super.hitTest(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    final shown = _shown;
    if (shown == null) {
      _clip.layer = null;
      super.paint(context, offset);
    } else {
      _clip.layer = context.pushClipRect(
        needsCompositing,
        offset,
        shown,
        super.paint,
        oldLayer: _clip.layer,
      );
    }
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

class const _Lollipop({
  required final Color color,
  required final double line,
  required final bool dotFirst,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const dot = LollipopControls._dot;
    const stem = LollipopControls._stem;
    final paint = Paint()..color = color;
    final stemTop = dotFirst ? dot - LollipopControls._overlap : 0.0;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH((dot - stem) / 2, stemTop, stem, line),
          const Radius.circular(stem / 2),
        ),
        paint,
      )
      ..drawCircle(
        Offset(dot / 2, dotFirst ? dot / 2 : size.height - dot / 2),
        dot / 2,
        paint,
      );
  }

  @override
  bool shouldRepaint(_Lollipop oldDelegate) =>
      color != oldDelegate.color ||
      line != oldDelegate.line ||
      dotFirst != oldDelegate.dotFirst;
}

/// No handles, for a platform whose selections a pointer drags.
///
/// Without any controls `EditableText` takes its menu for one the controls
/// draw: it never sees the menu up, so it cannot hide it once the system
/// closed it, and offers Cut and Copy with nothing selected.
@internal
final class PointerSelectionControls._()
    extends EmptyTextSelectionControls
    with TextSelectionHandleControls {
  /// The one instance.
  static final instance = PointerSelectionControls._();
}
