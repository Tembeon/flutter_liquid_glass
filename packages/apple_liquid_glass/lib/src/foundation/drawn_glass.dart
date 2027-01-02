import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A widget that draws glass of its own: a control that holds one is not drawn
/// whole by a presentation that grows out of it, as that would draw the glass
/// twice.
@internal
abstract interface class DrawnGlass() implements Widget;
