---
title: Filter chips
words: FilterChip, ChoiceChip, chip, filter
---

# Filter chips

A row of filters under the bar that narrows the list below. One chip opens a menu, the others are on or off, and one clears them all.

*Recording: A tap on By the lake colors the chip, a chip with a cross and the number 1 slides in before the others, and two cabins leave the list. A price is picked in a menu, one more cabin leaves, and a tap on the cross brings all five back.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

enum Wish(final String label, final IconData icon) {
  pets('Pets', CupertinoIcons.paw),
  lake('By the lake', CupertinoIcons.drop),
  sauna('Sauna', CupertinoIcons.flame),
  wifi('Wi-Fi', CupertinoIcons.wifi),
}

class const Cabin(
  final String name,
  final Photo photo,
  final int price,
  final Set<Wish> has,
) {}

const cabins = [
  Cabin('Pine hut', Photo.alpine, 90, {Wish.pets, Wish.lake}),
  Cabin('Boat house', Photo.coast, 160, {Wish.lake, Wish.wifi, Wish.sauna}),
  Cabin('Dune lodge', Photo.dunes, 120, {Wish.wifi, Wish.pets}),
  Cabin('North cabin', Photo.aurora, 145, {Wish.sauna, Wish.lake, Wish.pets}),
  Cabin('Garden room', Photo.bloom, 75, {Wish.wifi}),
];

class const CabinsPage({super.key}) extends StatefulWidget {
  @override
  State<CabinsPage> createState() => _CabinsPageState();
}

class _CabinsPageState() extends State<CabinsPage> {
  var _wishes = <Wish>{};
  int? _most;

  List<Cabin> get _found => [
    for (final cabin in cabins)
      if (cabin.has.containsAll(_wishes) && cabin.price <= (_most ?? 1000))
        cabin,
  ];

  /// The chips move on this spring, and the rows on the list's own.
  void _filter(Set<Wish> wishes, int? most) => withSpring(
    Spring.snappy,
    () => setState(() {
      _wishes = wishes;
      _most = most;
    }),
  );

