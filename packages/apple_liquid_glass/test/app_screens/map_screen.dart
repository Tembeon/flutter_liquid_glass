import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const MapScreen({super.key}) extends StatelessWidget {
  void openPlace(BuildContext context) => showGlassSheet<void>(
    context: context,
    detents: const [.fraction(0.3), .medium, .large],
    largestUndimmedDetent: .medium,
    builder: (context) => ListView(
      children: [
        GlassListSection(
          header: const Text('Nearby'),
          children: [
            for (final place in const ['Cafe', 'Museum', 'Park'])
              GlassListRow(
                title: Text(place),
                accessories: const [.disclosureIndicator()],
                onPressed: () => Navigator.pop(context),
              ),
          ],
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    child: Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF9CC5A1)),
        SafeArea(
          child: Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: GlassButton(
                semanticLabel: 'My location',
                onPressed: () {},
                child: const Icon(CupertinoIcons.location_fill),
              ),
            ),
          ),
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: GlassButton(
              onPressed: () => openPlace(context),
              child: const Text('Nearby'),
            ),
          ),
        ),
      ],
    ),
  );
}
