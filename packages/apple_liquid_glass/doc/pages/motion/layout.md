---
title: Layouts that animate
words: AnimatedSize, AnimatedContainer, AnimatedList, ReorderableListView, drag to reorder, reorder grid, stagger, grid, kanban, drag and drop
---

# Layouts that animate

Change a layout with setState inside withSpring, and every child slides to its new place, comes in or goes out.

*Recording: Songs of a queue slide past each other: a tapped one goes to the top, and Shuffle mixes them all.*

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

A child keeps its own size while it slides. It is laid out once, at the new size, and drawn around
the center of its moving frame. For a tile that should stretch with its frame, see
[Draw a child yourself](#draw-a-child-yourself).

### What it doesn't do

- **Its own box takes the new size at once.** What stands below a `MotionLayout` that grows jumps.
  Put a [`MotionSize`](#let-a-box-grow-with-its-content) around it, or put what stands below into the
  same `MotionLayout`, and it slides with the rest.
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

Under Reduce Motion children come and go by their opacity alone.

### Bring the first ones in, one after another

A list that is there at once with its page has nothing to animate from. With `appears` its first
children come in from `insert` too, and `stagger` lets each set out a little after the one before:

*Recording: Four departures rise into their places one after another. A tap plays it again.*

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
went.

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

Tap again while a card is opening and it turns around with the speed it has. `AnimatedSize` starts over
from rest there.

`alignment` is the edge the content is held at while the two sizes differ, the top unless you say so. A
box that is anchored at the bottom, such as a message field, wants `Alignment.bottomCenter`.

A new size that comes from outside, as when the phone is turned and the text wraps in other places, is
there at once.

Put it around the part that changes and inside whatever draws the background, as here. A `MotionSize`
around the whole card works too, but then the card is cut off at its lower edge on the way, corners
and all.

Every frame of a change lays out what is around the box. That is what moving the neighbors means, so
keep it for small lists. For a long one there is `SliverMotionList`.

## Animate a lazy list

A `MotionLayout` builds all its children, and its `layoutBuilder` can't put them into a `ListView` or
another scroll view. For a long list there is `SliverMotionList`, which goes into a
`CustomScrollView`. It comes with `package:apple_liquid_glass/motion.dart`. It wants the ids of the whole
data in order, and builds a row from its id:

*Recording: A page of reminders. New ones open a gap near the top, and tapped ones fade out while the rows below close up.*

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

## Touches while things slide

A sliding child takes touches where the layout put it, not where it is drawn, so that a second tap
at the same spot hits what will be there. Set `hitPolicy` to `MotionHitPolicy.drawn` for things a
finger catches in flight. A child that has left takes no touches and isn't read out.

## Let a finger reorder

For a list, take what is there: [`RawGlassList`](widgets/list-editing) reorders rows of any look by a
handle, scrolls at its ends and tells a screen reader how to move a row.

For a grid or any other layout that a hold may reorder, and for things that go from one place into another,
there is [drag and drop](motion/drag-and-drop).

A drag of your own is a `MotionLayout` with a `LayoutMotion` that you hold on to. While a finger
has a tile, `holdItem` draws it at the finger. Wherever its middle lies over another tile's place, the data
changes, and the others make room:

*Recording: Eight app icons in a grid. A dragged one floats over the others, which slide out of its way, and lands in the gap.*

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
once without one. `placeItem` puts a child somewhere for it to spring back, and `shiftItem` moves one
along with something that moves in every frame.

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

### SliverMotionList

### MotionSize
