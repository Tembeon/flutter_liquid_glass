import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
// #docregion look
/// Order slips at the bottom of a kitchen's screen: the next one lands on the
/// pile, and a swipe to the right sends one to the cook.
class const Kitchen({required final Widget child, super.key})
    extends StatelessWidget {
  static Widget _pile(BuildContext context, List<Widget> slips) => Stack(
    alignment: Alignment.bottomCenter,
    children: [
      for (final (place, slip) in slips.indexed.toList().reversed)
        Padding(
          padding: EdgeInsets.only(bottom: 20.0 * place),
          child: slip,
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => RawGlassToaster(
    alignment: Alignment.bottomCenter,
    margin: 18,
    maxShown: 4,
    dismissDirection: AxisDirection.right,
    planner: const LayoutPlanner.flip(
      animation: Spring.response(0.45, dampingRatio: 0.7),
      insert: MotionPose(offsetFraction: Offset(0, 1.4), rotation: 0.12),
      remove: MotionPose(offsetFraction: Offset(1.6, 0), rotation: 0.2),
    ),
    layoutBuilder: _pile,
    child: child,
  );
}
// #enddocregion look

class const Counter({super.key}) extends StatefulWidget {
  @override
  State<Counter> createState() => _CounterState();
}

class _CounterState() extends State<Counter> {
  static const _orders = [
    ('Table 4', '2 x gnocchi'),
    ('Table 9', '1 x soup, 1 x bread'),
    ('Bar', '3 x olives'),
  ];
  var _next = 0;

  void _order(BuildContext context) {
    final (table, food) = _orders[_next++ % _orders.length];
    RawGlassToaster.show(
      context: context,
      duration: null,
      toast: Slip(table: table, food: food),
    );
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xFF1F4E46),
    child: Kitchen(
      child: Align(
        alignment: const Alignment(0, -0.8),
        child: Builder(
          builder: (context) => RawGlassButton(
            onPressed: () => _order(context),
            builder: (context, details) => DecoratedBox(
              decoration: BoxDecoration(
                color: details.states.contains(WidgetState.pressed)
                    ? const Color(0xFFD08B1D)
                    : const Color(0xFFF2B53A),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                child: details.label,
              ),
            ),
            child: const Text(
              'New order',
              style: TextStyle(
                color: Color(0xFF23201A),
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A paper slip with a number of a table.
class const Slip({
  required final String table,
  required final String food,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    width: 230,
    height: 84,
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
    decoration: const BoxDecoration(
      color: Color(0xFFFFF8E7),
      border: Border(top: BorderSide(color: Color(0xFFD9482B), width: 5)),
      boxShadow: [
        BoxShadow(
          color: Color(0x40000000),
          blurRadius: 10,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: DefaultTextStyle.merge(
      style: const TextStyle(color: Color(0xFF23201A), fontSize: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            table,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          Text(food),
        ],
      ),
    ),
  );
}
// #enddocregion

const demo = Demo(
  child: Counter(),
  frame: DemoFrame.bare,
  height: 460,
  zoom: 1.5,
);
