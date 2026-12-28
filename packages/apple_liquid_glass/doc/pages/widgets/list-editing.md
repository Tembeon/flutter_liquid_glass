---
title: Editing, moving and selecting rows
words: ReorderableListView, reorder, drag handle, select rows, multi select, EditButton, select the next row, scroll to the selected row
---

# Editing, moving and selecting rows

An editing mode for lists, with a minus, a plus, a ring or a grip on each row, and a selection by mouse and keys as on a desktop.

*Recording: Edit turns on, and each song of a queue shows a red minus and a grip. A finger drags a song up two places, a minus opens Delete, the song goes, and Done ends the editing.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class const QueuePage({super.key}) extends StatefulWidget {
  @override
  State<QueuePage> createState() => _QueuePageState();
}

class _QueuePageState() extends State<QueuePage> {
  static const _covers = {
    'Slow Harbor': Photo.coast,
    'Paper Lanterns': Photo.city,
    'Fern and Moss': Photo.bloom,
    'North Face': Photo.alpine,
    'Dry Season': Photo.dunes,
  };

  final _songs = _covers.keys.toList();
  var _editing = false;

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: GlassNavigationBar(
      largeTitle: const Text('Up next'),
      trailing: [
        GlassBarItem(
          label: Text(_editing ? 'Done' : 'Edit'),
          onPressed: () => setState(() => _editing = !_editing),
        ),
      ],
    ),
    child: GlassListEditing<String>(
      editing: _editing,
      child: ListView(
        children: [
          GlassListSection(
            ids: [..._songs],
            onReorderItem: (from, to) => setState(
              () => _songs.insert(to, _songs.removeAt(from)),
            ),
            children: [for (final song in _songs) _row(song)],
          ),
        ],
      ),
    ),
  );

  Widget _row(String song) => GlassListRow(
    leading: ClipRSuperellipse(
      borderRadius: BorderRadius.circular(8),
      child: Image(
        image: _covers[song]!.image,
        width: 44,
        height: 44,
        fit: BoxFit.cover,
      ),
    ),
    title: Text(song),
    accessories: [
      GlassListAccessory.delete(
        onPressed: () => withSpring(
          Spring.smooth,
          () => setState(() => _songs.remove(song)),
        ),
      ),
    ],
  );
}
```

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

## Use it

`GlassListEditing` goes around a [list](widgets/list) and has one switch, `editing`. What the rows
then show depends on what you gave them:

| In editing a row shows | When |
| --- | --- |
| a red minus | it lists `GlassListAccessory.delete` |
| a green plus | it lists `GlassListAccessory.insert` |
| a ring to select | the `GlassListEditing` has a `selection`, and the row has an id |
| a grip to drag | its section has `ids` and an `onReorderItem` |

A minus, a plus or a ring slides in at the leading side and the text makes room for it; the grip comes
in at the other end. A row with any of the four hides its other accessories and no longer runs its
`onPressed`, so nothing opens by accident. A row with none of them stays as it was, and a tap still
opens it.

Your app keeps the `editing` flag and the data. The mode has no button of its own: put Edit and Done
in the [navigation bar](widgets/navigation-bar), or leave `editing` true for a page that is there
to arrange things.

## Delete rows

A tap on the minus does not delete. It opens the row's Delete action, and `onPressed` of
`GlassListAccessory.delete` runs when that is tapped. Remove the row's id there, inside `withSpring`,
and the rows below close the gap.

To ask first, give the accessory a `confirm`. It returns a `Future<bool>`: the row waits under its Delete
while your alert shows, and only `true` runs `onPressed`.

Outside editing, the same Delete usually waits behind [a swipe](widgets/swipe-actions).

## Insert rows

*Recording: Two sections of weather tiles, Shown and More. A plus moves Moon up to Shown, a minus and its Delete move Humidity down to More.*

```dart
void _move(String tile, List<String> from, List<String> to) => withSpring(
  Spring.smooth,
  () => setState(() {
    from.remove(tile);
    to.add(tile);
  }),
);

