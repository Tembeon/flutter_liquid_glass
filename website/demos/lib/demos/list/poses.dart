import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const DeparturesPage({super.key}) extends StatefulWidget {
  @override
  State<DeparturesPage> createState() => _DeparturesPageState();
}

class _DeparturesPageState() extends State<DeparturesPage> {
  static const _days = [
    [('6:40', 'Skagen'), ('8:15', 'Anholt'), ('11:30', 'Oslo')],
    [
      ('7:05', 'Aarhus'),
      ('9:20', 'Samso'),
      ('12:00', 'Kiel'),
      ('16:45', 'Oslo'),
    ],
  ];

  var _day = 0;

  void _next() => withSpring(
    Spring.smooth,
    () => setState(() => _day = (_day + 1) % _days.length),
  );

  // #docregion look
  Widget _boats() => GlassListSection(
    ids: [for (final (time, _) in _days[_day]) time],
    rowAnimation: const GlassListRowAnimation.pose(
      insert: MotionPose(offsetFraction: Offset(0.5, 0), opacity: 0),
      remove: MotionPose(offsetFraction: Offset(-0.2, 0), opacity: 0),
      stagger: Duration(milliseconds: 70),
      appears: true,
    ),
    children: [
      for (final (time, port) in _days[_day])
        GlassListRow(title: Text(port), detail: Text(time)),
    ],
  );
  // #enddocregion look

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: GlassNavigationBar(
      largeTitle: const Text('Departures'),
      trailing: [
        GlassBarItem(label: const Text('Next day'), onPressed: _next),
      ],
    ),
    child: ListView(children: [_boats()]),
  );
}
// #enddocregion

const demo = Demo(child: DeparturesPage(), frame: DemoFrame.phone);
