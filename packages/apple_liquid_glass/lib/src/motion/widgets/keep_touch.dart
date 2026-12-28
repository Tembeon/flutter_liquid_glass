import 'package:flutter/widgets.dart';

/// Lets the touch of [pointer] go on while routes come and go on the
/// navigators around [context]: for a finger that opens a route and then
/// moves it, as it pulls a page out of its source.
///
/// A [Navigator] cancels each touch that is down on it as it pushes or pops,
/// and has no word for one the route follows. This makes the navigators
/// forget the touch, which goes on where it landed. Call it right before the
/// push, once for the touch: as the finger lands is too early, for the
/// navigators hear of the touch last.
///
/// ```dart
/// keepTouch(context, input.pointer);
/// Navigator.of(context).push(route);
/// ```
///
/// See also:
///
///  * `GlassZoomSource.pullToOpen`, which does it for a page a finger pulls
///    open.
///  * `PresentationPortal`, which pushes no route.
void keepTouch(BuildContext context, int pointer) {
  var navigator = Navigator.maybeOf(context);
  while (navigator != null) {
    // The navigator learns that a touch ended from a listener of its own,
    // right above its overlay.
    void visit(Element element) {
      switch (element.widget) {
        case Listener(:final onPointerUp?):
          onPointerUp(PointerUpEvent(pointer: pointer));
        case Overlay():
          break;
        default:
          element.visitChildren(visit);
      }
    }

    // Not visitChildElements: a navigator whose pages change pops them as the
    // tree builds.
    (navigator.context as Element).visitChildren(visit);
    navigator = navigator.context.findAncestorStateOfType<NavigatorState>();
  }
}