@override
Widget build(BuildContext context) => GlassListEditing<String>(
  editing: true,
  child: ListView(
    padding: EdgeInsets.zero,
    children: [
      GlassListSection(
        header: const Text('Shown'),
        ids: [..._shown],
        onReorderItem: (from, to) =>
            setState(() => _shown.insert(to, _shown.removeAt(from))),
        children: [
          for (final tile in _shown)
            GlassListRow(
              leading: Icon(_icons[tile]),
              title: Text(tile),
              accessories: [
                GlassListAccessory.delete(
                  onPressed: () => _move(tile, _shown, _hidden),
                ),
              ],
            ),
        ],
      ),
```

The whole demo: [`list_editing/insert.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/list_editing/insert.dart).

The plus of `GlassListAccessory.insert` runs its `onPressed` at once. Two sections that trade rows
are two lists of ids. A row that moves between them leaves the one and arrives in the other.

A row deletes or inserts, one of the two.

## Reorder rows

`onReorderItem` gets the index the row had and the index it has after the move, so the change is one
line:

```dart
GlassListSection(
  ids: songs,
  onReorderItem: (from, to) => setState(() => songs.insert(to, songs.removeAt(from))),
  children: [for (final song in songs) GlassListRow(title: Text(song))],
)
```

The grip lifts its row at the touch, before the finger moves. Held at an end of what shows between the
bars, the row scrolls the list, faster the further past it you pull. A neighbor gives way once the
middle of the held row passes the edge between the two. The call comes once, on release, and not at all
when the row lands where it was.

- To keep one row in place, list `GlassListAccessory.reorder(hidden: true)` on it. Others can still
  move past it.
- If the ids change while a finger holds a row, the drag ends and the rows go back without a call.
- A row moves inside its own section only.

For rows that always show their grip and can be swiped away as well, as in the queue of a music player,
leave the editing out and put the parts together: a `RawGlassList` for the order, and in each row a
`RawGlassReorderHandle` as an accessory of its own:

```dart
RawGlassList(
  ids: songs,
  onReorderItem: (from, to) => setState(() => songs.insert(to, songs.removeAt(from))),
  itemBuilder: (context, song) => GlassSwipeActions(
    trailing: [
      GlassSwipeAction(
        title: 'Remove',
        destructive: true,
        onPressed: () => withSpring(Spring.smooth, () => setState(() => songs.remove(song))),
      ),
    ],
    child: GlassListRow(
      title: Text('$song'),
      accessories: [
        GlassListAccessory.custom(
          RawGlassReorderHandle(
            child: SizedBox.square(
              dimension: 44,
              child: Center(
                child: GlassListRowMark.reorder(color: GlassTheme.colorsOf(context).tertiaryLabel),
              ),
            ),
          ),
        ),
      ],
    ),
  ),
)
```

It is a sliver, for a `CustomScrollView`.

For a move across several screens, offer another way too, such as "Move to top" in a menu.

## Select several rows

Give the editing a `GlassListSelectionController`. Rows show a ring, and a tap anywhere on a row
selects it or takes it out.

*Recording: Select turns on, three recordings of two days are tapped, the title counts them, and the toolbar offers Share and Delete.*

```dart
final _selection = GlassListSelectionController<String>();
var _editing = false;

void _toggleEditing() => setState(() {
  _editing = !_editing;
  if (!_editing) _selection.clear();
});

Widget _list() => GlassListEditing<String>(
  editing: _editing,
  selection: _selection,
  child: ListView(
    children: [
      for (final MapEntry(key: day, value: takes) in _days.entries)
        GlassListSection(
          header: Text(day),
          ids: takes.keys.toList(),
          children: [
            for (final MapEntry(key: name, value: length) in takes.entries)
              GlassListRow(title: Text(name), detail: Text(length)),
          ],
        ),
    ],
  ),
);
```

The whole demo: [`list_editing/select.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/list_editing/select.dart).

One `GlassListEditing` around several sections keeps one selection for all of them. The controller is
a `ValueNotifier` of a `Set`, with a new set on each change, so bars can listen to it:

```dart
ValueListenableBuilder(
  valueListenable: selection,
  builder: (context, chosen, _) => Text('${chosen.length} selected'),
)
```

`GlassListSelectionController.toggle`, `select`, `deselect` and `clear` change it from code. The type
of the controller is the type of the ids, and in debug a row with an id of another type fails an
assert.

- A row that can be selected shows the ring and not its minus or plus.
- To keep a row out, list `GlassListAccessory.multiselect(hidden: true)` on it.
- The selection outlives the mode. Clear it when editing ends if it should not.
- The app owns the controller and disposes it.

A [context menu for every row](widgets/list#give-every-row-a-menu) works on the selection while the
list is being edited: held on a selected row, its builder gets all the selected ids.

## Select with a mouse and keys

The ring is for a finger. On a desktop, and on an iPad with a pointer, people select rows in a list that is
not being edited: they click, hold Shift, hold Command. `GlassListSelection` goes around the scroll view and
does that with the same `GlassListSelectionController`:

*Recording: A list of messages. A click selects one, a Shift-click the three below it, the arrow keys move the selection up, and a right click on the selected rows opens a menu that says Archive 3.*

```dart
final _selection = GlassListSelectionController<String>({'Ada Holm'});

void _archive(Set<String> senders) => withSpring(
  Spring.smooth,
  () => setState(() => _senders.removeWhere(senders.contains)),
);

Widget _list() => GlassListContextMenu<String>(
  menuBuilder: (context, senders) => [
    GlassMenuItem(
      title: senders.length == 1 ? 'Archive' : 'Archive ${senders.length}',
      onPressed: () => _archive(senders),
    ),
  ],
  child: GlassListSelection<String>(
    controller: _selection,
    ids: _senders,
    labelOf: (sender) => sender,
    onPrimaryAction: (senders) => debugPrint('open $senders'),
    autofocus: true,
    child: CustomScrollView(
      slivers: [
        SliverSafeArea(
          sliver: GlassSliverListSection(
            layout: GlassListLayout.plain,
            ids: _senders,
            itemCount: _senders.length,
            itemBuilder: (context, i) => GlassListRow(
              title: Text(_senders[i]),
              subtitle: Text(_subjects[_senders[i]]!),
            ),
          ),
        ),
      ],
    ),
  ),
);
```

The whole demo: [`list_editing/selection.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/list_editing/selection.dart).

`ids` are all the rows in the order they show, also those out of view and those of other sections. A row
whose id is not among them can't be selected. A row in it selects when it is tapped and doesn't run its
`onPressed`; what opens a row is `onPrimaryAction`.

| | |
| --- | --- |
| Click | Selects the row alone |
| Command-click, Control-click outside of Apple's platforms | Adds the row or takes it out |
| Shift-click | Selects from the last clicked row to this one |
| Up, Down, Page Up, Page Down, Home, End | Move the selection and scroll to it. With Shift they stretch it |
| Control with one of these keys, outside of Apple's platforms | Moves the ring and leaves the selection. Control-Space then adds the row or takes it out |
| Command-A, Control-A | Selects all |
| Escape | Goes from several rows back to one. With one row the key goes on, to close a sheet for example |
| Letters | Go to the next row whose `labelOf` starts with them. A space inside a name counts as one |
| Return, a double click, the action "Open" of a screen reader | Call `onPrimaryAction` with the selected ids |
| Space | Picks up the row in a [`MotionDragSource`](motion/drag-and-drop#keyboard-pointer-and-screen-reader), to carry it by keys |

- Tab stops once at the list and not at each row. A switch inside a row keeps its own stop.
- When the selected row leaves the list, the next arrow goes on from its place.
- Set `multiple` to false for a list that shows one thing at a time, such as a sidebar.
- A [context menu for every row](widgets/list#give-every-row-a-menu) gets all the selected ids when it is
  opened on one of them. A right click on another row acts on that row, and outside of Apple's platforms
  selects it too.
- An item of that menu with a [`shortcut`](widgets/menu#give-an-item-keys) acts on the selected rows without
  opening it, while the list has the focus. For that the `GlassListContextMenu` goes around the
  `GlassListSelection`. Its keys come before those above: an item that shows Return or Space has it.
- Only the rows that change are built, so a held arrow key costs the same in a list of 5,000.

### Open what is selected

A click selects and opens nothing, so that two rows can be chosen. Where the content of the one selected row shows
beside the list, as in a mail window, listen to the controller and open it there:

```dart
selection.addListener(() {
  if (selection.value.length == 1) openLetter(selection.value.single);
});
```

The arrows then open one letter after another. The page that opens in the
[column beside](widgets/split-view#navigate-inside-a-column) leaves the focus in the list, so they go on.

Keep the `GlassListSelection` around the list at every width. A phone's tap selects its row too, and the letter is
pushed over the list. If you put the widget there only in a wide window, the list starts over from its top when the
window crosses that width.

### Move the selection from code

`selectNext` and `selectPrevious` do what the arrows do: they move the selection from the row the keys are at and
scroll to it. The focus stays where it is, so a key for the whole page can call them, and the arrows go on from
there:

```dart
ScopeCommands(
  shortcuts: const {
    SingleActivator(LogicalKeyboardKey.keyJ): NextLetterIntent(),
    SingleActivator(LogicalKeyboardKey.keyK): PreviousLetterIntent(),
  },
  actions: {
    NextLetterIntent: CallbackAction<NextLetterIntent>(
      onInvoke: (_) => selection.selectNext(),
    ),
    PreviousLetterIntent: CallbackAction<PreviousLetterIntent>(
      onInvoke: (_) => selection.selectPrevious(),
    ),
  },
  child: letterList,
)
```

Call `selectNext` before you take the selected row away, and one key empties an inbox:

```dart
void archive(String letter) {
  selection.selectNext();
  withSpring(Spring.smooth, () => setState(() => letters.remove(letter)));
}
```

A change of the controller's `value` selects and doesn't scroll.

For a grid of your own, `KeyboardUse.extendsSelection` and `KeyboardUse.togglesSelection` say what a click
means with the keys held now.

## Accessories in editing

A row hides its chevron, its info button and its switch while it is edited. An accessory of your own
can stay, with `GlassListAccessoryDisplay.always`, or show only then:

```dart
GlassListAccessory.custom(
  const Icon(CupertinoIcons.pin),
  displayed: GlassListAccessoryDisplay.whenEditing,
)
```

## Make it yours

`GlassListEditing.maybeOf` gives a row of your own the mode around it, as a
`GlassListEditingDetails`:

Fields of `GlassListEditingDetails`:

- `editing`: `bool`. Whether the rows are in editing.
- `selects`: `bool`. Whether editing selects rows: the editing has a selection.
- `selection`: `Set<Object?>`. The ids of the selected rows; empty for editing that does not select.

`GlassListEditingDetails.isSelected` takes an id and says whether that row is selected, and
`GlassListEditingDetails.toggle` selects it or takes it out.

`GlassListRowMark.delete`, `GlassListRowMark.multiselect` and the other marks draw the stock controls
in a row of your own. They take no touch, so give them one.

To move rows from one section to another, without editing, give the sections a
[`GlassListDrag`](motion/drag-and-drop).

To reorder things that are not list rows, take `RawGlassList` and put a `RawGlassReorderHandle` into
each:

*Recording: Three photo cards of a trip. A finger takes the handle of the first card, drags it to the end, and back.*

```dart
final _stops = _photos.keys.toList();

@override
Widget build(BuildContext context) => CustomScrollView(
  slivers: [
    RawGlassList(
      ids: [..._stops],
      onReorderItem: (from, to) =>
          setState(() => _stops.insert(to, _stops.removeAt(from))),
      itemBuilder: (context, id) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: _stop(id as String),
      ),
    ),
  ],
);

Widget _stop(String name) => ClipRSuperellipse(
  borderRadius: BorderRadius.circular(24),
  child: SizedBox(
    height: 96,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image(image: _photos[name]!.image, fit: BoxFit.cover),
        Positioned(left: 18, bottom: 12, child: Text(name, style: _label)),
        const Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          child: RawGlassReorderHandle(
            child: SizedBox(
              width: 64,
              child: Icon(CupertinoIcons.move, color: Color(0xFFFFFFFF)),
            ),
          ),
        ),
      ],
    ),
  ),
);
```

The whole demo: [`list_editing/raw.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/list_editing/raw.dart).

[`image`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L14) is in a file beside this one.

`RawGlassList` is a sliver without a card, separators or an editing mode. Its handles work whenever it
has an `onReorderItem`. A widget inside a row can ask the list about itself:

- `RawGlassList.liftOf` says how far the row is lifted, as a listenable: 1 while a finger holds it and
  down to 0 as it lands. For a row at rest it is null. Drive a shadow or a scale with it.
- `RawGlassList.positionOf` is the place the row has now, the drag counted.
- `RawGlassList.maybeIdOf`, `RawGlassList.reordersOf` and `RawGlassList.levelOf` give its id, whether
  the list reorders, and its outline level.

A `planner` changes how rows come and go. `ListRowPlanner`, the default, is what the sections use.

## Accessibility

- **Screen reader.** The minus, the plus and the grip read with the title of their row, as "Delete, Fern".
  The grip offers Move up and Move down, which move the row one place, call `onReorderItem` and say
  where the row stands then. With a keyboard, Tab reaches the grip, and the up and down arrows do the same.
  A selected row reads as selected.
- **Keys.** The minus, the plus and each row that can be selected are Tab stops. Space or Enter
  presses them, and the minus hands the focus to the button that confirms it. The rows of a
  `GlassListSelection` are [one stop](#select-with-a-mouse-and-keys), and a screen reader reads each row the
  keys reach.
- **Right to left.** The controls stand at the right and the grip at the left.
- **Reduce Motion.** Rows with `GlassListRowAnimation.left` or `GlassListRowAnimation.right` fade in
  place. The other animations stay as they are, and rows still move to their new places.

## Test it

```dart
testWidgets('a song leaves the queue', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: QueuePage()));
  await tester.tap(find.text('Edit'));
  await tester.settleMotion();

  await tester.reorderGlassRow(find.glassListRow('North Face'), -120);
  await tester.deleteGlassRow(find.glassListRow('Dry Season'));
  expect(find.text('Dry Season'), findsNothing);
});
```

`reorderGlassRow` drags a row by its grip over a distance in points. `selectGlassRow` and
`insertGlassRow` do the other two.

## Reference

### GlassListEditing

Parameters of `GlassListEditing`:

- `editing`: `bool`, required. Whether the rows are in editing.
- `child`: `Widget`, required. The rows, usually in one or more list sections.
- `selection`: `GlassListSelectionController<T>?`. The ids of the selected rows; editing selects while it has one, and a tap on a row in editing toggles the row's id in it. Null for editing that does not select.

### GlassListSelection

Parameters of `GlassListSelection`:

- `controller`: `GlassListSelectionController<T>`, required. The ids of the selected rows.
- `ids`: `List<T>`, required. The ids of all rows that can be selected, in the order they show, those scrolled out of view and those of every section included.
- `child`: `Widget`, required. The list, with its scroll view.
- `labelOf`: `String Function(T id)?`. What typed letters are matched with, usually the title of the row of an id; null for a list that does not answer letters.
- `onPrimaryAction`: `ValueChanged<Set<T>>?`. Called with the selection on Return, on a double click and by the action "Open" of a screen reader; null leaves them alone.
- `multiple`: `bool`, by default `true`. Whether more than one row can be selected at a time.
- `focusNode`: `FocusNode?`. The list's focus node, or null for its own.
- `autofocus`: `bool`, by default `false`. Whether the list takes the focus when it first appears.

### GlassListAccessory.delete

Parameters of `GlassListAccessory.delete`:

- `onPressed`: `VoidCallback`, required. Called when the accessory is pressed: the info button, the outline chevron, the insert control, or the Delete action of the delete one.
- `confirm`: `Future<bool> Function()?`. Asked before the delete control's Delete action calls `onPressed`; an answer of false keeps the row.
- `hidden`: `bool`, by default `false`. Whether the accessory does not show at all (UIKit's `isHidden`).
- `statesController`: `WidgetStatesController?`. Where the button this accessory shows writes its states, or null for its own: the info button, the outline chevron, or the delete or insert disc while the list edits.
- `focusNode`: `FocusNode?`. The focus node of the button this accessory shows, or null for its own: the info button, the outline chevron, or the delete or insert disc while the list edits.

### GlassListAccessory.insert

Parameters of `GlassListAccessory.insert`:

- `onPressed`: `VoidCallback`, required. Called when the accessory is pressed: the info button, the outline chevron, the insert control, or the Delete action of the delete one.
- `hidden`: `bool`, by default `false`. Whether the accessory does not show at all (UIKit's `isHidden`).
- `statesController`: `WidgetStatesController?`. Where the button this accessory shows writes its states, or null for its own: the info button, the outline chevron, or the delete or insert disc while the list edits.
- `focusNode`: `FocusNode?`. The focus node of the button this accessory shows, or null for its own: the info button, the outline chevron, or the delete or insert disc while the list edits.

### RawGlassList

Parameters of `RawGlassList`:

- `ids`: `List<Object>`, required. What identifies each row, in order.
- `itemBuilder`: `Widget Function(BuildContext context, Object id)`, required. Builds the row of an id.
- `planner`: `LayoutPlanner`, by default `const ListRowPlanner()`. How a change of the rows animates.
- `onReorderItem`: `void Function(int fromIndex, int toIndex)?`. Called when a dragged row is dropped somewhere else, with the index it had and the index it takes once moved; null for a list whose rows do not reorder.
- `drag`: `GlassListDrag<Object>?`. Lets rows be picked up and dropped into this list and others; null for rows that stay in their list.
- `dragRadius`: `BorderRadius?`. The corners of a row in the hand of a `drag`, or null for a row that has a look of its own: with them it lies on a platter with a shadow.
- `cardBuilder`: `Widget Function(BuildContext context, ValueListenable<bool> parted, Widget rows)?`. Puts something around the sliver of the rows of a list with a `drag`, such as the card they stand on, given whether a drag parts them (`MotionDragRows.parted`).

### RawGlassReorderHandle

Parameters of `RawGlassReorderHandle`:

- `child`: `Widget`, required. What shows the handle, such as the three lines of UIKit's grip.
- `semanticLabel`: `String?`. What a screen reader reads for the handle.
- `enabled`: `bool`, by default `true`. Whether the handle drags its row; turned off while a finger drags, the drag is cancelled and the rows go back.
- `statesController`: `WidgetStatesController?`. Carries the handle's states, focused while the keyboard is on it, which `child` shows.
- `focusNode`: `FocusNode?`. The handle's focus node, or null for its own.
