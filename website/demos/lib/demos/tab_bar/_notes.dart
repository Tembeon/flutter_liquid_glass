import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

const paper = Color(0xFFFFF8EA);
const line = Color(0xFFF3E7CD);
const ink = Color(0xFF20201C);

const _notes = [
  'The beans are up, all but the last row.',
  'Ask Ines for the recipe with the quinces.',
  'Two herons by the weir at half past six.',
  'The blue pot has a crack. Plant the sage in the other one.',
  'Rain at last. The barrel is full and the gate is swollen shut.',
  'Return the ladder.',
  'A good day for doing nothing, and so I did.',
  'Sow the rocket again before the twelfth.',
  'The swifts are gone since Tuesday.',
  'Bread: less water, a longer rest.',
  'Found the key in the pocket of the green coat.',
  'Paint the bench, if it stays dry.',
  'Six jars of plums, one for the neighbours.',
];

/// The pages of a notebook, one a tab.
class const Notes({
  required final String name,
  required final int added,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final shift = name.length;
    final padding = MediaQuery.paddingOf(context);
    return GlassPageScaffold(
      backgroundColor: paper,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          24 + padding.left,
          70,
          24 + padding.right,
          130,
        ),
        children: [
          Text(
            name,
            style: const TextStyle(
              color: ink,
              fontSize: 40,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          for (var n = 0; n < added; n++) const _Note('A new note.'),
          for (var n = 0; n < _notes.length; n++)
            _Note(_notes[(n + shift) % _notes.length]),
        ],
      ),
    );
  }
}

class const _Note(final String text) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: line, width: 2)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Text(
        text,
        style: const TextStyle(color: ink, fontSize: 19, height: 1.35),
      ),
    ),
  );
}
