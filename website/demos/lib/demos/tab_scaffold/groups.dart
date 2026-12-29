import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/tab_scaffold/_photos.dart';
import 'package:glass_docs_demos/demos/tab_scaffold/_window.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Darkroom({super.key}) extends StatefulWidget {
  @override
  State<Darkroom> createState() => _DarkroomState();
}

class _DarkroomState() extends State<Darkroom> {
  final _albums = ['Dunes', 'Lakes', 'Coast'];

  @override
  Widget build(BuildContext context) => GlassTabScaffold(
    layout: const GlassTabLayoutPolicy.desktop(),
    tabs: [
      GlassTab(
        id: 'library',
        icon: const Icon(CupertinoIcons.photo),
        label: const Text('Library'),
        builder: (context) => const PhotoGrid('Library'),
      ),
      GlassTab(
        id: 'places',
        icon: const Icon(CupertinoIcons.map),
        label: const Text('Places'),
        builder: (context) => const PhotoGrid('Places', from: 3),
      ),
      // #docregion look
      for (final (index, album) in _albums.indexed)
        GlassTab(
          id: album,
          icon: const Icon(CupertinoIcons.rectangle_stack),
          label: Text(album),
          group: const GlassTabGroup(id: 'albums', label: Text('Albums')),
          menuChildren: [
            GlassMenuItem(
              title: 'Move to the Top',
              icon: const Icon(CupertinoIcons.arrow_up),
              enabled: index > 0,
              onPressed: () => setState(() {
                _albums
                  ..remove(album)
                  ..insert(0, album);
              }),
            ),
            GlassMenuItem(
              title: 'Delete',
              icon: const Icon(CupertinoIcons.trash),
              destructive: true,
              onPressed: () => setState(() => _albums.remove(album)),
            ),
          ],
          builder: (context) => PhotoGrid(album, from: index + 1),
        ),
      // #enddocregion look
    ],
  );
}
// #enddocregion

const demo = Demo(
  child: TitleBarRoom(child: Darkroom()),
  frame: DemoFrame.window,
  height: 520,
);
