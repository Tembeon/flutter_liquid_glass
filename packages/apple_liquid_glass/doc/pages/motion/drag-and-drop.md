---
title: Drag and drop
words: Draggable, DragTarget, LongPressDraggable, drag, drop, dnd, kanban, board, move between lists, drag between lists, drag into folder, spring loading, dropDestination, UIDragInteraction
---

# Drag and drop

Carry things from one place into another - cards between columns, mail into a folder, a photo onto a tab - with gaps that open under the finger.

*Recording: A finger holds a card, which lifts with a shadow. It is carried into the next column, whose cards part to make room, and lands in the gap. The first column closes up behind it.*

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
    label: 'Today',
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

What is dropped on a target flies into it and is gone there. A target has no items, so
`MotionDrop.index` is 0. The rows close up as your list changes, here without a `withSpring`. Around the
`setState` in `onDrop`, one slides them.

A folder may also be a row of a `SliverMotionDragList`. Then its middle half takes the drop, and at
its upper and lower quarter the thing goes between the rows.

`MotionDropTarget.accepts` turns away what a place doesn't want. A place that refuses shows nothing, and
a thing let go over it goes home.

## Out of a tray

With `MotionDragOperation.copy` the thing stays where it was, and the hand has another one:

*Recording: A green chip stays in the tray while a second one is carried into a box below, where the chips part for it.*

- A copy goes only where there isn't one already, since a list has each thing once.
- With both operations, `{MotionDragOperation.move, MotionDragOperation.copy}`, a drag moves, and copies while
  Option (Control outside of Apple's platforms) is held at the lift. `MotionDrop.operation` says which it was,
  and `MotionDrop.outOf` leaves a list alone after a copy.
- All that `layoutBuilder` builds takes a drop. Put the padding and a `minHeight` in there, as here, and
  an empty box has room to drop on.
- A layout that shrinks as a chip leaves takes its children along when it stands in a `Center` or a
  centered `Column`. Give it the full width.

## Open what is under the finger

A `MotionDropTarget` with `opens` calls it once a thing has been held over it for 0.8 seconds. The finger
keeps what it carries and goes on in what has opened:

*Recording: A photo is lifted out of a grid and let go on a tab, whose count goes up by one. The tab opens and shows it.*

`opens` may push a page, show a sheet or switch a tab. The drag outlives the widget it started from:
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
One gap shows where they go. They land in it one after another, in the order you returned them.

## Controls inside a thing

A row that opens and a card with a button lift as well: a tap still presses them, and the hold or the mouse that
drags takes the touch. A control that follows a drag itself, such as a slider or a switch, keeps it, so a finger on
the slider of a card moves the slider. The [swipe actions](widgets/swipe-actions) of a row go to a quick finger and
the lift to a still one.

A thing can have a [context menu](widgets/context-menu) as well. Its hold opens the menu, and a finger that
goes on from there takes the thing out of the preview while the menu closes. Because of that such a finger can't slide
onto a command; it lifts and taps one. A mouse drags with its button and opens the menu with the other one.

A control of your own that has the finger already hands it over with `MotionDragSource.lift`: a grip that lifts at
the touch, say.

## What the hand holds

The lifted card is the widget itself, painted above everything in its view. It isn't built or laid out
again, so a video goes on playing in it and a counter keeps counting. Dropped in another list, it turns into
the row that list builds for it, which starts with a `State` of its own.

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
  label: 'Archive',
  onDrop: (drop) => archive(drop.items),
  builder: (context, phase, child) => MotionPosed(
    pose: MotionPose(scale: phase == MotionDropPhase.over ? 1.2 : 1),
    animation: Spring.bouncy,
    child: child,
  ),
  child: const ArchiveIcon(),
)
```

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
- **Screen readers** offer an action for each place that has a `label`, takes the thing and can be reached:
  "Move to Done", or "Copy to Done". The items of a list also have "Move up" and "Move down". Give every place a
  label, and nobody needs a finger to use your board. The reader says what happens: "Picked up", then each place as
  "Done, position 2 of 5", then "Moved to Done, position 2 of 5" or "Put back". After an action it goes on from the
  thing where that is now.
- **Haptics.** One at the lift, one at each new place and one at the drop. Keys and actions play none.
- **Reduce Motion.** The thing still follows the finger. Let go, it fades out there and fades in at its place.
- **Right to left.** Grids and rows count from the right.

The names of the actions come from `GlassLocalizations.moveToLabel`, `GlassLocalizations.copyToLabel`,
`GlassLocalizations.moveUpLabel` and `GlassLocalizations.moveDownLabel`. What is said comes from `pickedUpLabel`,
`movedToLabel`, `copiedToLabel`, `positionLabel` and `putBackLabel` there, or from your own `MotionDragLook.tell`:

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
| Without a finger | write the actions yourself | write the actions yourself | from the `label` |
| Other apps | yes | no | no |

Flutter hands an app no drags from other apps and takes none to them without a plugin. A file from another app
arrives through one of those, and its drop can change the same list that `onDrop` does.

## Reference

### SliverMotionDragList

### GlassListDrag

### MotionDragLayout

### MotionDragSource

### MotionDropTarget

### MotionSpringLoading

### GlassTabDrop

### MotionDrop

### MotionDragRows

### MotionCarried
