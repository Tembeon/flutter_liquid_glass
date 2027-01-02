---
title: Tab bar
words: NavigationBar, BottomNavigationBar, CupertinoTabBar, bottom bar, NavigationDestination, BottomNavigationBarItem
names: GlassTabAccessoryPlacement, GlassTabBar, GlassTabBarAccessory, GlassTabBarAccessoryBuilder, GlassTabBarAccessoryDetails, GlassTabBarAction, GlassTabBarCustomTrailing, GlassTabBarGroupBuilder, GlassTabBarGroupDetails, GlassTabBarItem, GlassTabBarItemBuilder, GlassTabBarItemDetails, GlassTabBarMinimizeBehavior, GlassTabBarSearch, GlassTabBarStyle, GlassTabBarTrailing, GlassTabBarTrailingBuilder, GlassTabBarTrailingDetails, GlassTabDestination, GlassTabDrop, RawGlassTabBar
---

# Tab bar

Two to five tabs on a floating bar of glass. A finger lifts the lens off the selected tab and slides it over the others.

*Recording: A finger holds the first of four tabs. The lens lifts into clear glass, slides over the tabs to the third and settles there, and the page of photos changes.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const TravelApp({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassTabScaffold(
    tabs: [
      GlassTab(
        id: 'explore',
        icon: const Icon(CupertinoIcons.compass),
        selectedIcon: const Icon(CupertinoIcons.compass_fill),
        label: const Text('Explore'),
        builder: (context) => const PhotoFeed([
          (Photo.coast, 'Cala Morell'),
          (Photo.bloom, 'Tulip fields'),
          (Photo.aurora, 'Northern lights'),
        ]),
      ),
      GlassTab(
        id: 'trips',
        icon: const Icon(CupertinoIcons.airplane),
        label: const Text('Trips'),
        builder: (context) => const PhotoFeed([
          (Photo.alpine, 'Lake Louise'),
          (Photo.dunes, 'Erg Chebbi'),
          (Photo.city, 'Osaka'),
        ]),
      ),
      GlassTab(
        id: 'saved',
        icon: const Icon(CupertinoIcons.heart),
        selectedIcon: const Icon(CupertinoIcons.heart_fill),
        label: const Text('Saved'),
        builder: (context) => const PhotoFeed([
          (Photo.dunes, 'Erg Chebbi'),
          (Photo.coast, 'Cala Morell'),
          (Photo.alpine, 'Lake Louise'),
        ]),
      ),
      GlassTab(
        id: 'you',
        icon: const Icon(CupertinoIcons.person),
        selectedIcon: const Icon(CupertinoIcons.person_fill),
        label: const Text('You'),
        builder: (context) => const PhotoFeed([
          (Photo.aurora, 'Northern lights'),
          (Photo.city, 'Osaka'),
          (Photo.bloom, 'Tulip fields'),
        ]),
      ),
    ],
  );
}

class const PhotoFeed(final List<(Photo, String)> places, {super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    child: ListView(
      padding: EdgeInsets.zero,
      children: [
        for (final (photo, name) in places)
          Container(
            height: 440,
            padding: const EdgeInsets.all(20),
            alignment: AlignmentDirectional.bottomStart,
            decoration: BoxDecoration(
              image: DecorationImage(image: photo.image, fit: BoxFit.cover),
            ),
            child: SafeArea(
              top: false,
              bottom: false,
              child: Text(
                name,
                style: const TextStyle(
                  color: Color(0xFFFFFFFF),
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  shadows: [Shadow(blurRadius: 24)],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
```

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

## Use it

Most apps never build the bar themselves. `GlassTabScaffold` takes your tabs, floats a
`GlassTabBar` over them and shows the selected tab's page. The parameters on this page are the
scaffold's too, under the same name unless a section says otherwise. The scaffold's own page is
[Tabs and sidebar](widgets/tab-scaffold).

On its own, `GlassTabBar` holds no state. You pass the selected index and set it again when the bar
calls you. It knows a tab by its place in `destinations`, as `CupertinoTabBar` does. A scaffold goes
by the `id` of each `GlassTab` instead (`GlassTabController.selectedTab`): the tab's pages and what
restoration brings back belong to the id, and stay with the tab when your list of tabs changes.

```dart
GlassTabBar(
  selectedIndex: tab,
  onDestinationSelected: (index) => setState(() => tab = index),
  destinations: const [
    GlassTabDestination(
      icon: Icon(CupertinoIcons.house),
      selectedIcon: Icon(CupertinoIcons.house_fill),
      label: Text('Home'),
    ),
    GlassTabDestination(
      icon: Icon(CupertinoIcons.gear),
      label: Text('Settings'),
    ),
  ],
)
```

- A `GlassTabDestination` is an `icon` over a `label`. `selectedIcon` is the glyph the lens shows,
  usually the filled one.
- `onDestinationSelected` runs for every selection, the selected tab's too. That second tap is where
  an app scrolls its content back to the top. Pass null and the bar is disabled.
- If you don't pass the new index back, the lens returns to the tab it has.
- Pass a null `selectedIndex` while you show a page that belongs to none of the tabs. No tab is marked then,
  and the next one picked has the lens at once.

If your app keeps its own pages, a router's shell or a page view, float the bar over them with a
[`GlassFloatingTabBar`](widgets/floating-tab-bar). It gives the pages the room to scroll clear of
the bar.

**Icons are built several times** The bar draws each tab more than once in the same frame: under the lens, inside it and over it. An
icon with a `GlobalKey`, or with state only one copy may hold, throws or falls out of step.

## What a finger can do

*Recording: Close up: the lens lifts off the first of three tabs, bends the glyphs and the photo at its rim into colored fringes, and slides to the last.*

A tap moves the lens to a tab when the finger leaves. A finger that stays down lifts the lens: the
plate under the selected tab turns into clear glass, larger than the tab. Slide, and it follows.
Inside it the tabs show in their selected colors and icons, and its rim bends them and parts their
colors. The whole bar swells a little under the finger and a glow follows it. The tab under the lens
is selected when the finger lets go, so a page changes once per drag.

`enabled: false` on a destination keeps the tab in place and makes it unselectable. It looks like the
others, as on iOS: a finger on it swells the bar and the lens stays where it is.

## How large it is

On a phone the bar is 62 points tall, with 24 point glyphs over 10 point titles. With two or three
tabs it is only as wide as its widest title asks and stands in the middle. With four or more it spans
the width, and so does a bar that carries an [accessory](#keep-a-player-above-it). With a circle
beside it, such as a [search](#open-a-search), a bar of two tabs moves to the leading side and one of
three takes the room the circle leaves.

The widget draws no margin. The 21 points at the sides and below the bar come from the scaffold or
the `GlassFloatingTabBar` that floats it, so a bar you place yourself needs a `Padding`.

A title stays on one line. One that is too wide first draws its letters closer, by up to 1.2 points,
and after that ends in an ellipsis. The text size setting and Bold Text change neither the titles nor
the bar.

At the accessibility text sizes a finger that rests on a tab brings up a card with its glyph and title,
large and in the middle of the window ([What stays small](guide/accessibility#what-stays-small)). It follows the
finger along the bar, and the lift selects the tab it shows.

With more than five tabs iOS shows four and More, and this bar shows them all, so keep it to five. The
bar leaves out a destination with `sidebarOnly`, which stands
[in the sidebar alone](widgets/tab-scaffold#keep-tabs-out-of-the-bar).

Where the window is wide, the bar is too. Titles stand beside their glyphs, the bar is 44 points
tall, and it hugs its tabs in the middle of the window:

*Recording: A wide window with a photo of mountains. The bar at the bottom shows glyphs beside titles; a finger drags its lens to the last tab and back.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const Atlas({super.key}) extends StatelessWidget {
  static const _tabs = [
    ('Mountains', CupertinoIcons.triangle, Photo.alpine),
    ('Deserts', CupertinoIcons.sun_max, Photo.dunes),
    ('Gardens', CupertinoIcons.tree, Photo.bloom),
    ('Coasts', CupertinoIcons.drop, Photo.coast),
  ];

  @override
  Widget build(BuildContext context) => GlassTabScaffold(
    tabs: [
      for (final (name, glyph, photo) in _tabs)
        GlassTab(
          id: name,
          icon: Icon(glyph),
          label: Text(name),
          builder: (context) => Image(
            image: photo.image,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          ),
        ),
    ],
  );
}
```

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

A window gets this bar from 668 points of width, and so does an iPhone held sideways. An iPhone Duo
keeps the compact bar on both of its displays.
`GlassTabBar.metricsOf` gives the sizes of a bar at your context: `GlassTabBarMetrics.compact`,
`GlassTabBarMetrics.wide`, or [your own](#another-size).

In a sheet that ends above the bottom of the window, such as a form card, the bar stands 13 points
above the sheet's bottom and 18 from its sides.

## Show a badge

*Recording: Three tabs with badges: the number 12, the word New and a plain dot.*

```dart
destinations: const [
  GlassTabDestination(
    icon: Icon(CupertinoIcons.tray),
    label: Text('Inbox'),
    badge: GlassBadge.count(12),
  ),
  GlassTabDestination(
    icon: Icon(CupertinoIcons.calendar),
    label: Text('Plans'),
    badge: GlassBadge.text('New'),
  ),
  GlassTabDestination(
    icon: Icon(CupertinoIcons.cloud_download),
    label: Text('Files'),
    badge: GlassBadge.indicator(),
  ),
],
```

The whole demo: [`tab_bar/badges.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_bar/badges.dart).

Give a destination a `badge`, usually a [`GlassBadge`](widgets/badge). A count of 0 or less draws
nothing, so you can pass the number as it is. When the bar minimizes, the selected tab's badge goes
with it onto the circle.

A screen reader hears the count or the text of a `GlassBadge` after the tab's label, so leave it out of
`semanticLabel`. Any other widget says nothing, but for a `GlassBadge` in a `MotionReaction`, which
[jumps as the count changes](widgets/badge#put-it-on-a-tab-or-a-bar-button).

To send something into a tab, such as a photo into the bag, put a `MotionSourceBox` around the tab's `icon` and let
[`showMotionFlight`](motion/matched#send-one-more-thing-across) go there.

## Shrink it while the reader scrolls

*Recording: The page of a magazine scrolls up and the bar shrinks into a circle at the lower left. A tap on the circle opens the bar again.*

```dart
minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
```

The whole demo: [`tab_bar/minimize.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_bar/minimize.dart).

`minimizeBehavior` says when the bar gets out of the way:

Values of `GlassTabBarMinimizeBehavior`:

- `never`: The bar never minimizes, as with UIKit's `automatic`.
- `onScrollDown`: The bar minimizes when the content scrolls down.
- `onScrollUp`: The bar minimizes when the content scrolls up, mirroring `onScrollDown`; for content aligned to the bottom (a chat).

The bar follows the scroll view of the `GlassPageScaffold` over it, and on any other page the one in a
`GlassContentScroll`. After 64 points of a finger's scroll the bar morphs into a 48 point circle that keeps the selected glyph. It needs
content that scrolls at least 96 points, and a scroll from code never minimizes it. `never` is the
default and leaves the bar as it is. `GlassTabBarMinimizeBehavior.minimizes` tells whether a value
ever shrinks the bar.

It opens again when:

- the content glides to its top after a finger lets go of it;
- a finger pulls the content past its far end, from a start at that end, where the content bounces as
  on iOS;
- someone taps the status bar, on iOS;
- a finger taps the circle, which selects nothing.

Scrolling back up in the middle of the content leaves the circle alone, and so does a finger that
drags the content to its top and stops there. A finger can also hold the circle and slide: after 4
points the bar opens under it and carries the lens along, so one movement reaches any tab.

## Keep a player above it

*Recording: A strip with the playing song stands above the bar. As the shelf of records scrolls, the bar shrinks into a circle and the strip slides down beside it.*

```dart
class const NowPlaying({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final placement = GlassTabBar.accessoryPlacementOf(context);
    return Row(
      children: [
        ClipRSuperellipse(
          borderRadius: BorderRadius.circular(8),
          child: Image(image: Photo.aurora.image, width: 32, height: 32),
        ),
        const SizedBox(width: 10),
        const Expanded(child: Text('Polar Night', maxLines: 1)),
        const Icon(CupertinoIcons.pause_fill, size: 20),
        if (placement == GlassTabAccessoryPlacement.expanded) ...[
          const SizedBox(width: 18),
          const Icon(CupertinoIcons.forward_fill, size: 22),
        ],
      ],
    );
  }
}
```

The whole demo: [`tab_bar/accessory.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_bar/accessory.dart).

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

`bottomAccessory` is a widget on a glass strip of its own, 48 points tall and 8 above the bar: a
player, a timer, an order on its way. The strip pads it by 8 points above and below and 16 at the sides,
so your widget has 32 points of height: a cover of 32, or two lines of small text such as
`GlassTextRole.footnote` over `GlassTextRole.caption2`. The height is the same at every text size, so keep
that text from growing with `MediaQuery.withNoTextScaling`. When the bar minimizes, the strip slides down
beside the circle and gets narrower.

`GlassTabBar.accessoryPlacementOf` tells the accessory which `GlassTabAccessoryPlacement` it stands
in, or is on its way to. It flips as the move starts, so you can drop what no longer fits:

Values of `GlassTabAccessoryPlacement`:

- `expanded`: Above the expanded bar, across the bar group.
- `inline`: Beside the minimized bar's circle.

Set the accessory to null when there is nothing to show. On a bar that minimizes or has a search tab
it fades in and out over 0.3 s; on any other bar it comes and goes at once.

For another surface than the glass strip, give an `accessoryBuilder`. A `GlassTabBarAccessoryBuilder`
fills the box of the whole group and places the surface itself: `details.frame` holds the rectangle
the strip would have at this moment, and how opaque it is. The padding is yours too: the stock strip
takes it from `GlassTabBarMetrics.accessoryPadding`.

```dart
GlassTabBar(
  selectedIndex: tab,
  onDestinationSelected: select,
  destinations: destinations,
  bottomAccessory: const NowPlaying(),
  accessoryBuilder: (context, details) => ValueListenableBuilder(
    valueListenable: details.frame,
    child: details.child,
    builder: (context, frame, child) => Stack(
      children: [
        Positioned.fromRect(
          rect: frame.rect!,
          child: DecoratedBox(
            decoration: const ShapeDecoration(
              color: brand,
              shape: StadiumBorder(),
            ),
            child: child,
          ),
        ),
      ],
    ),
  ),
)
```

Fields of `GlassTabBarAccessoryDetails`:

- `frame`: `ValueListenable<GlassFrame>`. The accessory's glass, in the box the builder fills: above the bar, beside the minimized circle, or on its way; its opacity is how much of an accessory the app sets or takes away shows.
- `place`: `ValueListenable<Rect>`. The place the glass heads for, in the same box: what stands on it is laid out there at once, and `frame` goes there after it.
- `placement`: `ValueListenable<GlassTabAccessoryPlacement>`. Whether the accessory heads for its place above the bar or the one beside the circle.
- `metrics`: `GlassTabBarMetrics`. The metrics the tab bar lays out by.
- `child`: `Widget`. What stands on the accessory, such as a mini player.

The stock strip is a `GlassTabBarAccessory`. Return one from the builder to keep it and put something over it, such
as the line of a song's progress.

## Open a search

*Recording: A tap on the magnifier turns it into a search field that rises with the keyboard. Typing spain leaves one photo. The close button puts the keyboard away, and a tap on the circle beside the field brings the tabs back.*

```dart
Widget build(BuildContext context) => GlassTabScaffold(
  search: GlassTabBarSearch(
    controller: _search,
    field: GlassSearchField(
      controller: _search,
      placeholder: 'Places and countries',
    ),
  ),
  searchBuilder: (context) => ListenableBuilder(
    listenable: _search,
    builder: (context, _) => PlaceList(
      query: _search.text,
      navigationBar: const GlassNavigationBar(),
    ),
  ),
```

The whole demo: [`tab_bar/search.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_bar/search.dart).

`GlassTabBarSearch` puts a magnifier in a circle beside the tabs. A tap turns the circle into a
search field that takes the focus and rises with the keyboard, a close button beside it. On a
scaffold it is the `search` parameter, and `GlassTabScaffold.searchBuilder` builds the page that
shows while the search is open. On a bar of your own it goes into `trailing`.

The `GlassSearchController` is a text controller that also knows whether the search is open. Listen
to it for the query, call its `openView` and `closeView` from code. The field is a plain
`GlassSearchField` unless you pass one, for a prompt or an `onSubmitted`; it has to edit the same
controller.

- The close button and Escape clear the query and put the keyboard away. The search stays open, and
  the bar is now a circle with the selected tab's glyph.
- A tap on that circle closes the search, clears the query and brings the tabs back.
- While the search is open, scrolling does not minimize the bar.

The bar needs the whole bottom of the screen to do this, because the field rises above the keyboard.
`GlassTabScaffold` and `GlassFloatingTabBar` give it that room. Where a scaffold's tabs are a sidebar,
the field stands in the navigation bar of the search page instead, so give that page a
`GlassNavigationBar`.

## Put an action beside the tabs

*Recording: Three taps on a plus in a circle beside the tabs. The badge on the List tab counts to three.*

```dart
trailing: GlassTabBarAction(
  icon: const Icon(CupertinoIcons.plus),
  semanticLabel: 'Add to the list',
  onPressed: () => setState(() => _items++),
),
```

The whole demo: [`tab_bar/action.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_bar/action.dart).

`GlassTabBarAction` is a glass button at the end of the bar for the one thing your app adds: a note,
a photo, an entry. It selects no tab. On a scaffold it is the `action` parameter; a scaffold takes a
search or an action, one of the two. Where the tabs become a sidebar the action becomes a row after
them, or before them with `GlassTabBarAction.atSidebarStart`.

For the action your app is about, use `GlassTabBarAction.prominent`. Its circle is tinted glass, in
the primary color of the theme or in a `tint` of its own, and the icon takes the color that reads on
it. In a sidebar the row stands on a pill of the same color.

```dart
GlassTabScaffold(
  action: GlassTabBarAction.prominent(
    icon: const Icon(CupertinoIcons.paperplane_fill),
    semanticLabel: 'Send',
    onPressed: send,
  ),
  tabs: tabs,
)
```

What the action opens can grow out of its button. Give the action a `MotionSource` as its `zoomSource`
and pass the same one to `showGlassSheet` or `GlassPageRoute`. The sheet and the circle are one body of
glass on the way, and where the action is a row of the sidebar, the sheet grows out of the row:

```dart
GlassTabScaffold(
  action: GlassTabBarAction.prominent(
    icon: const Icon(CupertinoIcons.paperplane_fill),
    semanticLabel: 'Send',
    zoomSource: source,
    onPressed: () => showGlassSheet<void>(
      context: context,
      source: source,
      builder: (context) => const Composer(),
    ),
  ),
  tabs: tabs,
)
```

On a bar of your own, the same place takes a circle you draw yourself:

```dart
GlassTabBar(
  selectedIndex: tab,
  onDestinationSelected: select,
  destinations: destinations,
  trailing: GlassTabBarCustomTrailing(
    (context, details) => GlassSurface.interactive(
      shape: const LiquidOval(),
      child: UploadRing(progress: 0.7, shrunk: details.minimized),
    ),
  ),
)
```

The bar sizes the circle, on a phone 62 points and 48 once minimized, and your
`GlassTabBarTrailingBuilder` gets a `GlassTabBarTrailingDetails` with how far that has gone:

Fields of `GlassTabBarTrailingDetails`:

- `minimized`: `ValueListenable<double>`. How far the bar has minimized into its circle: 0 expanded, 1 minimized.
- `metrics`: `GlassTabBarMetrics`. The metrics the tab bar lays out by.
- `expand`: `bool Function()`. Expands a minimized bar, as a tap on its circle does, and tells whether it was minimized; does nothing in a bar that is not.

What `trailing` takes, all of them a `GlassTabBarTrailing`:

Subtypes of `GlassTabBarTrailing`:

- GlassTabBarAction: A glass circle at the trailing end of a `GlassTabBar` that runs an action, where a search tab's circle stands (`GlassTabBar.trailing`).
- GlassTabBarSearch: The search tab of a `GlassTabBar`: a glass circle at the trailing end that turns into a search field (`GlassTabBar.trailing`).
- GlassTabBarCustomTrailing: A circle of the app's at the trailing end of a `GlassTabBar`, on the bar's glass group: it shrinks as the bar minimizes (62 to 48 points) and stands beside an inline accessory as an action's circle does.

## Set one tab apart

*Recording: Films and Tickets stand in the bar and an account glyph in a circle beside it. A tap on the circle tints the glyph and the lens in the bar fades out.*

```dart
GlassTabDestination(
  icon: Icon(CupertinoIcons.person),
  selectedIcon: Icon(CupertinoIcons.person_fill),
  label: Text('Account'),
  prominent: true,
),
```

The whole demo: [`tab_bar/prominent.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_bar/prominent.dart).

`prominent: true` moves a tab out of the bar into the circle beside it. It is still a tab: selected,
its glyph takes the tint and the lens in the bar fades out over 0.25 s. One tab can be prominent, and
a bar with one has no search and no action.

## Open a menu from a held tab

*Recording: A finger holds the Library tab. The tab lifts off the bar and a menu with Dunes, Lakes and Coast opens over it; a tap on Lakes opens that page.*

```dart
tabBarStyle: GlassTabBarStyle(
  itemBuilder: (context, details) {
    final item = GlassTabBarItem(details: details);
    if (details.destination.id != 'Library') return item;
    final tabs = GlassTabs.of(context);
    return GlassContextMenu(
      menuChildren: [
        for (final tab in tabs.all)
          if (tab.sidebarOnly)
            GlassMenuItem(
              title: tab.id,
              icon: tab.icon,
              onPressed: () => tabs.select(tab.id),
            ),
      ],
      child: item,
    );
  },
),
```

The whole demo: [`tab_bar/held.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_bar/held.dart).

`GlassTabBarStyle.itemBuilder` builds each tab, and a `GlassTabBarItem` in it is the tab as the bar draws it.
Put a [`GlassContextMenu`](widgets/context-menu) around the one that should have a menu and return the
others as they are. In the demo the menu lists the tabs the bar leaves out (`sidebarOnly`), which
[`GlassTabs.of`](widgets/tab-scaffold#find-the-tabs-from-a-widget) knows.

A tap still selects the tab, and a finger that slides still carries the lens. The menu also opens with a right click,
with the context menu key on the focused tab and from a screen reader, and in a minimized bar on a held circle.

## Change the tabs

Give every destination an `id` and change the list inside `withSpring`. The tabs, the lens and the
bar move to their new places together, a new tab grows out of its neighbor, and a removed one fades.

```dart
withSpring(
  Spring.smooth,
  () => setState(() => showsDrafts = !showsDrafts),
);
```

The bar uses its own spring for this, critically damped with a response of 0.3 s, whichever one you
pass. Without `withSpring` the new tabs stand there in the next frame. Without an `id` a tab is told
apart by its position.

## Turn it into a page's own controls

*Recording: A tap on a photo opens a chat. The glass of the tabs becomes the message field and the plus beside them the send button; going back turns them into the tabs again.*

```dart
Widget build(BuildContext context) => GlassPageScaffold(
  hidesTabBar: true,
  resizeToAvoidBottomInset: false,
  navigationBar: GlassNavigationBar(title: Text(name)),
  child: GlassKeyboardBar(
    bar: SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: GlassContainer(
          slot: GlassTabBar.maybeSlotOf(context),
          spacing: 8,
          child: Row(
            children: [
              const Expanded(
                child: GlassIsland(
                  id: 'field',
                  child: MessageField(),
                ),
              ),
              const SizedBox(width: 8),
              RawGlassButton(
                semanticLabel: 'Send',
                onPressed: () {},
                builder: (context, details) => GlassIsland.live(
                  id: 'send',
                  frame: details.body,
                  statesListenable: details.statesListenable,
                  child: details.label,
                ),
                child: const SizedBox.square(
                  dimension: 50,
                  child: Icon(CupertinoIcons.arrow_up, size: 22),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    child: Messages(photo),
  ),
);
```

The whole demo: [`tab_bar/turn.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_bar/turn.dart).

A chat has no use for tabs, but it needs a message field in the same place. The page hides the bar
and offers its own glass instead:

1. `GlassPageScaffold.hidesTabBar` takes the bar away while the page shows.
2. A `GlassContainer` with `slot: GlassTabBar.maybeSlotOf(context)` takes over its glass.
3. Each `GlassIsland` with an `id` gets the body of the bar nearest to it. The glass moves, changes
   shape and springs into place while the old content in it gives way to the new.

Going back runs it the other way. During a back swipe the page's islands stay until the finger lets
go, and a swipe you give up changes nothing. Turn back halfway and the glass turns around from where
it is. If the page has more islands than the bar has bodies, the extra ones grow out of the others.

`GlassTabBar.maybeSlotOf` gives a `GlassContainerSlot`, or null where no bar floats over the page. The
container then draws its islands in place, so the same page works outside your tabs. A bar with an
open search or with a `builder` of its own can't hand its glass over and fades. So does the bar over
a page that hides it and has no such container.

`GlassKeyboardBar` in the demo keeps the field above the keyboard. More on islands and what they do
in [Containers](glass/containers).

## Change its colors

`GlassTabBar.styleFrom` makes a `GlassTabBarStyle` from plain colors. What you leave out comes from
the theme, then from iOS: untinted glass, a gray plate for the lens at rest, blue for the selected
tab.

*Recording: A bar of dark green glass with cream tabs and a lime lens is dragged from the first tab to the last.*

```dart
Widget build(BuildContext context) => GlassTabBar(
  selectedIndex: _selected,
  onDestinationSelected: (index) => setState(() => _selected = index),
  style: GlassTabBar.styleFrom(
    backgroundColor: const Color(0x66123D2B),
    thumbColor: const Color(0x59D9F26B),
    foregroundColor: const Color(0xFFF3F7E9),
    selectedForegroundColor: const Color(0xFFE4FF6E),
  ),
```

The whole demo: [`tab_bar/style.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_bar/style.dart).

The selected tab takes `GlassThemeData.primaryColor` when the theme has one, so an accent color for
the whole app needs no style here. In a `GlassTabBarStyle` the two glass colors, the foreground and
the text style are each a `WidgetStateProperty`. The tab's own states resolve `foregroundColor` and
`textStyle`, with `WidgetState.selected` inside the lens:

```dart
GlassTabBarStyle(
  textStyle: WidgetStateProperty.resolveWith(
    (states) => TextStyle(
      fontWeight: states.contains(WidgetState.selected)
          ? FontWeight.w800
          : FontWeight.w500,
    ),
  ),
)
```

Fields of `GlassTabBarStyle`:

- `brightness`: `Brightness?`. Whether the bar draws as it does in light or in dark, whatever stands around it: its glass, its tabs, its accessory and its search, such as over a page that is dark in a light app (SwiftUI `toolbarColorScheme`); what stands around it by default.
- `backgroundColor`: `WidgetStateProperty<Color?>?`. A tint over the bar's glass (UIKit `barTintColor`); none by default.
- `thumbColor`: `WidgetStateProperty<Color?>?`. The resting lens under the selected tab; by default UITabBar's, measured: black at 7 percent in light and 69 percent in dark.
- `foregroundColor`: `WidgetStateProperty<Color?>?`. The color of a tab's glyph and title: inside the lens the theme's primary color, else UIKit's measured blue tint; outside it the label of the theme's `GlassColorScheme`, else a near black in light and a near white in dark; by default.
- `textStyle`: `WidgetStateProperty<TextStyle?>?`. The text style of a tab's title: 10 points, medium, and semibold inside the lens, by default; beside the glyph of a wide bar 12 points regular, and semibold inside the lens. Both keep their size at every text size and under an app's text theme, as UIKit draws them in its own font.
- `focusColor`: `Color?`. The ring inside a tab focused from the keyboard; null derives it from systemBlue as Flutter's Cupertino controls do, and a transparent color draws none.
- `hoverColor`: `Color?`. What a mouse over a tab adds to its colors; null for the wash of a glass body at half a press's strength, and a transparent color shows none.
- `metrics`: `GlassTabBarMetrics?`. The bar's geometry: its height, insets, tab slots, circles and search field; null for the window's, `GlassTabBarMetrics.compact` or `GlassTabBarMetrics.wide` (`GlassTabBar.metricsOf`).
- `builder`: `GlassSelectorBuilder?`. Builds the bar's look in place of the default one; the bar then ignores `thumbColor`, and `backgroundColor` still tints the minimized circle and the bottom accessory.
- `itemBuilder`: `GlassTabBarItemBuilder?`. Builds what stands for each tab in place of a `GlassTabBarItem`, which it may keep, alone or in something around it, such as a `GlassContextMenu`.

### Over a dark page

The bar takes the appearance of the app. A page that is dark in a light app, such as one collection of a shop, has to
say so to the scaffold, and `brightness` then turns the glass, the tabs, the accessory and the search dark together:

```dart
GlassTabScaffold(
  tabs: tabs,
  tabBarStyle: GlassTabBar.styleFrom(brightness: night ? Brightness.dark : null),
)
```

Around the page itself put a [`GlassTraitsOverride`](guide/traits#set-them-for-a-part): its own bars, menus and
sheets follow that.

## Make it yours

Each level keeps the drag, the keys and the semantics of the one before it.

As iOS draws it:

```dart
Widget build(BuildContext context) => GlassTabBar(
  selectedIndex: _selected,
  onDestinationSelected: (index) => setState(() => _selected = index),
  destinations: const [
    GlassTabDestination(
      icon: Icon(CupertinoIcons.sun_max),
      selectedIcon: Icon(CupertinoIcons.sun_max_fill),
      label: Text('Today'),
    ),
    GlassTabDestination(
      icon: Icon(CupertinoIcons.tree),
      label: Text('Garden'),
    ),
    GlassTabDestination(
      icon: Icon(CupertinoIcons.book),
      selectedIcon: Icon(CupertinoIcons.book_fill),
      label: Text('Journal'),
    ),
  ],
);
```

Style:

```dart
Widget build(BuildContext context) => GlassTabBar(
  selectedIndex: _selected,
  onDestinationSelected: (index) => setState(() => _selected = index),
  style: GlassTabBar.styleFrom(
    backgroundColor: const Color(0x66123D2B),
    thumbColor: const Color(0x59D9F26B),
    foregroundColor: const Color(0xFFF3F7E9),
    selectedForegroundColor: const Color(0xFFE4FF6E),
  ),
```

Your parts:

```dart
style: GlassTabBarStyle(
  builder: (context, details) => Stack(
    children: [
      Positioned.fill(
        child: GlassSelectorBody(details: details, role: GlassRole.bar),
      ),
      Positioned.fill(
        child: CustomPaint(painter: _LanternLight(details.lens)),
      ),
      details.items(
        lens: GlassSelectorLens(
          details: details,
          color: const Color(0x12000000),
        ),
      ),
    ],
  ),
),
```

Raw:

```dart
Widget build(BuildContext context) => RawGlassTabBar(
  itemCount: _tabs.length,
  itemLabels: [for (final (name, _) in _tabs) name],
  selectedIndex: _selected,
  onChanged: (index) => setState(() => _selected = index),
  itemBuilder: (context, item) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 34),
    child: Icon(
      _tabs[item.index].$2,
      size: 26,
      color: item.states.contains(WidgetState.selected) ? _paper : _ink,
    ),
  ),
  builder: (context, details) => DecoratedBox(
    decoration: const ShapeDecoration(color: _paper, shape: StadiumBorder()),
    child: details.items(
      lens: CustomPaint(
        painter: _InkDrop(details.lens, _ink),
        child: const SizedBox.expand(),
      ),
    ),
  ),
);
```

`GlassTabBarStyle.builder` draws the bar and the lens. It is a `GlassSelectorBuilder`, the same one a
segmented control takes, and it gets `GlassSelectorDetails`:

- `items` is the row of tabs. Place it once, over your bar, and pass it your lens. It draws the
  selected copies inside the lens, whatever shape you give it.
- `body` and `lens` are the frames of the two. They change on every frame of a drag, and the builder
  doesn't run for them, so give them to a painter's `repaint` or to a `GlassSurface.live`.
- `GlassSelectorBody` and `GlassSelectorLens` are the stock parts. By default they are a
  segmented control's: pass the body `role: GlassRole.bar`, and the lens a `color` to rest in.

The bar still draws the tabs, their badges and the accessory. When it minimizes, your builder keeps
the box of the whole bar while the `rect` of `body` shrinks to the circle, so draw your surface in
that rectangle and not across the box. Null stands for the whole box.

`GlassTabBarStyle.itemBuilder` draws the tabs, one at a time. A `GlassTabBarItem` is the stock one, in a
`style` of its own or with a `child` in place of its glyph, title and badge:

```dart
GlassTabBarStyle(
  itemBuilder: (context, details) => GlassTabBarItem(
    details: details,
    child: details.destination.id == 'account' ? const Avatar() : null,
  ),
)
```

Any other widget fills the tab's place too, and the bar still hears the finger and the keys and tells a screen reader
what the tab is. The builder is a `GlassTabBarItemBuilder` and gets `GlassTabBarItemDetails`. It runs twice for each
tab, as it stands in the bar and as the lens shows it. A tab with `prominent` is the exception: it runs once there, and
the item is the whole circle, glass and press included. A circle you build yourself calls `details.onPressed`.

Fields of `GlassTabBarItemDetails`:

- `destination`: `GlassTabDestination`. The tab.
- `index`: `int`. The tab's position in `GlassTabBar.destinations`.
- `states`: `Set<WidgetState>`. The tab's states: [`WidgetState.selected`](https://api.flutter.dev/flutter/widgets/WidgetState.html#selected) in the look the lens shows, and the pressed, hovered, focused and disabled states of its target.
- `metrics`: `GlassTabBarMetrics`. The metrics the bar lays out by.
- `style`: `GlassTabBarStyle`. The bar's style, its own over the theme's and the defaults, which a `GlassTabBarItem` draws the tab in.
- `lensShare`: `ValueListenable<double>`. How much of the lens lies over the tab, as `GlassSelectorItemDetails.lensShare` says.
- `minimized`: `ValueListenable<double>`. How far the bar has minimized into its circle: 0 expanded, 1 minimized.
- `opening`: `ValueListenable<double>?`. How far a finger has opened the tabs of iPhone Duo's column, as `GlassSelectorItemDetails.opening` says, or null in a bar, which shows its titles at all times.
- `isCopy`: `bool`. Whether this is the look that the lens shows, and the circle of a minimized bar, and not the one that stands in the bar.
- `onPressed`: `VoidCallback?`. What a press of the circle of a `GlassTabDestination.prominent` tab does, or null where the tab is disabled; null, too, for every other tab, whose presses the bar answers itself.

### A bar of your own

*Recording: A notebook page on cream paper over a bar drawn in ink. The page scrolls and the bar fills with ink as it shrinks into a circle, a pencil in a circle of its own beside it. A tap opens it again and a finger carries the black blot from the sun to the book.*

```dart
bar: Builder(
  builder: (context) => RawGlassTabBar(
    itemCount: _tabs.length,
    itemLabels: [for (final (name, _) in _tabs) name],
    selectedIndex: _tab,
    onChanged: (index) => setState(() => _tab = index),
    metrics: _metrics,
    minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
    scroll: GlassContentScroll.maybeFollowedOf(context),
    statusBarTaps: GlassContentScroll.maybeStatusBarTapsOf(context),
    itemBuilder: (context, item) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Icon(
        _tabs[item.index].$2,
        size: 26,
        color: item.states.contains(WidgetState.selected) ? paper : ink,
      ),
    ),
    builder: (context, details) => CustomPaint(
      painter: _Strip(details),
      child: details.items(
        lens: CustomPaint(
          painter: _Blot(details.lens),
          child: const SizedBox.expand(),
        ),
      ),
    ),
    trailingBuilder: (context, details) => RawGlassButton(
      onPressed: () => setState(() => _added++),
      semanticLabel: 'Write a note',
      builder: (context, details) => DecoratedBox(
        decoration: const ShapeDecoration(
          color: ink,
          shape: CircleBorder(),
        ),
        child: Center(child: details.label),
      ),
      child: const Icon(CupertinoIcons.pencil, size: 26, color: paper),
    ),
  ),
),
```

The whole demo: [`tab_bar/notebook.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_bar/notebook.dart).

[`paper`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_bar/_notes.dart#L4) and [`ink`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_bar/_notes.dart#L6) are in a file beside this one.

`RawGlassTabBar` is the tab bar without its look. It does all that the page above tells: the lens under a
finger, the keys and the semantics, the circle the bar minimizes into, the circle beside it and the
accessory above. `GlassTabBar` is this core with iOS's glass on it. Import it from
`package:apple_liquid_glass/raw.dart`.

| What it asks for | What you get for it |
| --- | --- |
| `builder` | The `GlassSelectorDetails` of a `GlassTabBarStyle.builder`. `body` goes into the circle as the bar minimizes and `lens` fades by its `opacity` |
| `itemBuilder` | `GlassSelectorItemDetails` for each tab, twice: as it stands in the bar, and with `isCopy` as the lens and the circle show it |
| `trailingBuilder` | What stands in the circle at the end, or null for none |
| `accessory` and `accessoryBuilder` | What stands above the bar, and what it stands on |
| `groupBuilder` | Something around the tabs and the circle, such as a [`GlassContainer`](glass/containers) that lets the glass of both run together |

What changes as the bar minimizes reads `minimized`, from 0 to 1, which both the bar's details and each item's have.
The ink of the demo does. And the glyph goes to the middle of the circle by itself, if the metrics say where it
starts: `glyphCenter` is how far down the middle of your glyph stands, 31 points for one at half the height of
a 62 point bar.

The bar lays itself out in the width it is given and reads no page. In a
[`GlassFloatingTabBar.custom`](widgets/floating-tab-bar) it stands where the stock bar would.
`GlassContentScroll.maybeFollowedOf` finds the scroll view that minimizes it and `maybeStatusBarTapsOf` the taps that
open it. `RawGlassTabBar.heightOf` is the height with an accessory and without.

Fields of `GlassTabBarGroupDetails`:

- `child`: `Widget`. The tabs and the trailing, laid out.
- `hasTrailing`: `bool`. Whether a trailing stands in `child`, one on its way out included.

A control that only picks one of several things has no use for the rest: take
[`RawGlassSelector`](widgets/segmented-control) with a `TabBarSelectorLayout`, the tabs alone.

### Another size

`GlassTabBarMetrics` holds the numbers: height, insets, glyph size, the circles, the search field.
Change some with `copyWith` and put them in the style. A scaffold lays its pages out by them, and the
lens, the morphs and the springs follow. The glyph and the title have a fixed distance from the top
of the bar, so give a taller bar new ones:

```dart
GlassTabBarStyle(
  metrics: GlassTabBarMetrics.compact.copyWith(
    height: 72,
    circleSize: 72,
    glyphCenter: 29,
    titleBottom: 56,
  ),
)
```

Metrics in a style hold in every window, so this bar stays compact in a wide one. To keep both
layouts, choose by the width of the window.

These set the size and the place of the bar. `GlassTabBarMetrics` lists the rest, down to the drop of
a badge:

Fields of `GlassTabBarMetrics`:

- `height`: `double`. The bar's height, whatever its titles.
- `glyphCenter`: `double`. The height of a tab's glyph center in the bar: 24 points under the title; the bar's middle beside it.
- `titleBottom`: `double`. The height of a tab's title's bottom edge in the bar: a title in a taller script grows upward from it.
- `sideInset`: `double`. The least space between the bar group and the window's sides.
- `bottomInset`: `double`. The space between the bar and the window's bottom.
- `glyphSize`: `double`. The size of a tab's glyph: 24 under the title, 20 beside it.
- `titlesBeside`: `bool`. Whether a tab's title stands beside its glyph rather than under it.
- `sizesToContent`: `bool`. Whether a bar that hosts nothing is as wide as its tabs' content.
- `circleSize`: `double`. The diameter of a search tab's or an action's circle beside the bar.
- `minimizedSize`: `double`. The diameter of the circle the minimized bar becomes.
- `inlineAccessoryHeight`: `double`. The height of the accessory beside the minimized bar.
- `searchFieldHeight`: `double`. The height of a focused search tab's field and of its close button.

With an accessory above it, the bar takes `GlassTabBar.groupHeight` of its metrics.

## Keyboard, pointer and screen reader

- **Keys.** The bar is one Tab stop, entered at the selected tab. The arrows move to the next tab and
  select it, skipping disabled ones. Home and End go to the first and last. Space and Enter select
  the selected tab again. A circle beside the bar is a stop of its own.
- **Pointer.** A mouse over a tab washes its slot in `hoverColor`. The focus ring is `focusColor`.
- **Screen reader.** Every tab is a tab with its label and its selected state.
  `GlassTabDestination.semanticLabel` replaces the label, `GlassTabBar.semanticLabel` names the bar.
  A `GlassBadge` is read after the label.
- **Right to left.** Tabs run from the right, the circles change sides, and the arrows are mirrored.
- **Reduce Motion.** The lens slides from tab to tab as a flat plate and never lifts into glass.
  Neither the bar nor the minimized circle grows under a finger.
- **Increase Contrast.** The tint of the selected tab changes, and nothing else in the bar.

## Test it

`apple_liquid_glass_test` finds a tab by its `id` or its title. `scrollGlassContent` scrolls as a
finger does, which is what minimizes a bar:

```dart
testWidgets('a trip opens from its tab', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: TravelApp()));
  await tester.selectGlassTab('trips');
  expect(find.text('Lake Louise'), findsOneWidget);
});

testWidgets('the search finds a place', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: PlacesApp()));
  await tester.openGlassSearch();
  await tester.enterGlassText(find.byType(GlassSearchField), 'spain');
  expect(find.text('Cala Morell, Spain'), findsOneWidget);
  await tester.closeGlassSearch();
});
```

`openGlassSearch` needs the magnifier of a bar or a search field on the screen. In a window with a
[sidebar](widgets/tab-scaffold) the search is a row: tap it instead, and the field shows.

## Reference

Parameters of `GlassTabBar`:

- `destinations`: `List<GlassTabDestination>`, required. The tabs, of which the bar shows two to five: those a sidebar alone shows (`GlassTabDestination.sidebarOnly`) it leaves out.
- `selectedIndex`: `int?`, required. The position of the selected tab in `destinations`, clamped to them, or null for none.
- `onDestinationSelected`: `ValueChanged<int>?`, required. Called with the position in `destinations` of the tab the user selects or reselects; null disables the bar.
- `style`: `GlassTabBarStyle?`. The look, over the theme's and the bar's defaults.
- `statesController`: `WidgetStatesController?`. Where the bar writes its states, or null for its own.
- `focusNode`: `FocusNode?`. The bar's focus node, or null for its own.
- `autofocus`: `bool`, by default `false`. Whether the bar takes focus when it first appears.
- `semanticLabel`: `String?`. What accessibility reads for the bar as a whole.
- `minimizeBehavior`: `GlassTabBarMinimizeBehavior`, by default `GlassTabBarMinimizeBehavior.never`. When the bar minimizes as the content under it scrolls; `GlassTabBarMinimizeBehavior.never` does not minimize, as an iPhone tab bar that does not opt in.
- `bottomAccessory`: `Widget?`. The content of the glass accessory above the bar (UIKit `bottomAccessory`, SwiftUI `tabViewBottomAccessory`), or null.
- `accessoryBuilder`: `GlassTabBarAccessoryBuilder?`. Customizes the chrome and surface of `bottomAccessory`, or null for the default glass capsule.
- `trailing`: `GlassTabBarTrailing?`. What stands at the trailing end, beside the bar on one glass group: a search tab (`GlassTabBarSearch`), an action (`GlassTabBarAction`) or a circle of the app's (`GlassTabBarCustomTrailing`); null for none.

### RawGlassTabBar

Parameters of `RawGlassTabBar`:

- `itemCount`: `int`, required. The number of tabs.
- `selectedIndex`: `int?`, required. The selected tab, clamped to the tabs, or null for none (`RawGlassSelector.selectedIndex`).
- `onChanged`: `ValueChanged<int>?`, required. Called with the tab the user selects; with `onReselected` null too, the tabs are disabled.
- `itemBuilder`: `GlassSelectorItemBuilder`, required. Builds each tab, as it stands in the bar and as the lens and the circle of a minimized bar show it (`GlassSelectorItemDetails.isCopy`).
- `builder`: `GlassSelectorBuilder`, required. Builds the look of the bar: what the tabs stand on, and their lens.
- `onReselected`: `ValueChanged<int>?`. Called with the selected tab when the user selects it again (`RawGlassSelector.onReselected`); a tap on the circle of a minimized bar expands it instead.
- `disabledItems`: `Set<int>`, by default `const {}`. The tabs that cannot be selected.
- `itemKeys`: `List<Object>?`. What identifies each tab across changes of the tabs, or null to identify them by position (`RawGlassSelector.itemKeys`).
- `metrics`: `GlassTabBarMetrics`, by default `GlassTabBarMetrics.compact`. The numbers the bar lays itself out by; `GlassTabBar.metricsOf` has those of the window.
- `minimizeBehavior`: `GlassTabBarMinimizeBehavior`, by default `GlassTabBarMinimizeBehavior.never`. When the bar minimizes as the content under it scrolls.
- `scroll`: `ValueListenable<MotionScroll?>?`. The scroll view whose scrolling minimizes the bar, or null for none; `GlassContentScroll.maybeFollowedOf` finds the page's.
- `statusBarTaps`: `Listenable?`. Notifies as the content is about to scroll to its top from afar, which expands the bar at once, or null for nothing that does; `GlassContentScroll.maybeStatusBarTapsOf` tells of the taps on the status bar.
- `trailingBuilder`: `GlassTabBarTrailingBuilder?`. Builds what stands in a circle at the trailing end, or null for none.
- `accessory`: `Widget?`. What stands on an accessory above the bar, or null for none; it takes an `accessoryBuilder`.
- `accessoryBuilder`: `GlassTabBarAccessoryBuilder?`. Builds the `accessory`, and what it stands on.
- `groupBuilder`: `GlassTabBarGroupBuilder?`. Builds something around the tabs and the trailing, such as a `GlassContainer`, in which the glass of both runs together as it comes close; null for nothing.
- `statesController`: `WidgetStatesController?`. Where the tabs publish their states, or null for their own (`RawGlassSelector.statesController`).
- `focusNode`: `FocusNode?`. The focus node of the tabs, or null for their own.
- `autofocus`: `bool`, by default `false`. Whether the tabs take focus when the bar first appears.
- `semanticLabel`: `String?`. What accessibility reads for the tabs as a whole.
- `itemLabels`: `List<String?>?`. What accessibility reads for each tab, or null for none; the tabs' own semantics are not read.
- `itemValues`: `List<String?>?`. What accessibility reads after each tab's label, such as a badge's count, or null for none.
- `largeContentBuilder`: `NullableIndexedWidgetBuilder?`. Builds what shows in the middle of the window while a finger rests on a tab at an accessibility text size (`RawGlassSelector.largeContentBuilder`).

### GlassTabDestination

Parameters of `GlassTabDestination`:

- `icon`: `Widget`, required. The tab's glyph, 24 points by default, 20 beside the title of a wide bar.
- `label`: `Widget`, required. The tab's title.
- `selectedIcon`: `Widget?`. The glyph the tab shows inside the selection lens (UIKit `selectedImage`), or null for `icon`.
- `badge`: `Widget?`. A mark at the top trailing corner of the glyph, or over the end of a wide bar's title, usually a `GlassBadge`.
- `enabled`: `bool`, by default `true`. Whether the tab can be selected.
- `semanticLabel`: `String?`. What accessibility reads for the tab; null reads the text of its label: a [`Text`](https://api.flutter.dev/flutter/widgets/Text-class.html)'s, or an `Icon`'s semantic label.
- `id`: `String?`. What tells the tab apart across changes of the destinations, or null to tell it by its position.
- `atSidebarEnd`: `bool`, by default `false`. Whether a tab sidebar stands the tab's row at its end, below the others, as an account tab stands; a tab bar keeps the tabs' order.
- `sidebarOnly`: `bool`, by default `false`. Whether a tab sidebar alone shows the tab, and a tab bar and iPhone Duo's column leave it out, as UIKit's `UITab.Placement.sidebarOnly` and SwiftUI's `defaultVisibility(.hidden, for: .tabBar)` do: an app with more tabs than a bar has room for gives both the same destinations.
- `prominent`: `bool`, by default `false`. Whether a tab bar draws the tab in a glass circle of its own at the trailing side instead of among the others, as UIKit's `prominentTabIdentifier` and SwiftUI's prominent tab role do: 62 points across, where a search tab's circle stands.
- `drop`: `GlassTabDrop<Object>?`. What the tab does with a thing dropped on it, on all of the tab in a bar and on the whole row in a sidebar; null for a tab that takes none.
- `group`: `GlassTabGroup?`. The group a sidebar stands the tab's row in, or null for a row of its own.
- `menuChildren`: `List<GlassMenuEntry>`, by default `const []`. The entries of the menu the tab's row in a sidebar opens, or none.

### GlassTabBarSearch

Parameters of `GlassTabBarSearch`:

- `controller`: `GlassSearchController`, required. The search the tab opens and its field edits.
- `field`: `Widget?`. The search field, such as a `GlassSearchField` of `controller` with the app's prompt, focus node or `onSubmitted`, or null for a plain `GlassSearchField` of `controller`. A `GlassSearchField` given here takes `controller` as its own.
- `statesController`: `WidgetStatesController?`. Where the search circle writes its states, or null for its own.
- `focusNode`: `FocusNode?`. The focus node of the search circle, or null for its own. The circle takes no focus while the search is open.

### GlassTabBarAction

Parameters of `GlassTabBarAction`:

- `icon`: `Widget`, required. The circle's glyph, a tab's size (24 points, 20 beside a wide bar) and in the label color by default, or on a `prominent` action the color that reads on its tint.
- `semanticLabel`: `String`, required. What accessibility reads for the circle.
- `onPressed`: `VoidCallback?`, required. Called when the circle is pressed; null disables it.
- `atSidebarStart`: `bool`, by default `false`. Whether a tab sidebar stands the action's row first, above the tabs, as a compose row stands; false stands it after the tabs.
- `zoomSource`: `MotionSource?`. The source a sheet or a `GlassPageRoute` grows out of and goes back into: the circle, or the sidebar's row where that shows; null for none.
- `statesController`: `WidgetStatesController?`. Where the circle, or the sidebar's row, writes its states, or null for its own.
- `focusNode`: `FocusNode?`. The focus node of the circle, or of the sidebar's row, or null for its own.

- GlassTabAccessoryPlacement: Where a tab bar's bottom accessory stands.
- GlassTabBar: An iOS 27 tab bar: two to five tabs on a floating glass bar, the selected one under a lens.
- GlassTabBarAccessory: The bottom accessory as a `GlassTabBar` draws it: a glass capsule that goes between its places above the bar and beside the minimized circle, and the content on it, which stands in the place the glass heads for and is clipped to the glass on its way.
- GlassTabBarAccessoryBuilder: Builds the accessory of a tab bar, which fills the box it is given: what the accessory stands on goes where `GlassTabBarAccessoryDetails.frame` says.
- GlassTabBarAccessoryDetails: A tab bar's bottom accessory as it is built: where its glass is on its way between its two places, and where its content stands.
- GlassTabBarAction: A glass circle at the trailing end of a `GlassTabBar` that runs an action, where a search tab's circle stands (`GlassTabBar.trailing`).
- GlassTabBarCustomTrailing: A circle of the app's at the trailing end of a `GlassTabBar`, on the bar's glass group: it shrinks as the bar minimizes (62 to 48 points) and stands beside an inline accessory as an action's circle does.
- GlassTabBarGroupBuilder: Builds something around the tabs of a tab bar and its trailing, such as a `GlassContainer` whose islands both are.
- GlassTabBarGroupDetails: The tabs of a tab bar and its trailing, as one group.
- GlassTabBarItem: A tab as a `GlassTabBar` draws it: its glyph over its title, or beside it in a wide bar, with its badge; for a `GlassTabDestination.prominent` tab, the glass circle that holds them, a button of its own.
- GlassTabBarItemBuilder: Builds a tab of a `GlassTabBar` from `details` (`GlassTabBarStyle.itemBuilder`).
- GlassTabBarItemDetails: A tab of a `GlassTabBar` as its `GlassTabBarStyle.itemBuilder` draws it.
- GlassTabBarMinimizeBehavior: When a tab bar minimizes to its selected tab while the content under it scrolls.
- GlassTabBarSearch: The search tab of a `GlassTabBar`: a glass circle at the trailing end that turns into a search field (`GlassTabBar.trailing`).
- GlassTabBarStyle: The look of a `GlassTabBar`, like Flutter's `ButtonStyle`.
- GlassTabBarTrailing: What stands at the trailing end of a `GlassTabBar`, beside the bar on one glass group (`GlassTabBar.trailing`).
- GlassTabBarTrailingBuilder: Builds what stands at the trailing end of a tab bar, in the circle the bar lays out there.
- GlassTabBarTrailingDetails: What stands at the trailing end of a tab bar, as it is built: how far the bar has minimized, and what expands it again.
- GlassTabDestination: One tab of a `GlassTabBar`, or a row of a `GlassTabSidebar`.
- GlassTabDrop: Takes the things of a drag that are dropped on a tab (`GlassTabDestination.drop`), such as a photo on the tab of an album.
- RawGlassTabBar: A tab bar with the behavior of iOS 27's and no look of its own: the tabs under their lens, the circle it minimizes into, a circle beside it and an accessory above it. The builders decide how each of them looks.
