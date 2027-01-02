import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/tab_scaffold/_photos.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Gallery({super.key}) extends StatelessWidget {
  static const _tabs = [
    ('Library', CupertinoIcons.photo_fill),
    ('Places', CupertinoIcons.map_fill),
    ('Shared', CupertinoIcons.person_2_fill),
    ('Dunes', CupertinoIcons.sun_max),
    ('Lakes', CupertinoIcons.drop),
    ('Coast', CupertinoIcons.wind),
  ];

  @override
  Widget build(BuildContext context) => GlassTabScaffold(
    // #docregion look
    tabBarStyle: GlassTabBarStyle(
      itemBuilder: (context, details) {
        final item = GlassTabBarItem(details: details);
        if (details.destination.id != 'Library') return item;
        final tabs = GlassTabs.of(context);
        return GlassContextMenu(
          menuChildren: [
            for (final tab in tabs.all)
              if (tab.sidebarOnly)
                GlassMenuItem(
                  title: tab.id,
                  icon: tab.icon,
                  onPressed: () => tabs.select(tab.id),
                ),
          ],
          child: item,
        );
      },
    ),
    // #enddocregion look
    tabs: [
      for (final (index, (name, glyph)) in _tabs.indexed)
        GlassTab(
          id: name,
          icon: Icon(glyph),
          label: Text(name),
          sidebarOnly: index > 2,
          builder: (context) => PhotoGrid(name, from: index),
        ),
    ],
  );
}
// #enddocregion

const demo = Demo(child: Gallery(), frame: DemoFrame.phone);