  @override
  Widget build(BuildContext context) {
    final found = _found;
    return GlassPageScaffold(
      backgroundColor: GlassColors.systemGroupedBackground,
      navigationBar: GlassNavigationBar(
        title: const Text('Cabins'),
        subtitle: Semantics(
          container: true,
          liveRegion: true,
          child: Text('${found.length} free this weekend'),
        ),
      ),
      child: GlassSafeAreaBar(
        edge: AxisDirection.up,
        bar: _chips(),
        child: CustomScrollView(
          slivers: [
            SliverSafeArea(
              sliver: GlassSliverListSection(
                ids: [for (final cabin in found) cabin.name],
                itemCount: found.length,
                itemBuilder: (context, i) => CabinRow(found[i]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chips() {
    final count = _wishes.length + (_most == null ? 0 : 1);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      // The row scrolls under a sidebar or a notch, and starts clear of it.
      padding:
          MediaQuery.paddingOf(context).copyWith(top: 4, bottom: 8) +
          const EdgeInsets.symmetric(horizontal: 16),
      child: MotionLayout(
        layoutBuilder: (context, chips) => Row(spacing: 8, children: chips),
        children: [
          if (count > 0)
            GlassButton(
              key: const ValueKey('clear'),
              style: _chip,
              semanticLabel: 'Clear $count filters',
              onPressed: () => _filter(const {}, null),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  const Icon(CupertinoIcons.xmark),
                  MotionNumericText('$count'),
                ],
              ),
            ),
          GlassPopUpButton<int?>(
            key: const ValueKey('price'),
            value: _most,
            onChanged: (most) => _filter(_wishes, most),
            menuChildren: const [
              GlassPopUpItem(value: null, title: 'Any price'),
              GlassPopUpItem(value: 100, title: 'Up to 100'),
              GlassPopUpItem(value: 150, title: 'Up to 150'),
            ],
            style: GlassPopUpButtonStyle(
              builder: (context, details) => GlassButton(
                style: _chip,
                isSelected: _most != null,
                onPressed: details.onPressed,
                statesController: details.statesController,
                focusNode: details.focusNode,
                child: details.label,
              ),
            ),
          ),
          for (final wish in Wish.values)
            GlassButton(
              key: ValueKey(wish),
              style: _chip,
              isSelected: _wishes.contains(wish),
              onPressed: () => _filter(
                _wishes.contains(wish)
                    ? _wishes.difference({wish})
                    : _wishes.union({wish}),
                _most,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [Icon(wish.icon), Text(wish.label)],
              ),
            ),
        ],
      ),
    );
  }

  static final _chip = GlassButton.styleFrom(
    controlSize: GlassControlSize.small,
    iconSize: 15,
  );
}

class const CabinRow(final Cabin cabin, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassListRow(
    leading: ClipRSuperellipse(
      borderRadius: BorderRadius.circular(12),
      child: Image(
        image: cabin.photo.image,
        width: 64,
        height: 64,
        fit: BoxFit.cover,
      ),
    ),
    title: Text(cabin.name),
    subtitle: Text([for (final wish in cabin.has) wish.label].join(', ')),
    detail: Text('${cabin.price}'),
  );
}
```

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

`Wish` and `Cabin` are the parts to replace. The rest works for any list with ids.

## How it is built

### The chips stay under the bar

`GlassSafeAreaBar` holds the row under the navigation bar, and the list scrolls beneath both. Each chip
is a small `GlassButton`, whose `isSelected` gives it the color of the app and tells a screen reader that
it is on:

[`blocks/filter_chips.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/filter_chips.dart)

```dart
Widget _chips() {
  final count = _wishes.length + (_most == null ? 0 : 1);
  return SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    clipBehavior: Clip.none,
    // The row scrolls under a sidebar or a notch, and starts clear of it.
    padding:
        MediaQuery.paddingOf(context).copyWith(top: 4, bottom: 8) +
        const EdgeInsets.symmetric(horizontal: 16),
    child: MotionLayout(
      layoutBuilder: (context, chips) => Row(spacing: 8, children: chips),
      children: [
        if (count > 0)
          GlassButton(
            key: const ValueKey('clear'),
            style: _chip,
            semanticLabel: 'Clear $count filters',
            onPressed: () => _filter(const {}, null),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                const Icon(CupertinoIcons.xmark),
                MotionNumericText('$count'),
              ],
            ),
          ),
        GlassPopUpButton<int?>(
          key: const ValueKey('price'),
          value: _most,
          onChanged: (most) => _filter(_wishes, most),
          menuChildren: const [
            GlassPopUpItem(value: null, title: 'Any price'),
            GlassPopUpItem(value: 100, title: 'Up to 100'),
            GlassPopUpItem(value: 150, title: 'Up to 150'),
          ],
          style: GlassPopUpButtonStyle(
            builder: (context, details) => GlassButton(
              style: _chip,
              isSelected: _most != null,
              onPressed: details.onPressed,
              statesController: details.statesController,
              focusNode: details.focusNode,
              child: details.label,
            ),
          ),
        ),
        for (final wish in Wish.values)
          GlassButton(
            key: ValueKey(wish),
            style: _chip,
            isSelected: _wishes.contains(wish),
            onPressed: () => _filter(
              _wishes.contains(wish)
                  ? _wishes.difference({wish})
                  : _wishes.union({wish}),
              _most,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [Icon(wish.icon), Text(wish.label)],
            ),
          ),
      ],
    ),
  );
}

static final _chip = GlassButton.styleFrom(
  controlSize: GlassControlSize.small,
  iconSize: 15,
);
```

The price is a `GlassPopUpButton`. The `builder` of its style returns the same small button,
and passes on what the menu needs. The clear chip is in the row only while there is something to clear. `MotionLayout` slides
the others aside for it.

The chips keep their order. A chosen chip that jumped to the front would move the next one away from a
finger on its way to it.

### One change moves both

[`blocks/filter_chips.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/filter_chips.dart)

```dart
/// The chips move on this spring, and the rows on the list's own.
void _filter(Set<Wish> wishes, int? most) => withSpring(
  Spring.snappy,
  () => setState(() {
    _wishes = wishes;
    _most = most;
  }),
);
```

`withSpring` reaches everything the `setState` moves. The chips take its spring. The rows and the card
around them move on the list's own, as an iOS table's do. `GlassSliverListSection` finds out what left from
its `ids`.

## Accessibility

The number of cabins stands in the bar's subtitle, a live region, so a screen reader says how many are
left after each tap. The clear chip reads as "Clear 2 filters".

## Take it further

- For more filters than fit, open a [sheet](widgets/sheet) from a chip at the start of the row.
- No match is a state of its own: show the `Notice` of [Loading, empty, offline](gallery/page-states)
  with a button that clears the filters.

The widgets of this page: [button](widgets/button), [pop-up button](widgets/pop-up-button),
[bars of your own](widgets/safe-area-bar), [list](widgets/list) and
[layouts that animate](motion/layout).
