import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Centers a control of one size in a larger box, and lets through the
/// pointers its input region takes outside the control's own box.
class const CenteredControl({required super.child, super.key})
    extends SingleChildRenderObjectWidget {
  /// Centers [child].
  this;

  @override
  RenderPositionedBox createRenderObject(BuildContext context) =>
      _RenderCentered();
}

class _RenderCentered() extends RenderPositionedBox {
  this : super(widthFactor: 1, heightFactor: 1);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!hitTestChildren(result, position: position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }
}
