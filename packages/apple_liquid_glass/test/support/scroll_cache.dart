import 'package:flutter/rendering.dart';

/// Has a scroll view build [pixels] out of its view on either side. It is here
/// for its import: the widgets library of Flutter 3.47 does not export the type
/// yet, and a test that imports both is told on newer ones that it needs one.
ScrollCacheExtent scrollCache(double pixels) =>
    ScrollCacheExtent.pixels(pixels);
