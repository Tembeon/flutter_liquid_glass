import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/src/rendering/debug_built_by.dart';

/// Whether every render object between [shape] and [layer] paints its child
/// on the way down, so [shape] shows up on screen when [layer] paints.
///
/// A shape stays registered with its layer while attached, including inside
/// an [Offstage], an [IndexedStack] child that is not shown, a page an
/// [Overlay] keeps under an opaque one, or an opacity of zero, where Flutter
/// does not paint it.
@internal
bool isGlassShapePainted(RenderObject shape, RenderObject layer) {
  var child = shape;
  while (child != layer) {
    final parent = child.parent;
    if (parent == null || !_paintsChild(parent, child)) return false;
    child = parent;
  }
  return true;
}

// Whether [parent] paints [child]. An overlay and an indexed stack leave
// children out of their paint that [RenderObject.paintsChild] says they paint,
// and out of their semantics the same ones.
bool _paintsChild(RenderObject parent, RenderObject child) {
  if (!parent.paintsChild(child)) return false;
  if (parent is! ContainerRenderObjectMixin<RenderBox, StackParentData>) {
    return true;
  }
  if (parent is RenderStack && parent is! RenderIndexedStack) return true;
  var painted = false;
  parent.visitChildrenForSemantics((visited) {
    painted |= identical(visited, child);
  });
  return painted;
}

bool _debugWarnedOpacityBetweenShapeAndLayer = false;

/// Warns once per app when an [RenderOpacity] or [RenderAnimatedOpacity] sits
/// between one of [shapes] and its glass [layer], which would fade only the
/// glass's children. Returns `true` so it can run inside an `assert`.
@internal
bool debugCheckOpacityBetweenShapesAndLayer(
  RenderObject layer,
  Iterable<RenderObject> shapes,
) {
  if (_debugWarnedOpacityBetweenShapeAndLayer) return true;
  for (final shape in shapes) {
    for (
      var ancestor = shape.parent;
      ancestor != null && !identical(ancestor, layer);
      ancestor = ancestor.parent
    ) {
      if (ancestor is RenderOpacity || ancestor is RenderAnimatedOpacity) {
        _debugWarnedOpacityBetweenShapeAndLayer = true;
        debugPrint(
          'liquid_glass_renderer: an Opacity or FadeTransition between '
          'a LiquidGlass and its LiquidGlassLayer only fades the '
          "glass's children, not the glass. Fade glass with "
          'LiquidGlassVisibility instead. The glass is in '
          '${debugBuiltBy(shape.debugCreator ?? shape)}.',
        );
        return true;
      }
    }
  }
  return true;
}
