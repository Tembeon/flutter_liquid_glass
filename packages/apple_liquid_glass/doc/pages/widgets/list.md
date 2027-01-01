---
title: List
words: ListTile, ListView, CupertinoListTile, CupertinoListSection, ExpansionTile, settings list, group by date, sections, accordion, expandable list, ListTileChevron, CupertinoListTileChevron, disclosure indicator, Divider, separator, RadioListTile, CheckboxListTile
names: GlassListAccessory, GlassListAccessoryDisplay, GlassListBackground, GlassListContextMenu, GlassListDrag, GlassListEditing, GlassListEditingDetails, GlassListLayout, GlassListRow, GlassListRowAnimation, GlassListRowBody, GlassListRowBodyBuilder, GlassListRowBodyDetails, GlassListRowBuilder, GlassListRowDetails, GlassListRowMark, GlassListSection, GlassListSelection, GlassListSelectionController, GlassListStyle, GlassSliverListSection, GlassSwitchRow, GlassTextFieldRow, RawGlassList, RawGlassListRow, RawGlassReorderHandle
---

# List

Sections of rows on rounded cards, in full width or plain, from a settings page to a library of thousands of rows.

*Recording: A page of settings for a cabin scrolls up, its photo and rows passing under the glass bar. A tap turns on a switch, a tap on its row turns it off, and the page scrolls back.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const CabinPage({super.key}) extends StatefulWidget {
  @override
  State<CabinPage> createState() => _CabinPageState();
}

class _CabinPageState() extends State<CabinPage> {
  var _charging = false;

  void _open(String title) => Navigator.of(context).push(
    GlassPageRoute<void>(
      builder: (context) => GlassPageScaffold(
        backgroundColor: GlassColors.systemGroupedBackground,
        navigationBar: GlassNavigationBar(title: Text(title)),
        child: const SizedBox.expand(),
      ),
    ),
  );

  Widget _device(IconData icon, Color color, String title, String detail) =>
      GlassListRow(
        leading: IconTile(icon: icon, color: color),
        title: Text(title),
        detail: Text(detail),
        accessories: const [GlassListAccessory.disclosureIndicator()],
        onPressed: () => _open(title),
      );

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: GlassNavigationBar(
      largeTitle: const Text('Cabin'),
      trailing: [
        GlassBarItem(
          icon: const Icon(CupertinoIcons.plus),
          semanticLabel: 'Add a device',
          onPressed: () => _open('New device'),
        ),
      ],
    ),
    child: ListView(
      children: [
        GlassListSection(
          children: [
            Image(image: Photo.alpine.image, height: 170, fit: BoxFit.cover),
            GlassListRow(
              title: const Text('Birch Lake'),
              subtitle: const Text('Clear until Sunday'),
              detail: const Text('-4 C'),
              accessories: const [GlassListAccessory.disclosureIndicator()],
              onPressed: () => _open('Birch Lake'),
            ),
          ],
        ),
        GlassListSection(
          header: const Text('Warmth'),
          footer: const Text('The floor starts two hours before you arrive.'),
          children: [
            _device(
              CupertinoIcons.thermometer,
              GlassColors.systemOrange,
              'Living room',
              '19 C',
            ),
            _device(
              CupertinoIcons.flame_fill,
              GlassColors.systemRed,
              'Stove',
              'Off',
            ),
            _device(
              CupertinoIcons.square_stack_3d_up_fill,
              GlassColors.systemPink,
              'Floor',
              'Fri 16:00',
            ),
          ],
        ),
        GlassListSection(
          header: const Text('Power'),
          children: [
            _device(
              CupertinoIcons.sun_max_fill,
              GlassColors.systemYellow,
              'Roof',
              '1.2 kW',
            ),
            GlassListRow(
              leading: const IconTile(
                icon: CupertinoIcons.car_detailed,
                color: GlassColors.systemGreen,
              ),
              title: const Text('Charge the car'),
              accessories: [
                GlassListAccessory.custom(
                  GlassSwitch(
                    value: _charging,
                    semanticLabel: 'Charge the car',
                    onChanged: (on) => setState(() => _charging = on),
                  ),
                ),
              ],
              onPressed: () => setState(() => _charging = !_charging),
            ),
          ],
        ),
        GlassListSection(
          header: const Text('Doors'),
          children: [
            _device(
              CupertinoIcons.lock_fill,
              GlassColors.systemBlue,
              'Front door',
              'Locked',
            ),
            _device(
              CupertinoIcons.house_fill,
              GlassColors.systemIndigo,
              'Boathouse',
              'Locked',
            ),
          ],
        ),
      ],
    ),
  );
}

class const IconTile({
  required final IconData icon,
  required final Color color,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: GlassDynamicColor.resolve(color, context),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
    ),
    child: SizedBox.square(
      dimension: 30,
      child: Icon(icon, size: 18, color: const Color(0xFFFFFFFF)),
    ),
  );
}
```

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

## Use it

A list is made of three things: a page in the grouped background color, a scroll view, and a
`GlassListSection` for each group of rows.

```dart
GlassPageScaffold(
  backgroundColor: GlassColors.systemGroupedBackground,
  navigationBar: const GlassNavigationBar(title: Text('Tent')),
  child: ListView(
    children: [
      GlassListSection(
        header: const Text('Tonight'),
        footer: const Text('Quiet hours start at 22:00.'),
        children: [
          GlassListRow(
            title: const Text('Pitch 14'),
            detail: const Text('By the river'),
            accessories: const [GlassListAccessory.disclosureIndicator()],
            onPressed: () => debugPrint('open the pitch'),
          ),
        ],
      ),
    ],
  ),
)
```

The card stands 16 points in from the safe area's sides, with 26 point corners. Two cards with no
header or footer between them stand 35 points apart. `GlassListSection.margin` is that 16, for
content of your own that has to line up with the cards.

`header` stands above the card and `footer` below it. Both take any widget and give text its style.
Outside a `GlassPageScaffold`, wrap the scroll view in a `GlassListBackground`, which paints the same
grouped color.

A section takes the width it is given, so inside a `Row` wrap it in an `Expanded`. It has no size of
its own to report: an `IntrinsicWidth` or an `IntrinsicHeight` around it throws in debug.

A list draws no glass. It looks the same on every device, and the glass of the bars above it has
rows to bend.

## Fill a row

`GlassListRow` places what you give it and grows with the reader's text size:

- `title` is the main text.
- `subtitle` stands under it, smaller and in the secondary color.
- `detail` is a value at the trailing side. When the title or the subtitle doesn't fit beside it on one
  line, it moves under them, and at the accessibility text sizes it always stands there. For a text that
  stays at the side whatever the others say, such as the time of a message, list a
  `GlassListAccessory.label` instead.
- `leading` is an icon or a picture. Icons take the theme's tint. Beside one the text starts 60 points
  from the card's edge, and further in for a wider picture. The separator starts where the text does.
- `child` replaces the title and the subtitle with a widget of your own. `detail` and the accessories
  stay beside it, and the row keeps its own space above and below, so add none.

At the default text size a row is at least 53 points tall. The last row of a card has no separator.
Set `showsSeparator` to false to take it from another row, or `showsSeparators` on the section to take
it from all of them. The rows of a [sidebar](#choose-a-layout) have none until the section asks for them.

A section takes any widget as a row: the photo at the top of the cabin page is an `Image`, cut by
the card's corners. Only a `GlassListRow`, a `GlassSwitchRow` or a `GlassTextFieldRow` draws a separator.

## Show what a row does

`accessories` stand at the trailing end, in the order you list them.

*Recording: Five rows of a trip: a value with a chevron, a checkmark, an info button beside a chevron, a switch, and a pop-up button.*

```dart
GlassListRow(
  title: const Text('Night train'),
  subtitle: const Text('Leaves 21:43'),
  accessories: const [GlassListAccessory.checkmark()],
  onPressed: () {},
),
GlassListRow(
  title: const Text('Hotel Alma'),
  accessories: [
    GlassListAccessory.detail(onPressed: () {}),
    const GlassListAccessory.disclosureIndicator(),
  ],
  onPressed: () {},
),
GlassListRow(
  title: const Text('Flexible fare'),
  accessories: [
    GlassListAccessory.custom(
      GlassSwitch(
        value: _flexible,
        semanticLabel: 'Flexible fare',
        onChanged: (on) => setState(() => _flexible = on),
      ),
    ),
  ],
),
```

The whole demo: [`list/accessories.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/list/accessories.dart).

