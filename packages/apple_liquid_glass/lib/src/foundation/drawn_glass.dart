import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The state of a widget that draws glass of its own: a control that holds one
/// is not drawn whole by a presentation that grows out of it, as that would
/// draw the glass twice.
@internal
abstract interface class DrawnGlass() {
  /// Whether [element] is such a widget's.
  static bool isAt(Element element) =>
      element is StatefulElement && element.state is DrawnGlass;
}
