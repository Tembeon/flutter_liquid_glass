import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Tells the input hosts in a page that it goes for good.
///
/// They hear it as the page is popped, right before its navigator cancels the
/// touches on it: the last moment to keep one (`keepTouch`).
@internal
final class const LeavingPage({
  /// Whether the page goes.
  required final ValueListenable<bool> leaves,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Tells the hosts in [child] of the page they stand in.
  this;

  /// Whether the page around [context] goes, or null where no page tells.
  static ValueListenable<bool>? around(BuildContext context) =>
      context.getInheritedWidgetOfExactType<LeavingPage>()?.leaves;

  // Heard during a touch, never in a build.
  @override
  bool updateShouldNotify(LeavingPage oldWidget) => false;
}
