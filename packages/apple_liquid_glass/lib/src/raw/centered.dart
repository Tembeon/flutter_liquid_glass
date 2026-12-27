import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Centers a control of one size in a larger box, or puts it at
/// [alignment], and lets through the pointers its input region takes outside
/// the control's own box.
class const CenteredControl({
  required super.child,

  /// Where the control stands in the box.
  final AlignmentGeometry alignment = Alignment.center,
  super.key,
}) extends SingleChildRenderObjectWidget {
  /// Puts [child] at [alignment].
  this;

  @override
  RenderPositionedBox createRenderObject(BuildContext context) =>
      _RenderCentered(alignment, Directionality.maybeOf(context));

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPositionedBox renderObject,
  ) => renderObject
    ..alignment = alignment
    ..textDirection = Directionality.maybeOf(context);
}

class _RenderCentered(AlignmentGeometry alignment, TextDirection? direction)
    extends RenderPositionedBox {
  this
    : super(
        widthFactor: 1,
        heightFactor: 1,
        alignment: alignment,
        textDirection: direction,
      );

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!hitTestChildren(result, position: position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }
}
