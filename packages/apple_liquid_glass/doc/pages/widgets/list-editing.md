---
title: Editing, moving and selecting rows
words: ReorderableListView, reorder, drag handle, select rows
---

# Editing, moving and selecting rows

An editing mode for lists, with a minus, a plus, a ring or a grip on each row, and a selection by mouse and keys as on a desktop.

*Recording: Edit turns on, and each song of a queue shows a red minus and a grip. A finger drags a song up two places, a minus opens Delete, the song goes, and Done ends the editing.*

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

To ask first, give the accessory a `confirm`. It returns a `Future<bool>`: the row waits, open, while
your alert shows, and only `true` runs `onPressed`.

Outside editing, the same Delete usually waits behind [a swipe](widgets/swipe-actions).

## Insert rows

*Recording: Two sections of weather tiles, Shown and More. A plus moves Moon up to Shown, a minus and its Delete move Humidity down to More.*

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
| Letters | Go to the next row whose `labelOf` starts with them |
| Return, a double click | Call `onPrimaryAction` with the selected ids |
| Space | Picks up the row in a [`MotionDragSource`](motion/drag-and-drop#keyboard-pointer-and-screen-reader), to carry it by keys |

- Tab stops once at the list and not at each row. A switch inside a row keeps its own stop.
- When the selected row leaves the list, the next arrow goes on from its place.
- Set `multiple` to false for a list that shows one thing at a time, such as a sidebar.
- A [context menu for every row](widgets/list#give-every-row-a-menu) gets all the selected ids when it is
  opened on one of them. A right click on another row acts on that row, and outside of Apple's platforms
  selects it too.
- An item of that menu with a [`shortcut`](widgets/menu#give-an-item-keys) acts on the selected rows without
  opening it, while the list has the focus.
- Only the rows that change are built, so a held arrow key costs the same in a list of 5,000.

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

`GlassListEditingDetails.isSelected` takes an id and says whether that row is selected, and
`GlassListEditingDetails.toggle` selects it or takes it out.

`GlassListRowMark.delete`, `GlassListRowMark.multiselect` and the other marks draw the stock controls
in a row of your own. They take no touch, so give them one.

To move rows from one section to another, without editing, give the sections a
[`GlassListDrag`](motion/drag-and-drop).

To reorder things that are not list rows, take `RawGlassList` and put a `RawGlassReorderHandle` into
each:

*Recording: Three photo cards of a trip. A finger takes the handle of the first card, drags it to the end, and back.*

`RawGlassList` is a sliver without a card, separators or an editing mode. Its handles work whenever it
has an `onReorderItem`. A widget inside a row can ask the list about itself:

- `RawGlassList.liftOf` says how far the row is lifted, as a listenable: 1 while a finger holds it and
  down to 0 as it lands. For a row at rest it is null. Drive a shadow or a scale with it.
- `RawGlassList.positionOf` is the place the row has now, the drag counted.
- `RawGlassList.maybeIdOf`, `RawGlassList.reordersOf` and `RawGlassList.levelOf` give its id, whether
  the list reorders, and its outline level.

A `planner` changes how rows come and go. `ListRowPlanner`, the default, is what the sections use.

## Accessibility

- **Screen reader.** The grip reads "Reorder" and offers Move up and Move down, which move the row one
  place and call `onReorderItem`. A selected row reads as selected.
- **Keys.** The minus, the plus and each row that can be selected are Tab stops. Space or Enter
  presses them. The rows of a `GlassListSelection` are [one stop](#select-with-a-mouse-and-keys), and a
  screen reader reads each row the keys reach.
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

### GlassListSelection

### GlassListAccessory.delete

### GlassListAccessory.insert

### RawGlassList

### RawGlassReorderHandle