- `GlassListAccessory.disclosureIndicator` for a row that opens another page.
- `GlassListAccessory.checkmark` for the row that is chosen.
- `GlassListAccessory.detail` for an info button that does something else than the row.
- `GlassListAccessory.outlineDisclosure` for a row that opens and closes the rows under it.
- `GlassListAccessory.label` for a short text, such as a time, that looks like a `detail` and never moves
  under the title. Long texts wrap before it: give the subtitle `maxLines` and an `overflow` to cut it
  short.
- `GlassListAccessory.custom` for a widget of your own: a switch, a badge, a menu.
- `GlassListAccessory.delete`, `GlassListAccessory.insert`, `GlassListAccessory.reorder` and
  `GlassListAccessory.multiselect` for a list that is being edited, see [Editing, moving and
  selecting rows](widgets/list-editing).

The first two are marks: they take no touch, and the row's `onPressed` does the work. The info button
has an `onPressed` of its own, a 44 point target and its own place in the Tab order.

A row shows one info button or one outline chevron, and labels and your own accessories stand before it.
Accessories take their room first. The title keeps at least its longest word, up to half the row, and
a custom accessory narrows to leave it that.

`displayed` says when an accessory shows, and `hidden` takes one out while it stays in the list:

Values of `GlassListAccessoryDisplay`:

- `always`: Whether or not the row edits.
- `whenEditing`: Only while the row edits.
- `whenNotEditing`: Only while the row does not edit.

## Let a row answer a tap

A row with an `onPressed` fills while a finger holds it. In a scroll view the fill waits 0.15
seconds, so a finger that starts to scroll lights nothing. Once the finger lifts, the fill fades over
half a second.

