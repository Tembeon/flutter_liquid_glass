---
title: Triage
---

# Triage

A mail window for a mouse and a keyboard. Letters are selected as in any desktop list, and go into folders by a key, a menu or a drag.

*Recording: A window with four folders beside a list of letters. A click and a Shift-click select three letters, a right click opens a menu that says Archive 3, the three are dragged onto the Garden folder, whose count goes to 3, and Undo in a toast brings them back. The arrow keys then walk down the list.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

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

  @override
  void dispose() {
    _chosen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GlassSplitView(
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

  Widget _sidebar() => ListView(
    children: [
      for (final MapEntry(key: folder, value: icon) in _folders.entries)
        MotionDropTarget<Letter>(
          semanticLabel: folder,
          accepts: (_) => folder != _open,
          onDrop: (drop) => _move(drop.items, folder),
          child: GlassListRow(
            leading: Icon(icon),
            title: Text(folder),
            detail: Text('${_in(folder).length}'),
            isSelected: folder == _open,
            onPressed: () => setState(() {
              _open = folder;
              _chosen.clear();
            }),
          ),
        ),
    ],
  );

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
}
```

`Letter` is the part to replace, and `_folders`. The window keeps one map, the folder of each letter.

## How it is built

### One selection, three ways to use it

[`blocks/triage.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/triage.dart)

```dart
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
```

- `GlassListSelection` has the clicks, the arrows, Shift, the letters that jump to a sender, and the scrolling.
- `GlassListContextMenu` around it gets all the selected letters. Its `shortcut` is shown in the row on a
  desktop and answers without the menu.
- `MotionDragSource` around a row carries the others along when the row is one of the selected. Space picks
  them up from the keyboard, Tab goes from folder to folder and Return drops.

### Keys that are written once

[`blocks/triage.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/triage.dart)

```dart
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
```

The buttons take the same `KeyShortcut`s as the menu. A mouse that rests on one shows its name and its keys.
With nothing selected they are disabled, and their keys with them.

### One change, with a way back

[`blocks/triage.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/triage.dart)

```dart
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
```

Every way ends here: the key, the button, the menu, the drop. The toast keeps the folders as they were, so
Undo puts back all that went together.

### Folders that take letters

[`blocks/triage.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/triage.dart)

```dart
Widget _sidebar() => ListView(
  children: [
    for (final MapEntry(key: folder, value: icon) in _folders.entries)
      MotionDropTarget<Letter>(
        semanticLabel: folder,
        accepts: (_) => folder != _open,
        onDrop: (drop) => _move(drop.items, folder),
        child: GlassListRow(
          leading: Icon(icon),
          title: Text(folder),
          detail: Text('${_in(folder).length}'),
          isSelected: folder == _open,
          onPressed: () => setState(() {
            _open = folder;
            _chosen.clear();
          }),
        ),
      ),
  ],
);
```

## Accessibility

The list is one Tab stop, and a screen reader reads each letter the arrows reach. It also offers "Move to
Garden" and the others on every letter, from the `label` of the folders, and the items of the menu.

## Take it further

- Show the letter in a third column: another `GlassSplitView` in the `secondary`.
- Open a letter on Return with `GlassListSelection.onPrimaryAction`.
- Select the next letter before an archive with `GlassListSelectionController.selectNext`, so that one key empties
  the inbox.

The parts of this page: [select with a mouse and keys](widgets/list-editing#select-with-a-mouse-and-keys),
[drag and drop](motion/drag-and-drop), [keys](motion/keyboard), [menu](widgets/menu) and
[toast](widgets/toast).
