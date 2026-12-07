import 'package:apple_liquid_glass/foundation.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Merges the control into one node that is expanded while the menu shows
/// and opens it on a long press, as large as the anchor's minimum target.
@internal
class const MenuControlSemantics({
  required final bool expanded,
  required final VoidCallback? onLongPress,
  required super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderProxyBox createRenderObject(BuildContext context) =>
      _RenderControlSemantics(
        expanded: expanded,
        onLongPress: onLongPress,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderProxyBox renderObject,
  ) {
    (renderObject as _RenderControlSemantics)
      ..expanded = expanded
      ..onLongPress = onLongPress;
  }
}

class _RenderControlSemantics({
  required var bool _expanded,
  required var VoidCallback? _onLongPress,
}) extends RenderProxyBox {
  bool get expanded => _expanded;
  set expanded(bool value) {
    if (value == _expanded) return;
    _expanded = value;
    markNeedsSemanticsUpdate();
  }

  VoidCallback? get onLongPress => _onLongPress;
  set onLongPress(VoidCallback? value) {
    if ((value == null) == (_onLongPress == null)) {
      _onLongPress = value;
      return;
    }
    _onLongPress = value;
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
    if (_onLongPress != null) config.onLongPress = () => _onLongPress?.call();
  }
}
