---
title: Bars of your own
words: bottomNavigationBar, persistentFooterButtons, chat input, message composer, keyboard toolbar, filter bar, inputView, emoji panel
names: GlassKeyboardBar, GlassSafeAreaBar
---

# Bars of your own

Puts a row of your own under a navigation bar, above a toolbar or on the keyboard. The content keeps clear of it and scrolls under it like under the page's own bars.

*Recording: A page of trips with a large title and a segmented control under it. As the photos scroll up the title folds away, the control rides up with the bar, and the photos blur under both.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class const TripsPage({super.key}) extends StatefulWidget {
  @override
  State<TripsPage> createState() => _TripsPageState();
}

class _TripsPageState() extends State<TripsPage> {
  static const _trips = {
    'Ahead': [
      (Photo.dunes, 'Merzouga', '4 to 9 May'),
      (Photo.coast, 'Lofoten', '12 to 20 June'),
      (Photo.alpine, 'Dolomites', 'September'),
      (Photo.aurora, 'Abisko', 'February'),
    ],
    'Behind': [
      (Photo.city, 'Lisbon', 'October'),
      (Photo.bloom, 'Kyoto', 'April'),
      (Photo.alpine, 'Chamonix', 'January'),
    ],
  };

  var _shown = 'Ahead';

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: const GlassNavigationBar(largeTitle: Text('Trips')),
    child: GlassSafeAreaBar(
      edge: AxisDirection.up,
      bar: SafeArea(
        top: false,
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: GlassSegmentedControl(
            segments: [
              for (final name in _trips.keys)
                GlassSegment(value: name, label: Text(name)),
            ],
            value: _shown,
            onChanged: (name) => setState(() => _shown = name),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        bottom: false,
        child: ListView(
          children: [
            for (final (photo, place, dates) in _trips[_shown]!)
              TripCard(photo: photo, place: place, dates: dates),
          ],
        ),
      ),
    ),
  );
}

class const TripCard({
  required final Photo photo,
  required final String place,
  required final String dates,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        ClipRSuperellipse(
          borderRadius: BorderRadius.circular(22),
          child: Image(
            image: photo.image,
            height: 170,
            width: double.infinity,
            fit: BoxFit.cover,
          ),
        ),
        GlassDefaultTextStyle(
          role: GlassTextRole.headline,
          child: Text(place),
        ),
        GlassDefaultTextStyle(
          role: GlassTextRole.subheadline,
          child: Text(dates),
        ),
      ],
    ),
  );
}
```

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

## Use it

`GlassSafeAreaBar` goes between the page and its scroll view:

- `edge` is `AxisDirection.up` for a bar under the navigation bar, `AxisDirection.down` for one above
  the toolbar, the tab bar or the home indicator.
- `bar` is any widget. It gets the full width of the content and is as tall as it lays out. A `Column` in it takes
  all of the page unless its `mainAxisSize` is `MainAxisSize.min`.
- `child` is the content, usually a list.

Leave the bar without a background. The [scroll edge effect](widgets/scroll-edge) lies under it and
keeps it readable: under a navigation bar the hard film grows down to your bar's far edge, and
anywhere else your bar gets a soft one.

## What the page does for you

- **The content starts below the bar.** Its media query padding grows by the bar's height, in the
  same frame that height changes, so a bar with text in it can grow with the text size. A `ListView`
  takes the padding by itself, unless you give it a `padding` of its own: then
  [add the two](guide/environment#safe-areas). In a `CustomScrollView`, wrap the slivers in a
  `SliverSafeArea`.
- **A large title takes the bar along.** The bar stands at the far edge of the navigation bar and
  rides up with it as the title folds away.
- **Section headers pin under the bar**, not behind it. The hard film covers a pinned header as it
  covers the rows, so with a navigation bar above, ask for a soft edge, as in
  [Pin section headers](widgets/page-scaffold#pin-section-headers).
- **Touches land on the bar's controls**, not on the content under them. An empty stretch of the bar
  lets a touch through to the content.
- **The bar runs from edge to edge.** Beside a [sidebar](widgets/tab-scaffold#keep-rows-clear-of-the-sidebar)
  or in a phone held sideways its ends lie under the sidebar or the notch. Put what has to be reached in a
  `SafeArea(top: false, bottom: false)`, or, for a row that scrolls sideways, add
  `MediaQuery.paddingOf(context).copyWith(top: 0, bottom: 0)` to its padding, as the
  [filter chips](gallery/filter-chips) do.
- **It works outside a page too.** With no `GlassPageScaffold` around it, the bar stands at the media
  query's padding and the content still keeps clear of it.
- **It works in a floating panel.** In a `GlassSurface` or a popover the bar belongs to that glass: it
  stays at the glass's edge while the page scrolls, and the rows fade toward the glass under it.

## Stack bars at the bottom

Bars stack by wrapping. The outer one is nearer the edge:

*Recording: A shopping basket whose rows fade out behind a glass capsule with the delivery time and, below it, a row with the total and a Pay button.*

```dart
child: GlassSafeAreaBar(
  edge: AxisDirection.down,
  bar: const _Checkout(total: '43.70'),
  child: GlassSafeAreaBar(
    edge: AxisDirection.down,
    bar: const _Delivery('Tomorrow, 9 to 11'),
    child: SafeArea(
      top: false,
      bottom: false,
      child: ListView(
        children: [
          for (final (name, price) in _basket)
            GlassListRow(title: Text(name), detail: Text(price)),
        ],
      ),
    ),
  ),
),
```

The whole demo: [`safe_area_bar/stacked.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/safe_area_bar/stacked.dart).

