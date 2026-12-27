import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const TeaMixer({super.key}) extends StatefulWidget {
  @override
  State<TeaMixer> createState() => _TeaMixerState();
}

class _TeaMixerState() extends State<TeaMixer> {
  static const _herbs = ['Mint', 'Sage', 'Verbena', 'Ginger', 'Rose'];
  var _tea = ['Mint'];

  // #docregion look
  Widget _shelf() => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final herb in _herbs)
        MotionDragSource<String>(
          item: herb,
          operations: const {MotionDragOperation.copy},
          borderRadius: BorderRadius.circular(20),
          child: HerbChip(herb),
        ),
    ],
  );

  Widget _pot() => MotionDragLayout<String>(
    semanticLabel: 'the pot',
    items: _tea,
    borderRadius: BorderRadius.circular(20),
    itemBuilder: (context, herb) => HerbChip(herb),
    // All of what is built here takes a drop, the padding too.
    layoutBuilder: (context, chips) => Container(
      constraints: const BoxConstraints(minHeight: 108),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: GlassColors.tertiarySystemFill.resolveFrom(context),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Wrap(spacing: 8, runSpacing: 8, children: chips),
    ),
    onDrop: (drop) => setState(() => _tea = drop.into(_tea)),
  );
  // #enddocregion look

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 330,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 20,
      children: [
        _shelf(),
        _pot(),
        Center(
          child: GlassButton(
            onPressed: () => setState(() => _tea = []),
            child: const Text('Empty the pot'),
          ),
        ),
      ],
    ),
  );
}

class const HerbChip(final String herb, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: GlassColors.systemGreen.resolveFrom(context),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Text(herb, style: const TextStyle(color: Color(0xFFFFFFFF))),
    ),
  );
}
// #enddocregion

const demo = Demo(child: TeaMixer(), height: 440, zoom: 1.3);
