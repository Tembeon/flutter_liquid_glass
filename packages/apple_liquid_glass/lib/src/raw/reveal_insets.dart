import 'package:flutter/widgets.dart';

/// How much of the scroll view below the bars over it cover, at its top and
/// its bottom.
///
/// Flutter scrolls the caret of a field as the field takes the focus, the
/// keyboard rises, the user types and the arrow keys move it, until the scroll
/// view's box holds it, and the bars lie over that box: a field asks for these
/// insets around what it shows.
class const RevealInsets({
  /// What the bars cover.
  required final EdgeInsets insets,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Tells the fields in the scroll view [child] of [insets].
  this;

  /// The insets of the scroll view around [context] as they are now; none
  /// without one.
  ///
  /// A field reads them as it shows something: the bars may move at every frame
  /// of the keyboard's, and build no field then.
  static EdgeInsets of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<RevealInsets>()?.insets ??
      EdgeInsets.zero;

  @override
  bool updateShouldNotify(RevealInsets oldWidget) => insets != oldWidget.insets;
}
