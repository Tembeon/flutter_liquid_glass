import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart' show internal;

/// How a scroll view that is a control scrolls at [context]: as the app's do,
/// dragged by a mouse too and with no scrollbar.
///
/// Flutter leaves a mouse out of [ScrollBehavior.dragDevices], as a page is
/// scrolled with the wheel and the scrollbar there. A picker's rows have no
/// scrollbar, and nothing else turns them.
@internal
ScrollBehavior draggedByMouse(BuildContext context) {
  final behavior = ScrollConfiguration.of(context);
  return behavior.copyWith(
    scrollbars: false,
    dragDevices: {...behavior.dragDevices, PointerDeviceKind.mouse},
  );
}