At the bottom the bar comes after the content in reading order, at the top before it, so a screen
reader meets them where they stand.

## Ride on the keyboard

`GlassKeyboardBar` is a bar for typing: it stands at the bottom of the page, and on top of the
software keyboard while that shows.

*Recording: A tap on the message field raises the keyboard with the field on top of it. A message is typed and sent, and a drag on the conversation lowers the keyboard again.*

The keyboard is drawn by the demo; on a phone it is the system's.

```dart
@override
Widget build(BuildContext context) => GlassPageScaffold(
  navigationBar: const GlassNavigationBar(title: Text('Rowan')),
  resizeToAvoidBottomInset: false,
  child: GlassKeyboardBar(
    bar: _Composer(draft: _draft, onSend: _send),
    child: GlassContentScroll(
      keyboardDismissBehavior: GlassKeyboardDismissBehavior.interactive,
      child: SafeArea(
        top: false,
        bottom: false,
        child: ListView(
          reverse: true,
          children: [
            for (final (text, mine) in _messages.reversed)
              _Bubble(text, mine: mine),
          ],
        ),
      ),
    ),
  ),
);
```

The whole demo: [`safe_area_bar/keyboard.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/safe_area_bar/keyboard.dart).

On iOS, under a [`GlassScope`](guide/scope), the bar moves on the keyboard's own spring, toward the
height the system announces, so the two travel as one. Where nothing announces it, as on Android, the
bar follows the keyboard's height frame by frame.

Set `GlassContentScroll.keyboardDismissBehavior` to `interactive`, and a finger that drags down into
the keyboard takes the bar and the keyboard down together. Where the keyboard can't be dragged, the
drag dismisses it.

`gap` is the space between the bar and the keyboard, 8 points unless you say otherwise. With no
keyboard the bar stands on the bottom safe area, or `gap` above the bottom of the screen where there is
less of one, as on a phone with a Home button.

**Turn off resizeToAvoidBottomInset** A page ends its content at the keyboard by default. Your bar then still stands above the keyboard, but
it follows the page's end frame by frame and loses the spring. Set
`GlassPageScaffold.resizeToAvoidBottomInset` to false, as the demo does, and leave the keyboard to
the bar.

The content needs nothing for this. While the keyboard is up its bottom padding reaches the top of
the bar, and it sees no keyboard inset of its own, so nothing in it moves away twice. For a chat, give
the list `reverse: true`: the last message then stays above the bar as it rises.

## Put a panel in the keyboard's place

An editor shows its text styles where the keyboard was, and a chat its stickers. Give the bar a `panel`, and
null for the keyboard:

*Recording: A name is typed after an at sign and picked from a glass bubble under it. A tap on the styles button lowers the keyboard, and a panel with four styles stands in its place under the bar, which stays still. A tap on Heading makes the line larger, and the keyboard comes back over the panel.*

```dart
@override
Widget build(BuildContext context) => GlassPageScaffold(
  navigationBar: const GlassNavigationBar(title: Text('Studio')),
  resizeToAvoidBottomInset: false,
  child: GlassKeyboardBar(
    panel: _styling ? _Styles(note) : null,
    onPanelDismissed: () => setState(() => _styling = false),
    bar: _FormatBar(
      undo: _undo,
      styling: _styling,
      onStyles: () => setState(() => _styling = !_styling),
      onMention: () => note.replace(
        TextRange.collapsed(note.selection.extentOffset),
        '@',
      ),
      onDone: () {
        focus.unfocus();
        setState(() => _styling = false);
      },
    ),
    child: SafeArea(
      top: false,
      bottom: false,
      child: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onKeyEvent: _key,
              child: GlassTextField(
                controller: note,
                focusNode: focus,
                undoController: _undo,
                maxLines: null,
                semanticLabel: 'Note',
              ),
            ),
          ),
        ],
      ),
    ),
  ),
);
```

The whole demo: [`safe_area_bar/note.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/safe_area_bar/note.dart).

