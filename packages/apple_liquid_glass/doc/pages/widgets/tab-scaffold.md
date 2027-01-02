---
title: Tabs and sidebar
words: CupertinoTabScaffold, NavigationRail, NavigationDrawer, Drawer, sidebar, TabView, CupertinoTabView, NavigationDestination
names: GlassSelectTabIntent, GlassTab, GlassTabController, GlassTabGroup, GlassTabLayout, GlassTabLayoutPolicy, GlassTabLayoutState, GlassTabPlacement, GlassTabScaffold, GlassTabSidebar, GlassTabSidebarBuilder, GlassTabSidebarDetails, GlassTabSidebarEntry, GlassTabSidebarPanel, GlassTabSidebarRow, GlassTabSidebarRowBuilder, GlassTabSidebarRowDetails, GlassTabSidebarStyle, GlassTabStack, GlassTabs, RawGlassTabSidebar
---

# Tabs and sidebar

The frame of an app with tabs. A tab bar on a phone, a sidebar in a wide window, and each tab keeps its own stack of pages through both.

*Recording: A pointer drags a window from the width of a phone to the width of an iPad. The tab bar at the bottom gives way to a sidebar, and the photos fill the new width; dragged back, the bar returns.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/tab_scaffold/_photos.dart';
import 'package:glass_docs_demos/demos/tab_scaffold/_window.dart';

