---
title: Drag and drop
words: Draggable, DragTarget, LongPressDraggable, drag, drop, dnd, kanban, board, move between lists, drag between lists, drag into folder, spring loading, dropDestination, UIDragInteraction
names: GlassDragLook, MotionCarried, MotionDragLayout, MotionDragLook, MotionDragNews, MotionDragOperation, MotionDragRows, MotionDragScope, MotionDragSource, MotionDrop, MotionDropPhase, MotionDropTarget, MotionEdgeScroll, MotionPickUpIntent, MotionSpringLoading, SliverMotionDragList
---

# Drag and drop

Carry things from one place into another - cards between columns, mail into a folder, a photo onto a tab - with gaps that open under the finger.

*Recording: A finger holds a card, which lifts with a shadow. It is carried into the next column, whose cards part to make room, and lands in the gap. The first column closes up behind it.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class const ChoresBoard({super.key}) extends StatefulWidget {
  @override
  State<ChoresBoard> createState() => _ChoresBoardState();
}

class _ChoresBoardState() extends State<ChoresBoard> {
  final _columns = {
    'To do': ['Water the ferns', 'Repot the fig', 'Buy soil'],
    'Done': ['Sweep the shed', 'Label the seeds'],
  };

  Widget _column(String name) => CustomScrollView(
    slivers: [
      SliverMotionDragList<String>(
        semanticLabel: name,
        items: _columns[name]!,
        margin: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        borderRadius: BorderRadius.circular(16),
        itemBuilder: (context, chore) => ChoreCard(chore),
        onDrop: (drop) => setState(() {
          _columns.updateAll((_, chores) => drop.outOf(chores));
          _columns[name] = drop.into(_columns[name]!);
        }),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      for (final name in _columns.keys)
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              GlassDefaultTextStyle(
                role: GlassTextRole.headline,
                child: Text(name),
              ),
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: GlassColors.tertiarySystemFill.resolveFrom(context),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: _column(name),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

class const ChoreCard(final String chore, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: GlassColors.tertiarySystemBackground.resolveFrom(context),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Padding(padding: const EdgeInsets.all(14), child: Text(chore)),
  );
}
```

Each column is a `SliverMotionDragList` in a scroll view of its own. Give all of them the same type and
they take each other's cards; nothing connects them but that type. A finger lifts a card by a hold, so
a quick one still scrolls. A mouse lifts it as soon as it drags.

## Change your data once

While a card is carried your data stays as it is. `onDrop` is called when the finger lets go, and it is
the only place where you change something:

- `MotionDrop.outOf` gives a list without the things that were dropped. Call it for every list they
  may have come from.
- `MotionDrop.into` puts them into the list they were dropped on. The index it uses,
  `MotionDrop.index`, counts the items without the dropped ones, so a move within one list needs no
  correction by one.

A list hears of a drop from itself the same way, so these two lines reorder as well. It hears nothing
when the order stays what it was.

Things are told apart by `==`, as the ids of a `SliverMotionList` are, and a list may have each only once.
Hand over a new list with every change.

If your list doesn't have the card by the time it has landed, the card flies back home. That is what you
see when a server says no before the flight is over: put the change back and it returns.

## The three pieces

| You have | Use | It gives |
| --- | --- | --- |
| sections of a glass list | `GlassListDrag` on each | the same with their cards, corners and separators |
| a list that scrolls | `SliverMotionDragList` | things to lift, gaps, scrolling at the ends |
| a grid, a wrap, any other layout | `MotionDragLayout` | the same around your `layoutBuilder` |
| one thing to lift | `MotionDragSource` | a lift, an empty place while it is away |
| one place to drop on | `MotionDropTarget` | a highlight, and what a held finger opens |
| a tab to drop on | `GlassTabDrop` | the same on the whole tab or sidebar row |
| controls that open | `MotionSpringLoading` around them | a tap from a finger that rests on one |

Mix them as you like, as long as the types agree. A `MotionDropTarget<Message>` ignores a drag of
photos.

## Rows of a list, from section to section

A `GlassSliverListSection` or a `GlassListSection` with `ids` takes a `drag`, and its rows go from card to card:

```dart
GlassSliverListSection(
  header: const Text('Today'),
  ids: today,
  itemCount: today.length,
  itemBuilder: (context, i) => GlassListRow(title: Text(today[i].name)),
  drag: GlassListDrag<Task>(
    semanticLabel: 'Today',
    onDrop: (drop) => setState(() {
      later = drop.outOf(later);
      today = drop.into(today);
    }),
  ),
)
```

The `ids` are what is carried, so use the things themselves or a type of your own for their ids. The card stays one
card around the gap, and its corners sit on whatever ends it. In the hand a row is round on all sides and has no
separator.

- What is held over a section finds a gap of the height it has where it comes from. The section isn't asked for a
  row it doesn't have.
- An empty section takes a drop at its header.
- `GlassListDrag` has the `accepts`, `carries`, `operations` and `canLift` of a `SliverMotionDragList`.
- The grip of `onReorderItem` works beside it, in [editing](widgets/list-editing).

A card of your own under the rows of a `SliverMotionDragList` is what `rowsBuilder` is for: `MotionDragRows` says
which rows are away and when they are parted.

## Rows into folders

Wrap the rows that move in a `MotionDragSource` and the folders in a `MotionDropTarget`. The rows
themselves stay what they are:

*Recording: A mail is lifted out of an inset list, carried up onto a folder, which lights up, and shrinks into it. The rows below close up and the folder counts one more.*

```dart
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
```

The whole demo: [`motion_drag/folders.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_drag/folders.dart).

What is dropped on a target flies into it and is gone there. A target has no items, so
`MotionDrop.index` is 0. The rows close up as your list changes, here without a `withSpring`. Around the
`setState` in `onDrop`, one slides them.

A folder may also be a row of a `SliverMotionDragList`. Then its middle half takes the drop, and at
its upper and lower quarter the thing goes between the rows.

`MotionDropTarget.accepts` turns away what a place doesn't want. A place that refuses shows nothing, and
a thing let go over it goes home. Ask there where the things are, `folderOf(item) != name`, and not which folder is
open: one that [opens under the finger](#open-what-is-under-the-finger) would refuse the thing it has opened for.

## Out of a tray

With `MotionDragOperation.copy` the thing stays where it was, and the hand has another one:

*Recording: A green chip stays in the tray while a second one is carried into a box below, where the chips part for it.*

```dart
Widget _shelf() => Wrap(
  spacing: 8,
  runSpacing: 8,
  children: [
    for (final herb in _herbs)
      MotionDragSource<String>(
        item: herb,
        operations: const {MotionDragOperation.copy},
        borderRadius: BorderRadius.circular(20),
        child: HerbChip(herb),
      ),
  ],
);

Widget _pot() => MotionDragLayout<String>(
  semanticLabel: 'the pot',
  items: _tea,
  borderRadius: BorderRadius.circular(20),
  itemBuilder: (context, herb) => HerbChip(herb),
  // All of what is built here takes a drop, the padding too.
  layoutBuilder: (context, chips) => Container(
    constraints: const BoxConstraints(minHeight: 108),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: GlassColors.tertiarySystemFill.resolveFrom(context),
      borderRadius: BorderRadius.circular(28),
    ),
    child: Wrap(spacing: 8, runSpacing: 8, children: chips),
  ),
  onDrop: (drop) => setState(() => _tea = drop.into(_tea)),
);
```

The whole demo: [`motion_drag/tray.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_drag/tray.dart).

- A copy goes only where there isn't one already, since a list has each thing once.
- With both operations, `{MotionDragOperation.move, MotionDragOperation.copy}`, a drag moves, and copies while
  Option (Control outside of Apple's platforms) is held at the lift. `MotionDrop.operation` says which it was,
  and `MotionDrop.outOf` leaves a list alone after a copy.
- All that `layoutBuilder` builds takes a drop. Put the padding and a `minHeight` in there, as here, and
  an empty box has room to drop on.
- A card that one can make larger in its grid goes into a
  [`MotionItemSize`](motion/layout#let-a-tile-change-its-size), or it jumps to the new size.
- A layout that shrinks as a chip leaves takes its children along when it stands in a `Center` or a
  centered `Column`. Give it the full width.

## Open what is under the finger

A `MotionDropTarget` with `onSpringLoad` calls it once a thing has been held over it for 0.8 seconds. The finger
keeps what it carries and goes on in what has opened:

*Recording: A photo is lifted out of a grid and let go on a tab, whose count goes up by one. The tab opens and shows it.*

```dart
Widget _tab(String album) => MotionDropTarget<Photo>(
  semanticLabel: album,
  borderRadius: BorderRadius.circular(20),
  onSpringLoad: () => setState(() => _shown = album),
  onDrop: (drop) => _put(drop, album),
  child: GlassButton(
    onPressed: () => setState(() => _shown = album),
    child: Text('$album ${_albums[album]!.length}'),
  ),
);

Widget _grid() => MotionDragLayout<Photo>(
  key: ValueKey(_shown),
  items: _albums[_shown]!,
  borderRadius: BorderRadius.circular(18),
  itemBuilder: (context, photo) => PhotoTile(photo),
  layoutBuilder: (context, tiles) =>
      Wrap(spacing: 8, runSpacing: 8, children: tiles),
  onDrop: (drop) => _put(drop, _shown),
);
```

The whole demo: [`motion_drag/albums.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_drag/albums.dart).

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

`onSpringLoad` may push a page, show a sheet or switch a tab. The drag outlives the widget it started from:
when the row or its page leaves the tree, the hand keeps what it looked like last. Leave `onDrop` out for
a place that only opens.

Controls need no target of their own to open. Say once what may open them, around what holds them:

```dart
MotionSpringLoading<Photo>(
  child: GlassTabScaffold(tabs: tabs),
)
```

A finger that rests on a tab, a sidebar row, a segment, a button or a list row in there taps it and goes on
carrying. Whatever a tap does is done, so leave out what deletes, or put a `MotionSpringLoading(enabled: false)`
around it. The bars of a page are drawn by its route: for the back button, wrap the navigator or the whole app.

A tab takes a drop itself with `GlassTabDestination.drop`, over all of the tab in a bar and over the whole row in a
sidebar. Its label names it to a screen reader:

```dart
GlassTab(
  id: 'favorites',
  icon: const Icon(CupertinoIcons.heart),
  label: const Text('Favorites'),
  drop: GlassTabDrop<Photo>(
    onDrop: (drop) => setState(() => favorites = drop.into(favorites)),
  ),
  builder: (context) => const FavoritesPage(),
)
```

For another small thing to hit, `MotionDropTarget.reach` takes a drop some points past its box.

## Carry several

`carries` says what goes along when an item is lifted, such as everything that is selected:

```dart
SliverMotionDragList<Message>(
  items: messages,
  carries: (message) =>
      selected.contains(message) ? selected.toList() : [message],
  itemBuilder: (context, message) => MessageRow(message),
  onDrop: (drop) => setState(() => messages = drop.into(messages)),
)
```

They gather under the one the finger holds, three at most are drawn, and a badge says how many there are.
One gap shows where they go. They land in it one after another, in the order the list has them, whichever of
them the finger picked up and however you keep what is selected. Those of another list go where you put them among
the others.

## Controls inside a thing

A finger that rests for a third of a second lifts the thing, wherever in it that is: on a button, a slider or a
switch too, which then does nothing. A finger that doesn't rest is the control's. A tap presses a row that opens or
the button of a card, and a drag moves a slider, a switch, a segmented control or a
[dial of your own](motion/gestures). The [swipe actions](widgets/swipe-actions) of a row go to a quick finger as
well.

A mouse doesn't rest first, so what follows a drag keeps it: the slider moves, text is selected, and a card is lifted
beside them or by a slider that is disabled.

Text to read that can be selected, as in a `SelectionArea`, lifts the thing under a finger too. A finger that then lifts
where it rested, and hasn't carried the thing anywhere, selects the word. A field that takes text keeps the hold for its
caret, so a row with a text field is lifted beside it.

A thing can have a [context menu](widgets/context-menu) as well. Its hold opens the menu, and a finger that
goes on to the menu slides onto a command. One that goes anywhere else takes the thing out of the preview while the
menu closes. A mouse drags with its button and opens the menu with the other one.

A control of your own that has the finger already hands it over with `MotionDragSource.lift`: a grip that lifts at
the touch, say. One that does something else for a hold, as a menu does, calls `MotionDragSource.leaveHold` as the
finger lands, and the thing isn't lifted from under it. If the finger has gone on by the time it gets the thing, say where
it `landed`, and the thing comes back under it.

## What the hand holds

The lifted card is the widget itself, painted above everything in its view. It isn't built or laid out
again, so a video goes on playing in it and a counter keeps counting. Dropped in another list, it turns into
the row that list builds for it, which starts with a `State` of its own.

A text field in it keeps the focus. What follows a part of the card over the app, as the handles of a selection
do, is out of sight while the card is in the hand, and there again once it has landed.

The gap is that row too, built and laid out but not painted. It has the right height before the drop, even
if the other list draws its rows larger.

Three things follow from it:

- **Room between rows is a `margin`.** `SliverMotionDragList.margin` stays behind. Padding that
  `itemBuilder` puts around a card would be lifted with it.
- **Say the corners.** With a `borderRadius` a lifted thing lies on a platter with a shadow, which a row
  without a background of its own needs. Without one it only grows a little.
- **`itemBuilder` meets guests.** It is asked for the row of an item that your list doesn't have yet. Look
  up what it needs by the item and not by an index.

`preview` (`previewBuilder` on a list) draws something else in the hand. It is built in the app's overlay with
the themes of the place it comes from. An inherited widget of your own from further down isn't there, so
pass in what it needs. The same goes for the picture of a copy, which must not hold a `GlobalKey`.

## Change the look

Under a `GlassScope` a drag wears `GlassDragLook`. For a place that shows its state its own way, there is
`builder`:

```dart
MotionDropTarget<Message>(
  semanticLabel: 'Archive',
  onDrop: (drop) => archive(drop.items),
  builder: (context, phase, child) => MotionPosed(
    pose: MotionPose(scale: phase == MotionDropPhase.over ? 1.2 : 1),
    animation: Spring.bouncy,
    child: child,
  ),
  child: const ArchiveIcon(),
)
```

Values of `MotionDropPhase`:

- `idle`: Nothing is carried that the place would take.
- `offered`: Something the place would take is carried, elsewhere.
- `over`: It is held over the place, which takes it on release.

`MotionDropPhase.offered` comes with the lift, on every place that would take the thing.

For another shadow, badge or highlight everywhere, extend `GlassDragLook`, or `MotionDragLook` to start from
nothing, and give it to a `MotionDragScope`:

```dart
final class const PaperLook() extends GlassDragLook {
  @override
  double get scale => 1.1;

  @override
  Widget target(
    BuildContext context,
    MotionDropPhase phase,
    BorderRadius borderRadius,
    Widget child,
  ) => Opacity(opacity: phase == MotionDropPhase.over ? 0.6 : 1, child: child);
}
```

`MotionCarried` tells `MotionDragLook.carried` how far a thing is lifted, how many it stands for and which
corners it has.

## Scroll views

Held at an end of what a scroll view shows between the bars, a thing scrolls it. On a board that scrolls
sideways, whose columns scroll up and down, both do. For a drag of your own, `MotionEdgeScroll` is the same
scrolling to use alone.

A list takes whatever is dropped anywhere in its scroll view, the empty room below the last row included.
Of two lists in one scroll view the nearer one takes it. A row that is scrolled out of view while it is carried
goes on being carried.

Moving over a list builds no row that stays. In a list of 300 rows the ones in view slide and none of them is
built, which a test of the package holds.

## Interruptions

- **Escape**, or a touch the system cancels, sends the thing home.
- **A thing you delete** while it is carried is gone: it fades in the hand, and `onDrop` isn't called.
- **A flight can be caught.** Press the place it flies to and it goes on from where it is.
- **Each window has drags of its own**, one at a time.

## Keyboard, pointer and screen reader

- **Keys.** Space picks up the thing that has the focus. Where the focus is on a button inside it, that
  button keeps Space, and Shift+Space picks up. The arrows move it place by place and into the next list, Tab
  and Shift+Tab go from place to place, Space or Enter drops, Escape gives up. The focus goes along. An app
  changes the first keys with `Shortcuts` for `MotionPickUpIntent`. In a
  [list to select in](widgets/list-editing#select-with-a-mouse-and-keys) the things are no Tab stops, and
  Space picks up the row the list's keys are at, with what `carries` adds. A list of your own that takes the
  keys for its rows does the same with `MotionDragScope.takesFocus`. When the focus goes elsewhere, as with an
  alert that opens, the thing goes home.
- **Screen readers** offer an action for each place that has a `semanticLabel`, takes the thing and can be reached:
  "Move to Done", or "Copy to Done". The items of a list also have "Move up" and "Move down". Give every place a
  name, and nobody needs a finger to use your board. The reader says what happens: "Picked up", then each place as
  "Done, position 2 of 5", then "Moved to Done, position 2 of 5" or "Put back". After an action it goes on from the
  thing where that is now.
- **Haptics.** One at the lift, one at each new place and one at the drop. Keys and actions play none.
- **Reduce Motion.** The thing still follows the finger. Let go, it fades out there and fades in at its place.
- **Right to left.** Grids and rows count from the right, and Tab goes to the places from there.

The names of the actions come from `GlassLocalizations.moveToLabel`, `GlassLocalizations.copyToLabel`,
`GlassLocalizations.moveUpLabel` and `GlassLocalizations.moveDownLabel`. What is said comes from `pickedUpLabel`,
`movedToLabel`, `copiedToLabel`, `positionLabel` and `putBackLabel` there, or from your own `MotionDragLook.tell`:

Values of `MotionDragNews`:

- `lifted`: The things were picked up.
- `over`: They are held over a place, or over another gap of one.
- `dropped`: They were dropped there.
- `returned`: They go back where they came from.

## Test it

```dart
testWidgets('a chore is done', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: ChoresPage()));
  await tester.dragGlassItem(
    find.text('Repot the fig'),
    onto: find.text('Label the seeds'),
  );
  expect(chores.done, ['Sweep the shed', 'Repot the fig', 'Label the seeds']);
});
```

Over a row the thing takes that row's place. `liftGlassItem` returns the finger that holds it, for a test that
looks at what shows on the way.

## Coming from SwiftUI or Flutter

| | SwiftUI | Flutter | Here |
| --- | --- | --- | --- |
| Lift | `draggable`, of a `Transferable` type | `Draggable`, `LongPressDraggable` | `MotionDragSource`, of any type |
| Take | `dropDestination` | `DragTarget` | `MotionDropTarget` |
| A gap between rows | `dropDestination` on a `ForEach` in a `List` | write it yourself | `SliverMotionDragList`, `MotionDragLayout` |
| In the hand | a picture of the view | `feedback`, built once more | the widget itself |
| After the drop | the system's animation | `feedback` disappears | it flies to its place at the finger's speed |
| Without a finger | write the actions yourself | write the actions yourself | from the `semanticLabel` |
| Other apps | yes | no | no |

Flutter hands an app no drags from other apps and takes none to them without a plugin. A file from another app
arrives through one of those, and its drop can change the same list that `onDrop` does.

## Reference

### SliverMotionDragList

Parameters of `SliverMotionDragList`:

- `items`: `List<T>`, required. The things of the list, in order.
- `itemBuilder`: `Widget Function(BuildContext context, T item)`, required. Builds the row of a thing: also of one that is carried here from elsewhere and that `items` does not have.
- `onDrop`: `ValueChanged<MotionDrop<T>>?`. Called when something is dropped here; null for a list that gives and takes nothing.
- `semanticLabel`: `String?`. Its name, such as "Done": a screen reader offers "Move to Done" on everything that can be dropped here. Null offers nothing.
- `accepts`: `bool Function(List<T> items)?`. Whether it takes these things; it takes all of its type when null.
- `carries`: `List<T> Function(T item)?`. Everything that is carried when an item is picked up, such as all that is selected if it is among them; the item alone when null.
- `operations`: `Set<MotionDragOperation>`, by default `const {.move}`. What a drag from here may do, as `MotionDragSource.operations` says.
- `previewBuilder`: `Widget Function(BuildContext context, T item)?`. Draws what the hand has instead of an item's row.
- `borderRadius`: `BorderRadiusGeometry?`. The corners of the rows, as `MotionDragSource.borderRadius` says.
- `margin`: `EdgeInsetsGeometry`, by default `EdgeInsets.zero`. The room around each row: no part of what is lifted, as padding that `itemBuilder` puts around it would be.
- `canLift`: `bool Function(T item)?`. Whether an item can be picked up; all can when null.
- `planner`: `LayoutPlanner?`. How a change of the items that no drag made animates when the list keeps its own motion, `LayoutPlanner.flip` when null.
- `motion`: `LayoutMotion?`. The motion the list drives, kept by an owner that also reads it, such as one that draws a card under the rows; the list keeps one of its own on `planner` when null.
- `rowsBuilder`: `Widget Function(BuildContext context, MotionDragRows rows)?`. Makes the sliver of the rows, in place of a `SliverMotionList` of them, for an owner that puts something around each.

### GlassListDrag

Parameters of `GlassListDrag`:

- `onDrop`: `ValueChanged<MotionDrop<T>>?`, required. Called when something is dropped on the list; null for one that gives and takes nothing.
- `semanticLabel`: `String?`. The list's name, such as "Today": a screen reader offers "Move to Today" on everything that can be dropped here. Null offers nothing.
- `accepts`: `bool Function(List<T> items)?`. Whether the list takes these things; it takes every `T` when null.
- `carries`: `List<T> Function(T item)?`. Everything that is carried when a row is picked up, such as all that is selected if it is among them; the row alone when null. Those of this list are dropped in the order it has them.
- `operations`: `Set<MotionDragOperation>`, by default `const {.move}`. What a drag from here may do; the first is what it does by itself.
- `canLift`: `bool Function(T item)?`. Whether a row can be picked up; all can when null.

### MotionDragLayout

Parameters of `MotionDragLayout`:

- `items`: `List<T>`, required. The things of the layout, in order.
- `itemBuilder`: `Widget Function(BuildContext context, T item)`, required. Builds the child of a thing: also of one that is carried here from elsewhere and that `items` does not have.
- `layoutBuilder`: `MotionLayoutBuilder`, required. Lays the children out.
- `onDrop`: `ValueChanged<MotionDrop<T>>?`. Called when something is dropped here; null for a layout that gives and takes nothing.
- `semanticLabel`: `String?`. Its name, such as "Favorites": a screen reader offers "Move to Favorites" on everything that can be dropped here. Null offers nothing.
- `accepts`: `bool Function(List<T> items)?`. Whether it takes these things; it takes all of its type when null.
- `carries`: `List<T> Function(T item)?`. Everything that is carried when an item is picked up, such as all that is selected if it is among them; the item alone when null.
- `operations`: `Set<MotionDragOperation>`, by default `const {.move}`. What a drag from here may do, as `MotionDragSource.operations` says.
- `previewBuilder`: `Widget Function(BuildContext context, T item)?`. Draws what the hand has instead of an item's child.
- `borderRadius`: `BorderRadiusGeometry?`. The corners of the children, as `MotionDragSource.borderRadius` says.
- `canLift`: `bool Function(T item)?`. Whether an item can be picked up; all can when null.
- `planner`: `LayoutPlanner`, by default `const LayoutPlanner.flip()`. How a change of the items that no drag made animates.

### MotionDragSource

Parameters of `MotionDragSource`:

- `item`: `T`, required. What is carried, as places receive it.
- `child`: `Widget`, required. What is picked up.
- `carries`: `ValueGetter<List<T>>?`. Everything that is carried when `item` is picked up, such as all that is selected; `item` alone when null.
- `operations`: `Set<MotionDragOperation>`, by default `const {.move}`. What a drag may do; the first is what it does by itself.
- `previewBuilder`: `WidgetBuilder?`. Draws what the hand has instead of `child`, which turns into it as it is lifted.
- `borderRadius`: `BorderRadiusGeometry?`. The corners of `child`: a look lays a lifted thing whose corners it knows on a platter with a shadow.
- `enabled`: `bool`, by default `true`. Whether it can be picked up.

### MotionDropTarget

Parameters of `MotionDropTarget`:

- `child`: `Widget`, by default `const SizedBox.shrink()`. The place.
- `onDrop`: `ValueChanged<MotionDrop<T>>?`. Called when something is dropped here; null for a place that only opens (`onSpringLoad`).
- `semanticLabel`: `String?`. Its name, such as "Done": a screen reader offers "Move to Done" on everything that can be dropped here. Null offers nothing.
- `accepts`: `bool Function(List<T> items)?`. Whether it takes these things; it takes all of its type when null.
- `onSpringLoad`: `VoidCallback?`. Called when a thing has been held over it for a moment, to open what it stands for, such as a folder's page or a tab: the finger goes on carrying it there.
- `builder`: `Widget Function(BuildContext context, MotionDropPhase phase, Widget child)?`. Builds the place in each phase of a drag, in place of the highlight the `MotionDragScope` gives it.
- `borderRadius`: `BorderRadiusGeometry`, by default `BorderRadius.zero`. The corners of its highlight.
- `reach`: `EdgeInsets`, by default `EdgeInsets.zero`. How far past its box it still takes a drop: for a small `child`, such as the symbol of a tab.

### MotionSpringLoading

Parameters of `MotionSpringLoading`:

- `child`: `Widget`, required. The controls that open.
- `accepts`: `bool Function(List<T> items)?`. Whether they open for these things; they do for all of the type when null.
- `enabled`: `bool`, by default `true`. Whether they open at all.

### GlassTabDrop

Parameters of `GlassTabDrop`:

- `onDrop`: `ValueChanged<MotionDrop<T>>`, required. Called when something is dropped on the tab.
- `accepts`: `bool Function(List<T> items)?`. Whether the tab takes these things; it takes every `T` when null.
- `semanticLabel`: `String?`. The name a screen reader offers the tab by, as in "Move to Favorites"; the tab's own by default.

### MotionDrop

Fields of `MotionDrop`:

- `items`: `List<T>`. The things dropped, in the order they were carried in.
- `index`: `int`. Where they go among the items of a list or a layout, counted without `items` themselves: take them out of the list first, then insert them here. Zero on a `MotionDropTarget`, which has no items.
- `operation`: `MotionDragOperation`. Whether they move or are copied.

### MotionDragRows

Fields of `MotionDragRows`:

- `ids`: `List<Object>`. Every row in the order it shows, the gap of what is held over the list among them: the ids of a `SliverMotionList`. What a drag carries without a picture of it, as most of a long selection, stays in its place until it is dropped.
- `motion`: `LayoutMotion`. The motion the rows are to be laid out by.
- `itemBuilder`: `Widget Function(BuildContext context, Object id)`. Builds a row, the same widget as last time where nothing changed.
- `away`: `Set<Object>`. Those of `ids` that take no room: a drag has them elsewhere.
- `still`: `Set<Object>`. Those of `ids` a drag has, here or elsewhere, which take their places at once: `SliverMotionList.still`.
- `guests`: `Map<Object, Size>`. The size where they lay of those of `ids` that come from elsewhere and that the list's items do not have.
- `parted`: `ValueListenable<bool>`. Whether a drag parts the rows, until they lie edge to edge again: when a card under them shows, for the gap, and what a row that slides has left or not come to yet, is a part of it. The sliver ends where the last row is drawn to end.

### MotionCarried

Fields of `MotionCarried`:

- `lift`: `ValueListenable<double>`. How far it is lifted: 0 where it lay, 1 in the hand, and back to 0 as it lands.
- `count`: `int`. How many things are carried, on the one on top; 1 on those under it.
- `operation`: `MotionDragOperation`. What the drag does.
- `borderRadius`: `BorderRadius?`. Its corners, or null where the app does not say them.

- GlassDragLook: The look `MotionDragScope` has under a `GlassScope`: a lifted thing grows a little, and where its corners are known it lies on a platter that throws a shadow; a stack says how many it is of, a place that would take what is held over it fills with the tint, and what the keyboard has shows the focus ring.
- MotionCarried: A thing in the hand, as `MotionDragLook.carried` draws it.
- MotionDragLayout: A layout whose children can be picked up, that makes room for what is held over it and takes what is dropped: a grid of photos, a tray of chips.
- MotionDragLook: How a drag looks and what it is called: the lifted thing, the places that take it, and the words a screen reader offers.
- MotionDragNews: What a drag has just done, for `MotionDragLook.tell`.
- MotionDragOperation: What a drag does with the things it carries.
- MotionDragRows: The rows of a `SliverMotionDragList` as it shows them now, for `SliverMotionDragList.rowsBuilder`.
- MotionDragScope: Gives the drags below it a `look`.
- MotionDragSource: Lets `child` be picked up and carried to a place that takes `item`.
- MotionDrop: What was dropped, and where: what an app changes its data by, once, as the finger lets go.
- MotionDropPhase: How a place that takes drops stands to the drag that runs.
- MotionDropTarget: A place that takes what a drag carries: a folder, an album, a trash, a tab.
- MotionEdgeScroll: Scrolls a scroll view while something a finger carries is held at an end of what it shows between the bars.
- MotionPickUpIntent: Asks the thing that has the focus to be picked up by the keyboard.
- MotionSpringLoading: Lets what is held over a control in `child` open it: a tab, a row of a sidebar, a segment, a back button, a folder.
- SliverMotionDragList: A lazy list whose rows can be picked up, that makes room for what is held over it and takes what is dropped: a column of a board, a section of a list.