- `onLongPress` runs after half a second with the finger still, and the tap then does not. A row with
  no `onPressed` beside it does not fill. For a menu, use [a context menu](#give-every-row-a-menu)
  instead.
- `isSelected` keeps the fill, for the row whose content the page shows beside the list. For several rows, the
  arrow keys and Shift, let a [selection](widgets/list-editing#select-with-a-mouse-and-keys) keep it.
- `destructive` turns the title and the icon red, for a row that signs out or deletes. It asks nobody: show
  [an alert](widgets/alert) from its `onPressed`.
- `enabled: false` dims the texts and the icon and stops the row. Accessories keep their look, so
  disable a switch in the row yourself. A text color of your own stays too, as in iOS: give its
  `disabledForegroundColor` or `disabledSecondaryColor` if it should dim.

A row with no callback is plain content. It takes no touch and does not dim.

## Put fields and controls in rows

*Recording: A form of three rows: a name field, a field with an icon, and a row with a stepper.*

```dart
GlassTextFieldRow(
  field: GlassTextField(controller: _name, placeholder: 'Name'),
),
GlassTextFieldRow(
  leading: const Icon(CupertinoIcons.house),
  field: GlassTextField(controller: _roaster, placeholder: 'Roaster'),
),
```

The whole demo: [`list/form.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/list/form.dart).

`GlassTextFieldRow` lines a [text field](widgets/text-field) up with the titles of the rows around
it. Its `field` is a whole `GlassTextField`, so the keyboard, the clear button and the validation are
the field's. So is its name: `labelText`, or `semanticLabel` where only an icon or the placeholder says
what the field is for. `leading` is for the icon. A word there names nothing to a screen reader, and in
large text it takes the field's room. A field also works as the `title` of a `GlassListRow`, for a row
that needs a `detail`, a `subtitle` or `accessories` beside it.

`GlassSwitchRow` is a title with [a switch](widgets/switch#put-it-in-a-list) that it names.
Sliders, steppers and pop-up buttons go into a `GlassListRow` as a custom accessory.

When the control has one obvious action, do the same in the row's `onPressed`. The whole row is then
a target, as "Charge the car" is on the cabin page.

## Choose a layout

*Recording: A segmented control in the bar switches a list of runs from rounded cards to full width groups and to a plain list.*

```dart
GlassListSection(
  layout: _layout,
  header: Text(week),
  footer: Text('${runs.length} runs'),
```

The whole demo: [`list/layouts.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/list/layouts.dart).

Values of `GlassListLayout`:

- `insetGrouped`: Rows on a card `GlassListSection.margin` in from the list's sides, with 26 point corners, their text 20 points into it (UIKit `.insetGrouped`).
- `grouped`: Rows on a card as wide as the list, square, with a separator across its whole width at its top and bottom and the text 16 points in from the safe area's side; headers, footers and the space between sections are the inset grouped ones (UIKit `.grouped`).
- `plain`: Rows as wide as the list on the page's own color, systemBackground, the text 16 points in from the safe area's side: a header stands 22 points below the rows above it and 28 tall, a footer 28 tall, and a section without either runs straight on from the one above; the last row keeps its separator unless a footer follows (UIKit `.plain`).
- `sidebar`: Rows on the page itself, with no card and no separators, as in the sidebar beside an app's content: 44 points tall and `GlassListSection.margin` in from the list's sides, with the text 16 points into the row, or 54 after a symbol. A selected row stands on a gray capsule, `GlassColors.quaternarySystemFill`, and keeps the colors of its text; one under a finger has no fill, and its content dims to 0.4 of its opacity. A header is as tall as a row and medium, and 10 points follow a section (UIKit `.sidebar`, SwiftUI `.listStyle(.sidebar)`).

A plain list stands on `GlassColors.systemBackground`, which is the default of `GlassPageScaffold`.
Its headers stand closer to their rows, and sections without a header or footer run on as one list.

In both full width layouts the rows run to the edges of the screen, on a phone held sideways too, and a
`GlassListRow` keeps what it holds beside the notch. Put a `SafeArea` inside a row of your own.

A sidebar list is for the column beside an app's content, such as the `primary` of a
[split view](widgets/split-view). It has no cards: each row is 44 points tall on the color of the page,
and the one with `isSelected` stands on a gray capsule. A row under a mouse shows half of that capsule. One
under a finger has no fill: its content dims instead, as in a `GlassTabSidebar`. With an `overlayColor` in the
style of its own it fills, as the rows of the other layouts do.

```dart
GlassListSection(
  layout: GlassListLayout.sidebar,
  header: const Text('Mailboxes'),
  children: [
    for (final box in ['Inbox', 'Drafts', 'Sent'])
      GlassListRow(
        leading: const Icon(CupertinoIcons.tray),
        title: Text(box),
        isSelected: box == 'Inbox',
        onPressed: () => debugPrint('open $box'),
      ),
  ],
)
```

The sidebar of a split view has a tint of its own, and the rows follow it. On any other page set the
`backgroundColor` of the scaffold to `GlassColors.secondarySystemBackground`.

## Let rows pass under the bars

In a `GlassPageScaffold` the rows start below the bars and scroll under their glass, and the large
title collapses with the offset.

A `ListView` takes the room of the bars by itself. A `CustomScrollView` does not, so wrap its slivers
in a `SliverSafeArea`, as the songs below do.

[Page scaffold](widgets/page-scaffold) has the bars, and [Scroll edge](widgets/scroll-edge) the
blur that keeps their text readable over the rows.

## Show thousands of rows

`GlassListSection` builds all of its rows, which is fine for a page of settings.
`GlassSliverListSection` builds the ones in view, from an `itemCount` and an `itemBuilder`. It is a
sliver, so it goes into a `CustomScrollView`.

*Recording: A library of 5,200 songs flies past under a navigation bar and a toolbar of glass, and back to the top.*

```dart
child: CustomScrollView(
  slivers: [
    SliverSafeArea(
      sliver: GlassSliverListSection(
        layout: GlassListLayout.plain,
        itemCount: 5200,
        itemBuilder: (context, i) => GlassListRow(
          leading: Cover(Photo.values[i % Photo.values.length]),
          title: Text(_title(i)),
          subtitle: Text(_artists[i % _artists.length]),
          onPressed: () {},
        ),
      ),
    ),
  ],
),
```

The whole demo: [`list/library.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/list/library.dart).

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

Rows may have any height. A jump far away, by the End key, the scroll indicator or your own `jumpTo`, builds
the rows it lands on and none on the way. Where they stand is an estimate from the rows seen so far, which
the list puts right on its way back to the first one. Rows of yours without a section scroll the same way in a
[`SliverJumpList`](motion/scroll#jump-across-thousands-of-rows).

A section out of view holds no row, only how long it is, where every sliver list of Flutter's keeps one built. A
mail box of 5,000 letters in sections by day costs the rows you see, however many days it has, as you flag a
letter with a `setState` around the list. A row out of view that has the keyboard's focus stays, as does one
that asks for it with an `AutomaticKeepAlive`. Look for no other by its `GlobalKey`: scroll to its section first.

In the plain layout the header of a sliver section pins: it stays right under the bar while its rows
scroll past, and the last row pushes it out. The header of a `GlassListSection` scrolls away with its
rows in every layout.

For letters along the edge to jump between sections, add a [section index](widgets/section-index).
For a refresh by pulling, see [Pull to refresh](widgets/refresh).

## Add and remove rows

Give a section `ids`, one for each row, and change the rows inside `withSpring`. The section finds
which rows came, went and moved, and animates them. The card and the sections below follow.

*Recording: An eye button hides the packed things of two bags. Their rows slide away and the cards shrink, and a second tap brings them back.*

```dart
void _toggleHiding() =>
    withSpring(Spring.smooth, () => setState(() => _hides = !_hides));

Widget _bag(String name, List<String> all) {
  final items = [
    for (final item in all)
      if (!_hides || !_packed.contains(item)) item,
  ];
  return GlassListSection(
    header: Text(name),
    ids: items,
    children: [for (final item in items) _item(item)],
  );
}
```

The whole demo: [`list/animate.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/list/animate.dart).

An id is any object that stays equal for the same row and that no other row has: a database key, or
the string itself. A change outside `withSpring` jumps to the new rows.

What comes or goes above the view leaves the rows you see where they are, under a finger and in a fling
too: the scroll offset takes the change. That holds for whole sections as well, where each has a `key` of
its own. At the top of the page the new rows show.

`rowAnimation` picks how a row comes and goes:

Values of `GlassListRowAnimation`:

- `automatic`: `GlassListRowAnimation`. `bottom` for a deleted row and `top` for an inserted one, as UIKit's `.automatic`; `fade` for both where a row would show through the one it goes under, on the glass of a sheet.
- `fade`: `GlassListRowAnimation`, by default `GlassListRowAnimation._(ListRowAnimationKind.fade)`. The row fades out, or in, where it stands.
- `right`: `GlassListRowAnimation`, by default `GlassListRowAnimation._(ListRowAnimationKind.right)`. The row slides off to the right edge, or in from it, and fades.
- `left`: `GlassListRowAnimation`, by default `GlassListRowAnimation._(ListRowAnimationKind.left)`. The row slides off to the left edge, or in from it, and fades.
- `top`: `GlassListRowAnimation`, by default `GlassListRowAnimation._(ListRowAnimationKind.top)`. A deleted row slides up one row with the rows below it, which cover it; an inserted one slides down from one row up.
- `bottom`: `GlassListRowAnimation`, by default `GlassListRowAnimation._(ListRowAnimationKind.bottom)`. A deleted row stays and the rows below slide up over it, or slides up under the row above where none is below it, as the last; an inserted one slides up from one row down.
- `middle`: `GlassListRowAnimation`, by default `GlassListRowAnimation._(ListRowAnimationKind.middle)`. The row moves half a row up and fades, or comes from half a row up and fades in.
- `none`: `GlassListRowAnimation`, by default `GlassListRowAnimation._(ListRowAnimationKind.none)`. The row goes or comes at once; the others still move.

For a way of your own, give two poses. `GlassListRowAnimation.pose` brings a row in from `insert` and sends
it into `remove`, and the rows around it make room as ever:

*Recording: The departures of a harbour come in from the side one after another. A tap on Next day sends them out and brings in others the same way.*

```dart
Widget _boats() => GlassListSection(
  ids: [for (final (time, _) in _days[_day]) time],
  rowAnimation: const GlassListRowAnimation.pose(
    insert: MotionPose(offsetFraction: Offset(0.5, 0), opacity: 0),
    remove: MotionPose(offsetFraction: Offset(-0.2, 0), opacity: 0),
    stagger: Duration(milliseconds: 70),
    appears: true,
  ),
  children: [
    for (final (time, port) in _days[_day])
      GlassListRow(title: Text(port), detail: Text(time)),
  ],
);
```

The whole demo: [`list/poses.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/list/poses.dart).

`stagger` is the time between two rows that come in together, and `appears` has the rows a list starts with
come in too. An offset across goes with the reading direction, and under Reduce Motion a row fades in its
place.

Rows move on their own critically damped spring with a response of 0.3 seconds, whichever spring you
hand to `withSpring`. That is measured on iOS, where a table has one speed. To have your own, give the
poses an `animation`: the rows, the card and the sections below all move on it. The change still needs
its `withSpring`, or it jumps:

```dart
const GlassListRowAnimation.pose(
  insert: MotionPose(offset: Offset(-90, 0), rotation: -0.1, opacity: 0),
  remove: MotionPose(offset: Offset(0, 60), rotation: 0.2, opacity: 0),
  animation: Spring(duration: 0.5, bounce: 0.3),
)
```

Rows of an
[outline](#open-and-close-rows) open and close a little quicker, at 0.25.

Leave `ids` out where rows never change. With them each row is a layer of its own, which the glass
over the list has to go through, while a short section without them paints as one picture.

## Open and close rows

An outline is a flat list of the rows that show now, plus a level for each. `outlineLevelOf` gives the
level: 0 at the top, one more for each step in, and null for a row that is not part of the outline.

*Recording: A field guide opens Owls to show two kinds, then closes and opens Birds with everything under it.*

```dart
void _toggle(String name) => withSpring(
  Spring.smooth,
  () => setState(() {
    if (!_open.remove(name)) _open.add(name);
  }),
);

Map<String, int> _outline(String name, int level) => {
  name: level,
  if (_open.contains(name))
    for (final child in _children[name] ?? const <String>[])
      ..._outline(child, level + 1),
};

@override
Widget build(BuildContext context) {
  final levels = {
    for (final root in ['Birds', 'Mosses', 'Lichens']) ..._outline(root, 0),
  };
  return GlassListSection(
    ids: levels.keys.toList(),
    outlineLevelOf: (id) => levels[id],
    children: [
      for (final name in levels.keys)
        GlassListRow(
          title: Text(name),
          expanded: _open.contains(name),
          accessories: [
            if (_children.containsKey(name))
              GlassListAccessory.outlineDisclosure(
                onPressed: () => _toggle(name),
              ),
          ],
        ),
    ],
  );
}
```

The whole demo: [`list/outline.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/list/outline.dart).

Your app keeps what is open and leaves the rows under a closed one out of `ids`. In `withSpring` they
slide out from under their parent and back. `expanded` turns the chevron of
`GlassListAccessory.outlineDisclosure`, a 44 point button that a screen reader reads as Expand or
Collapse with the row's title.

Each level moves the row further in, 10 points from the second level on. For a row outside an outline,
`indentationLevel` does the same.
A level of -1 is a row that heads its section, for a card that opens and closes as a whole. Give that
row `header: true` and it looks like a section header.

## Give every row a menu

`GlassListContextMenu` goes around the list, once. Holding a row that has an id opens the menu your
`menuBuilder` returns for it. The type you give it is the type of the ids.

*Recording: A finger holds a row of a list of places. The row lifts, the page dims, a glass menu opens under it, and Star puts a star on the row.*

```dart
child: GlassListContextMenu<String>(
  menuBuilder: (context, places) => [
    GlassMenuItem(
      title: 'Directions',
      icon: const Icon(CupertinoIcons.arrow_turn_up_right),
      onPressed: () {},
    ),
    GlassMenuItem(
      title: _starred.containsAll(places) ? 'Remove star' : 'Star',
      icon: const Icon(CupertinoIcons.star),
      onPressed: () => setState(() => _star(places)),
    ),
  ],
  onPrimaryAction: (places) => debugPrint('open ${places.single}'),
```

The whole demo: [`list/context_menu.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/list/context_menu.dart).

The held row lifts off the page with its piece of the card, over the dimmed list. The line under it
stays behind.

The builder of the menu gets a set, because in editing, and in a
[selection](widgets/list-editing#select-with-a-mouse-and-keys), the menu acts on every selected row when
the held one is among them. It runs for each row as the row builds, so keep it light. Return no entries and
nothing opens. `onPrimaryAction` runs when a row that has no `onPressed` of its own is tapped. [Context
menu](widgets/context-menu) has the entries.

## Put a list in a sheet

*Recording: A half sheet of glass shows facts about a trail over a photo. Dragged up it fills the screen and its list gets the grouped background.*

```dart
void _showTrail(BuildContext context) => showGlassSheet<void>(
  context: context,
  detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
  showDragHandle: true,
  builder: (context) => GlassListBackground(
    child: ListView(
```

The whole demo: [`list/in_sheet.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/list/in_sheet.dart).

In a sheet that floats, `GlassListBackground` is clear and the cards let the glass through. Both turn
solid as the sheet reaches the edges of the screen. One drag moves the sheet and then scrolls the list.

## Make it yours

As iOS draws it:

```dart
GlassListSection(
  header: const Text('Power'),
  children: [
    _device(
      CupertinoIcons.sun_max_fill,
      GlassColors.systemYellow,
      'Roof',
      '1.2 kW',
    ),
    GlassListRow(
      leading: const IconTile(
        icon: CupertinoIcons.car_detailed,
        color: GlassColors.systemGreen,
      ),
      title: const Text('Charge the car'),
      accessories: [
        GlassListAccessory.custom(
          GlassSwitch(
            value: _charging,
            semanticLabel: 'Charge the car',
            onChanged: (on) => setState(() => _charging = on),
          ),
        ),
      ],
      onPressed: () => setState(() => _charging = !_charging),
    ),
  ],
),
```

Style:

```dart
Widget build(BuildContext context) => GlassListSection(
  style: GlassListSection.styleFrom(
    backgroundColor: const Color(0xFF3B2418),
    overlayColor: const Color(0xFF5A3A28),
    separatorColor: const Color(0x33F6E3C5),
    foregroundColor: const Color(0xFFF6E3C5),
    secondaryColor: const Color(0xFFC9A57E),
    iconColor: const Color(0xFFE8893A),
    titleTextStyle: const TextStyle(fontWeight: FontWeight.w600),
    minRowHeight: 64,
    separatorEndIndent: 0,
  ),
  children: [
    GlassListRow(
      leading: const Icon(CupertinoIcons.drop_fill),
      title: const Text('Espresso'),
      subtitle: const Text('Double, 36 g out'),
      detail: const Text('2.80'),
      onPressed: () {},
    ),
    GlassListRow(
      leading: const Icon(CupertinoIcons.flame_fill),
      title: const Text('Cortado'),
      subtitle: const Text('With oat milk'),
      detail: const Text('3.40'),
      onPressed: () {},
    ),
    GlassListRow(
      leading: const Icon(CupertinoIcons.snow),
      title: const Text('Cold brew'),
      subtitle: const Text('Steeped overnight'),
      detail: const Text('4.10'),
      onPressed: () {},
    ),
  ],
);
```

Your parts:

```dart
Widget build(BuildContext context) => GlassListSection(
  showsSeparators: false,
  style: GlassListSection.styleFrom(
    builder: (context, details) => Stack(
      children: [
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            child: GlassHighlightPaint(
              statesListenable: details.statesListenable,
              pressed: details.highlight,
              pressColor: const Color(0x555B4BD6),
              shape: const LiquidRoundedSuperellipse(radius: 20),
              inside: true,
              child: const SizedBox.expand(),
            ),
          ),
        ),
        details.content,
      ],
    ),
  ),
  children: [
    for (final (icon, name, count) in _boxes)
      GlassListRow(
        leading: Icon(icon),
        title: Text(name),
        detail: Text(count),
        isSelected: _shown == name,
        onPressed: () => setState(() => _shown = name),
      ),
  ],
);
```

Raw:

```dart
class const Departure({
  required final String time,
  required final String place,
  required final String track,
  required final VoidCallback onPressed,
  super.key,
}) extends StatelessWidget {
  static const _board = Color(0xFF15130F);
  static const _amber = Color(0xFFFFC53D);

  @override
  Widget build(BuildContext context) => RawGlassListRow(
    onPressed: onPressed,
    builder: (context, details) => ValueListenableBuilder(
      valueListenable: details.highlight,
      builder: (context, lit, _) => ColoredBox(
        color: Color.lerp(_board, _amber, lit)!,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: DefaultTextStyle.merge(
            style: TextStyle(
              color: Color.lerp(_amber, _board, lit),
              fontSize: 24,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            child: Row(
              children: [
                SizedBox(width: 88, child: Text(time)),
                Expanded(child: Text(place)),
                Text(track),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
```

`GlassListSection.styleFrom` builds a `GlassListStyle` from plain colors, and has a second one for the
parts that dim when a row is disabled. Without it a text keeps its color there. A row takes its own `style` first, then its section's, then
the theme's:

```dart
GlassScope(
  theme: GlassThemeData(
    styles: [GlassListSection.styleFrom(iconColor: brand, minRowHeight: 48)],
  ),
  child: app,
)
```

Colors inside the text styles are ignored: `foregroundColor` and `secondaryColor` have them, for every
state.

Fields of `GlassListStyle`:

- `backgroundColor`: `WidgetStateProperty<Color?>?`. The fill of a section's card; `GlassColors.secondarySystemGroupedBackground` by default, and a shade of the sidebar's tint in the tinted primary column of a `GlassSplitView`.
- `overlayColor`: `WidgetStateProperty<Color?>?`. The fill of a pressed row and of a selected one; `GlassColors.systemGray4`, the grouped cell's highlighted color, by default.
- `separatorColor`: `WidgetStateProperty<Color?>?`. The separators between rows; `GlassColors.separator` by default.
- `foregroundColor`: `WidgetStateProperty<Color?>?`. A row's title; the label of `GlassTheme.colorsOf` by default, and its tertiary label on a disabled row.
- `secondaryColor`: `WidgetStateProperty<Color?>?`. A row's subtitle, detail and `GlassListAccessory.label`, and a section's header and footer; the secondary label of `GlassTheme.colorsOf` by default, and its quaternary label on a disabled row.
- `iconColor`: `WidgetStateProperty<Color?>?`. A row's leading symbol, checkmark and info button; the theme's primary color, else `GlassColors.systemBlue`, by default.
- `destructiveColor`: `Color?`. The title and the symbol of a destructive row; the destructive color of `GlassTheme.colorsOf`, systemRed, by default. A disabled one takes the colors of any disabled row.
- `disclosureColor`: `WidgetStateProperty<Color?>?`. The disclosure chevron; the tertiary label of `GlassTheme.colorsOf` by default.
- `focusColor`: `Color?`. The ring inside a row, and around an info button, focused from the keyboard; null derives it from systemBlue as Flutter's Cupertino controls do, and a transparent color shows no focus, neither the ring nor the tint a focused row fills with.
- `hoverColor`: `Color?`. What a mouse over a row or an info button fills under it; null for `overlayColor` at half strength, and a transparent color shows none.
- `titleTextStyle`: `TextStyle?`. A row's title, over the theme's body style, 17 point regular text.
- `subtitleTextStyle`: `TextStyle?`. The line under a row's title, over the theme's subheadline style, 15 point regular text.
- `detailTextStyle`: `TextStyle?`. A row's detail value and its `GlassListAccessory.label`, over the theme's body style, 17 point regular text.
- `headerTextStyle`: `TextStyle?`. A section's header label, over the theme's headline style, 17 point semibold text.
- `footerTextStyle`: `TextStyle?`. A section's footer label, over the theme's footnote style, 13 point regular text.
- `minRowHeight`: `double?`. The least height of a row, in points; 53 by default, the least height UIKit gives an inset grouped table's row, with its text centered in it.
- `contentPadding`: `EdgeInsetsGeometry?`. The space around a row's content, as UIKit's `directionalLayoutMargins` and SwiftUI's `listRowInsets` set it, like `ListTile.contentPadding`: its start moves the leading symbol or the text in, its top and bottom stand above and below the text, and its end ends the text of a row without an accessory, which keeps its own end.
- `separatorIndent`: `double?`. How far a row's separator starts from the card's leading edge, as UIKit's `separatorInset` and `Divider.indent` set it; by default where the row's text starts, and at least 20 points in.
- `separatorEndIndent`: `double?`. How far a row's separator ends from the card's trailing edge, as `Divider.endIndent`; by default the text's inset of the section's layout.
- `sectionMargin`: `double?`. How far an inset grouped section's card stands in from the list's sides, past the safe area, as SwiftUI's `listSectionMargins(.horizontal, _:)` sets it; by default 16 (`GlassListSection.margin`).
- `sectionSpacing`: `double?`. The space between the cards of two grouped sections where no header or footer stands between them, as SwiftUI's `listSectionSpacing(_:)` sets it; by default 35, of which 17.67 stands above a card without a header and 17.33 below one without a footer, the split this keeps.
- `builder`: `GlassListRowBodyBuilder?`. Builds a row's body around the row as the list lays it out: its fill and its press. Null draws `GlassListRowBodyDetails`' default, `GlassListRowBody`.

### Draw the row yourself

`GlassListStyle.builder` is a `GlassListRowBodyBuilder`. It replaces what a row draws behind its
content, which is the fill of a press, a selection or a pointer and the focus ring, and gets a
`GlassListRowBodyDetails`:

Fields of `GlassListRowBodyDetails`:

- `states`: `Set<WidgetState>`. The row's states now.
- `statesListenable`: `ValueListenable<Set<WidgetState>>`. The row's states, to repaint on without a rebuild.
- `highlight`: `ValueListenable<double>`. How far the row's highlight shows, 0 to 1, a press's or a selection's, moving on its own clock.
- `pressed`: `ValueListenable<double>`. How far a press alone shows, 0 to 1: `highlight` without what the row shows as the selected one, which shows no press.
- `highlights`: `bool`. Whether a press highlights the row: it presses, it is selected, or it selects in editing. A row that does not highlight shows `content` as it is.
- `onCard`: `bool`. Whether the row stands on a section's card.
- `style`: `GlassListStyle`. The row's style, resolved over its section's, the theme's and the defaults.
- `content`: `Widget`. The row as the list lays it out.

`content` is the laid out row with its texts, accessories and separator, so a builder can put something
behind it, as the mailboxes do. A `GlassListRowBody` with the same details is the stock body, for the
rows that keep it or to stand on a color of your own.

`GlassListRowMark` has the marks of the accessories without their behavior, for a row you lay out
yourself: `GlassListRowMark.chevron`, `GlassListRowMark.checkmark`, `GlassListRowMark.info`,
`GlassListRowMark.outlineDisclosure`, `GlassListRowMark.delete`, `GlassListRowMark.insert`,
`GlassListRowMark.multiselect` and `GlassListRowMark.reorder`. They take no touch.

### Start from the behavior

`RawGlassListRow` has the touch, the keys, the wait before the fill and its fade, and draws nothing.
Its `GlassListRowBuilder` gets a `GlassListRowDetails`:

Fields of `GlassListRowDetails`:

- `states`: `Set<WidgetState>`. The states the part is in.
- `highlight`: `ValueListenable<double>`. How strongly the row shows highlighted, 0 to 1, with the measured timing of `ListRowHighlightMotion`: a builder hands it to what paints the row's fill (`GlassHighlightPaint.pressed`), which follows it without a build.
- `pressed`: `ValueListenable<double>`. How strongly the row shows a touch, 0 to 1: `highlight` without what the row shows as a highlighted one (`RawGlassListRow.isHighlighted`), for a look that answers a finger in another way than it marks a selection, as the rows of a sidebar do.
- `statesListenable`: `ValueListenable<Set<WidgetState>>`. The part's states as they change: a builder hands it to the highlight of the part, which then draws the focus ring and the hover response.

`highlight` changes every frame of a fade and does not run the builder, so listen to it, as the
departures do. `pressed` is the same for a touch alone, without the selection. `infoBuilder` adds a second target inside the row, for an info button of your own.

`RawGlassList` is the list below the sections: rows by id that come, go and move, without a card. Its
`planner` says how, and takes any [`LayoutPlanner`](motion/layout#choose-how-children-come-and-go). It
is a sliver too, and [the editing page](widgets/list-editing) builds one.

## Accessibility

- **Screen reader.** A row reads as one button with its texts. A row that `isSelected` and one with a
  checkmark read as selected. Section headers read as headings. An info button and an outline's chevron
  read with the row's title, as "More info, Fern", or what you give as their `semanticLabel`.
- **Keys.** Tab goes from row to row and to each info button, and Space or Enter presses. The focused
  row shows a ring inside its edges and a light fill of the tint. A list to
  [select in](widgets/list-editing#select-with-a-mouse-and-keys) is one stop, with the arrows inside.
- **Mouse.** A row that takes a tap fills with half of its pressed color under the pointer, and a row of a
  sidebar with half of its selected one.
- **Text size.** Rows grow with the text. At the accessibility sizes a detail stands under its title.
- **Right to left.** Leading icons, accessories, chevrons and indents all change sides.

## Test it

`apple_liquid_glass_test` finds a row by its id or its title:

```dart
testWidgets('the stove opens', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: CabinPage()));
  await tester.tap(find.glassListRow('Stove'));
  await tester.settleMotion();
  expect(find.byType(StovePage), findsOneWidget);
});
```

`toggleGlassOutlineRow` opens a row of an outline, and `tapGlassRowDetail` presses an info button.

## Reference

### GlassListSection

Parameters of `GlassListSection`:

- `children`: `List<Widget>`, required. The rows on the card.
- `ids`: `List<Object>?`. The identity of each row, in the order of `children`, which lets the rows animate as they come, go and move, and reorder (see `GlassSliverListSection.ids`); null for rows known by their place.
- `rowAnimation`: `GlassListRowAnimation`, by default `GlassListRowAnimation.automatic`. How rows animate as they come, go and move, with `ids`.
- `outlineLevelOf`: `int? Function(Object id)?`. The outline level of the row of an id, with `ids`; see `GlassSliverListSection.outlineLevelOf`.
- `onReorderItem`: `void Function(int fromIndex, int toIndex)?`. Called when the user drags a row from `fromIndex` to `toIndex`; the rows need `ids`.
- `drag`: `GlassListDrag<Object>?`. Lets the rows be picked up and dropped, here and in other sections; the rows need `ids`.
- `header`: `Widget?`. The label above the card, usually a [`Text`](https://api.flutter.dev/flutter/widgets/Text-class.html): 17 points semibold in the secondary color unless it sets its own style.
- `footer`: `Widget?`. The label below the card, usually a [`Text`](https://api.flutter.dev/flutter/widgets/Text-class.html): 13 points in the secondary color unless it sets its own style.
- `showsSeparators`: `bool?`. Whether the rows draw the separators between them (UIKit `showsSeparators`, SwiftUI `listRowSeparator`); a row can say otherwise for itself (`GlassListRow.showsSeparator`). Null for the rule of the `layout`: they do in all but `GlassListLayout.sidebar`.
- `layout`: `GlassListLayout`, by default `GlassListLayout.insetGrouped`. How the section lays out its card and rows.
- `style`: `GlassListStyle?`. The look of the section and its rows, over the theme's.

### GlassSliverListSection

It has the header, the footer, the layout and the rest of `GlassListSection`, and builds its rows:

Parameters of `GlassSliverListSection`:

- `itemBuilder`: `IndexedWidgetBuilder`, required. Builds the row at an index, usually a `GlassListRow`.
- `itemCount`: `int`, required. The number of rows.
- `ids`: `List<Object>?`. What identifies each row across changes of the rows, or null to identify them by position, which animates nothing.

### GlassListRow

Parameters of `GlassListRow`:

- `title`: `Widget?`. The primary text, usually a [`Text`](https://api.flutter.dev/flutter/widgets/Text-class.html), or a text field where the row shows a `detail`, a `subtitle` or `accessories` with it.
- `subtitle`: `Widget?`. The secondary line below `title`.
- `detail`: `Widget?`. The value in the secondary color: at the trailing edge, or under the text when the two do not fit side by side, each text on one line.
- `leading`: `Widget?`. The symbol or image before the text, usually an [`Icon`](https://api.flutter.dev/flutter/widgets/Icon-class.html); 22 points in the icon color unless it sets its own.
- `accessories`: `List<GlassListAccessory>`, by default `const []`. The row's accessories: its trailing glyphs and the app's own widgets in the order it lists them, and the edit controls it shows while its list edits. A row in a list that reorders shows the reorder grip, and a row with an `id` in a list that edits and selects the selection circle, unless it lists that accessory itself; at most one info button or outline chevron, and not a delete and an insert control together.
- `child`: `Widget?`. Content that fills the text area instead of `title` and `subtitle`.
- `onPressed`: `VoidCallback?`. Called when the row is pressed; null, with `onLongPress` null too, makes the row inert.
- `onLongPress`: `VoidCallback?`. Called when a finger holds the row for 0.5 s, as a `UILongPressGestureRecognizer` on a cell sees it.
- `enabled`: `bool`, by default `true`. Whether the row takes presses.
- `destructive`: `bool`, by default `false`. Whether the row does what cannot be undone, such as signing out or deleting an account: its title and symbol take `GlassListStyle.destructiveColor`, as those of a `GlassMenuItem` do (SwiftUI: a `Button` with the `.destructive` role in a `List`).
- `isSelected`: `bool`, by default `false`. Whether the row is the selected one, such as the page a sidebar shows now (UIKit `isSelected` in a table that keeps its selection): it keeps its overlay fill until this turns false.
- `showsSeparator`: `bool?`. Whether a separator stands below the row, or null for its section's choice (`GlassListSection.showsSeparators`); the last row of a section has none, but in a plain section without a footer.
- `style`: `GlassListStyle?`. The look, over the section's and the theme's.
- `statesController`: `WidgetStatesController?`. Where the row writes its states, or null for its own.
- `focusNode`: `FocusNode?`. The row's focus node, or null for its own.
- `autofocus`: `bool`, by default `false`. Whether the row takes focus when it first appears.
- `id`: `Object?`. What identifies the row in a `GlassListEditing.selection` and to a `GlassListContextMenu`; null for the id the row has in its section's `ids`, which an id given here must equal. In editing that selects, a row with an id shows a ring at its leading side, filled with a check while selected, and a tap on the row selects or deselects it.
- `expanded`: `bool`, by default `false`. Whether an outline row shows its children: its `GlassListAccessory.outlineDisclosure` chevron points down, turning there and back on the critically damped 0.25 s spring of UIKit's collection view lists.
- `indentationLevel`: `int?`. How deep in an outline the row stands: each level moves its content and separator 10 points in, and an indented row's content inset drops from 20 to 16 points, as UIKit's `indentationLevel` does. The edit control keeps its place at every level; whether UIKit's moves with them is not measured.
- `header`: `bool`, by default `false`. Whether the row heads its section, as the first item of a UIKit list whose `headerMode` is `.firstItemInSection` does, usually with a `GlassListAccessory.outlineDisclosure` over the rows it holds: at least 40.33 points tall, its title 17 point semibold in the secondary color 10 points from its top and bottom.

### GlassSwitchRow

Parameters of `GlassSwitchRow`:

- `title`: `Widget`, required. What the switch turns on, usually a [`Text`](https://api.flutter.dev/flutter/widgets/Text-class.html).
- `value`: `bool`, required. Whether the switch is on.
- `onChanged`: `ValueChanged<bool>?`, required. Called with the new value when the user turns the switch; null disables the row.
- `subtitle`: `Widget?`. A second line below `title`, or null for none.
- `leading`: `Widget?`. A symbol before the title, or null for none.
- `showsSeparator`: `bool?`. Whether the row draws its separator, or null for its section's rule.
- `style`: `GlassListStyle?`. The row's look over its section's; the switch takes the theme's.
- `statesController`: `WidgetStatesController?`. Where the switch writes its states, or null for its own.
- `focusNode`: `FocusNode?`. The switch's focus node, or null for its own.
- `autofocus`: `bool`, by default `false`. Whether the switch takes focus when it first appears.

### GlassTextFieldRow

Parameters of `GlassTextFieldRow`:

- `field`: `Widget`, required. The text field, usually a `GlassTextField`.
- `leading`: `Widget?`. A symbol before the field.
- `showsSeparator`: `bool?`. Whether the row draws its separator, or null for its section's rule.
- `style`: `GlassListStyle?`. The row's look over its section's.

### GlassListContextMenu

Parameters of `GlassListContextMenu`:

- `menuBuilder`: `List<GlassMenuEntry> Function(BuildContext context, Set<T> ids)`, required. The entries of the menu over the ids of the rows a held row acts on.
- `child`: `Widget`, required. The rows, usually in one or more list sections.
- `onPrimaryAction`: `ValueChanged<Set<T>>?`. Called with a tapped row's id, out of editing, for a row without an `onPressed` of its own; null for rows a tap leaves alone.
- `style`: `GlassMenuStyle?`. The look of the rows' menus, over the theme's.

### RawGlassListRow

Parameters of `RawGlassListRow`:

- `builder`: `GlassListRowBuilder`, required. Builds the row's look.
- `onPressed`: `VoidCallback?`. Called when the row is pressed; null, with `onLongPress` null too, makes the row inert.
- `onLongPress`: `VoidCallback?`. Called when a finger holds the row for 0.5 s without moving more than 10 points.
- `enabled`: `bool`, by default `true`. Whether the row and its info button take presses.
- `isSelected`: `bool`, by default `false`. Whether a screen reader reads the row as selected, as a row with a checkmark is.
- `isHighlighted`: `bool`, by default `false`. Whether the row stays highlighted, as UIKit draws the selected row of a table that keeps its selection (`isSelected`, a sidebar's current row): the highlight shows at once and stays, and fades out over 0.5 s when this turns false, as after a tap, or goes at once while the keyboard is in use.
- `isFocused`: `bool?`. Whether the row reads as focused ([`WidgetState.focused`](https://api.flutter.dev/flutter/widgets/WidgetState.html#focused)), for a row whose keys are its list's, as those below a `GlassListSelection` are: a screen reader reads the row as this turns true. Null for the row's own focus while the keyboard is in use.
- `infoBuilder`: `GlassListRowBuilder?`. Builds the info button's look inside its target, or null for a row without one.
- `onInfoPressed`: `VoidCallback?`. Called when the info button is pressed (UIKit `accessoryButtonTappedForRowWith`); null leaves it inert.
- `infoCenterInset`: `double`, by default `0`. How far the center of the info button lies from the row's end edge.
- `infoSemanticLabel`: `String?`. What accessibility reads for the info button; the localized `GlassLocalizations.moreInfoLabel` when null.
- `infoStatesController`: `WidgetStatesController?`. Where the info button publishes its states, or null for its own.
- `infoFocusNode`: `FocusNode?`. The info button's focus node, or null for its own.
- `statesController`: `WidgetStatesController?`. Where the row publishes its states, or null for its own.
- `focusNode`: `FocusNode?`. The row's focus node, or null for its own.
- `autofocus`: `bool`, by default `false`. Whether the row takes focus when it first appears.

- GlassListAccessory: One accessory of a `GlassListRow`, in its `GlassListRow.accessories`.
- GlassListAccessoryDisplay: When a `GlassListAccessory` shows.
- GlassListBackground: The page behind an inset grouped list.
- GlassListContextMenu: Context menus over the list rows below it by their ids, as SwiftUI's context menus over a list's selection.
- GlassListDrag: Lets the rows of a list be picked up and dropped into it and into the other lists that take a `T`, by a hold, by a mouse, by the keyboard and by a screen reader: the `RawGlassList.drag` of a list, the `drag` of a `GlassListSection` and of a `GlassSliverListSection`.
- GlassListEditing: Puts the list rows below it into editing, as UIKit's `isEditing` on a table and SwiftUI's `editMode` do.
- GlassListEditingDetails: What a `GlassListEditing` tells the rows below it: whether they are in editing, and which of them are selected, by id.
- GlassListLayout: How a list section lays out its rows, as UIKit's table styles do.
- GlassListRow: A row of an inset grouped list: a title with an optional subtitle, symbol, value, control and accessory.
- GlassListRowAnimation: How a list row that is deleted leaves, and one that is inserted arrives, while the rows around them make room: one of iOS's ways, or poses of the app's own (`GlassListRowAnimation.pose`).
- GlassListRowBody: A glass list row's default body, the part of its look a `GlassListStyle.builder` may keep: the row's content under its focus ring and fill, hover wash and press, the press in the style's overlay color, or the content dimmed where the style has none for it, as in `GlassListLayout.sidebar`. Focused from the keyboard, the row fills with its tint at 0.12 under the ring, as a UIKit list cell does; the ring and the fills follow the corners the card gives the row.
- GlassListRowBodyBuilder: Builds a glass list row's body from its `GlassListRowBodyDetails`: `GlassListStyle.builder`.
- GlassListRowBodyDetails: What a `GlassListRowBodyBuilder` builds a row's body from: the row's states, its press, its resolved style and its `content`, the row as the list lays it out for those states (its text, accessories, edit controls and separator).
- GlassListRowBuilder: Builds a part of a glass list row from `details`; it runs when the part builds, such as when its states change, never on a frame of the highlight.
- GlassListRowDetails: What a `GlassListRowBuilder` builds a part of a list row from.
- GlassListRowMark: A mark of a glass list row, a part of its look a raw list row's builder may keep, drawn by the painter the row draws it with: the disclosure chevron, the checkmark or the info button's glyph in `color`, in the box the row gives it at the text size around it (the chevron and the checkmark grow with the text, the info glyph keeps its 25.67 points); the outline chevron in its 44 point button; the edit controls in their 25.67 point box; the reorder grip.
- GlassListSection: One section of an inset grouped list, as iOS 27 settings screens draw it: a header, rows on one rounded card, and a footer.
- GlassListSelection: Selects the list rows below it as a list on a desktop does: by click, by the arrow keys and by typing, one or many.
- GlassListSelectionController: The selected rows of a list, by id, as SwiftUI's `List(selection:)` binding holds them: those checked in a `GlassListEditing`, or the ones a `GlassListSelection` highlights.
- GlassListStyle: The look of an inset grouped list, like Flutter's `ButtonStyle`.
- GlassSliverListSection: A `GlassListSection` as a sliver that builds its rows lazily, for a long list in a [`CustomScrollView`](https://api.flutter.dev/flutter/widgets/CustomScrollView-class.html).
- GlassSwitchRow: A row of an inset grouped list that turns something on and off.
- GlassTextFieldRow: A row of an inset grouped list that holds a text field, as a settings form lays one out.
- RawGlassList: The rows of a list by id in a sliver: a change of `ids` inside `withSpring` slides the rows that stay to their new places, fades new rows in and gone rows out where they were, and moves reordered rows; outside one it jumps.
- RawGlassListRow: A row of a list with the behavior of an iOS 27 table cell and no look of its own: `builder` decides how the row looks and `infoBuilder` how its info button looks.
- RawGlassReorderHandle: What drags its row of a `RawGlassList` that reorders: a touch on it lifts the row at once and moves it with the finger, held against the scroll around the list.