class const PhotosApp({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassTabScaffold(
    layout: const GlassTabLayoutPolicy.desktop(),
    tabs: [
      GlassTab(
        id: 'library',
        icon: const Icon(CupertinoIcons.photo),
        selectedIcon: const Icon(CupertinoIcons.photo_fill),
        label: const Text('Library'),
        builder: (context) => const PhotoGrid('Library'),
      ),
      GlassTab(
        id: 'places',
        icon: const Icon(CupertinoIcons.map),
        selectedIcon: const Icon(CupertinoIcons.map_fill),
        label: const Text('Places'),
        badge: const GlassBadge.count(3),
        builder: (context) => const PhotoGrid('Places', from: 2),
      ),
      GlassTab(
        id: 'shared',
        icon: const Icon(CupertinoIcons.person_2),
        selectedIcon: const Icon(CupertinoIcons.person_2_fill),
        label: const Text('Shared'),
        builder: (context) => const PhotoGrid('Shared', from: 4),
      ),
    ],
  );
}
```

[`PhotoGrid`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_scaffold/_photos.dart#L7) is in a file beside this one.

## Use it

`GlassTabScaffold` is usually the `home` of an app. Give it a `GlassTab` for each place your app has,
two to five on a phone:

- `id` names the tab. Its pages, its state and its saved layout go by it, so you can reorder, add and
  remove tabs and each keeps what it had.
- `icon` and `label` are what the bar and the sidebar show. `selectedIcon`, `badge`, `enabled` and
  the rest of a `GlassTabDestination` work as on the [tab bar's page](widgets/tab-bar).
- `builder` builds the tab's first page, usually a [`GlassPageScaffold`](widgets/page-scaffold).

A tab is built when it is first selected. After that it stays: scroll positions, text and pages are
there when the user comes back. While it is out of sight its animations are paused.

The [tab bar](widgets/tab-bar) of the scaffold is set up by parameters of the same names:
`minimizeBehavior`, `bottomAccessory` and `accessoryBuilder`. Its look is `tabBarStyle`, and what else
is the bar's alone starts with `tabBar` too. The circle beside the tabs is `search` or `action`, one of
the two.

A floating tab bar covers the toolbar of a page.
[Toolbar](widgets/toolbar#use-it) says where the buttons of such a page can go.

## Open pages inside a tab

*Recording: A tap on an album opens its photo over the list, under the same tab bar. A tap on the selected tab goes back to the list.*

```dart
GestureDetector(
  onTap: () => GlassTabStack.of(context).push(
    GlassPage<void>(child: AlbumView(album, _photos[album]!)),
  ),
```

The whole demo: [`tab_scaffold/stack.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_scaffold/stack.dart).

Every tab is a stack of pages. `GlassTabStack.of` finds the one your widget is on:

- `GlassTabStack.push` opens a `GlassPage` on top of the page that asked. Whatever stood above that
  page goes, so a list beside its detail replaces the detail.
- `GlassTabStack.pop` takes the page off, `GlassTabStack.popToRoot` all of them.
- `GlassTabStack.tab`, `GlassTabStack.depth` and `GlassTabStack.page` say where you are. The first
  page has depth 0.

`GlassTabStack.maybeOf` gives null outside a scaffold.

`Navigator.push` and `Navigator.pushNamed` work in a tab too, with the named routes of your app. A page
pushed that way stands on the page that pushed it and is in no list of `GlassTabController`.

A tap on the selected tab goes back to its first page. Set `GlassTab.onReselected` to do something
else, such as scrolling to the top. The callback then replaces the popping.

### Open a page from outside

A link or a notification has no context on a tab. Give the scaffold a `GlassTabController` and write
to it:

```dart
void openTrip(String id) {
  controller
    ..selectedTab = 'trips'
    ..setPages('trips', [GlassPage<void>(child: TripPage(id))]);
}
```

`GlassTabController.push`, `GlassTabController.pop` and `GlassTabController.popToRoot` change one
tab's pages, and `GlassTabController.pagesOf` lists them. The scaffold writes to the controller too.
A tap on the bar or a back swipe reaches its listeners.

### Find the tabs from a widget

`GlassTabs.of` gives a widget in the scaffold all of its tabs, so you need not pass the list down. It works
on a page of a tab, on a page pushed there, on the search page and in the sidebar. This is a list of the
tabs in one [group](#group-the-rows):

```dart
class AlbumList extends StatelessWidget {
  const AlbumList({super.key});

  @override
  Widget build(BuildContext context) {
    final tabs = GlassTabs.of(context);
    return GlassListSection(
      header: const Text('Albums'),
      children: [
        for (final tab in tabs.all)
          if (tab.group?.id == 'albums')
            GlassListRow(
              leading: tab.icon,
              title: tab.label,
              onPressed: () => tabs.select(tab.id),
            ),
      ],
    );
  }
}
```

- `GlassTabs.all` has every `GlassTab` in your order, those that only the sidebar shows too.
- `GlassTabs.selected` is the tab whose page shows, null while the search page does. The widget builds
  again when it changes.
- `GlassTabs.select` does what a tap on the tab's row does: it closes the search, and the tab that is
  selected already goes back to its first page.
- `GlassTabs.controller` is the scaffold's `GlassTabController`, yours or its own.

A sheet or an alert stands over the scaffold. Take the tabs before you show it and hand them in.
`GlassTabs.maybeOf` gives null outside a scaffold.

### Keep the pages in your own state

If your pages come from a store or a router, give a tab `pages` and `onDidRemovePage`. The scaffold
then holds no copy. It shows your list and tells you which page the user took off:

```dart
GlassTab(
  id: 'trips',
  icon: const Icon(CupertinoIcons.airplane),
  label: const Text('Trips'),
  builder: (context) => const TripList(),
  pages: [
    for (final id in openTrips)
      GlassPage<void>(key: ValueKey(id), child: TripPage(id)),
  ],
  onDidRemovePage: (page) =>
      setState(() => openTrips.remove((page.key! as ValueKey<String>).value)),
)
```

Give pages a key, as in a `Navigator`. A page without one is matched by its place in the list.
`GlassTabStack.push` is an error on such a tab: add the page to your list instead.

go_router keeps a navigator for each tab itself. [With a router](guide/router) puts those into the
tabs of this scaffold.

## Show a list beside its pages

*Recording: A wide window with a list of hikes at the left and a photo of the selected one at the right. A tap on another hike changes the photo.*

```dart
GlassTab(
  id: 'hikes',
  icon: const Icon(CupertinoIcons.map),
  selectedIcon: const Icon(CupertinoIcons.map_fill),
  label: const Text('Hikes'),
  builder: (context) => const HikeList(),
  detailPlaceholderBuilder: (context) => const HikePhoto(
    Photo.alpine,
    'Where to next?',
  ),
),
```

The whole demo: [`tab_scaffold/list_detail.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_scaffold/list_detail.dart).

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

Give a tab a `detailPlaceholderBuilder` and it is a list with a detail. Where there is room, its
first page stands in a column and the pages it opens stand beside it. The placeholder fills that
place until something is opened. It already stands on a page with an empty navigation bar, so return
only its content. In a narrow window the same pages cover the list, and they keep their state on the
way.

A page with a [`source`](widgets/page-route#zoom-out-of-a-card) grows out of its card where it covers the list.
Beside the list it is there at once, and the card stays in its place.

A button hides and shows the column. Set `GlassTab.showsListButton` to false to keep it always in
place. The user can also drag the edge between the two.
`GlassTabController.splitOf` holds the column's width and whether it shows.

The columns are those of a [`GlassSplitView`](widgets/split-view).

## Decide where the tabs go

`layout` takes a `GlassTabLayoutPolicy`. It looks at the size and the `GlassEnvironment`, never at
the platform, so a window of one size lays out the same on every desktop and in a browser. Two
policies are ready to use, `GlassTabLayoutPolicy.automatic` and `GlassTabLayoutPolicy.desktop`:

| Window | Automatic | Desktop |
| --- | --- | --- |
| Under 668 points wide | bar at the bottom | bar at the bottom |
| A phone held sideways | bar at the bottom | sidebar beside the content |
| An iPhone Duo with its [column](#in-the-column-of-an-iphone-duo) | in the column | in the column, unfolded a sidebar beside the content |
| 668 points and wider | wide bar at the bottom | sidebar beside the content |
| 1024 and wider, and not taller than wide | sidebar beside the content | sidebar beside the content |

The two also treat the sidebar differently:

- Under `GlassTabLayoutPolicy.automatic` its button hides it: it slides out past the side of the
  window, and the button stays. The choice lasts as long as the scaffold does, and a
  [saved layout](#let-the-user-size-the-sidebar) leaves it out.
- Under `GlassTabLayoutPolicy.desktop` it folds into a rail of icons, and a saved layout keeps the
  choice.

`GlassTabLayoutPolicy.automatic` is the default and follows iOS and iPadOS, except where iPadOS moves
the tabs to the top of the window: there they stay at the bottom. Take `GlassTabLayoutPolicy.desktop`
for an app that lives in windows.

`GlassTabLayoutPolicy.custom` takes a function that returns a `GlassTabLayout`:

```dart
GlassTabScaffold(
  layout: GlassTabLayoutPolicy.custom(
    (environment, size) => size.width < 900
        ? const GlassTabLayout.bottom()
        : const GlassTabLayout.sidebar(beside: true, hides: false),
    remembersSidebar: true,
  ),
  tabs: tabs,
)
```

`GlassTabLayout.bottom` is the bar. `GlassTabLayout.column` is the column of an iPhone Duo, and the bar
in a window without one. `GlassTabLayout.sidebar` is the sidebar, `beside` the content or over it. Over
the content it dims what it covers, and a tap there hides it. `GlassTabLayout.none` draws neither, for
[a bar or a sidebar of your own](#stand-your-own-panel-around-the-tabs). The rest are sizes and what a hand
may do:

Fields of `GlassTabLayout`:

- `placement`: `GlassTabPlacement`. Where the tabs go.
- `sidebarBeside`: `bool`. Whether the sidebar stands beside the content and shows by itself, where `placement` is `GlassTabPlacement.sidebar`.
- `sidebarHides`: `bool`. Whether the sidebar hides, leaving its button alone.
- `sidebarFolds`: `bool`. Whether the sidebar folds into a rail of icons.
- `sidebarWidth`: `GlassWidthRange`. The sidebar's widths.
- `railWidth`: `double`. The width of the sidebar folded into a rail.
- `minContentWidth`: `double`. The width the sidebar leaves the content beside it at the least.
- `sidebarPanel`: `GlassTabSidebarPanel`. What the sidebar stands on.
- `sidebarMargin`: `double`. The room between a floating sidebar and the window's edges, and between it and the content beside it.
- `list`: `GlassSplitViewMode`. How a tab with a `GlassTab.detailPlaceholderBuilder` shows its root page, the list, beside the pages it opens: as one stack where its pages cover it, or as a split view's primary column.
- `listWidth`: `GlassWidthRange`. A list's widths beside its pages.

`GlassTabLayout.placement` is one of:

Values of `GlassTabPlacement`:

- `bottom`: A tab bar floating over the bottom of the content, each tab one stack or a list beside its pages, as on an iPhone.
- `column`: The foot of iPhone Duo's column of bars, the tabs one under another in a glass of their own at the side of the window the column runs along (`GlassEnvironment.barColumn`), under the items of the page's bars.
- `sidebar`: A tab sidebar, which folds into a rail of icons and hides to leave its button alone, as its `GlassTabLayout` allows.
- `none`: Nowhere: the scaffold shows the selected tab and draws neither a bar nor a sidebar, for an app whose own stands around the tabs (`GlassTabScaffold.chromeBuilder`).

A page that wants to know reads `GlassTabScaffold.maybeLayoutOf`. For a policy of your own that is
constant or compares by value, extend `GlassTabLayoutPolicy` and override
`GlassTabLayoutPolicy.resolve`.

### In the column of an iPhone Duo

The tabs stand one under another at the foot of
[the column](guide/environment#the-iphone-duos-bar-column), below the buttons of the page. They show
their icons alone, and a screen reader reads their labels. Rest a finger on the tabs, or slide it along
them, and they open: they grow, their labels come in, and the tab under the finger is selected as it
lifts.

- A `prominent` tab stands in a circle of its own under the others, and so do the search tab and the
  `action`.
- A tap on the search tab opens the page of `searchBuilder` with the keyboard and the field above it. On
  the outer display the close button goes back to the tab you came from. On the inner display it puts
  the keyboard away, and the field waits at the bottom of the page until you tap another tab.
- The `bottomAccessory` lies at the bottom of the content, in the middle beside the column. Its glass is
  as wide as what you put on it: give it an `Expanded`, or another widget that takes all the room, for a
  strip across the page.
- `minimizeBehavior` does nothing: the tabs take no height from the content.
- A page with `hidesTabBar` gives their place to its toolbar.

### Keep rows clear of the sidebar

The sidebar lies over the page, so a photo or a background runs on under its glass. What has to stay
clear reads the width of the sidebar from the side padding of `MediaQuery`. A `GlassNavigationBar` and
a `GlassListSection` do that by themselves. The rows of a plain `ListView` don't: they start at the
edge of the window, under the sidebar. Wrap them in a `SliverSafeArea`:

```dart
CustomScrollView(
  slivers: [
    SliverSafeArea(sliver: SliverList.list(children: rows)),
  ],
)
```

It also keeps them clear of the bars at the top and the bottom.

While the sidebar shows or hides, or a hand moves its edge, the padding changes in every frame. The photo
under the glass stands still, and only what reads the padding builds again, so read it low in the tree, as
`SafeArea` does.

## Let the user size the sidebar

*Recording: A finger drags the edge of the sidebar to the left. Past its minimum the sidebar folds into a rail of icons; dragged back out, the titles return.*

```dart
layout: const GlassTabLayoutPolicy.desktop(
  sidebarWidth: GlassWidthRange(min: 220, preferred: 260, max: 340),
  railWidth: 76,
),
```

The whole demo: [`tab_scaffold/sidebar.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_scaffold/sidebar.dart).

The sidebar's edge follows the hand between the minimum and the maximum of
`GlassTabLayout.sidebarWidth`. 50 points past the minimum it folds into a rail of icons. Where the
layout lets it hide, 50 points past the rail hide it and leave its button. The same drag brings it back
at the width it had, and a double tap on the edge resets it. `resizable: false` turns off this drag
and the one of the list column. The buttons stay.

To open the app the way it was left, store what the controller says:

```dart
controller.layoutState = GlassTabLayoutState.fromJson(saved);
controller.addListener(() => store(controller.layoutState.toJson()));
```

`GlassTabLayoutState` holds only what the user chose: the width of the sidebar, whether it is a rail,
which groups are collapsed, the list column of each tab and, under a policy that remembers the sidebar, whether it shows. What
they left alone still follows the layout.

The same choices are on the controller as `GlassTabController.showsSidebar`,
`GlassTabController.sidebarWidth` and `GlassTabController.showsSidebarAsRail`. Set them to move the
sidebar from code.

**State restoration** With a `restorationId` the scaffold restores the selected tab and, by each tab's `id`, what the tab's
first page restores. Pages you pushed don't come back: to restore those too, keep them in your own
state and pass them as [`pages`](#keep-the-pages-in-your-own-state). If you pass a controller,
restoring the selected tab is up to you as well.

## Group the rows

*Recording: A tap on the header Albums slides its three rows under it, another tap brings them back. A hold on the row Lakes lifts it out of the sidebar over a menu with Move to the Top and Delete.*

```dart
for (final (index, album) in _albums.indexed)
  GlassTab(
    id: album,
    icon: const Icon(CupertinoIcons.rectangle_stack),
    label: Text(album),
    group: const GlassTabGroup(id: 'albums', label: Text('Albums')),
    menuChildren: [
      GlassMenuItem(
        title: 'Move to the Top',
        icon: const Icon(CupertinoIcons.arrow_up),
        enabled: index > 0,
        onPressed: () => setState(() {
          _albums
            ..remove(album)
            ..insert(0, album);
        }),
      ),
      GlassMenuItem(
        title: 'Delete',
        icon: const Icon(CupertinoIcons.trash),
        destructive: true,
        onPressed: () => setState(() => _albums.remove(album)),
      ),
    ],
    builder: (context) => PhotoGrid(album, from: index + 1),
  ),
```

The whole demo: [`tab_scaffold/groups.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_scaffold/groups.dart).

[`PhotoGrid`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_scaffold/_photos.dart#L7) is in a file beside this one.

Give the tabs that belong together one `GlassTabGroup` as their `group`. In the sidebar they stand under
its header, below the tabs without a group. A tap on the header hides the rows and shows them again.
With `collapsible` off the header is a heading alone.

The bar and iPhone Duo's column know no groups: they show the tabs in the order of `tabs`. So put the
tabs in the order a bar should have, and [keep the ones it has no room for](#keep-tabs-out-of-the-bar)
out of it. If a tab is selected while its row is hidden, its page shows and the group stays collapsed.

`GlassTabController.collapsedGroups` is the set of groups that are collapsed, by their ids. Set it to
collapse or open them from code; the rows move as they do under a tap. The
[saved layout](#let-the-user-size-the-sidebar) keeps it too. A `GlassTabSidebar` without the scaffold
has `collapsedGroups` and `onCollapsedGroupsChanged` in place of the controller.

### Give a row a menu

`menuChildren` of a tab or a group are the entries of a [context menu](widgets/context-menu) on its row
or header. A hold opens it, as does a right click, and Shift+F10 or the context menu key on the focused
row. A screen reader finds the items as actions of the row. A bar shows no menu, so give what the menu
does a place on the tab's page as well.

## Keep tabs out of the bar

A sidebar has room for every album, a bar for five tabs. Set `sidebarOnly` on a tab that only the sidebar
shows:

```dart {12}
GlassTabScaffold(
  controller: controller,
  tabs: [
    library,
    settings,
    for (final album in albums)
      GlassTab(
        id: album,
        icon: const Icon(CupertinoIcons.rectangle_stack),
        label: Text(album),
        group: const GlassTabGroup(id: 'albums', label: Text('Albums')),
        sidebarOnly: true,
        builder: (context) => AlbumPage(album),
      ),
  ],
)
```

The bar and iPhone Duo's column leave the tab out. A phone has no sidebar, so give the tab a way in on
another page, such as [the list of albums](#find-the-tabs-from-a-widget) at the top of the library.
`GlassTabScaffold.maybeLayoutOf` tells that page whether the sidebar stands there already.

While such a tab is selected, no tab of the bar is marked, and a tap on any of them leaves it. A window that
gets too narrow for the sidebar keeps the tab's page, and the row is marked again when the sidebar is back.

`GlassSelectTabIntent.at` and the number shortcuts count all of `tabs`, so put the ones of the bar first.

## Stand the sidebar on something else

*Recording: A sidebar on a panel of glass that floats 12 points inside the window, photos beside it.*

```dart
layout: const GlassTabLayoutPolicy.desktop(
  sidebarPanel: GlassTabSidebarPanel.floating,
  sidebarMargin: 12,
),
```

The whole demo: [`tab_scaffold/panel.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_scaffold/panel.dart).

`GlassTabSidebarPanel` says what the sidebar stands on:

Values of `GlassTabSidebarPanel`:

- `glass`: Glass to the window's edges, as UIKit draws its sidebar.
- `flush`: Part of the window: an opaque fill (`GlassTabSidebarStyle.backgroundColor`) and a hairline on the content's side, no glass.
- `floating`: Glass `GlassTabLayout.sidebarMargin` from the window's edges, its corners concentric with the window's where they are known (`GlassEnvironment.windowCornerRadius`) and the button's elsewhere; the content stands beside it, the margin past it.

A sidebar over the content floats on every panel but `GlassTabSidebarPanel.glass`.

## Fill the sidebar

*Recording: A sidebar titled Expeditions whose rows are photos of a desert, a lake and a cove.*

```dart
sidebarHeader: const Padding(
  padding: EdgeInsets.fromLTRB(10, 0, 10, 12),
  child: Text(
    'Expeditions',
    maxLines: 1,
    softWrap: false,
    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
  ),
),
sidebarRowBuilder: (context, row) {
  final index = row.index;
  if (index == null) return GlassTabSidebarRow(details: row);
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: PhotoRow(
      photo: _tabs[index].$3,
      selected: row.isSelected,
      open: row.open,
      title: row.destination.label,
    ),
  );
},
```

The whole demo: [`tab_scaffold/custom_rows.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_scaffold/custom_rows.dart).

- `sidebarHeader` stands above the rows, `sidebarFooter` at the bottom.
- `GlassTab.atSidebarEnd` moves a tab's row down there too, above the footer: an account, an archive.
- `sidebarTopBackground` fills the band beside the sidebar's button. On a desktop, put the area that
  drags the window there.
- `sidebarToggleIcon` is the icon of the button that shows and hides the sidebar, in place of the
  system's sidebar symbol.
- `search` and `action` become rows. The search field moves into the navigation bar of the page that
  `searchBuilder` builds, so give that page a `GlassNavigationBar`. Without one there is no field.
- `bottomAccessory` leaves the sidebar alone and floats over the bottom of the content, always on the
  stock glass: `accessoryBuilder` is for the bar.

`sidebarStyle` colors the stock rows. `GlassTabSidebar.styleFrom` makes a `GlassTabSidebarStyle` from
plain values:

```dart
GlassTabScaffold(
  sidebarStyle: GlassTabSidebar.styleFrom(
    indicatorColor: brand,
    selectedForegroundColor: const Color(0xFFFFFFFF),
    rowHeight: 52,
  ),
  tabs: tabs,
)
```

Fields of `GlassTabSidebarStyle`:

- `backgroundColor`: `Color?`. What the sidebar's panel is filled with: the opaque fill of a `GlassTabSidebarPanel.flush` panel, the scaffold's background by default, and a tint over a glass one, none by default.
- `separatorColor`: `Color?`. The hairline a `GlassTabSidebarPanel.flush` panel draws on the content's side; `GlassColors.separator` by default.
- `indicatorColor`: `Color?`. The pill of the selected row; the accent by default.
- `quietIndicatorColor`: `Color?`. The pill of the selected row while the selection is quiet (`GlassTabSidebar.quietSelection`); `GlassColors.quaternarySystemFill`, UIKit's gray, by default.
- `foregroundColor`: `WidgetStateProperty<Color?>?`. The color of a row's title: the label of `GlassTheme.colorsOf` by default, and on an opaque pill of the selected row the color that reads on it.
- `iconColor`: `WidgetStateProperty<Color?>?`. The color of a row's glyph: the accent by default, and on an opaque pill of the selected row the color that reads on it.
- `overlayColor`: `WidgetStateProperty<Color?>?`. The wash over a row under a finger, a pointer or the focus, resolved with [`WidgetState.pressed`](https://api.flutter.dev/flutter/widgets/WidgetState.html#pressed), [`WidgetState.hovered`](https://api.flutter.dev/flutter/widgets/WidgetState.html#hovered) or [`WidgetState.focused`](https://api.flutter.dev/flutter/widgets/WidgetState.html#focused), as `ButtonStyle.overlayColor` is.
- `textStyle`: `WidgetStateProperty<TextStyle?>?`. The text style of a row's title: the theme's body style, 17 points, medium on the selected row, by default.
- `iconSize`: `double?`. The size of a row's glyph: 24 by default.
- `groupTextStyle`: `TextStyle?`. The text style of a group's title (`GlassTabGroup.label`), over the theme's body style: medium in the secondary label color by default, which its chevron takes too.
- `rowHeight`: `double?`. The height of a row at the default text size, which a `GlassTabSidebarRow` grows past with its text, and the width of its circle on the rail: 44 by default.
- `groupSpacing`: `double?`. The space above a group's header under other rows: 10 by default.
- `padding`: `EdgeInsetsGeometry?`. The room around the rows inside the sidebar: from its leading and trailing sides, from the top of its safe area, which leaves the sidebar's button its row, and from the bottom of it. 20, 63, 16 and 20 by default; the rail centers its rows instead of `padding`'s sides.

`sidebarRowBuilder` draws the rows your way. The sidebar still makes each row one button, with its
keys and its semantics. A `GlassTabSidebarRowBuilder` gets `GlassTabSidebarRowDetails`:

Fields of `GlassTabSidebarRowDetails`:

- `destination`: `GlassTabDestination`. The tab the row shows; on the action's row, the action's icon with its semantic label for a title, and on a group's header the group's label with an empty icon.
- `index`: `int?`. The tab's position in `GlassTabSidebar.destinations`, or null on the action's row and a group's header.
- `isSelected`: `bool`. Whether the row's tab is the selected one.
- `quietSelection`: `bool`. Whether the selection is quiet (`GlassTabSidebar.quietSelection`).
- `statesListenable`: `ValueListenable<Set<WidgetState>>`. The row's states as they change: pressed, hovered, focused, disabled.
- `open`: `double`. How far the sidebar stands open: 0 on the rail, where the row is a circle's width, 1 from `GlassTabSidebar.minWidth` up, and between them while a fold springs the sidebar's width.
- `openWidth`: `double`. The row's width at the narrowest sidebar with titles: content laid out at it and clipped by the row folds into the rail without reflowing, as the default row's title does.
- `style`: `GlassTabSidebarStyle`. The sidebar's style, its own over the theme's and the defaults, which a `GlassTabSidebarRow` draws the row in.
- `action`: `GlassTabBarAction?`. The action the row runs (`GlassTabSidebar.action`), or null on a tab's row.
- `group`: `GlassTabGroup?`. The group whose header the row is, or null on a tab's and the action's row.
- `isCollapsed`: `bool`. Whether the group's rows are hidden, on its header.

`open` goes from 0 on the rail to 1, so fade and shrink by it what the rail has no room for. The
stock row is `GlassTabSidebarRow`: return it for the rows you leave alone, or stack something over it.
A row of the scaffold's `action` has that action in `action` and no `index`, and the header of a group
has the group in `group`, `isCollapsed` and no `index` either.

For rows of more kinds than these, or a sidebar laid out another way, take
[the sidebar without its look](#a-sidebar-of-your-own).

## Stand your own panel around the tabs

*Recording: A narrow window with three tabs in a glass bar is dragged wider. The bar gives way to a panel at the left with a photo for each of six tabs; a tap on the photo Lakes shows the page Lakes beside it.*

```dart
  @override
  Widget build(BuildContext context) => GlassTabScaffold(
    layout: GlassTabLayoutPolicy.custom(
      (environment, size) => size.width < 668
          ? const GlassTabLayout.bottom()
          : const GlassTabLayout.none(),
    ),
    chromeBuilder: (context, child) => Row(
      children: [
        const SizedBox(
          width: 260,
          child: GlassPane(right: false, child: CoverPanel()),
        ),
        Expanded(child: GlassPane(left: false, child: child)),
      ],
    ),
    tabs: [
      for (final (index, (name, glyph)) in _tabs.indexed)
        GlassTab(
          id: name,
          icon: Icon(glyph),
          label: Text(name),
          sidebarOnly: index > 2,
          builder: (context) => PhotoGrid(name, from: index),
        ),
    ],
  );
}

class const CoverPanel({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final tabs = GlassTabs.of(context);
    return GridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      padding: const EdgeInsets.all(14) + MediaQuery.paddingOf(context),
      children: [
        for (final tab in tabs.all)
          RawGlassButton(
            isSelected: tab == tabs.selected,
            onPressed: () => tabs.select(tab.id),
            builder: (context, button) => Cover(
              _covers[tab.id]!,
              framed: button.states.contains(WidgetState.selected),
              child: button.label,
            ),
            child: tab.label,
          ),
      ],
    );
  }
}
```

The whole demo: [`tab_scaffold/own_panel.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_scaffold/own_panel.dart).

[`PhotoGrid`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_scaffold/_photos.dart#L7) is in a file beside this one.

Some apps want what neither the bar nor the sidebar can be: a wall of covers, a tree of folders, a dock. Where
the layout is `GlassTabLayout.none`, the scaffold draws no bar and no sidebar, and `chromeBuilder` builds what
stands there instead. Put `child`, the page of the selected tab, in it once. Without a `chromeBuilder` the
page fills the scaffold.

The tabs are the scaffold's as before. Each keeps its state and its pages while the window moves between the
stock bar and your panel, and [`GlassTabs.of`](#find-the-tabs-from-a-widget) gives your panel the tabs, the
selected one and `select`.

What your panel covers, the pages have to know:

- **Beside the page.** Wrap both sides in a [`GlassPane`](widgets/arrangement), as above. The panel then
  takes the safe area of its side of the window, and the page that of the others.
- **Over the page.** Give the `GlassPane` around `child` the width of the panel as `covered`. Backgrounds run on
  under the panel, and bars and lists keep clear of it.
- **Over the foot of the page.** A [`GlassFloatingTabBar`](widgets/floating-tab-bar) around `child` floats your bar over
  the pages, which clear its height, and takes it away under a page with `hidesTabBar`.

`GlassTabs.controller` holds the state a sidebar has: `GlassTabController.showsSidebar`,
`GlassTabController.sidebarWidth`, `GlassTabController.showsSidebarAsRail` and
`GlassTabController.collapsedGroups`. Draw your panel by them, and the
[saved layout](#let-the-user-size-the-sidebar) keeps them.

The page of `searchBuilder` has its field in its navigation bar, as beside the stock sidebar. Open it with
`GlassSearchController.openView`. The `action` and the `bottomAccessory` are yours to draw. The keys that
toggle the sidebar send a `GlassToggleSidebarIntent`: handle it with an `Actions` in your `chromeBuilder`.

### A sidebar without the scaffold

`GlassTabSidebar` is the sidebar by itself, for a shell of your own. It fills the box you give it,
and the width of the box decides how it draws: at `railWidth` it is a rail.

```dart
Row(
  children: [
    SizedBox(
      width: 260,
      child: GlassTabSidebar(
        destinations: destinations,
        selectedIndex: tab,
        onDestinationSelected: (index) => setState(() => tab = index),
        panel: GlassTabSidebarPanel.flush,
      ),
    ),
    Expanded(child: page),
  ],
)
```

Put a `GlassColumnDivider` on its edge if the user should drag it. With an `onToggle` it draws the
sidebar's button too, with your `toggleIcon` if you give one, and hiding or folding the box is then up
to you.

In a narrow window your shell shows a [`GlassTabBar`](widgets/tab-bar) instead, usually in a
[`GlassFloatingTabBar`](widgets/floating-tab-bar). The two take the same destinations and the same index,
and the bar leaves out those with `sidebarOnly`. They can also have a list each: pass the bar a null
`selectedIndex` while the page you show has no tab in it.

### A sidebar of your own

*Recording: A binder of cream paper with a dark spine, whose rows are dividers. The one of the page is of its paper and runs into it. A group of them closes and opens, and the spine folds into a narrow rail of glyphs and back.*

```dart
child: RawGlassTabSidebar<String>(
  railWidth: 72,
  minWidth: 250,
  entries: [
    GlassTabSidebarEntry.action(
      id: 'fold',
      semanticLabel: _folded ? 'Open the binder' : 'Fold the binder',
      onPressed: () => setState(() => _folded = !_folded),
    ),
    for (final name in _loose.keys) _tab(name),
    GlassTabSidebarEntry.header(
      id: 'garden',
      semanticLabel: 'Garden',
      expanded: _open,
      onExpandedChanged: (open) => withSpring(
        Spring.smooth,
        () => setState(() => _open = open),
      ),
    ),
    if (_open)
      for (final name in _garden.keys) _tab(name),
  ],
  builder: (context, details) {
    Widget flag(String id, String title, Widget glyph) => details.row(
      id,
      child: Flag(
        title: title,
        glyph: glyph,
        selected: id == _page,
        open: details.open,
        states: details.states(id),
      ),
    );
    return details.rows(
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 18),
        children: [
          MotionLayout(
            layoutBuilder: (context, children) =>
                Column(children: children),
            children: [
              flag(
                'fold',
                'My binder',
                const Icon(CupertinoIcons.book_fill),
              ),
              for (final MapEntry(:key, :value) in _loose.entries)
                flag(key, key, Icon(value)),
              flag(
                'garden',
                'Garden',
                MotionPosed(
                  pose: MotionPose(rotation: _open ? math.pi / 2 : 0),
                  child: const Icon(CupertinoIcons.chevron_right),
                ),
              ),
              if (_open)
                for (final MapEntry(:key, :value) in _garden.entries)
                  flag(key, key, Icon(value)),
            ],
          ),
        ],
      ),
    );
  },
),
```

The whole demo: [`tab_scaffold/binder.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tab_scaffold/binder.dart).

`RawGlassTabSidebar` is the sidebar without its look: the rows are one Tab stop with the arrows across
them, groups open and close, a row can have a context menu, and the width folds it into a rail.
`GlassTabSidebar` is this core with iOS's glass and its button on it. Import it from
`package:apple_liquid_glass/raw.dart`.

In a `GlassTabScaffold` it stands in the [`chromeBuilder`](#stand-your-own-panel-around-the-tabs), with a
row for each tab of `GlassTabs.of`.

Say first what the rows are, in the order the arrow keys go through them:

| `GlassTabSidebarEntry` | What the row is |
| --- | --- |
| `.tab` | One choice of the tabs. An arrow key that comes to it chooses it |
| `.header` | The header of the tabs after it, which shows and hides them. Leave the entries of hidden tabs out |
| `.action` | A button among the rows: a new album, or what folds the sidebar. The arrows come to it and do not press it |

Then draw them in `builder`. Give the widget that holds all rows to `details.rows`, a `ListView` in most
sidebars, and each row in it to `details.row` with the id of its entry. Anything can stand between the
rows, and a button over them goes around what `rows` returns. A screen reader reads the `semanticLabel` of an entry
and not your widget, unless you set `excludeChildSemantics` to false for a row with a control of its own:

Fields of `GlassTabSidebarDetails`:

- `constraints`: `BoxConstraints`. The box the sidebar is laid out in.
- `open`: `double`. How far the sidebar stands open: 0 on the rail, 1 from `RawGlassTabSidebar.minWidth` up, and between them while its width goes from one to the other.

The row of a tab is yours to draw: build it by your own selected tab, and let what follows a finger or the
mouse listen to `details.states`. A `GlassHighlightPaint` takes them as its `statesListenable`. Around
rows that slide as a group opens put a [`MotionLayout`](motion/layout): a row on its way takes a touch
where it will stand.

The sidebar fills the box you give it, and `details.open` says where the width of the box stands between
`railWidth` and `minWidth`. The width is yours to spring, as the demo does with a
[`MotionValueBuilder`](motion/values).

## Keyboard, pointer and screen reader

- **Toggle the sidebar.** Control-command-S on iOS and macOS sends a `GlassToggleSidebarIntent`. It
  hides or shows the selected tab's list column first, and the sidebar where there is none. Like the
  shortcuts below, it works while the focus is in the scaffold, where it is from the start.
- **Pick a tab by number.** `GlassSelectTabIntent` selects a tab by its id, `GlassSelectTabIntent.at`
  by its position. `GlassSelectTabIntent.numberShortcutsFor` binds command-1 to command-9, or
  control on other platforms. The scaffold doesn't bind these by itself:

```dart
GlassTabScaffold(
  shortcuts: {
    ...GlassToggleSidebarIntent.defaultShortcutsFor(defaultTargetPlatform),
    ...GlassSelectTabIntent.numberShortcutsFor(defaultTargetPlatform),
  },
  tabs: tabs,
)
```

- **Rows.** The sidebar's rows are one Tab stop. The up and down arrows, Home and End select. A group's
  header is a stop on their way that selects nothing: Space, Enter and the arrows across hide and show its
  rows.
- **The edge.** The sidebar's edge takes the focus, and the arrows step its width.
- **Focus.** Each tab remembers its own. If the focus is in a page when the tab changes, it moves to
  where it was in the new tab.
- **Text size.** The rows of the sidebar grow with the text size setting, and a title too wide for its row
  shrinks to fit. The bar does not grow: at the accessibility sizes a held tab
  [shows large](guide/accessibility#what-stays-small) in the middle of the window.

## Test it

`selectGlassTab` finds a tab in the bar, in the sidebar and in iPhone Duo's column, and opens a
hidden sidebar first. So one test can cover every layout. `GlassTestWindows` has the windows to run it in, and its `apply` gives
the test the size and the insets of one. Without it a test lays out in Flutter's 800 by 600:

```dart
for (final window in [GlassTestWindows.iPhone, GlassTestWindows.iPadFull]) {
  testWidgets('an album opens and closes on $window', (tester) async {
    window.apply(tester);
    await tester.pumpWidget(const GlassTestApp(home: Albums()));
    await tester.selectGlassTab('shared');

    await tester.tap(find.text('Winter'));
    await tester.settleMotion();
    expect(find.text('24 photos'), findsOneWidget);

    await tester.popGlassPage();
    expect(find.text('24 photos'), findsNothing);
  });
}
```

`toggleGlassSidebar` presses the sidebar's button, and `toggleGlassTabGroup` the header of a group.
`selectGlassTab` opens a collapsed group that hides its tab first. `openGlassContextMenu` with
`find.glassTab` or `find.glassTabGroup` opens the menu of a row.

## Reference

Parameters of `GlassTabScaffold`:

- `tabs`: `List<GlassTab>`, required. The tabs, of which two to five stand in a bar: the sidebar alone shows those with `GlassTab.sidebarOnly`.
- `controller`: `GlassTabController?`. The selected tab and the pages on each tab, or null for the scaffold's own.
- `restorationId`: `String?`. Restores the selected tab of the scaffold's own `controller` under this id, as a `CupertinoTabScaffold` restores its own, and the state each tab's root page keeps, by the tab's id, so a reorder of the tabs keeps it. Null restores nothing.
- `search`: `GlassTabBarSearch?`. The bar's search tab, or null for a bar without one; a scaffold has a search or an `action`, not both.
- `searchBuilder`: `WidgetBuilder?`. Builds the page of the search tab, shown while the search is open.
- `bottomAccessory`: `Widget?`. The content of the glass accessory above the bar (`GlassTabBar.bottomAccessory`), or null.
- `accessoryBuilder`: `GlassTabBarAccessoryBuilder?`. Customizes the chrome and surface of `bottomAccessory` above the bar and beside iPhone Duo's column of bars, or null for the default glass capsule (`GlassTabBar.accessoryBuilder`).
- `action`: `GlassTabBarAction?`. The action of a glass circle beside the bar, and of a row of the sidebar (`GlassTabBarAction`), or null.
- `sidebarHeader`: `Widget?`. What stands above the rows of the tab sidebar, such as the app's name (`GlassTabSidebar.header`), or null.
- `sidebarTopBackground`: `Widget?`. What fills the band at the top of the tab sidebar, under its button, such as an app's area that drags its window (`GlassTabSidebar.topBackground`), or null.
- `sidebarToggleIcon`: `Widget?`. The icon of the button that shows and hides the tab sidebar (`GlassTabSidebar.toggleIcon`), or null for the system's sidebar symbol.
- `sidebarFooter`: `Widget?`. What stands at the bottom of the tab sidebar, such as the account (`GlassTabSidebar.footer`), or null.
- `sidebarRowBuilder`: `GlassTabSidebarRowBuilder?`. Draws the rows of the tab sidebar an app's own way (`GlassTabSidebar.rowBuilder`), or null for `GlassTabSidebarRow`s.
- `sidebarStyle`: `GlassTabSidebarStyle?`. The look of the tab sidebar's rows (`GlassTabSidebar.style`), over the theme's `GlassTabSidebarStyle`.
- `minimizeBehavior`: `GlassTabBarMinimizeBehavior`, by default `GlassTabBarMinimizeBehavior.never`. When the bar minimizes as the content under it scrolls (`GlassTabBar.minimizeBehavior`); tabs in iPhone Duo's column never do.
- `tabBarStyle`: `GlassTabBarStyle?`. The bar's look, over the theme's and the bar's defaults.
- `tabBarSemanticLabel`: `String?`. What accessibility reads for the bar as a whole.
- `tabBarStatesController`: `WidgetStatesController?`. Where the bar writes its states, or null for its own (`GlassTabBar.statesController`).
- `tabBarFocusNode`: `FocusNode?`. The bar's focus node, or null for its own (`GlassTabBar.focusNode`).
- `backgroundColor`: `Color?`. The background behind the tabs; the background of `GlassTheme.colorsOf`, systemBackground, by default.
- `resizable`: `bool`, by default `true`. Whether a hand resizes the tab sidebar and a list tab's column by their edges: the sidebar folds into a rail of icons past its minimum and hides past the rail as the layout allows (`GlassTabController.sidebarWidth`, `GlassTabController.showsSidebarAsRail`), the column hides past its minimum where its button shows (`GlassTabController.splitOf`).
- `layout`: `GlassTabLayoutPolicy`, by default `const GlassTabLayoutPolicy.automatic()`. Decides where the tabs stand and how a list tab shows its list for the environment and the scaffold's size.
- `chromeBuilder`: `Widget Function(BuildContext context, Widget child)?`. Builds an app's own bar, sidebar or both around the tabs, `child`, where the `layout` leaves the scaffold's out (`GlassTabLayout.none`); null leaves the tabs alone there, and any other layout does not call it.
- `shortcuts`: `Map<ShortcutActivator, Intent>?`. The keys the scaffold binds while the focus is in it, or null for the platform's (`GlassToggleSidebarIntent.defaultShortcutsFor` `defaultTargetPlatform`): control-command-S to `GlassToggleSidebarIntent` on iOS and macOS, none elsewhere.

### GlassTab

Parameters of `GlassTab`:

- `id`: `String`, required. What tells the tab apart: its selection, its pages, its list, what restoration brings back and the saved layout go by it, as UIKit's `UITab.identifier`. The ids of a scaffold's tabs differ.
- `icon`: `Widget`, required. The tab's glyph, 24 points by default.
- `label`: `Widget`, required. The tab's title.
- `builder`: `WidgetBuilder`, required. Builds the tab's root page, the first time the tab is selected and again with each new widget the app gives the scaffold.
- `detailPlaceholderBuilder`: `WidgetBuilder?`. Builds what the detail column shows while nothing is pushed on the root, or null for a tab that is one stack at every width.
- `showsListButton`: `bool`, by default `true`. Whether the list column beside the pages has its button, the split view's sidebar button, which hides and shows it (`GlassSplitView.showsSidebarButton`).
- `onReselected`: `VoidCallback?`. Called when the user selects the tab already selected, from its bar or its sidebar row, as an app scrolls the tab's page to its top; null pops the tab's stack to its root page, as UIKit does.
- `pages`: `List<GlassPage<Object?>>?`. The pages above the tab's root, bottom first, which the app owns, or null for the pages the `GlassTabController` holds.
- `onDidRemovePage`: `ValueChanged<GlassPage<Object?>>?`. Called with each page of `pages` the user or the scaffold takes off, top first: a back swipe or the back button, `GlassTabStack.pop` and `GlassTabStack.popToRoot`, and a selection of the selected tab without `onReselected`. The app removes the page from its list. A change of the list by the app itself calls nothing, as with [`Navigator.onDidRemovePage`](https://api.flutter.dev/flutter/widgets/Navigator/onDidRemovePage.html).
- `selectedIcon`: `Widget?`. The glyph the tab shows inside the selection lens (UIKit `selectedImage`), or null for `icon`.
- `badge`: `Widget?`. A mark at the top trailing corner of the glyph, or over the end of a wide bar's title, usually a `GlassBadge`.
- `enabled`: `bool`, by default `true`. Whether the tab can be selected.
- `semanticLabel`: `String?`. What accessibility reads for the tab; null reads the text of its label: a [`Text`](https://api.flutter.dev/flutter/widgets/Text-class.html)'s, or an `Icon`'s semantic label.
- `atSidebarEnd`: `bool`, by default `false`. Whether a tab sidebar stands the tab's row at its end, below the others, as an account tab stands; a tab bar keeps the tabs' order.
- `sidebarOnly`: `bool`, by default `false`. Whether a tab sidebar alone shows the tab, and a tab bar and iPhone Duo's column leave it out, as UIKit's `UITab.Placement.sidebarOnly` and SwiftUI's `defaultVisibility(.hidden, for: .tabBar)` do: an app with more tabs than a bar has room for gives both the same destinations.
- `prominent`: `bool`, by default `false`. Whether a tab bar draws the tab in a glass circle of its own at the trailing side instead of among the others, as UIKit's `prominentTabIdentifier` and SwiftUI's prominent tab role do: 62 points across, where a search tab's circle stands.
- `drop`: `GlassTabDrop<Object>?`. What the tab does with a thing dropped on it, on all of the tab in a bar and on the whole row in a sidebar; null for a tab that takes none.
- `group`: `GlassTabGroup?`. The group a sidebar stands the tab's row in, or null for a row of its own.
- `menuChildren`: `List<GlassMenuEntry>`, by default `const []`. The entries of the menu the tab's row in a sidebar opens, or none.

### GlassTabGroup

Parameters of `GlassTabGroup`:

- `id`: `String`, required. What tells the group apart, and what is kept of it.
- `label`: `Widget`, required. The header's title.
- `semanticLabel`: `String?`. What accessibility reads for the header; null reads the text of its `label`.
- `collapsible`: `bool`, by default `true`. Whether the header hides and shows the rows: a header that does not has no chevron, and folds away toward the rail.
- `menuChildren`: `List<GlassMenuEntry>`, by default `const []`. The entries of the menu the header opens, or none, as a tab's row does (`GlassTabDestination.menuChildren`).

### GlassTabController

Fields of `GlassTabController`:

- `selectedTab`: `String?`. The id of the selected tab, or null for the scaffold's first enabled tab.
- `showsSidebar`: `bool?`. Whether the tab sidebar shows, as a sidebar or as `showsSidebarAsRail` has it, or null for what the layout shows by itself: the rail, the sidebar where it stands beside the content, its button alone where the sidebar would cover the content.
- `sidebarWidth`: `double?`. The width a hand gave the tab sidebar, or null for the layout's preferred width (`GlassTabLayout.sidebarWidth`).
- `showsSidebarAsRail`: `bool`. Whether the tab sidebar shows as a rail of its tabs' icons, `GlassTabLayout.railWidth` wide and beside the content in either layout, where `showsSidebar` shows it and the layout folds the sidebar (`GlassTabLayout.sidebarFolds`).
- `collapsedGroups`: `Set<String>`. The ids of the groups whose rows the tab sidebar hides under their headers (`GlassTabGroup.id`); none by default.
- `layoutState`: `GlassTabLayoutState`. What the user chose of the layout, to keep across launches: the sidebar's width and form, its collapsed groups, each list's width and whether it shows, and whether the sidebar shows where the scaffold's policy remembers it (`GlassTabLayoutPolicy.remembersSidebar`).

### GlassTabSidebar

Parameters of `GlassTabSidebar`:

- `destinations`: `List<GlassTabDestination>`, required. The tabs, each a row.
- `selectedIndex`: `int?`, required. The position of the selected tab in `destinations`, or null for none.
- `onDestinationSelected`: `ValueChanged<int>?`, required. Called with the position of the tab a row selects, the selected one too; null disables the rows.
- `quietSelection`: `bool`, by default `false`. Whether the selected row is a gray pill with its content in its own colors rather than a tint pill with content that reads on the tint.
- `style`: `GlassTabSidebarStyle?`. The look of the rows, over the theme's `GlassTabSidebarStyle` and the defaults; the sidebar lays its rows out by its row height and padding.
- `rowBuilder`: `GlassTabSidebarRowBuilder?`. Builds each row, the action's too, in place of a `GlassTabSidebarRow`; null for that row.
- `collapsedGroups`: `Set<String>`, by default `const {}`. The ids of the groups that hide their rows (`GlassTabGroup.id`).
- `onCollapsedGroupsChanged`: `ValueChanged<Set<String>>?`. Called with the groups that hide their rows as a header asks for its own to hide or to show; null disables the headers.
- `header`: `Widget?`. What stands above the rows, such as the app's name, or null.
- `footer`: `Widget?`. What stands at the bottom, such as the account, or null.
- `topBackground`: `Widget?`. What fills the band at the top, above the rows, under the window buttons and the sidebar's button, such as an app's area that drags its window, or null.
- `action`: `GlassTabBarAction?`. The action of a row of its own, or null.
- `onToggle`: `VoidCallback?`. Called when the sidebar's button at the top is pressed, which hides the sidebar or folds it into the rail; null leaves the button out.
- `toggleIcon`: `Widget?`. The icon of the sidebar's button, or null for the system's sidebar symbol.
- `toggleSemanticLabel`: `String?`. What accessibility reads for the sidebar's button; null reads Show Sidebar on the rail and Hide Sidebar elsewhere.
- `toggleFocusNode`: `FocusNode?`. The focus node of the sidebar's button, or null for its own.
- `railWidth`: `double`, by default `GlassTabLayout.defaultRailWidth`. The width at which, and below which, the sidebar is a rail.
- `minWidth`: `double?`. The width from which the sidebar shows its titles, or null for the narrowest of `GlassTabLayout.defaultSidebarWidth`.
- `panel`: `GlassTabSidebarPanel?`, by default `GlassTabSidebarPanel.glass`. What the sidebar stands on, filling its box, or null for nothing: a floating panel's corners are concentric with the window's (`GlassEnvironment.windowCornerRadius`) at `GlassTabLayout.defaultSidebarMargin` from its edges, where they are known.
- `besideContent`: `bool`, by default `false`. Whether the sidebar stands beside the content, as a `GlassTabScaffold`'s does in a wide window, rather than over it: its button at the top then stands 10 points from its trailing side instead of 16.

### RawGlassTabSidebar

Parameters of `RawGlassTabSidebar`:

- `entries`: `List<GlassTabSidebarEntry<T>>`, required. The rows a hand, a key or a screen reader reaches, in the order the arrow keys go through them.
- `builder`: `GlassTabSidebarBuilder<T>`, required. Builds the sidebar: its look, and the rows in it.
- `railWidth`: `double`, required. The width at which, and below which, the sidebar is a rail.
- `minWidth`: `double`, required. The width from which the sidebar stands open.
- `focusNode`: `FocusNode?`. A focus node that hands the focus to the row Tab enters at, or null for none.

### GlassTabSidebarEntry

Fields of `GlassTabSidebarEntry`:

- `id`: `T`. What tells the row apart as the rows come, go and change places.
- `semanticLabel`: `String?`. What a screen reader reads for the row. A row without one is a button with no name.
- `semanticValue`: `String?`. What a screen reader reads after `semanticLabel`, such as what a badge counts.
- `isSelected`: `bool?`. Whether the row is the tab that shows; null on a header and an action.
- `expanded`: `bool?`. Whether the rows of the group show; null on a tab and an action.
- `onPressed`: `VoidCallback?`. What a tap does on a tab and an action; null disables the row.
- `onExpandedChanged`: `ValueChanged<bool>?`. Called with whether a group should show its rows, as a tap or a key on its header asks for it; null disables the header.

- GlassSelectTabIntent: Selects a tab of the closest `GlassTabScaffold`, as a tap on its bar or its sidebar row does, but a selected tab stays as it is: the tab `tab`, or with `GlassSelectTabIntent.at` the tab at a position.
- GlassTab: A tab of a `GlassTabScaffold`: what its bar and sidebar show and the page it starts from.
- GlassTabController: The selected tab and the stack of pages on each tab of a `GlassTabScaffold`.
- GlassTabGroup: A group of tabs in a sidebar: a header with their rows under it, which a tap on the header hides and shows again.
- GlassTabLayout: How a `GlassTabScaffold` lays its tabs out at one size, as a `GlassTabLayoutPolicy` resolves it.
- GlassTabLayoutPolicy: Decides how a `GlassTabScaffold` lays its tabs out for the environment and the size it is given.
- GlassTabLayoutState: What the user chose of a `GlassTabScaffold`'s layout, as `GlassTabController.layoutState` keeps it across launches.
- GlassTabPlacement: Where a `GlassTabScaffold` puts its tabs.
- GlassTabScaffold: An iOS 27 app of tabs: a tab bar over the selected tab's stack of pages, which lays itself out for the width it is given.
- GlassTabSidebar: The tab sidebar of a `GlassTabScaffold` as a block of its own, for an app that lays out its own shell: its button at the top, then a row per destination, the selected one a tint pill with its content in the color that reads on it (`GlassThemeData.primaryContrastingColor`).
- GlassTabSidebarBuilder: Builds a `RawGlassTabSidebar` from its `details`.
- GlassTabSidebarDetails: What a `RawGlassTabSidebar` gives its builder: how far it stands open, and what makes rows of an app's widgets.
- GlassTabSidebarEntry: A row of a `RawGlassTabSidebar` as a finger, the keys and a screen reader know it: a tab, the header of a group of tabs, or an action.
- GlassTabSidebarPanel: What a `GlassTabScaffold`'s tab sidebar stands on.
- GlassTabSidebarRow: The row a `GlassTabSidebar` draws by default for `details`.
- GlassTabSidebarRowBuilder: Builds a row of a `GlassTabSidebar` from its `details`.
- GlassTabSidebarRowDetails: A row of a `GlassTabSidebar` as its `GlassTabSidebar.rowBuilder` draws it.
- GlassTabSidebarStyle: The look of a `GlassTabSidebar`'s panel and rows, like Flutter's `ButtonStyle`.
- GlassTabStack: The stack of a tab of a `GlassTabScaffold` as a page on it sees it.
- GlassTabs: The tabs of a `GlassTabScaffold` as a widget in it sees them.
- RawGlassTabSidebar: A sidebar of tabs with the behavior of iOS's and no look of its own: rows that are one choice, groups that open and close, and a width that folds it into a rail. The `builder` draws it and lays it out.
