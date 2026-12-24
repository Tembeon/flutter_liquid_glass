import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Letter(final int id, final String from, final String subject);

const _letters = [
  Letter(1, 'Ada Holm', 'The greenhouse roof leaks again'),
  Letter(2, 'Bo Lind', 'Seeds for March'),
  Letter(3, 'Cleo Marsh', 'Two photos of the fig'),
  Letter(4, 'Dag Berg', 'Lunch on Friday?'),
  Letter(5, 'Ewa Nowak', 'Minutes of the yard meeting'),
  Letter(6, 'Finn Oak', 'The key is under the pot'),
  Letter(7, 'Gia Rossi', 'Invoice 204'),
  Letter(8, 'Hugo Stein', 'Rain tomorrow, bring the chairs in'),
  Letter(9, 'Ines Costa', 'A bench for the yard'),
  Letter(10, 'Jon Vik', 'Who has the long ladder?'),
  Letter(11, 'Kit Moss', 'Compost is ready'),
];

const _folders = {
  'Inbox': CupertinoIcons.tray,
  'Garden': CupertinoIcons.leaf_arrow_circlepath,
  'Bills': CupertinoIcons.doc_text,
  'Archive': CupertinoIcons.archivebox,
};

class const Triage({super.key}) extends StatefulWidget {
  @override
  State<Triage> createState() => _TriageState();
}

class _TriageState() extends State<Triage> {
  static const _archiveKeys = KeyShortcut(
    LogicalKeyboardKey.keyE,
    command: true,
  );
  static const _gardenKeys = KeyShortcut(
    LogicalKeyboardKey.keyG,
    command: true,
  );

  final _chosen = GlassListSelectionController<Letter>();
  final Map<Letter, String> _folderOf = {
    for (final letter in _letters) letter: 'Inbox',
  };
  String _open = 'Inbox';

  List<Letter> _in(String folder) => [
    for (final letter in _letters)
      if (_folderOf[letter] == folder) letter,
  ];

  // #docregion move
  void _move(Iterable<Letter> letters, String folder) {
    final before = Map.of(_folderOf);
    void put(Map<Letter, String> folders) => withSpring(
      Spring.smooth,
      () => setState(() => _folderOf.addAll(folders)),
    );

    put({for (final letter in letters) letter: folder});
    _chosen.clear();
    showGlassToast(
      context: context,
      toast: GlassToast(
        title: Text('${letters.length} to $folder'),
        action: GlassToastAction(
          onPressed: () => put(before),
          child: const Text('Undo'),
        ),
      ),
    );
  }
  // #enddocregion move

  @override
  void dispose() {
    _chosen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GlassSplitView(
    resizable: true,
    primary: GlassPageScaffold(
      navigationBar: const GlassNavigationBar(title: Text('Mail')),
      child: _sidebar(),
    ),
    secondary: ValueListenableBuilder(
      valueListenable: _chosen,
      builder: (context, chosen, list) => GlassPageScaffold(
        navigationBar: _bar(chosen),
        child: list!,
      ),
      child: _list(),
    ),
  );

  // #docregion folders
  Widget _sidebar() => ListView(
    children: [
      for (final MapEntry(key: folder, value: icon) in _folders.entries)
        MotionDropTarget<Letter>(
          label: folder,
          accepts: (_) => folder != _open,
          onDrop: (drop) => _move(drop.items, folder),
          child: GlassListRow(
            leading: Icon(icon),
            title: Text(folder),
            detail: Text('${_in(folder).length}'),
            selected: folder == _open,
            onPressed: () => setState(() {
              _open = folder;
              _chosen.clear();
            }),
          ),
        ),
    ],
  );
  // #enddocregion folders

  // #docregion bar
  GlassNavigationBar _bar(Set<Letter> chosen) => GlassNavigationBar(
    title: Text(chosen.length > 1 ? '${chosen.length} selected' : _open),
    trailing: [
      GlassBarItem(
        icon: const Icon(CupertinoIcons.leaf_arrow_circlepath),
        tooltip: 'Move to Garden',
        shortcut: _gardenKeys,
        onPressed: chosen.isEmpty ? null : () => _move(chosen, 'Garden'),
      ),
      GlassBarItem(
        icon: const Icon(CupertinoIcons.archivebox),
        tooltip: 'Archive',
        shortcut: _archiveKeys,
        onPressed: chosen.isEmpty ? null : () => _move(chosen, 'Archive'),
      ),
    ],
  );
  // #enddocregion bar

  // #docregion list
  Widget _list() {
    final letters = _in(_open);
    return GlassListContextMenu<Letter>(
      menuBuilder: (context, chosen) => [
        GlassMenuItem(
          title: chosen.length == 1 ? 'Archive' : 'Archive ${chosen.length}',
          shortcut: _archiveKeys,
          onPressed: () => _move(chosen, 'Archive'),
        ),
        GlassSubmenu(
          title: 'Move to',
          children: [
            for (final folder in _folders.keys)
              if (folder != _open)
                GlassMenuItem(
                  title: folder,
                  onPressed: () => _move(chosen, folder),
                ),
          ],
        ),
      ],
      child: GlassListSelection<Letter>(
        controller: _chosen,
        ids: letters,
        labelOf: (letter) => letter.from,
        autofocus: true,
        child: CustomScrollView(
          slivers: [
            SliverSafeArea(
              sliver: GlassSliverListSection(
                layout: GlassListLayout.plain,
                ids: letters,
                itemCount: letters.length,
                itemBuilder: (context, i) => _row(letters[i]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(Letter letter) => MotionDragSource<Letter>(
    item: letter,
    borderRadius: BorderRadius.circular(12),
    carries: () => _chosen.value.contains(letter)
        ? [letter, ..._chosen.value.where((other) => other != letter)]
        : [letter],
    child: GlassListRow(
      title: Text(letter.from),
      subtitle: Text(letter.subject),
    ),
  );
  // #enddocregion list
}
// #enddocregion

const demo = Demo(child: Triage(), frame: DemoFrame.window);
