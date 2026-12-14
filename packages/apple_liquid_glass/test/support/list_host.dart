import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';

/// Lays [child] out as the list tests' list: 402 points wide at the top
/// centre of the view, at 3x, left to right, on flat glass under [theme],
/// with no app around it.
Widget listHost(
  Widget child, {
  GlassThemeData theme = const GlassThemeData(),
}) => MediaQuery(
  data: const MediaQueryData(devicePixelRatio: 3),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: GlassTestScope(
      theme: theme,
      child: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(width: 402, child: child),
      ),
    ),
  ),
);
