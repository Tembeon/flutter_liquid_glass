import 'package:apple_liquid_glass/foundation.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Merges the control into one node that is expanded while the menu shows,
/// as large as the anchor's minimum target; the long press that opens the
/// menu merges in from the hold of the anchor's region below.
@internal
class const MenuControlSemantics({
  required final bool expanded,
  required super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderProxyBox createRenderObject(BuildContext context) =>
      _RenderControlSemantics(expanded: expanded);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderProxyBox renderObject,
  ) {
    (renderObject as _RenderControlSemantics).expanded = expanded;
  }
}

class _RenderControlSemantics({required var bool _expanded})
    extends RenderProxyBox {
  bool get expanded => _expanded;
  set expanded(bool value) {
    if (value == _expanded) return;
    _expanded = value;
    markNeedsSemanticsUpdate();
  }

  @override
  Rect get semanticBounds => glassButtonReach.hitRect(Offset.zero & size);

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.isSemanticBoundary = true;
    config.isMergingSemanticsOfDescendants = true;
    config.isExpanded = _expanded;
  }
}
