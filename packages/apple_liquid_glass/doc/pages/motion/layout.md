---
title: Layouts that animate
words: resize a tile, widget grid, AnimatedSize, AnimatedContainer, AnimatedList, ReorderableListView, drag to reorder, reorder grid, stagger, grid, kanban, drag and drop
names: LayoutCarry, LayoutChange, LayoutEntering, LayoutEntry, LayoutItem, LayoutLeave, LayoutLeaving, LayoutMotion, LayoutPlan, LayoutPlanner, LayoutStaying, MotionItemSize, MotionLayout, MotionLayoutBuilder, MotionMeasure, MotionSize, SliverMotionList
---

# Layouts that animate

Change a layout with setState inside withSpring, and every child slides to its new place, comes in or goes out.

*Recording: Songs of a queue slide past each other: a tapped one goes to the top, and Shuffle mixes them all.*

```dart
void _shuffle() => withSpring(
  Spring.snappy,
  () => setState(() => _songs.shuffle(_random)),
);

void _playNext(int i) => withSpring(
  Spring.snappy,
  () => setState(() => _songs.insert(0, _songs.removeAt(i))),
);

Widget _list() => MotionLayout(
  layoutBuilder: (context, songs) => Column(spacing: 8, children: songs),
  children: [
    for (final (i, (cover, title, artist)) in _songs.indexed)
      GestureDetector(
        key: ValueKey(title),
        onTap: () => _playNext(i),
        child: _Song(cover, title, artist),
      ),
  ],
);
```

The whole demo: [`motion_layout/queue.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_layout/queue.dart).

`MotionLayout` wraps the children of any layout and watches where they land. When a build puts a
child somewhere else, the child is drawn where it was and slides over. You don't tell it what
changed, and there is no list key, no index and no controller to keep in step with your data.

## Wrap a layout

Pass the children, and lay them out in `layoutBuilder` as you would without it: a `Column`, a `Wrap`,
a `Row` with `Expanded`, a `Stack` with `Positioned`, a layout of your own. Two things matter:

- Give each child a key that stays with its data. A child without one is known by its type and its
  place, so in a list that reorders it would be taken for its neighbor.
- Make the change inside `withSpring` or `withAnimation`. Without one the layout jumps, unless its
  `planner` has an animation of its own.

A change in the middle of a slide sets out from where the children are drawn, with their speed.

The build that moves the children has to come in the frame of the `withSpring`. A `setState` in the
closure does that. Data that comes back later, from a stream or a server, arrives in a frame of its
own and jumps: put the `withSpring` around the `setState` that shows it, or give the planner an
animation.

What changes can be as much as you like. Children may come along with a new arrangement, and
`layoutBuilder` may answer another layout than before: every child keeps its state on the way from a
`Row` into a `Wrap`. Here six photos make a grid, and at the switch each gets a label that fills the
rest of its line:

*Recording: Photos in a grid move into a column when the list is picked, and names fade in beside them. Picking the grid sends them back, also halfway.*

```dart
Widget _arranged() => MotionLayout(
  layoutBuilder: (context, children) => Wrap(
    spacing: 10,
    runSpacing: 10,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: children,
  ),
  children: [
    for (final (photo, name, weather) in _places) ...[
      ClipRRect(
        key: ValueKey(photo),
        borderRadius: BorderRadius.circular(14),
        child: Image(
          image: photo.image,
          width: 64,
          height: 64,
          fit: BoxFit.cover,
        ),
      ),
      if (!_grid)
        SizedBox(
          key: ValueKey(name),
          width: 212,
          child: _Label(name, weather),
        ),
    ],
  ],
);

void _arrange(bool grid) =>
    withSpring(Spring.snappy, () => setState(() => _grid = grid));
```

The whole demo: [`motion_layout/grid_list.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_layout/grid_list.dart).

[`image`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L14) is in a file beside this one.

