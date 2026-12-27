import 'package:flutter/widgets.dart';

/// The nearest [T] above [context] that [context] is drawn in, or null where
/// what lies between the two draws it elsewhere: a [Navigator], whose pages
/// come, go and cover each other on their own, or an [OverlayPortal], whose
/// overlay child lies in an [Overlay] around the [T].
///
/// A glass group draws its members' glass in one place, below all that the
/// group holds. A page's glass would lie there under the page's own
/// background, and that of an overlay's child under what the overlay covers.
///
/// NEAR, ours: iOS's glass container around a navigation controller is not
/// captured.
T? dependOnInPlace<T extends InheritedWidget>(BuildContext context) {
  final found = context.dependOnInheritedWidgetOfExactType<T>();
  if (found == null) return null;
  final scope = context.getElementForInheritedWidgetOfExactType<T>();
  var ofPage = false;
  RenderObject? nearest;
  RenderObject? farthest;
  context.visitAncestorElements((above) {
    if (identical(above, scope)) return false;
    if (above is RenderObjectElement) {
      farthest = above.renderObject;
      nearest ??= farthest;
    }
    return !(ofPage = above.widget is Navigator);
  });
  if (ofPage) return null;
  for (var drawn = nearest; !identical(drawn, farthest);) {
    drawn = drawn?.parent;
    if (drawn == null) return null;
  }
  return found;
}
