import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/src/rendering/render_liquid_glass_geometry.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';
import 'package:meta/meta.dart';

/// Whether a [Visibility] between [context] and its glass layer hides it and
/// keeps its place ([Visibility.maintainSize]), which paints nothing and says
/// so nowhere in the render tree.
///
/// [context] rebuilds as one of them hides or shows it. The rest say so there:
/// an [Offstage] paints nothing ([RenderObject.paintsChild]), and what a
/// hidden [Visibility] shows instead ([Visibility.replacement]) is not hidden,
/// though [Visibility.of] calls it so.
@internal
bool hiddenInPlace(BuildContext context) {
  if (Visibility.of(context)) return false;
  final layer = context.findAncestorWidgetOfExactType<RawGlassLayer>();
  var hidden = false;
  InheritedElement? scope;
  context.visitAncestorElements((above) {
    if (identical(above.widget, layer)) return false;
    if (above is InheritedElement) scope = above;
    if (above.widget case Visibility(:final visible, :final maintainSize)) {
      // [Visibility.of] hears them up to the first that hides.
      context.dependOnInheritedElement(scope!);
      hidden |= !visible && maintainSize;
    }
    return true;
  });
  return hidden;
}

/// Whether a [SliverVisibility] between [context] and its glass layer hides it
/// and keeps its place ([SliverVisibility.maintainSize]).
///
/// Unlike a [Visibility] it tells nothing below it, so the layer asks each
/// time it gathers its shapes ([RenderLiquidGlassGeometry.hiddenInSliver]).
@internal
bool hiddenInSliver(BuildContext context) {
  final layer = context.findAncestorWidgetOfExactType<RawGlassLayer>();
  var hidden = false;
  context.visitAncestorElements((above) {
    if (identical(above.widget, layer)) return false;
    hidden = switch (above.widget) {
      SliverVisibility(visible: false, maintainSize: true) => true,
      _ => false,
    };
    return !hidden;
  });
  return hidden;
}
