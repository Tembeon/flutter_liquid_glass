---
title: List
words: ListTile, ListView, CupertinoListTile, CupertinoListSection, ExpansionTile, settings list, group by date, sections, accordion, expandable list
---

# List

Sections of rows on rounded cards, in full width or plain, from a settings page to a library of thousands of rows.

*Recording: A page of settings for a cabin scrolls up, its photo and rows passing under the glass bar. A tap turns on a switch, a tap on its row turns it off, and the page scrolls back.*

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
- `detail` is a value at the trailing side. When it doesn't fit beside the title it moves under it,
  and at the accessibility text sizes it always stands there.
- `leading` is an icon or a picture. Icons take the theme's tint. Beside one the text starts 60 points
  from the card's edge, and further in for a wider picture. The separator starts where the text does.
- `child` replaces the title and the subtitle with a widget of your own. `detail` and the accessories
  stay beside it.

At the default text size a row is at least 53 points tall. The last row of a card has no separator.
Set `showsSeparator` to false to take it from another row, or `showsSeparators` on the section to take
it from all of them.

A section takes any widget as a row: the photo at the top of the cabin page is an `Image`, cut by
the card's corners. Only a `GlassListRow`, a `GlassSwitchRow` or a `GlassTextFieldRow` draws a separator.

## Show what a row does

`accessories` stand at the trailing end, in the order you list them.

*Recording: Five rows of a trip: a value with a chevron, a checkmark, an info button beside a chevron, a switch, and a pop-up button.*

- `GlassListAccessory.disclosureIndicator` for a row that opens another page.
- `GlassListAccessory.checkmark` for the row that is chosen.
- `GlassListAccessory.detail` for an info button that does something else than the row.
- `GlassListAccessory.outlineDisclosure` for a row that opens and closes the rows under it.
- `GlassListAccessory.custom` for a widget of your own: a switch, a badge, a menu.
- `GlassListAccessory.delete`, `GlassListAccessory.insert`, `GlassListAccessory.reorder` and
  `GlassListAccessory.multiselect` for a list that is being edited, see [Editing, moving and
  selecting rows](widgets/list-editing).

The first two are marks: they take no touch, and the row's `onPressed` does the work. The info button
has an `onPressed` of its own, a 44 point target and its own place in the Tab order.

A row shows one info button or one outline chevron, and your own accessories stand before it.
Accessories take their room first. The title keeps at least its longest word, up to half the row, and
a custom accessory narrows to leave it that.

`displayed` says when an accessory shows, and `hidden` takes one out while it stays in the list:

## Let a row answer a tap

A row with an `onPressed` fills while a finger holds it. In a scroll view the fill waits 0.15
seconds, so a finger that starts to scroll lights nothing. Once the finger lifts, the fill fades over
half a second.