The bar stays where it is both ways. The panel is as tall as the keyboard last was, and the keyboard uncovers it
as it leaves and covers it as it comes back. The text keeps its focus, its caret and what a keyboard still
composes in it, so a button of the panel formats the selection.

- Call `setState` and pass null in `onPanelDismissed`. The bar calls it when a tap in the text brings the keyboard
  back, and for Android's Back.
- With no text focused, the panel comes up and goes down on the keyboard's spring, and no keyboard is asked for.
- `panelHeight` gives it a height of its own. The bar then moves by the difference.
- The panel draws its own background, and its `MediaQuery` has the bottom safe area in its padding: a `ListView`
  in it ends above the home indicator.
- With a hardware keyboard no other one comes back. The panel then goes after half a second.

A click on the bar or the panel leaves the text its focus on a desktop too.

## Which one to use

| You want | Use |
| --- | --- |
| A row under the title, above the toolbar or over the tabs | `GlassSafeAreaBar` |
| A field or a formatting row that follows the keyboard | `GlassKeyboardBar` |
| Styles or stickers where the keyboard was | `GlassKeyboardBar.panel` |
| To replace the navigation bar or toolbar altogether | [`GlassScaffoldBar`](widgets/scroll-edge#tell-a-page-about-a-bar-of-your-own) |
| A line of text under the title | `GlassNavigationBar.subtitle` |

## Test it

`GlassTestKeyboard` stands in for the software keyboard. Give it to the test's scope and raise it as
iOS would:

```dart
testWidgets('the composer rides on the keyboard', (tester) async {
  final keyboard = GlassTestKeyboard();
  await tester.pumpWidget(
    GlassTestApp(keyboardReader: keyboard, home: const ChatPage()),
  );
  await tester.raiseGlassKeyboard(keyboard, height: 336);

  final page = tester.getRect(find.byType(ChatPage));
  final composer = tester.getRect(find.byType(Composer));
  expect(composer.bottom, page.bottom - 336 - 8);
});
```

`lowerGlassKeyboard` takes it away again, and `dragGlassKeyboard` moves it under a finger.

## Reference

### GlassSafeAreaBar

Parameters of `GlassSafeAreaBar`:

- `edge`: `AxisDirection`, required. The edge: [`AxisDirection.up`](https://api.flutter.dev/flutter/painting/AxisDirection.html#up) under the navigation bar, [`AxisDirection.down`](https://api.flutter.dev/flutter/painting/AxisDirection.html#down) above the toolbar or tab bar.
- `bar`: `Widget`, required. The bar, as wide as the content and as tall as it lays out: its ends lie under a sidebar or a notch, which a [`SafeArea`](https://api.flutter.dev/flutter/widgets/SafeArea-class.html) in it keeps clear of.
- `child`: `Widget`, required. The content, usually a scroll view.

### GlassKeyboardBar

Parameters of `GlassKeyboardBar`:

- `bar`: `Widget`, required. The bar.
- `child`: `Widget`, required. The content, usually a scroll view.
- `gap`: `double`, by default `8`. The space between the keyboard and the bar; 8 points by default.
- `panel`: `Widget?`. What stands in the keyboard's place, from the bar to the bottom of the box; null for the keyboard.
- `panelHeight`: `double?`. How tall `panel` is; by default as tall as the keyboard last was in a window of this size, so the bar stays where it stands.
- `onPanelDismissed`: `VoidCallback?`. Called when something else takes the place of `panel`: the keyboard, as a tap in the text brings it back, or Android's Back. Pass a null `panel` then.

- GlassKeyboardBar: A bar of the app's own that rides on the software keyboard at the bottom of its content, such as a message composer or a toolbar of its own: the content keeps clear of the bar and of the keyboard under it.
- GlassSafeAreaBar: A bar of the app's own at the top or bottom edge of a page's content, under the navigation bar or above the toolbar: the content keeps clear of it and the scroll edge effect lies under it, as under the page's own bars.
