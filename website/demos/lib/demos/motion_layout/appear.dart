import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Departures({super.key}) extends StatefulWidget {
  @override
  State<Departures> createState() => _DeparturesState();
}

class _DeparturesState() extends State<Departures> {
  static const _trains = [
    ('08:12', 'Lisbon', Color(0xFFFF9F0A)),
    ('08:40', 'Porto', Color(0xFF30B0C7)),
    ('09:05', 'Faro', Color(0xFFFF375F)),
    ('09:30', 'Braga', Color(0xFF5E5CE6)),
  ];

  var _board = 0;

  // #docregion look
  Widget _list() => MotionLayout(
    planner: const LayoutPlanner.flip(
      appears: true,
      stagger: 0.06,
      insert: MotionPose(offset: Offset(0, 28), opacity: 0),
    ),
    layoutBuilder: (context, rows) => Column(spacing: 8, children: rows),
    children: [
      for (final (time, city, color) in _trains)
        _Train(time, city, color, key: ValueKey(time)),
    ],
  );
  // #enddocregion look

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => setState(() => _board++),
    // A new key makes the list anew, as opening its page does.
    child: SizedBox(
      width: 300,
      child: KeyedSubtree(key: ValueKey(_board), child: _list()),
    ),
  );
}
// #enddocregion

class const _Train(
  final String time,
  final String city,
  final Color color, {
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    height: 46,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      color: GlassDynamicColor.resolve(
        GlassColors.secondarySystemGroupedBackground,
        context,
      ),
    ),
    child: DefaultTextStyle.merge(
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: GlassDynamicColor.resolve(GlassColors.label, context),
      ),
      child: Row(
        spacing: 12,
        children: [
          Container(
            width: 6,
            height: 22,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          Text(time),
          Text(city),
        ],
      ),
    ),
  );
}

const demo = Demo(child: Departures(), height: 410, zoom: 1.5);
