import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:apple_liquid_glass/src/raw/reveal_insets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The handles that stand at the ends of a field's selection.
///
/// Flutter holds them in the root overlay, where they take their touches above
/// all. They draw with their text ([HandlesWithText]), as UIKit's do: what
/// lies over the text in the page lies over them.
@internal
final class TextHandles({
  /// The text they belong to.
  required final GlobalKey<EditableTextState> text,
}) {
  /// The handles of the field that shows [text].
  this;

  final _up = <_RenderHandle>[];
  _RenderHandlesWithText? _drawnBy;

  void _repaint() => _drawnBy?.markNeedsPaint();

  RenderEditable? get _render {
    final render = text.currentState?.renderEditable;
    return render != null && render.attached && render.hasSize ? render : null;
  }

  // The point of [render] that a handle of its selection stands on, where
  // Flutter links it: the end of the selection, held inside the text's box.
  Offset? _at(RenderEditable render, {required bool start}) {
    final selection = render.selection;
    if (selection == null || !selection.isValid) return null;
    final ends = render.getEndpointsForSelection(selection);
    final at = (start ? ends.first : ends.last).point;
    return Offset(
      clampDouble(at.dx, 0, render.size.width),
      clampDouble(at.dy, 0, render.size.height),
    );
  }
}

/// Draws [handles] over the field [child] whose text they belong to.
@internal
class const HandlesWithText({
  /// The handles of the field, the same for as long as it stands.
  required final TextHandles handles,
  required Widget super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  /// Draws the handles that are up.
  this;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHandlesWithText(handles);
}

class _RenderHandlesWithText(final TextHandles handles)
    extends RenderProxyBox
    with MotionResolveHost {
  // The handles as drawn, where the text may paint or move without this box:
  // from a layer of its own, as on a field's glass, or one that an app's scroll
  // behavior puts around the lines with a scroll bar.
  List<(_RenderHandle, Offset)>? _drawn;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    handles._drawnBy = this;
  }

  @override
  void detach() {
    if (identical(handles._drawnBy, this)) handles._drawnBy = null;
    super.detach();
  }

  @override
  bool get resolvesEveryFrame => _drawn != null;

  @override
  void resolve() {
    if (!listEquals(_drawn, _places())) markNeedsPaint();
  }

  // The handles that show, and where the anchor of each stands in this box.
  List<(_RenderHandle, Offset)> _places() {
    final render = handles._render;
    if (render == null) return const [];
    final toHere = transformBetween(render, this);
    return [
      for (final handle in handles._up)
        if (handle.handle._look case final look?)
          if (handles._at(render, start: look.dotFirst) case final at?)
            (handle, MatrixUtils.transformPoint(toHere, at)),
    ];
  }

  bool get _paintsApart {
    for (RenderObject? at = handles._render; at != null; at = at.parent) {
      if (identical(at, this)) return false;
      if (at.isRepaintBoundary) return true;
    }
    return false;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    if (handles._up.isEmpty) {
      _drawn = null;
      return;
    }
    final places = _places();
    _drawn = _paintsApart ? places : null;
    for (final (handle, at) in places) {
      handle._draw(context.canvas, offset + at);
    }
  }
}

