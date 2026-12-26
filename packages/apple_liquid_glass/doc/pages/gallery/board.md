---
title: Board
words: kanban, trello, task board, columns, drag and drop, drag between lists, move between lists
---

# Board

A board of columns whose cards are carried from one into the other, and into a glass bin that swells under them.

*Recording: A card with a photo is lifted and let go lower in its column. Another is carried to the side of the screen, where the board scrolls, and lands between two cards of the next column. A third shrinks into a glass bin at the bottom, which swells while the card is over it.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart' show MotionNumericText;
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

/// What a card says. Cards are told apart as objects, so two may have the same
/// title.
class Chore(final String title, final Bed bed, {final Photo? photo}) {}

enum Bed(final String label, final GlassDynamicColor color) {
  glasshouse('Glasshouse', GlassColors.systemGreen),
  orchard('Orchard', GlassColors.systemOrange),
  pond('Pond', GlassColors.systemCyan),
}

class BoardColumn(final String name, var List<Chore> chores) {}

class const BoardPage({super.key}) extends StatefulWidget {
  @override
  State<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState() extends State<BoardPage> {
  final _columns = [
    BoardColumn('This week', [
      Chore('Pick the first plums', Bed.orchard, photo: Photo.bloom),
      Chore('Water the ferns', Bed.glasshouse),
      Chore('Skim the pond', Bed.pond),
      Chore('Tie up the tomatoes', Bed.glasshouse),
    ]),
    BoardColumn('Under way', [
      Chore('Mend the jetty', Bed.pond, photo: Photo.coast),
      Chore('Prune the pears', Bed.orchard),
    ]),
    BoardColumn('Done', [Chore('Sweep the glasshouse', Bed.glasshouse)]),
  ];
  var _compost = 0;

  /// The one place a drop changes the board. A null column is the compost.
  void _drop(MotionDrop<Chore> drop, BoardColumn? to) => setState(() {
    for (final column in _columns) {
      column.chores = drop.outOf(column.chores);
    }
    if (to == null) {
      _compost += drop.items.length;
    } else {
      to.chores = drop.into(to.chores);
    }
  });

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: const GlassNavigationBar(title: Text('Garden')),
    child: Builder(
      builder: (context) => Stack(
        children: [
          ListView(
            scrollDirection: Axis.horizontal,
            padding: MediaQuery.paddingOf(
              context,
            ).add(const EdgeInsetsDirectional.fromSTEB(16, 8, 4, 76)),
            children: [
              for (final column in _columns)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 12),
                  child: SizedBox(width: 272, child: _column(column)),
                ),
            ],
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(minimum: const EdgeInsets.all(16), child: _bin()),
          ),
        ],
      ),
    ),
  );

  Widget _column(BoardColumn column) => DecoratedBox(
    decoration: BoxDecoration(
      color: GlassColors.tertiarySystemFill.resolveFrom(context),
      borderRadius: BorderRadius.circular(26),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title(column),
        Expanded(
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(26),
            ),
            child: CustomScrollView(
              slivers: [
                SliverMotionDragList<Chore>(
                  label: column.name,
                  items: column.chores,
                  margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  borderRadius: BorderRadius.circular(18),
                  itemBuilder: (context, chore) => ChoreCard(chore),
                  onDrop: (drop) => _drop(drop, column),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _title(BoardColumn column) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
    child: Row(
      children: [
        Expanded(
          child: GlassDefaultTextStyle(
            role: GlassTextRole.headline,
            child: Semantics(header: true, child: Text(column.name)),
          ),
        ),
        GlassDefaultTextStyle(
          role: GlassTextRole.subheadline,
          child: MotionNumericText('${column.chores.length}'),
        ),
      ],
    ),
  );

  /// Glass that swells while a card is held over it.
  Widget _bin() => MotionDropTarget<Chore>(
    label: 'Compost',
    reach: const EdgeInsets.all(16),
    onDrop: (drop) => _drop(drop, null),
    builder: (context, phase, child) => MotionPosed(
      pose: switch (phase) {
        MotionDropPhase.idle => MotionPose.identity,
        MotionDropPhase.offered => const MotionPose(scale: 1.06),
        MotionDropPhase.over => const MotionPose(scale: 1.24),
      },
      animation: Spring.bouncy,
      child: child,
    ),
    child: GlassSurface(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            const Icon(CupertinoIcons.arrow_3_trianglepath, size: 20),
            Text(_compost == 0 ? 'Compost' : 'Compost $_compost'),
          ],
        ),
      ),
    ),
  );
}

