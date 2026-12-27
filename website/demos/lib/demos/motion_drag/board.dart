import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const ChoresBoard({super.key}) extends StatefulWidget {
  @override
  State<ChoresBoard> createState() => _ChoresBoardState();
}

class _ChoresBoardState() extends State<ChoresBoard> {
  final _columns = {
    'To do': ['Water the ferns', 'Repot the fig', 'Buy soil'],
    'Done': ['Sweep the shed', 'Label the seeds'],
  };

  // #docregion look
  Widget _column(String name) => CustomScrollView(
    slivers: [
      SliverMotionDragList<String>(
        semanticLabel: name,
        items: _columns[name]!,
        margin: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        borderRadius: BorderRadius.circular(16),
        itemBuilder: (context, chore) => ChoreCard(chore),
        onDrop: (drop) => setState(() {
          _columns.updateAll((_, chores) => drop.outOf(chores));
          _columns[name] = drop.into(_columns[name]!);
        }),
      ),
    ],
  );
  // #enddocregion look

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      for (final name in _columns.keys)
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              GlassDefaultTextStyle(
                role: GlassTextRole.headline,
                child: Text(name),
              ),
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: GlassColors.tertiarySystemFill.resolveFrom(context),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: _column(name),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

class const ChoreCard(final String chore, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: GlassColors.tertiarySystemBackground.resolveFrom(context),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Padding(padding: const EdgeInsets.all(14), child: Text(chore)),
  );
}
// #enddocregion

const demo = Demo(child: ChoresBoard(), height: 380, zoom: 1.3);
