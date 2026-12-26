---
title: Coming from Material
words: Drawer, FloatingActionButton, Scaffold, AppBar, ListTile, TabBar, InkWell, ScaffoldMessenger, SnackBar, showBottomSheet, RefreshIndicator, ThemeData, Checkbox, Radio, showDialog
---

# Coming from Material

The widgets of Flutter's Material library, the glass widget that takes the place of each, and what changes when you swap them.

This page is the dictionary. How a scope gets into a `MaterialApp`, and what happens where an old page
meets a new one, is in [In an app you already have](guide/existing-app).

Material and iOS put the same things in different places. A drawer becomes tabs, a floating action button
goes into a bar, and a tab bar under an app bar becomes a control in it. So for a page look at the bars
first, and at the controls last.

## A page, before and after

**Material**

```dart
Widget page(BuildContext context) => Scaffold(
  appBar: AppBar(
    title: const Text('Plants'),
    actions: [
      IconButton(
        icon: const Icon(Icons.search),
        tooltip: 'Search',
        onPressed: () {},
      ),
    ],
  ),
  floatingActionButton: FloatingActionButton(
    tooltip: 'Add a plant',
    onPressed: () {},
    child: const Icon(Icons.add),
  ),
  body: ListView(
    children: [
      ListTile(
        leading: const Icon(Icons.grass),
        title: const Text('Fern'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.pushNamed(context, '/plant'),
      ),
    ],
  ),
);
```

**Glass**

```dart
Widget page(BuildContext context) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    largeTitle: const Text('Plants'),
    searchField: GlassSearchField(controller: query, placeholder: 'Search'),
    trailing: [
      GlassBarItem(
        icon: const Icon(Icons.add),
        semanticLabel: 'Add a plant',
        onPressed: () {},
      ),
    ],
  ),
  child: ListView(
    children: [
      GlassListSection(
        layout: GlassListLayout.plain,
        children: [
          GlassListRow(
            leading: const Icon(Icons.grass),
            title: const Text('Fern'),
            accessories: const [GlassListAccessory.disclosureIndicator()],
            onPressed: () => Navigator.pushNamed(context, '/plant'),
          ),
        ],
      ),
    ],
  ),
);
```

`Icons` goes on working on glass. Import it alone, with `show Icons`, once nothing else of Material is left
in a file.

## The app