class const ChoreCard(final Chore chore, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(18),
    child: ColoredBox(
      color: GlassColors.tertiarySystemBackground.resolveFrom(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (chore.photo case final photo?)
            Image(
              image: photo.image,
              height: 96,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [Text(chore.title), _BedLabel(chore.bed)],
            ),
          ),
        ],
      ),
    ),
  );
}

class const _BedLabel(final Bed bed) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: bed.color.resolveFrom(context),
          shape: BoxShape.circle,
        ),
      ),
      Flexible(
        child: GlassDefaultTextStyle(
          role: GlassTextRole.footnote,
          child: Text(bed.label),
        ),
      ),
    ],
  );
}
```

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

`Chore` is the part to replace, with `ChoreCard` that draws one. The page keeps a list of columns, each with a
list of chores.

## How it is built

### A column

[`blocks/board.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/board.dart)

```dart
Widget _column(BoardColumn column) => DecoratedBox(
  decoration: BoxDecoration(
    color: GlassColors.tertiarySystemFill.resolveFrom(context),
    borderRadius: BorderRadius.circular(26),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _title(column),
      Expanded(
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(26),
          ),
          child: CustomScrollView(
            slivers: [
              SliverMotionDragList<Chore>(
                label: column.name,
                items: column.chores,
                margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                borderRadius: BorderRadius.circular(18),
                itemBuilder: (context, chore) => ChoreCard(chore),
                onDrop: (drop) => _drop(drop, column),
              ),
            ],
          ),
        ),
      ),
    ],
  ),
);
```

- The list sits in a scroll view of its own, so a long column scrolls alone, and the room below its last card
  takes a drop too.
- `margin` is the room between the cards. A lifted card leaves it behind.
- The board around the columns is a `ListView` that scrolls sideways. It knows nothing of the cards; a card
  held at its side scrolls it all the same.

### One change

[`blocks/board.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/board.dart)

```dart
/// The one place a drop changes the board. A null column is the compost.
void _drop(MotionDrop<Chore> drop, BoardColumn? to) => setState(() {
  for (final column in _columns) {
    column.chores = drop.outOf(column.chores);
  }
  if (to == null) {
    _compost += drop.items.length;
  } else {
    to.chores = drop.into(to.chores);
  }
});
```

Every drop comes through here: within a column, into another, into the compost. While a card is carried
nothing changes, so an undo has one step to take back.

### The compost

[`blocks/board.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/board.dart)

```dart
/// Glass that swells while a card is held over it.
Widget _bin() => MotionDropTarget<Chore>(
  label: 'Compost',
  reach: const EdgeInsets.all(16),
  onDrop: (drop) => _drop(drop, null),
  builder: (context, phase, child) => MotionPosed(
    pose: switch (phase) {
      MotionDropPhase.idle => MotionPose.identity,
      MotionDropPhase.offered => const MotionPose(scale: 1.06),
      MotionDropPhase.over => const MotionPose(scale: 1.24),
    },
    animation: Spring.bouncy,
    child: child,
  ),
  child: GlassSurface(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          const Icon(CupertinoIcons.arrow_3_trianglepath, size: 20),
          Text(_compost == 0 ? 'Compost' : 'Compost $_compost'),
        ],
      ),
    ),
  ),
);
```

Its `builder` hears of the lift with `MotionDropPhase.offered` and of the card over it with
`MotionDropPhase.over`. `reach` lets a card count that is let go a little beside it.

## Accessibility

A screen reader reads each card as one and offers "Move to Under way", "Move to Done" and "Move to Compost" on
it, with "Move up" and "Move down". They come from the `label` of each place. With a keyboard, Space picks a
card up, the arrows carry it and Space drops it.

## Take it further

- Select several cards and return them from `SliverMotionDragList.carries`: they gather in the hand.
- Save the board in `_drop`, and put the old columns back when that fails: the card flies home.
- Let a column refuse with `SliverMotionDragList.accepts`, such as one that has room for three.

[Drag and drop](motion/drag-and-drop) tells the rest. The other widgets of this page:
[page scaffold](widgets/page-scaffold), [surface](glass/surface) and
[layouts that animate](motion/layout).