- `onLongPress` runs after half a second with the finger still, and the tap then does not. A row with
  no `onPressed` beside it does not fill. For a menu, use [a context menu](#give-every-row-a-menu)
  instead.
- `selected` keeps the fill, for the row whose content the page shows beside the list. For several rows, the
  arrow keys and Shift, let a [selection](widgets/list-editing#select-with-a-mouse-and-keys) keep it.
- `destructive` turns the title and the icon red, for a row that signs out or deletes. It asks nobody: show
  [an alert](widgets/alert) from its `onPressed`.
- `enabled: false` dims the texts and the icon and stops the row. Accessories keep their look, so
  disable a switch in the row yourself.

A row with no callback is plain content. It takes no touch and does not dim.

## Put fields and controls in rows

*Recording: A form of three rows: a name field, a field with an icon, and a row with a stepper.*

`GlassTextFieldRow` lines a [text field](widgets/text-field) up with the titles of the rows around
it. Its `field` is a whole `GlassTextField`, so the keyboard, the clear button and the validation are
the field's. `GlassSwitchRow` is a title with [a switch](widgets/switch#put-it-in-a-list) that it names.
Sliders, steppers and pop-up buttons go into a `GlassListRow` as a custom accessory.

When the control has one obvious action, do the same in the row's `onPressed`. The whole row is then
a target, as "Charge the car" is on the cabin page.

## Choose a layout

*Recording: A segmented control in the bar switches a list of runs from rounded cards to full width groups and to a plain list.*

A plain list stands on `GlassColors.systemBackground`, which is the default of `GlassPageScaffold`.
Its headers stand closer to their rows, and sections without a header or footer run on as one list.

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

Rows may have any height. A jump far away, by the End key, the scroll indicator or your own `jumpTo`, builds
the rows it lands on and none on the way. Where they stand is an estimate from the rows seen so far, which
the list puts right on its way back to the first one. Rows of yours without a section scroll the same way in a
[`SliverJumpList`](motion/scroll#jump-across-thousands-of-rows).

In the plain layout the header of a sliver section pins: it stays right under the bar while its rows
scroll past, and the last row pushes it out. The header of a `GlassListSection` scrolls away with its
rows in every layout.

**A pinned header under a navigation bar** The bar's edge effect grows by the height of the pinned header, and today it lies over the header as
  well as the rows, so the header's text all but fades away. For headers that stay readable, leave
  `header` out and put the section into a [`GlassPinnedSection`](widgets/page-scaffold#pin-section-headers),
  with a header that paints the page's color behind its text and a soft edge at the top.

For letters along the edge to jump between sections, add a [section index](widgets/section-index).
For a refresh by pulling, see [Pull to refresh](widgets/refresh).

## Add and remove rows

Give a section `ids`, one for each row, and change the rows inside `withSpring`. The section finds
which rows came, went and moved, and animates them. The card and the sections below follow.

*Recording: An eye button hides the packed things of two bags. Their rows slide away and the cards shrink, and a second tap brings them back.*

An id is any object that stays equal for the same row and that no other row has: a database key, or
the string itself. A change outside `withSpring` jumps to the new rows.

`rowAnimation` picks how a row comes and goes:

For a way of your own, give two poses. `GlassListRowAnimation.pose` brings a row in from `insert` and sends
it into `remove`, and the rows around it make room as ever:

*Recording: The departures of a harbour come in from the side one after another. A tap on Next day sends them out and brings in others the same way.*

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

Your app keeps what is open and leaves the rows under a closed one out of `ids`. In `withSpring` they
slide out from under their parent and back. `expanded` turns the chevron of
`GlassListAccessory.outlineDisclosure`, a 44 point button that a screen reader reads as Expand or
Collapse.

Each level moves the row further in, 10 points from the second level on. For a row outside an outline,
`indentationLevel` does the same.
A level of -1 is a row that heads its section, for a card that opens and closes as a whole. Give that
row `header: true` and it looks like a section header.

## Give every row a menu

`GlassListContextMenu` goes around the list, once. Holding a row that has an id opens the menu your
`menuBuilder` returns for it. The type you give it is the type of the ids.

*Recording: A finger holds a row of a list of places. The row lifts, the page dims, a glass menu opens under it, and Star puts a star on the row.*

The held row lifts off the page as a copy. Today that copy leaves the card behind and is plain text
over a dimmed list, unless the row draws the card's color itself. The `_style` above does that for its
section: its `builder` puts the color under the stock row.

The builder of the menu gets a set, because in editing, and in a
[selection](widgets/list-editing#select-with-a-mouse-and-keys), the menu acts on every selected row when
the held one is among them. It runs for each row as the row builds, so keep it light. Return no entries and
nothing opens. `onPrimaryAction` runs when a row that has no `onPressed` of its own is tapped. [Context
menu](widgets/context-menu) has the entries.

## Put a list in a sheet

*Recording: A half sheet of glass shows facts about a trail over a photo. Dragged up it fills the screen and its list gets the grouped background.*

In a sheet that floats, `GlassListBackground` is clear and the cards let the glass through. Both turn
solid as the sheet reaches the edges of the screen. Give the scroll view
`GlassSheet.scrollControllerOf`, so that one drag scrolls the list and then moves the sheet.

## Make it yours

`GlassListSection.styleFrom` builds a `GlassListStyle` from plain colors, and has a second one for the
parts that dim when a row is disabled. A row takes its own `style` first, then its section's, then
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

### Draw the row yourself

`GlassListStyle.builder` is a `GlassListRowBodyBuilder`. It replaces what a row draws behind its
content, which is the fill of a press, a selection or a pointer and the focus ring, and gets a
`GlassListRowBodyDetails`:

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

`highlight` changes every frame of a fade and does not run the builder, so listen to it, as the
departures do. `infoBuilder` adds a second target inside the row, for an info button of your own.

`RawGlassList` is the list below the sections: rows by id that come, go and move, without a card. Its
`planner` says how, and takes any [`LayoutPlanner`](motion/layout#choose-how-children-come-and-go). It
is a sliver too, and [the editing page](widgets/list-editing) builds one.

## Accessibility

- **Screen reader.** A row reads as one button with its texts. A `selected` row and one with a
  checkmark read as selected. Section headers read as headings.
- **Keys.** Tab goes from row to row and to each info button, and Space or Enter presses. The focused
  row shows a ring inside its edges and a light fill of the tint. A list to
  [select in](widgets/list-editing#select-with-a-mouse-and-keys) is one stop, with the arrows inside.
- **Mouse.** A row that takes a tap fills with half of its pressed color under the pointer.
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

### GlassSliverListSection

It has the header, the footer, the layout and the rest of `GlassListSection`, and builds its rows:

### GlassListRow

### GlassSwitchRow

### GlassTextFieldRow

### GlassListContextMenu

### RawGlassListRow