/// UIKit's selection handles: a stem 2 wide and as tall as the line, rounded by
/// 1, with a dot 16.5 across centered on it, above the stem at the start and
/// below it at the end, overlapping it by 3.
///
/// A caret has none, but its box still takes a drag.
///
/// They are a part of the page, drawn with their text by [HandlesWithText]: a
/// bar, a header pinned over the text and the fade at the bar's edge lie over
/// them as they do over the text. A touch finds them where the scroll views
/// around the text show it, and what covers it there takes the touch itself.
///
/// Measured on the iOS 27.2 simulator (text field passport, "Selection"), and
/// on the iOS 27.3 simulator under a navigation bar, a pinned header and the
/// keyboard. Not measured: a field written right to left, whose handles are the
/// same, the start's at the right of its line.
@internal
@immutable
class LollipopControls(
  /// The color of the stem and its dot.
  final Color color, {

  /// The handles of the field, which draws those these controls put up.
  required final TextHandles handles,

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
      identical(other.handles, handles) &&
      other.textDirection == textDirection &&
      other.run == run;

  @override
  int get hashCode => Object.hash(color, handles, textDirection, run);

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
    return SelectionHandle._(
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
      handles: handles,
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

/// A handle in Flutter's overlay, which takes the touches and has the text draw
/// it, or nothing at a caret.
///
/// The field's overlay fades in the handle that a selection brings; the other
/// one stood there for the caret, shown and empty, and fades in here, as fast.
@internal
class const SelectionHandle._({
  required final Size _size,
  required final _Lollipop? _look,
  required final TextHandles _handles,

  // The point of the handle that stands on the end of the selection.
  required final Offset _anchor,
}) extends StatefulWidget {
  /// Whether it is the handle of a range, which draws one.
  bool get draws => _look != null;

  @override
  State<SelectionHandle> createState() => _SelectionHandleState();
}

class _SelectionHandleState() extends State<SelectionHandle> {
  static const _fade = TimingCurve(duration: 0.15, curve: Curves.linear);

  late final _shown = MotionValue<double>(
    1,
    clock: MotionClockScope.of(context),
  );
  late final Animation<double> _overlayFade =
      context.findAncestorWidgetOfExactType<FadeTransition>()?.opacity ??
      kAlwaysCompleteAnimation;

  @override
  void didUpdateWidget(SelectionHandle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.draws || !widget.draws) return;
    final now = _shown.clock.now;
    _shown
      ..snap(now, 0)
      ..animate(now, 1, animation: _fade);
  }

  @override
  Widget build(BuildContext context) =>
      _HandleBox(widget, shown: _shown, overlayFade: _overlayFade);
}

class const _HandleBox(
  final SelectionHandle handle, {
  required final MotionValue<double> shown,
  required final Animation<double> overlayFade,
}) extends LeafRenderObjectWidget {
  @override
  _RenderHandle createRenderObject(BuildContext context) =>
      _RenderHandle(handle, shown: shown, overlayFade: overlayFade);

  @override
  void updateRenderObject(BuildContext context, _RenderHandle renderObject) =>
      renderObject.handle = handle;
}

class _RenderHandle(
  var SelectionHandle _handle, {
  required final MotionValue<double> shown,
  required final Animation<double> overlayFade,
}) extends RenderBox {
  SelectionHandle get handle => _handle;
  set handle(SelectionHandle value) {
    _handle = value;
    markNeedsLayout();
    _repaint();
  }

  void _repaint() => handle._handles._repaint();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    handle._handles._up.add(this);
    shown.addRenderListener(_repaint);
    overlayFade.addListener(_repaint);
    _repaint();
  }

  @override
  void detach() {
    handle._handles._up.remove(this);
    shown.removeRenderListener(_repaint);
    overlayFade.removeListener(_repaint);
    _repaint();
    super.detach();
  }

  @override
  void performLayout() => size = constraints.constrain(handle._size);

  // Where the scroll views around the text show it: the rest is under what lies
  // over the text there. A caret's lets a touch through to its text.
  @override
  bool hitTestSelf(Offset position) {
    final SelectionHandle(
      _handles: handles,
      _look: look,
      _anchor: anchor,
    ) = handle;
    if (look == null) return false;
    final context = handles.text.currentContext;
    final render = handles._render;
    if (context == null || render == null) return true;
    final window = shownInScrollViews(context, render);
    final at = handles._at(render, start: look.dotFirst);
    return window == null ||
        at == null ||
        window.contains(position - anchor + at);
  }

  void _draw(Canvas canvas, Offset at) {
    final SelectionHandle(_look: look, _size: size, _anchor: anchor) = handle;
    final opacity = shown.value * overlayFade.value;
    if (look == null || opacity <= 0) return;
    final box = at - anchor & size;
    if (opacity == 1) return look.draw(canvas, box);
    canvas.saveLayer(
      box.inflate(1),
      Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
    );
    look.draw(canvas, box);
    canvas.restore();
  }
}

class const _Lollipop({
  required final Color color,
  required final double line,
  required final bool dotFirst,
}) {
  void draw(Canvas canvas, Rect box) {
    const dot = LollipopControls._dot;
    const stem = LollipopControls._stem;
    final paint = Paint()..color = color;
    final stemTop = dotFirst ? dot - LollipopControls._overlap : 0.0;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            box.left + (dot - stem) / 2,
            box.top + stemTop,
            stem,
            line,
          ),
          const Radius.circular(stem / 2),
        ),
        paint,
      )
      ..drawCircle(
        Offset(
          box.left + dot / 2,
          dotFirst ? box.top + dot / 2 : box.bottom - dot / 2,
        ),
        dot / 2,
        paint,
      );
  }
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
