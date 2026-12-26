import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const TrainWheel({super.key}) extends StatefulWidget {
  @override
  State<TrainWheel> createState() => _TrainWheelState();
}

class _TrainWheelState() extends State<TrainWheel> {
  static const _trains = [
    '6:12 Skagen',
    '7:40 Aarhus',
    '8:05 Odense',
    '9:30 Ribe',
    '11:15 Esbjerg',
  ];

  var _train = 1;

  // #docregion look
  static Widget _lines(BuildContext context, GlassPickerBandDetails details) =>
      const DecoratedBox(
        decoration: BoxDecoration(
          border: Border.symmetric(
            horizontal: BorderSide(color: Color(0xFFE08A1E), width: 2),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => GlassPicker(
    style: const GlassPickerStyle(bandBuilder: _lines),
    columns: [
      GlassPickerColumn(
        titles: _trains,
        value: _train,
        semanticLabel: 'Train',
        onChanged: (train) => setState(() => _train = train),
      ),
    ],
  );
  // #enddocregion look
}
// #enddocregion

const demo = Demo(child: TrainWheel(), height: 340, zoom: 1.3);
