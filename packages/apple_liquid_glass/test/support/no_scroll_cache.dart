import 'package:flutter/rendering.dart';

/// Has a scroll view build nothing out of its view. It is here for its import:
/// the widgets library of Flutter 3.47 does not export the type yet, and a test
/// that imports both is told on newer ones that it needs one.
const noScrollCache = ScrollCacheExtent.pixels(0);
