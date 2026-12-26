import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The corners of the display around [context], which a page in motion and an
/// indicator beside its edge round themselves by: a phone's where the platform
/// does not tell.
@internal
BorderRadius displayCornersOf(BuildContext context) =>
    MediaQuery.maybeDisplayCornerRadiiOf(context) ??
    const BorderRadius.all(Radius.circular(SheetMotion.fallbackDisplayRadius));
