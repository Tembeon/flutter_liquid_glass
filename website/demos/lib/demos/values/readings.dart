import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Tanks({super.key}) extends StatefulWidget {
  @override
  State<Tanks> createState() => _TanksState();
}

class _TanksState() extends State<Tanks> {
  static const _names = ['Roof', 'Shed', 'Pond', 'Well'];
  static const _readings = [
    [0.55, 0.3, 0.8, 0.45],
    [0.9, 0.65, 0.35, 0.7],
    [0.25, 0.85, 0.6, 0.15],
  ];

  var _reading = 0;

  // #docregion look
  Widget _water(double level) => MotionValueBuilder<double>(
    value: level,
    from: 0,
    animation: const Spring(duration: 0.7, bounce: 0.25),
    builder: (context, level, water) => MotionDriven(
      template: () => FractionallySizedBox(
        alignment: Alignment.bottomCenter,
        heightFactor: level.value.clamp(0, 1),
      ),
      child: water,
    ),
    child: const ColoredBox(color: Color(0xFF32ADE6)),
  );
  // #enddocregion look

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => setState(() => _reading = (_reading + 1) % _readings.length),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 16,
      children: [
        for (final (i, name) in _names.indexed)
          _Tank(name, water: _water(_readings[_reading][i])),
      ],
    ),
  );
}
// #enddocregion

class const _Tank(final String name, {required final Widget water})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: ColoredBox(
          color: GlassDynamicColor.resolve(
            GlassColors.secondarySystemGroupedBackground,
            context,
          ),
          child: SizedBox(width: 60, height: 120, child: water),
        ),
      ),
      Text(
        name,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: GlassDynamicColor.resolve(GlassColors.secondaryLabel, context),
        ),
      ),
    ],
  );
}

const demo = Demo(child: Tanks(), height: 320, zoom: 1.5);
