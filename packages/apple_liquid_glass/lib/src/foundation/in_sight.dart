import 'package:apple_liquid_glass/motion/widgets.dart' show followsMotion;
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// Whether what is built at [context] shows: a page under another and a tab out
/// of sight are muted ([followsMotion]), a child of an [IndexedStack] is only
/// not visible.
@internal
bool isShownAt(BuildContext context) =>
    followsMotion(context) && Visibility.of(context);