A child keeps its own size while it slides. It is laid out once, at the new size, and drawn around
the center of its moving frame. That is right for a child that only moves. One that changes its size as
well shows the new size at once, and needs a [`MotionItemSize`](#let-a-tile-change-its-size).

### What it doesn't do

- **Its own box takes the new size at once.** What stands below a `MotionLayout` that grows jumps.
  Put a [`MotionSize`](#let-a-box-grow-with-its-content) around it, or put what stands below into the
  same `MotionLayout`, and it slides with the rest.
- **A height or a width around it that follows its children**, such as `SizedBox(height: rows * 60)`, is another
  room for the layout to stand in, as a turned phone is: a child on its way out moves along with the room's sides
  and jumps. Put that box inside `layoutBuilder`, around the `Stack` or the `Column`, and it goes from where it was.
- **An `Align` or a `Center` around it** moves the whole box when it shrinks, and takes the sliding
  children along. Align the children inside `layoutBuilder` instead.
- **The first build** puts every child in place without motion, unless the planner
  [has them appear](#bring-the-first-ones-in-one-after-another). So does a new size from outside, such
  as a turned phone, unless the planner has an animation of its own.
- **`Expanded`, `Flexible`, `Positioned` and `LayoutId`** work as direct children. Other widgets that
  talk to their parent's layout, such as `TableCell`, don't reach it.

## Choose how children come and go

A new child fades in at its place. A removed one stays drawn, with its state, until it has faded out,
though the others close up at once. A `LayoutPlanner` changes that. `LayoutPlanner.flip` takes the
[pose](motion/transitions#put-a-look-in-one-value) a child arrives from and the one it leaves in.
Give it an `animation` and every change of this layout moves on that one, whatever a `withSpring`
says, so a bare `setState` is enough; `withoutAnimation` still jumps:

*Recording: Name badges roll in one after another as guests are invited, and rise and blur away when they are tapped, while the others close up.*

```dart
static const _arrivals = LayoutPlanner.flip(
  animation: Spring.bouncy,
  insert: MotionPose(scale: 0.2, rotation: -1.2, opacity: 0),
  remove: MotionPose(offset: Offset(0, -54), blur: 6, opacity: 0),
);

Widget _row() => MotionLayout(
  planner: _arrivals,
  layoutBuilder: (context, guests) => Wrap(
    alignment: WrapAlignment.center,
    runAlignment: WrapAlignment.center,
    spacing: 8,
    runSpacing: 8,
    children: guests,
  ),
  children: [
    for (final name in _guests)
      GestureDetector(
        key: ValueKey(name),
        onTap: () => setState(() => _guests.remove(name)),
        child: _Badge(name),
      ),
  ],
);
```

The whole demo: [`motion_layout/guests.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_layout/guests.dart).

Under Reduce Motion children come and go by their opacity alone.

### Bring the first ones in, one after another

A list that is there at once with its page has nothing to animate from. With `appears` its first
children come in from `insert` too, and `stagger` lets each set out a little after the one before:

*Recording: Four departures rise into their places one after another. A tap plays it again.*

```dart
Widget _list() => MotionLayout(
  planner: const LayoutPlanner.flip(
    appears: true,
    stagger: 0.06,
    insert: MotionPose(offset: Offset(0, 28), opacity: 0),
  ),
  layoutBuilder: (context, rows) => Column(spacing: 8, children: rows),
  children: [
    for (final (time, city, color) in _trains)
      _Train(time, city, color, key: ValueKey(time)),
  ],
);
```

The whole demo: [`motion_layout/appear.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_layout/appear.dart).

- `appears` covers every arrival in an empty layout. A list that is empty until its data has loaded
  brings the rows in when they come, with nothing around the `setState`.
- It needs no `animation`. Without one, and without a `withSpring` around the build, the children come
  in on `Spring.smooth`.
- `stagger` is the time between two children that enter in the same change, in seconds. Children that
  stay or leave don't wait. A hundred children don't take a hundred times as long: the last one sets
  out after 0.6 s at most.
- A tap in the middle is fine. A child that hasn't set out yet when it is removed never shows up.

A `SliverMotionList` takes the same planner. It brings in the rows in view, and a row that scrolls in
later is there at once.

### Plan each child yourself

For full control, extend `LayoutPlanner` and return a `LayoutPlan` for each child. You get the whole
`LayoutChange`: its time, its animation, and an entry per child that says whether it came, stayed or
went. Its `leaving` has the children of earlier changes that are still on their way out, and where
each is headed: a plan with a `destination` sends one on.

Subtypes of `LayoutEntry`:

- LayoutEntering: An item that arrived in a change, or came back while it left.
- LayoutStaying: An item that was there before and is still there.
- LayoutLeaving: An item that left in a change.

This one lets all children set out one after another, those that stay included:

```dart
final class Cascade extends LayoutPlanner {
  const Cascade();

  @override
  Map<Object, LayoutPlan> plan(LayoutChange change) {
    var order = 0;
    return {
      for (final MapEntry(key: id, value: entry) in change.entries.entries)
        id: LayoutPlan(
          animation: change.animation,
          delay: 0.02 * order++,
          absent: entry is LayoutStaying
              ? MotionPose.identity
              : const MotionPose(scale: 0.8, opacity: 0),
        ),
    };
  }
}
```

A child you return no plan for moves on the animation of the change, and comes or goes without a
pose.

Fields of `LayoutPlan`:

- `animation`: `MotionAnimation?`. The animation of the presence and, without `rectAnimation`, of the rect: a spring, or a curve as a UIView animation of a duration moves its layers; null jumps.
- `rectAnimation`: `RectAnimation?`. The animations of the rect's center, width and height, when they differ from `animation`; the item jumps without `animation` all the same.
- `delay`: `double`. Seconds the item keeps its course before it moves.
- `origin`: `Rect?`. Where an entering item starts, instead of where layout puts it.
- `destination`: `Rect?`. Where a leaving item goes while it leaves, instead of staying where it was laid out.
- `absent`: `MotionPose`. The pose the item wears while absent: an entering item starts in it and a leaving one ends in it.
- `restDistance`: `ValueGetter<double>?`. The distance, in logical pixels, within which the item's rect rests, asked each time rest is; `MotionRest.length` when it is null. A leaving item goes once its presence and its rect both rest, so a finer `restDistance` keeps an item that shrinks into a `destination` drawn until it lands.
- `mask`: `Rect?`. Where, in the layout's rects, an entering or leaving item shows until it rests: what lies outside is hidden, as UIKit's hiding mask reveals rows sliding out from under a row; null shows it all.
- `maskAlong`: `Object?`. The id of an item that takes the `mask` along: until both rest, the mask stands as far from its place as that item is drawn from where layout puts it. So a row slides out from under one that moves itself. Null keeps the mask in its place.

## Let a box grow with its content

A card that opens, a message that gets a second line, a form that shows an error: the content changes its
size, and everything below it jumps. Wrap the content in a `MotionSize`:

```dart
MotionSize(
  child: Column(children: [title, if (open) details]),
)
```

You give it no height. It lays its child out once, at the size the child wants, and lets its own size
travel there with what doesn't fit yet clipped away. What stands below rides along. A plain `setState`
is enough, since it has an `animation` of its own; a `withSpring` around the change takes its place.

The details above are gone at once when they close, while the box still shrinks. With a `MotionLayout`
in place of the `Column` they fade as well:

*Recording: Three questions in cards. A tapped one opens to show its answer and pushes the others down; three quick taps turn it around on the way.*

```dart
void _toggle(String question) => withSpring(
  Spring.smooth,
  () => setState(() => _open = _open == question ? null : question),
);

Widget _row(String question) => GestureDetector(
  onTap: () => _toggle(question),
  child: _Card(
    child: MotionSize(
      child: MotionLayout(
        layoutBuilder: (context, children) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: children,
        ),
        children: [
          _Question(question),
          if (_open == question) _Answer(_answers[question]!),
        ],
      ),
    ),
  ),
);
```

The whole demo: [`motion_layout/size.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_layout/size.dart).

Tap again while a card is opening and it turns around with the speed it has. `AnimatedSize` starts over
from rest there.

`alignment` is the edge the content is held at while the two sizes differ, the top unless you say so. A
box that is anchored at the bottom, such as a message field, wants `Alignment.bottomCenter`.

With a `MotionLayout` inside, leave it at the top, also in a box at the bottom of the page. The layout
moves its children from where they stood itself, and a box that holds the new content by its bottom edge
moves them once more, all at once. Give both the same `animation`, and what stands at the bottom keeps
still while the box grows over it:

```dart
MotionSize(
  animation: Spring.snappy,
  child: MotionLayout(
    planner: const LayoutPlanner.flip(animation: Spring.snappy),
    layoutBuilder: (context, children) =>
        Column(mainAxisSize: MainAxisSize.min, children: children),
    children: [
      if (open) KeyedSubtree(key: const ValueKey('details'), child: details),
      KeyedSubtree(key: const ValueKey('title'), child: title),
    ],
  ),
)
```

What you put in may move its size by itself, on a spring of its own: another `MotionSize`, a
`MotionTransition` with a `height`, an `AnimatedContainer`. The box then goes along with it and doesn't
travel after it on a second spring. It takes a few frames to pick the speed up and is some points behind for
those, since nothing tells the first steps of such content from changes you make one after another.

For something of your own that a layout moves, `LayoutCarry` has that rule: how far to go along with a step
of the layout at once. The rest you slide.

A new size that comes from outside, as when the phone is turned and the text wraps in other places, is
there at once.

Put it around the part that changes and inside whatever draws the background, as here. A `MotionSize`
around the whole card works too, but then the card is cut off at its lower edge on the way, corners
and all.

Every frame of a change lays out what is around the box. That is what moving the neighbors means, so
keep it for small lists. For a long one there is `SliverMotionList`.

## Let a tile change its size

A tile goes from half the row to the whole of it. `MotionLayout` alone draws it at its new width from the
first frame, around the middle of where the narrow one was, so half of it hangs out of the grid. Wrap the
tile in a `MotionItemSize`, and it has every size on the way:

*Recording: Three tiles of a day's health. Tapped ones grow from half the row to all of it and back, pushing the others along; three quick taps turn one around on the way.*

```dart
void _resize(String name) => withSpring(
  Spring.snappy,
  () => setState(() => _wide.remove(name) || _wide.add(name)),
);

@override
Widget build(BuildContext context) => SizedBox(
  width: 320,
  height: 248,
  child: MotionLayout(
    layoutBuilder: (context, children) =>
        Wrap(spacing: 10, runSpacing: 10, children: children),
    children: [
      for (final MapEntry(key: name, value: tile) in _tiles.entries)
        MotionItemSize(
          key: ValueKey(name),
          child: SizedBox(
            width: _wide.contains(name) ? 320 : 155,
            height: 76,
            child: GestureDetector(
              onTap: () => _resize(name),
              child: _Tile(name, icon: tile.icon, says: tile.says),
            ),
          ),
        ),
    ],
  ),
);
```

The whole demo: [`motion_layout/tiles.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_layout/tiles.dart).

- It is the child itself: put the key on it, and what sets the size inside. It works in a `MotionDragLayout`
  and a `SliverMotionList` too, around what `itemBuilder` returns.
- The tile is laid out in each frame of the change, so its text wraps and its corners stay round. The layout
  around it is not, and nothing is built. A tile that keeps its size costs nothing more.
- Its content has to fit every size between the two. A bouncy spring goes a little past them.
- Rows are as wide as their list whatever they show. Give them the `axis` along which their size changes, and
  they have the other one at once.

A glass surface that turns from one shape into another takes its frame itself: see
[Draw a child yourself](#draw-a-child-yourself).

## Animate a lazy list

A `MotionLayout` builds all its children, and its `layoutBuilder` can't put them into a `ListView` or
another scroll view. For a long list there is `SliverMotionList`, which goes into a
`CustomScrollView`. It wants the ids of the whole data in order, and builds a row from its id. An id can
be the thing itself, if it has a good `==`, and `itemBuilder` gets it in its own type:

*Recording: A page of reminders. New ones open a gap near the top, and tapped ones fade out while the rows below close up.*

```dart
void _add() => withSpring(
  Spring.snappy,
  () => setState(() => _ids.insert(1, _next++)),
);

void _finish(Object id) =>
    withSpring(Spring.snappy, () => setState(() => _ids.remove(id)));

@override
Widget build(BuildContext context) => GlassPageScaffold(
  backgroundColor: GlassColors.systemGroupedBackground,
  navigationBar: GlassNavigationBar(
    title: const Text('Reminders'),
    trailing: [
      GlassBarItem(
        icon: const Icon(CupertinoIcons.plus),
        semanticLabel: 'Add',
        onPressed: _add,
      ),
    ],
  ),
  child: CustomScrollView(
    slivers: [
      SliverSafeArea(
        sliver: SliverMotionList(
          ids: _ids,
          itemBuilder: (context, id) => GestureDetector(
            onTap: () => _finish(id),
            child: _Reminder(id, color: _colors[id % _colors.length]),
          ),
        ),
      ),
    ],
  ),
);
```

The whole demo: [`motion_layout/inbox.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_layout/inbox.dart).

The list compares the ids with those of the build before, also when you change your own list in place
and hand it over again. Ids have to be unique and equal by `==`.

Only what is in view moves. A row that scrolls in is placed without motion, a change further down
moves nothing, and scrolling during a change carries the moving rows along. A row that has scrolled
out of view loses its `State` unless it asks to be kept alive, as one whose text field has the focus
does, so keep what has to last with your data.

`raised` draws one row above the others, for a row under a finger, and `lowered` draws some below
their neighbors.

### A list that arrives at the bottom

A chat or a log shows its newest row at the bottom. Put the list into a `CustomScrollView` with
`reverse: true` and give it the ids newest first:

```dart
CustomScrollView(
  reverse: true,
  slivers: [
    SliverMotionList(
      ids: [for (final line in log.reversed) line],
      itemBuilder: (context, line) => Text('$line'),
    ),
  ],
)
```

At the bottom a new row comes in and moves the others up. Once a reader has scrolled away, the rows
they read stay where they are, whatever arrives, leaves or grows below: the scroll offset takes the
change. To show a row all the same, such as a message they just sent, scroll there yourself, as
[Chat](gallery/chat) does.

If all you want is a list of settings or messages, `GlassSliverListSection` does this for its rows
once you give it their `ids`.

### A lazy grid

There is no lazy grid with this motion. Where every cell has the same size you know where each one stands, so a
`MotionLayout` of the cells in view does it. The [shelf](gallery/shelf) is one to copy: it filters thousands of
cells, and two fingers take it from two columns to three.

## Touches while things slide

A sliding child takes touches where the layout put it, not where it is drawn, so that a second tap
at the same spot hits what will be there. Set `hitPolicy` to `MotionHitPolicy.drawn` for things a
finger catches in flight. A child that has left takes no touches and isn't read out.

Where one [`InputZones`](motion/keyboard#many-parts-one-control) over the layout takes the touches, add
`MotionLayout.wayLeftOf` to the place its `frameOf` measures: how far the child still has to slide.

## Let a finger reorder

For a list, take what is there: [`RawGlassList`](widgets/list-editing) reorders rows of any look by a
handle, scrolls at its ends and tells a screen reader how to move a row.

For a grid or any other layout that a hold may reorder, and for things that go from one place into another,
there is [drag and drop](motion/drag-and-drop).

A drag of your own is a `MotionLayout` with a `LayoutMotion` that you hold on to. While a finger
has a tile, `holdItem` draws it at the finger. Wherever its middle lies over another tile's place, the data
changes, and the others make room:

*Recording: Eight app icons in a grid. A dragged one floats over the others, which slide out of its way, and lands in the gap.*

```dart
final _layout = LayoutMotion(
  planner: const LayoutPlanner.flip(animation: Spring.snappy),
);
_App? _last;
var _dragging = false;
var _from = Rect.zero;

late final _drags = {
  for (final app in _App.values)
    app: DragInteraction(
      onStart: (drag) => setState(() {
        _last = app;
        _dragging = true;
        _from = _layout.item(ValueKey(app)).rect;
      }),
      onUpdate: (drag) =>
          _move(drag.time, app, _from.shift(drag.translation)),
      onEnd: (drag) => _drop(drag.time, app),
      onCancel: (t) => _drop(t, app),
    ),
};

void _move(double t, _App app, Rect rect) {
  _layout.holdItem(t, ValueKey(app), rect);
  final to = _apps.indexWhere(
    (other) => _layout.laidOut(ValueKey(other))!.contains(rect.center),
  );
  if (to < 0 || _apps[to] == app) return;
  setState(
    () => _apps = [..._apps]
      ..remove(app)
      ..insert(to, app),
  );
}

void _drop(double t, _App app) {
  _layout.releaseItem(t, ValueKey(app), animation: Spring.snappy);
  setState(() => _dragging = false);
}

Widget _grid() => MotionLayout(
  motion: _layout,
  raised: switch (_last) {
    final app? => ValueKey(app),
    null => null,
  },
  layoutBuilder: (context, children) =>
      Wrap(spacing: 14, runSpacing: 14, children: children),
  children: [
    for (final app in _apps)
      InputRegion(
        key: ValueKey(app),
        interactions: [_drags[app]!],
        child: MotionPosed(
          pose: MotionPose(scale: _dragging && _last == app ? 1.15 : 1),
          animation: Spring.snappy,
          child: _Tile(app),
        ),
      ),
  ],
);
```

The whole demo: [`motion_layout/reorder.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_layout/reorder.dart).

- Compare with `laidOut`, where the tiles belong, and not with where they are drawn. Tiles on the move would
  otherwise trade places back and forth under the finger.
- `raised` draws one child above the others. The demo leaves it on the last one held, so that the tile stays
  on top until it has landed. It takes the child's key, and a `ValueKey` of a nullable type is another key: a
  debug build tells you.
- In a page that scrolls, let the drag wait for a hold, so that a quick finger still scrolls:
  `LongPressInteraction(...).sequenced(DragInteraction(...))`. The pinned chats of
  [Inbox](gallery/inbox#hold-first-then-drag) do that.
- A finger is not the only way to use an app. Offer the same moves to a screen reader and the keyboard, for
  example in a menu.

## Draw a child yourself

`MotionLayout.maybeItemOf` gives a descendant of a child a `ValueListenable` of the `LayoutItem` it
is drawn as: its `rect` in the layout, its `pose` and its `mask`. `MotionLayout.adoptItemOf` says
you draw it yourself, and the layout then adds no transform of its own. That is how a glass tile
stretches from a square to a row without being laid out in between: its `GlassSurface` takes the
moving rect as its frame. The gallery shows it in [Grid to list](gallery/grid-to-list).

A `CustomPainter` can draw the item too: give it a `MotionSelection` of the rect as `repaint`, moved by
`-motion.laidOut(key).topLeft`, since it paints from where the layout put the child. The layout has the
child painted again in the frame it moves it, so what you draw sets out from its old place.

`MotionLayout.leavingOf` tells a widget that its child has been removed and is on the way out, and the
`leave` of its `LayoutItem` the animation it goes on, so that your own exit can keep step with what
closes up behind it. If yours takes longer than the layout's, hold the child with
`MotionLayout.holdLeaveOf` and call what it returns when you are done.

## Read the motion

Give a `LayoutMotion` as `motion` when something outside the layout has to know where its children
are, such as a marker that stays on one of them. The planner then goes to the motion, not to the
layout:

```dart
final motion = LayoutMotion(planner: const LayoutPlanner.flip());
late final marker = motion.select(
  (layout) => layout.item(const ValueKey('Winter')).rect.bottomCenter,
);
```

The layout knows its children by their keys. `item` is a child as it is drawn now, `laidOut` where it
will end up, `bounds` the box around all that are there to stay, and `isLeaving` and `presence` tell of
those that come and go. For a row under a finger, `holdItem` draws a child at the rect you say, whatever
the layout does meanwhile, and `releaseItem` sends it to its place on the `animation` you give, or at
once without one. `placeItem` puts a child somewhere for it to spring back. `shiftItem` moves one
along with something that moves in every frame, and `refitItem` with something that changes its size.

`LayoutMotion` needs no widgets. Call `layout` with a time and a map of rects, and it is a layout
animation for a render object or a test.

`onLayout` runs with every change after it has been planned. It comes before paint, so it may start
values, but it must not rebuild.

## Learn a size in time

A `MotionMeasure` reports the size its child was laid out at, in the same frame and before paint:

```dart
MotionMeasure(
  onSize: (time, size) => height.retarget(time, size.height),
  child: details,
)
```

It hears the first size too, and every later one. The `retarget` above lets the height grow from
where it stood before the first layout; `snap` the first time if it should be right from the start.
Set values from it, not state: a build has already happened in this frame.

## Reference

### MotionLayout

Parameters of `MotionLayout`:

- `layoutBuilder`: `MotionLayoutBuilder`, required. Lays the wrapped children out.
- `children`: `List<Widget>`, required. The children, in layout order.
- `planner`: `LayoutPlanner?`. How a change of layout animates when the layout keeps its own motion, `LayoutPlanner.flip` when null.
- `motion`: `LayoutMotion?`. The motion the layout drives, kept by an owner that also reads or leans it; the layout keeps one of its own on `planner` when null.
- `onLayout`: `ValueChanged<LayoutChange>?`. Called with each change of layout, after the planner planned it, in the frame's resolve phase before paint: it must not rebuild; what it marks for layout is laid out again in that frame.
- `hitPolicy`: `MotionHitPolicy`, by default `MotionHitPolicy.model`. Where a child takes touches while it slides: by default where layout put it, as UIKit hit-tests a view's model layer during an animation.
- `semanticsPolicy`: `MotionSemanticsPolicy`, by default `MotionSemanticsPolicy.atRest`. When accessibility reads a child while it slides: by default once it rests, where it rests.
- `still`: `Set<Object>`, by default `const {}`. The keys of the children that a change puts in their places at once, whatever the planner says, such as those a finger carries.
- `raised`: `Object?`. The key of the child drawn above the others, as one lifted under a finger, or null to draw them as the layout does.

### MotionItemSize

Parameters of `MotionItemSize`:

- `child`: `Widget`, required. The child, whose size changes.
- `axis`: `Axis?`. The axis along which the child takes the size of its frame; null takes both.

### SliverMotionList

Parameters of `SliverMotionList`:

- `ids`: `List<T>`, required. The rows' ids, in order: the whole data, built or not.
- `itemBuilder`: `Widget Function(BuildContext context, T id)`, required. Builds the row of an id.
- `planner`: `LayoutPlanner?`. How a change animates when the list keeps its own motion, `LayoutPlanner.flip` when null.
- `motion`: `LayoutMotion?`. The motion the list drives, kept by an owner that also reads it; the list keeps one of its own on `planner` when null.
- `onLayout`: `ValueChanged<LayoutChange>?`. Called with each change of the rows in view, after the planner planned it, in the frame's resolve phase before paint: it must not rebuild; what it marks for layout is laid out again in that frame.
- `hitPolicy`: `MotionHitPolicy`, by default `MotionHitPolicy.model`. Where a child takes touches while it slides: by default where layout put it, as UIKit hit-tests a view's model layer during an animation.
- `semanticsPolicy`: `MotionSemanticsPolicy`, by default `MotionSemanticsPolicy.atRest`. When accessibility reads a child while it slides: by default once it rests, where it rests.
- `raised`: `Object?`. The id of the row drawn above the others, or null to draw them in order.
- `lowered`: `Set<Object>`, by default `const {}`. The ids of the rows drawn below the others.
- `still`: `Set<Object>`, by default `const {}`. The ids of the rows that a change puts in their places at once, whatever the planner says, such as those a finger carries.

### MotionSize

Parameters of `MotionSize`:

- `animation`: `MotionAnimation`, by default `Spring.smooth`. The `MotionAnimation` a change made outside a transaction runs on.
- `alignment`: `AlignmentGeometry`, by default `Alignment.topCenter`. Where `child` is held while its size and this widget's differ: by default at the top, in the middle, so that a card opens downward.
- `clipBehavior`: `Clip`, by default `Clip.hardEdge`. How what `child` draws outside this widget's size is clipped while the two sizes differ.
- `child`: `Widget?`. The widget whose size this one takes.

- LayoutCarry: How a layout that moves something, with no change to account for it, takes it along: at `speed` in the frame at `at`.
- LayoutChange: What one layout did to the items of a `LayoutMotion`.
- LayoutEntering: An item that arrived in a change, or came back while it left.
- LayoutEntry: One item of a `LayoutChange`: it arrived (`LayoutEntering`), stayed (`LayoutStaying`) or left (`LayoutLeaving`).
- LayoutItem: Where an item of a `LayoutMotion` is drawn: the rect its animations have in the layout's coordinates, and the pose its presence gives it.
- LayoutLeave: What an item leaves a `LayoutMotion` on: the animation its plan gave it and the seconds it waits first.
- LayoutLeaving: An item that left in a change.
- LayoutMotion: The motion of a keyed layout, pure: feed it layouts at explicit times and read where each item is drawn.
- LayoutPlan: How one item of a change animates.
- LayoutPlanner: Plans how a change of layout animates.
- LayoutStaying: An item that was there before and is still there.
- MotionItemSize: Lays `child` out at the size its moving frame has, for a child of a `MotionLayout`, a `MotionDragLayout` or a `SliverMotionList` whose size changes too: a tile that goes from half the row to the whole of it.
- MotionLayout: Animates whatever layout did to its children.
- MotionLayoutBuilder: Builds a `MotionLayout`'s layout around its `children`, which are the layout's children wrapped for motion.
- MotionMeasure: Tells `onSize` the size layout gave [`child`](https://api.flutter.dev/flutter/widgets/SingleChildRenderObjectWidget/child.html), in the frame that laid it out, before paint: a motion that sizes itself from its content, such as a menu card from its rows or a sheet from its fitted content, commands from it in that frame and draws the new size at once.
- MotionSize: Lets its size travel to the size of `child` whenever that changes, so what is laid out around it moves along rather than jumps.
- SliverMotionList: A lazy list that animates whatever a change of its data did to its rows: the sliver counterpart of `MotionLayout`.
