import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Print({super.key}) extends StatefulWidget {
  @override
  State<Print> createState() => _PrintState();
}

class _PrintState() extends State<Print> {
  final _offset = MotionValue(Offset.zero);
  final _scale = MotionValue<double>(1);
  final _turn = MotionValue<double>(0);
  var _from = (scale: 1.0, turn: 0.0);

  // #docregion pinch
  late final List<Interaction> _interactions = [
    PinchInteraction(
      onStart: (_) => _from = (scale: _scale.value, turn: _turn.value),
      onUpdate: _hold,
      onEnd: (_) => _home(),
      onCancel: (_) => _home(),
    ),
    CommandInteraction(
      onAdjust: (input) => withSpring(
        Spring.smooth,
        () => _scale.target = switch (input.command) {
          ValueCommand.increase ||
          ValueCommand.increaseLarge ||
          ValueCommand.toMaximum => 1.6,
          _ => 1,
        },
      ),
    ),
  ];

  void _hold(PinchInteractionDetails pinch) {
    final scale = _from.scale * pinch.scale;
    final turn = _from.turn + pinch.rotation;
    final middle = context.size!.center(Offset.zero);
    _offset.target =
        pinch.carry(
          middle + _offset.value,
          scaledBy: scale / _scale.value,
          turnedBy: turn - _turn.value,
        ) -
        middle;
    _scale.target = scale;
    _turn.target = turn;
  }

  void _home() => withSpring(Spring.bouncy, () {
    _offset.target = Offset.zero;
    _scale.target = 1;
    _turn.target = 0;
  });
  // #enddocregion pinch

  @override
  Widget build(BuildContext context) => InputRegion(
    interactions: _interactions,
    child: MotionTransition(
      offset: _offset,
      scale: _scale,
      rotation: _turn,
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: Color(0xFFFFFFFF),
            boxShadow: [
              BoxShadow(
                color: Color(0x40000000),
                blurRadius: 18,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(9, 9, 9, 30),
            child: Image(
              image: Photo.alpine.image,
              width: 150,
              height: 150,
              fit: BoxFit.cover,
              semanticLabel: 'A mountain lake',
            ),
          ),
        ),
      ),
    ),
  );
}
// #enddocregion

const demo = Demo(child: Print(), height: 340);
