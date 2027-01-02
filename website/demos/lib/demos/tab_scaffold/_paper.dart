import 'package:flutter/widgets.dart';

const paper = Color(0xFFFFF8EA);
const line = Color(0xFFE5D5B0);
const ink = Color(0xFF20201C);
const faded = Color(0xFF3D3C35);

const _pages = {
  'Today': [
    'Return the ladder.',
    'Bread: less water, a longer rest.',
    'Two herons by the weir at half past six.',
    'Paint the bench, if it stays dry.',
  ],
  'Letters': [
    'From Ines, with the recipe for the quinces.',
    'From the library. The atlas is a month late.',
    'To the neighbours, about the plums.',
  ],
  'Beds': [
    'The beans are up, all but the last row.',
    'Sow the rocket again before the twelfth.',
    'The sage goes in the other pot. The blue one has a crack.',
  ],
  'Weather': [
    'Rain at last. The barrel is full.',
    'The gate is swollen shut.',
    'Frost on the cold frame, the first this year.',
  ],
  'Birds': [
    'The swifts are gone since Tuesday.',
    'A wren in the wood pile.',
    'One owl, heard and not seen.',
    'Starlings on the wire, two hundred or so.',
  ],
};

/// A page of the binder [name] stands on.
class const PaperPage(final String name, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: paper,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(56, 52, 56, 40),
      children: [
        Text(
          name,
          style: const TextStyle(
            color: ink,
            fontSize: 44,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 16),
        for (final text in _pages[name]!)
          DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: line, width: 2)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                text,
                style: const TextStyle(color: ink, fontSize: 20, height: 1.35),
              ),
            ),
          ),
      ],
    ),
  );
}
