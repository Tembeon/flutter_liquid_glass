import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const WeekStrip({super.key}) extends StatefulWidget {
  @override
  State<WeekStrip> createState() => _WeekStripState();
}

class _WeekStripState() extends State<WeekStrip> {
  static const _day = 62.0;
  static const _names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  final _scroll = ScrollController(initialScrollOffset: 10 * _day);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  // #docregion look
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 92,
    child: LayoutBuilder(
      builder: (context, constraints) => Stack(
        alignment: Alignment.center,
        children: [
          ListView.builder(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            physics: const SnapScrollPhysics(extent: _day),
            // The first day and the last one reach the lens too.
            padding: EdgeInsets.symmetric(
              horizontal: math.max(0, (constraints.maxWidth - _day) / 2),
            ),
            itemExtent: _day,
            itemCount: 31,
            itemBuilder: (context, index) => MotionScrollPosed(
              poseAt: (place) {
                final near = 1 - (place.center.abs() * 5).clamp(0.0, 1.0);
                return MotionPose(
                  scale: 0.85 + 0.3 * near,
                  opacity: 0.55 + 0.45 * near,
                );
              },
              child: _Day(name: _names[index % 7], date: index + 1),
            ),
          ),
          const IgnorePointer(
            child: GlassSurface(
              glass: Glass.clear(),
              shape: LiquidRoundedSuperellipse(radius: 26),
              child: SizedBox(width: _day + 8, height: 88),
            ),
          ),
        ],
      ),
    ),
  );
  // #enddocregion look
}

class const _Day({required final String name, required final int date})
    extends StatelessWidget {
  static const _ink = Color(0xFFFFFFFF);

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Text(
        name,
        style: GlassTheme.textStyleOf(
          context,
          GlassTextRole.caption1,
        ).copyWith(color: _ink),
      ),
      Text(
        '$date',
        style: GlassTheme.textStyleOf(
          context,
          GlassTextRole.title2,
        ).copyWith(color: _ink, fontWeight: FontWeight.w600),
      ),
    ],
  );
}
// #enddocregion

const demo = Demo(
  child: WeekStrip(),
  padding: EdgeInsets.zero,
  backdrop: Backdrop.dunes,
  height: 240,
);
