import 'package:apple_liquid_glass/src/foundation/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// What a presentation dims the page with, opaque: the presentation's motion
/// holds the color's alpha and fades the dim to it.
@internal
class const DimmingFill({
  /// Reads the color of the presentation's style where the dim shows.
  required final Color? Function(BuildContext context) given,
  super.key,
}) extends StatelessWidget {
  /// Fills its box with the hue of the dim ([glassDimmingColorOf]).
  this;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: glassDimmingColorOf(context, given(context)).withValues(alpha: 1),
  );
}
