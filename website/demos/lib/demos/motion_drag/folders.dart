import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const SortMail({super.key}) extends StatefulWidget {
  @override
  State<SortMail> createState() => _SortMailState();
}

class _SortMailState() extends State<SortMail> {
  var _mail = ['Seed catalog', 'Water bill', 'Greenhouse tour'];
  final _folders = {'Garden': <String>[], 'Bills': <String>[]};

  // The rows close up over what left, and make room for what comes back.
  void _change(VoidCallback change) =>
      withSpring(Spring.snappy, () => setState(change));

  void _empty() => _change(() {
    _mail = [..._mail, ..._folders.values.expand((mail) => mail)];
    _folders.updateAll((_, _) => []);
  });

  // #docregion look
  Widget _message(String mail) => MotionDragSource<String>(
    item: mail,
    borderRadius: BorderRadius.circular(26),
    child: GlassListRow(
      leading: const Icon(CupertinoIcons.envelope),
      title: Text(mail),
    ),
  );

  Widget _folder(String name) => MotionDropTarget<String>(
    semanticLabel: name,
    onDrop: (drop) => _change(() {
      _mail = drop.outOf(_mail);
      _folders[name] = drop.into(_folders[name]!);
    }),
    child: GlassListRow(
      leading: const Icon(CupertinoIcons.folder),
      title: Text(name),
      detail: Text('${_folders[name]!.length}'),
    ),
  );
  // #enddocregion look

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 380,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GlassListSection(
          header: const Text('Folders'),
          children: [for (final name in _folders.keys) _folder(name)],
        ),
        GlassListSection(
          header: const Text('Inbox'),
          ids: [..._mail, 'Start over'],
          children: [
            for (final mail in _mail) _message(mail),
            GlassListRow(
              title: const Text('Start over'),
              onPressed: _mail.length == 3 ? null : _empty,
            ),
          ],
        ),
      ],
    ),
  );
}
// #enddocregion

const demo = Demo(child: SortMail(), height: 500);
