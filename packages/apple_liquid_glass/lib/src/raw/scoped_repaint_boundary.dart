import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A [LayoutBuilder] that is a repaint boundary: a rebuild of its subtree lays
/// out and repaints from here down.
///
/// A [LayoutBuilder] lays itself out with every widget it is given and every
/// rebuild below it, and a layout paints: a control built in one paints the
/// page around it with each rebuild of its app, one that changes nothing
/// included. Under tight constraints this one leaves the page as it was laid
/// out and painted, so give it a box whose size does not depend on what it
/// builds.
class const ScopedRepaintBoundary({required super.builder, super.key})
    extends ConstrainedLayoutBuilder<BoxConstraints> {
  /// Builds what [builder] makes of the constraints it is laid out to.
  this;

  @override
  RenderAbstractLayoutBuilderMixin<BoxConstraints, RenderBox>
  createRenderObject(BuildContext context) => _RenderScopedRepaintBoundary();
}

class _RenderScopedRepaintBoundary()
    extends RenderBox
    with
        RenderObjectWithChildMixin<RenderBox>,
        RenderObjectWithLayoutCallbackMixin,
        RenderAbstractLayoutBuilderMixin<BoxConstraints, RenderBox> {
  @override
  bool get isRepaintBoundary => true;

  // A layout marks its render object for paint; this one paints nothing
  // but its child at its origin, so a layout that keeps its size and its
  // child leaves the paint to whatever below it changed (a change below
  // marks this boundary on its own).
  bool _keepsPaint = false;

  @override
  void markNeedsPaint() {
    if (_keepsPaint) {
      _keepsPaint = false;
      return;
    }
    super.markNeedsPaint();
  }

  @override
  void performLayout() {
    final constraints = this.constraints;
    final before = hasSize ? size : null;
    final childBefore = this.child;
    runLayoutCallback();
    final child = this.child;
    if (child != null) {
      child.layout(constraints, parentUsesSize: true);
      size = constraints.constrain(child.size);
    } else {
      size = constraints.biggest;
    }
    _keepsPaint = size == before && identical(child, childBefore);
  }

  // What it builds is known once it is laid out, as with a [LayoutBuilder].
  bool _debugBuildsInLayout(String asked) {
    assert(() {
      if (!RenderObject.debugCheckingIntrinsics) {
        throw FlutterError(
          'A ScopedRepaintBoundary has no $asked: it builds its child in '
          'layout, and the child would have to be built to be asked.',
        );
      }
      return true;
    }(), 'refuses in debug only');
    return true;
  }

  double _noIntrinsic() {
    assert(_debugBuildsInLayout('intrinsic size'), 'throws where it is asked');
    return 0;
  }

  @override
  double computeMinIntrinsicWidth(double height) => _noIntrinsic();

  @override
  double computeMaxIntrinsicWidth(double height) => _noIntrinsic();

  @override
  double computeMinIntrinsicHeight(double width) => _noIntrinsic();

  @override
  double computeMaxIntrinsicHeight(double width) => _noIntrinsic();

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    if (constraints.isTight) return constraints.smallest;
    assert(_debugBuildsInLayout('dry layout'), 'throws where it is asked');
    return Size.zero;
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      child?.getDistanceToActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      child?.hitTest(result, position: position) ?? false;

  @override
  void paint(PaintingContext context, Offset offset) {
    _keepsPaint = false;
    final child = this.child;
    if (child != null) context.paintChild(child, offset);
  }
}