| Material | Glass | What changes |
| --- | --- | --- |
| `MaterialApp` | `GlassApp` | Last of all: you can [keep `MaterialApp`](guide/existing-app) as long as a page needs it. `routes`, `onGenerateRoute` and the localizations carry over. `themeMode` is `GlassApp(traits: GlassTraitsOverrideData(brightness: ...))` |
| `ThemeData`, `ColorScheme` | `GlassThemeData` | One theme for light and dark, whose colors are dynamic. `colorSchemeSeed` is `GlassThemeData.fromSeed`, and `colorScheme.primary` is `primaryColor` |
| `scaffoldBackgroundColor` | `GlassColorScheme.background` | The cards on it are `GlassListStyle.backgroundColor` |
| `TextTheme` | `GlassTextTheme` | Named after the text styles of iOS. The large title of a bar is apart: `GlassNavigationBarStyle.largeTitleTextStyle` |
| `ButtonThemeData`, `SwitchThemeData` and the others | `GlassThemeData.styles` | [One list of styles](guide/theme), one for each widget it changes |
| `MaterialPageRoute`, `MaterialPage` | [`GlassPageRoute`, `GlassPage`](widgets/page-route) | A swipe takes the page back on every platform. A `Hero` [doesn't fly to it](guide/router#hero) |
| `MaterialLocalizations` | `GlassLocalizations` | English until you give it a [delegate](guide/localization) |

## Pages, bars and tabs

| Material | Glass | What changes |
| --- | --- | --- |
| `Scaffold` with an `AppBar` | [`GlassPageScaffold`](widgets/page-scaffold) with a [`GlassNavigationBar`](widgets/navigation-bar) | `actions` are `trailing`, a list of `GlassBarItem`. The page runs under the bar, so [an old body needs a `SafeArea`](guide/existing-app#keep-the-old-body) |
| `SliverAppBar` | `GlassNavigationBar` with a `largeTitle` | It is no sliver: it goes into the scaffold, and your `CustomScrollView` loses its first child |
| `NavigationBar`, `BottomNavigationBar` | [`GlassTabScaffold`](widgets/tab-scaffold), or [`GlassFloatingTabBar`](widgets/floating-tab-bar) with a `GlassTabBar` | The first keeps a stack of pages for each tab, the second goes around pages your app keeps. Neither goes into `Scaffold.bottomNavigationBar`. Two to five tabs |
| `NavigationRail` | `GlassTabScaffold` | A wide window shows the tabs as a sidebar by itself, so the breakpoint goes away |
| `Drawer`, `NavigationDrawer` | `GlassTabScaffold`, [`GlassSplitView`](widgets/split-view) | iOS has no drawer. Up to five places are tabs. More, such as the mailboxes of a mail app, are the list of a split view, which is the first page on a phone |
| `TabBar` with a `TabBarView` | [`GlassSegmentedControl`](widgets/segmented-control), or tabs | A segmented control as the `title` of the bar switches what one page shows. Places of their own are tabs |
| `BottomAppBar` | [`GlassToolbar`](widgets/toolbar) | The `toolbar` of the page |
| `FloatingActionButton` | `GlassBarItem`, `GlassTabBarAction` | A button in the bar, `GlassBarItem.prominent` where it is the point of the page. In an app with tabs it can be [the circle beside them](widgets/tab-bar#put-an-action-beside-the-tabs) |
| `SearchBar`, `SearchAnchor`, `SearchDelegate`, a `TextField` in the `AppBar` | [`GlassSearchField`](widgets/search-field) | In `GlassNavigationBar.searchField` it opens and closes by itself, and Back needs no code of yours |
| `PopScope` | `PopScope` | Nothing: [a page asks it](widgets/page-route), and so do a sheet and a full screen |
| `BackButton` | None needed | The bar draws one when the page below is glass. Over an old page, [put your own](guide/existing-app#move-a-page-at-a-time) in `leading` |
| `PageView` with dots | [`GlassPageView`](widgets/page-view) | It brings the dots |
| `Scrollbar` | None needed | A page puts an indicator on every vertical scroll view in it |

## Lists

| Material | Glass | What changes |
| --- | --- | --- |
| `Card` with `ListTile`s | [`GlassListSection`](widgets/list) with `GlassListRow`s | The section draws the card and the lines between rows. `onTap` is `onPressed`, and `trailing` is `accessories`, a list |
| A `Card` around anything else | [`GlassSurface`](glass/surface) | Its `shape` has the corners. Glass is for what floats over a page: a card that lies on one is a `ColoredBox` |
| `ListView.builder` of `ListTile`s | `GlassSliverListSection` | A sliver, for a `CustomScrollView`. `GlassListLayout.plain` leaves the cards out |
| `SwitchListTile` | `GlassSwitchRow` | The row and the switch are one for a screen reader |
| `InkWell` | `GlassListRow.onPressed` | The row fills while it is held, without a ripple. For another shape, a `RawGlassButton` |
| `Divider` | None needed | `GlassListRow.showsSeparator` takes a line out |
| `ExpansionTile`, `ExpansionPanelList` | `GlassListRow` | With a `GlassListAccessory.outlineDisclosure`. You [add and remove the rows](widgets/list#open-and-close-rows) under it |
| `Dismissible` | [`GlassSwipeActions`](widgets/swipe-actions) | A swipe shows buttons, and a long one runs the first |
| `ReorderableListView` | [`GlassListEditing`](widgets/list-editing) | Rows show a grip while the list is edited |
| `RefreshIndicator` | [`GlassSliverRefreshControl`](widgets/refresh) | It doesn't go around the list: it is the first sliver in it |

## Sheets, dialogs and menus

| Material | Glass | What changes |
| --- | --- | --- |
| `showModalBottomSheet` | [`showGlassSheet`](widgets/sheet) | Name the heights it rests at in `detents`: `GlassSheetDetent.fitted` is as tall as its content. A list in it moves the sheet too, without a `DraggableScrollableSheet` |
| `showBottomSheet`, which leaves the page in use | `showGlassSheet` | With a [`largestUndimmedDetent`](widgets/sheet#keep-the-page-in-use) |
| `showDialog` with an `AlertDialog` | [`showGlassAlert`](widgets/alert) | An action closes the alert itself, so take the `Navigator.pop` out of its callback. `showGlassConfirmation` asks yes or no and gives a `bool` that is never null |
| `Dialog.fullscreen` | [`showGlassFullScreen`](widgets/full-screen) | |
| `PopupMenuButton`, `MenuAnchor` | [`GlassMenuAnchor`](widgets/menu) | The button turns into the menu. Each `GlassMenuItem` has its own `onPressed`, in place of one `onSelected`. In a bar, the `menuChildren` of a `GlassBarItem` are all it takes |
| `CheckedPopupMenuItem` | `GlassMenuItem` | `checked` is `state` |
| `DropdownMenu`, `DropdownButton` | [`GlassPopUpButton`](widgets/pop-up-button) | The button shows the choice, and the menu checks it |
| `showMenu` | `GlassMenuAnchor` with a `GlassMenuController` | A menu has an anchor, not a position: its glass comes out of it |
| `SnackBar`, `MaterialBanner` | [`showGlassToast`](widgets/toast) | It needs a [`GlassToaster`](guide/existing-app#put-the-scope-in-the-builder) and no `Scaffold`. It drops in at the top |
| `Tooltip` | [`GlassTooltip`](widgets/tooltip) | The `tooltip` of an `IconButton` is the `semanticLabel` of a `GlassBarItem` |

## Controls and text

| Material | Glass | What changes |
| --- | --- | --- |
| `FilledButton`, `ElevatedButton`, `TextButton` | [`GlassButton`](widgets/button) | `GlassButton.filled` and `GlassButton.plain` are flat too. `GlassButton.prominent` is glass in your accent |
| `IconButton` | `GlassButton`, `GlassBarItem` | With an `Icon` as its child, and a `semanticLabel` |
| `Switch` | [`GlassSwitch`](widgets/switch) | |
| `Slider` | [`GlassSlider`](widgets/slider) | `divisions: 4` is `ticks: 5`: you count the stops |
| `SegmentedButton`, `ToggleButtons` | `GlassSegmentedControl` | One choice: `value` is a value, where `selected` is a set |
| `TextField`, `TextFormField` | [`GlassTextField`](widgets/text-field) | No `InputDecoration`: `placeholder`, `labelText` and `errorText` are parameters. In a list it goes into a `GlassTextFieldRow`. One with a `validator` is a field of the `Form` above |
| `showDatePicker`, `showTimePicker` | [`GlassCompactDatePicker`, `GlassDatePicker`, `GlassTimePicker`](widgets/date-picker) | Widgets and not functions: the compact one is a label in a row that opens the calendar |
| `CircularProgressIndicator`, `LinearProgressIndicator` | [`GlassActivityIndicator`, `GlassProgressView`](widgets/progress) | The first one spins, the second one shows a `value` |
| `Badge` | [`GlassBadge`](widgets/badge) | On a tab, `GlassTab.badge` |

## What has no counterpart

- **Checkbox and radio.** iOS has neither. A setting that is on or off is a `GlassSwitch`. One of a few is
  a check mark in a list (`GlassListAccessory.checkmark`), in a menu (`GlassMenuItem.state`) or a
  `GlassPopUpButton`, and many of many are [editing rows](widgets/list-editing).
- **Chips.** [Filter chips](gallery/filter-chips) and a [token field](gallery/token-field) are files to
  copy.
- **A data table, a stepper of steps, an about dialog.** Keep Material's.

Material's own go on working [on a glass page](guide/existing-app#keep-material-on-a-glass-page), so
nothing stops you from leaving them in.
