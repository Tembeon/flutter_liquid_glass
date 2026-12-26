import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const ReadingGlass({super.key}) extends StatefulWidget {
  @override
  State<ReadingGlass> createState() => _ReadingGlassState();
}

class _ReadingGlassState() extends State<ReadingGlass> {
  // #docregion look
  final _center = MotionValue(const Offset(230, 150));

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    dragStartBehavior: DragStartBehavior.down,
    onPanUpdate: (drag) => withSpring(
      Spring.interactive,
      () => _center.target += drag.delta,
      tracking: true,
    ),
    child: GlassLoupe(
      at: _center,
      open: const AlwaysStoppedAnimation(1),
      zoom: 1.7,
      size: const Size.square(184),
      lift: 0,
      shape: const LiquidOval(),
      child: const SizedBox.expand(),
    ),
  );
  // #enddocregion look
}
// #enddocregion

const demo = Demo(
  child: ReadingGlass(),
  backdrop: Backdrop.type,
  height: 400,
  padding: EdgeInsets.zero,
);
