import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/kinesis/gallery.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

/// The motion engine's demos, the kinesis catalog's groups, as sections of
/// the gallery's Motion tab: each opens on the catalog's own route, drawn
/// with kinesis alone, as in its own app (`kinesis_main.dart`).
List<Widget> engineSlivers() => [
  for (final group in demoGroups)
    SliverToBoxAdapter(
      child: GlassListSection(
        header: Text('Engine: ${group.title}'),
        children: [
          for (final demo in group.demos)
            Builder(
              builder: (context) => GlassListRow(
                leading: const Icon(CupertinoIcons.waveform_path),
                title: Text(demo.title),
                subtitle: Text(demo.summary),
                accessories: const [GlassListAccessory.disclosureIndicator()],
                onPressed: () => Navigator.of(
                  context,
                  rootNavigator: true,
                ).push(DemoRoute(demo)),
              ),
            ),
        ],
      ),
    ),
];
