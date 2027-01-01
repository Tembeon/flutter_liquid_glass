import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Where the item of a layout that holds what [finder] finds shows on the
/// screen while a mask hides the rest of it, or null where it shows whole.
Rect? itemMaskOf(WidgetTester tester, Finder finder) {
  var child = tester.renderObject(finder);
  while (child.parent!.debugLayer is! MotionTransitionLayer) {
    child = child.parent!;
  }
  final clip = (child.parent!.debugLayer! as MotionTransitionLayer).clip;
  if (clip == null) return null;
  final box = child as RenderBox;
  return Rect.fromPoints(
    box.localToGlobal(clip.outerRect.topLeft),
    box.localToGlobal(clip.outerRect.bottomRight),
  );
}

/// How much of the item of a layout that holds [object] shows, from 0 to 1,
/// with every fade it stands in.
double itemOpacityOf(RenderObject object) {
  var opacity = 1.0;
  for (RenderObject? box = object; box != null; box = box.parent) {
    if (box.debugLayer case final MotionTransitionLayer layer) {
      opacity *= (layer.alpha ?? 255) / 255;
    }
  }
  return opacity;
}
