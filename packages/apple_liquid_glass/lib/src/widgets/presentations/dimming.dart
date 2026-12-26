import 'package:apple_liquid_glass/src/foundation/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// What a presentation dims the page with, opaque: the presentation's motion
/// holds the color's alpha and fades the dim to it.
///
/// Its hue is that of [given], the color of the presentation's style, or of
/// the theme's dim ([glassDimmingColorOf]), read where the dim shows.
@internal
Widget dimmingFill(BuildContext context, Color? given) => ColoredBox(
  color: glassDimmingColorOf(context, given).withValues(alpha: 1),
);
