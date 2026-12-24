import 'package:flutter/widgets.dart';

/// How much of the scroll view below the bars over it cover, at its top and
/// its bottom.
///
/// Flutter scrolls the caret of a field as the field takes the focus, the
/// keyboard rises and the user types, until the scroll view's box holds it, and
/// the bars lie over that box: a field adds these insets to what it asks for.
class const RevealInsets({
  /// What the bars cover.
  required final EdgeInsets insets,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Tells the fields in the scroll view [child] of [insets].
  this;

  /// The insets of the scroll view around [context]; none without one.
  static EdgeInsets of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RevealInsets>()?.insets ??
      EdgeInsets.zero;

  @override
  bool updateShouldNotify(RevealInsets oldWidget) => insets != oldWidget.insets;
}
