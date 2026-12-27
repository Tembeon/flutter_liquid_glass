---
title: In an app you already have
words: material, MaterialApp, migrate, go_router, router
---

# In an app you already have

Put a GlassScope into a MaterialApp, a CupertinoApp or a router, then move to glass one page or one control at a time.

*Recording: An old settings page made of Cupertino widgets. A tap on Playback slides in a new page with a glass switch and a slider, and a swipe takes it away again*

The first page is Cupertino, the second is glass. The app around them is still a CupertinoApp.

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart';

const oldTheme = CupertinoThemeData(
  textTheme: CupertinoTextThemeData(
    textStyle: TextStyle(
      color: CupertinoColors.label,
      fontFamily: 'Inter',
      fontSize: 17,
    ),
    navTitleTextStyle: TextStyle(
      color: CupertinoColors.label,
      fontFamily: 'Inter',
      fontSize: 17,
      fontWeight: FontWeight.w600,
    ),
  ),
);

class const OldApp({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => CupertinoApp(
    debugShowCheckedModeBanner: false,
    builder: (context, child) => GlassScope(child: GlassToaster(child: child!)),
    theme: oldTheme,
    home: const OldSettingsPage(),
  );
}

class const OldSettingsPage({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
    backgroundColor: CupertinoColors.systemGroupedBackground,
    navigationBar: const CupertinoNavigationBar(middle: Text('Settings')),
    child: SafeArea(
      child: CupertinoListSection.insetGrouped(
        children: [
          const CupertinoListTile(title: Text('Profile')),
          const CupertinoListTile(title: Text('Notifications')),
          CupertinoListTile(
            title: const Text('Playback'),
            trailing: const CupertinoListTileChevron(),
            onTap: () => Navigator.push(
              context,
              GlassPageRoute<void>(
                builder: (context) => const NewPlaybackPage(),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class const NewPlaybackPage({super.key}) extends StatefulWidget {
  @override
  State<NewPlaybackPage> createState() => _NewPlaybackPageState();
}

class _NewPlaybackPageState() extends State<NewPlaybackPage> {
  var _gapless = false;
  final _volume = ValueNotifier(0.4);

  @override
  void dispose() {
    _volume.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: GlassNavigationBar(
      leading: [
        GlassBarItem(
          icon: const GlassBackChevron(),
          semanticLabel: GlassLocalizations.of(context).backButtonLabel,
          onPressed: () => Navigator.maybePop(context),
        ),
      ],
      title: const Text('Playback'),
    ),
    child: ListView(
      children: [
        GlassListSection(
          children: [
            GlassListRow(
              title: const Text('Gapless'),
              accessories: [
                GlassListAccessory.custom(
                  GlassSwitch(
                    value: _gapless,
                    onChanged: (on) => setState(() => _gapless = on),
                  ),
                ),
              ],
            ),
          ],
        ),
        GlassListSection(
          header: const Text('Volume limit'),
          children: [
            GlassListRow(
              child: ValueListenableBuilder(
                valueListenable: _volume,
                builder: (context, volume, _) => GlassSlider(
                  value: volume,
                  onChanged: (volume) => _volume.value = volume,
                  semanticLabel: 'Volume limit',
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
```

You do not have to start over. Glass pages are routes on the navigator you have, and glass controls
stand on the pages you have. [Install](guide/install) the packages, then make one change first: a
`GlassScope` above the navigator, which gives all glass below it a theme and a way to draw.

Then look at `environment: sdk:` in your `pubspec.yaml`. It has to be `^3.13.0` or higher, even if your
Flutter is newer, or the samples here stop at `class const`:
[A word on the syntax](guide/first-app#a-word-on-the-syntax). For a Material app with go_router, a
whole `main.dart` stands [below](#with-go_router).

**Is your app still on package:flutter/material.dart, with gen-l10n?** Leave `cupertino_ui` out of `pubspec.yaml`, and take `CupertinoIcons` from
`package:flutter/cupertino.dart`. `flutter gen-l10n` looks for that name: where it stands without
`material_ui`, the generated `localizationsDelegates` lose those of Material, and your app throws
`No MaterialLocalizations found` in every language but English. An app whose imports are
`material_ui` already names both and has nothing to do. `dart run apple_liquid_glass:doctor` checks it.

## Put the scope in the builder

`MaterialApp`, `CupertinoApp` and their `.router` forms all have a `builder`, which wraps the
navigator. The scope goes there:

**MaterialApp**

```dart {3}
MaterialApp(
  builder: (context, child) =>
      GlassScope(child: GlassToaster(child: child!)),
  theme: materialTheme,
  home: const HomePage(),
)
```

**CupertinoApp**

```dart {3}
CupertinoApp(
  builder: (context, child) =>
      GlassScope(child: GlassToaster(child: child!)),
  theme: cupertinoTheme,
  home: const HomePage(),
)
```

Why there and not around one page: a sheet, a menu and a pushed page are built by the navigator, so
they see what is above the navigator and nothing of the page that opened them. With the scope lower
down, the page would be glass and its sheets flat. Around the whole app is too high: `MaterialApp`
then sets its own text style below the scope, and plain text on a glass page comes out red.

`GlassToaster` is where [toasts](widgets/toast) show. Leave it out if you never call
`showGlassToast`.

Two steps are not about widgets. [Turn on Flutter GPU](guide/install#turn-on-flutter-gpu) in each
platform's folder, or the glass blurs and never bends. And wait for `precacheGlass` in `main`, as
[Install shows](guide/install#load-the-shaders-before-the-first-frame), so that it is there from
the first frame.

## Bring your theme along

The scope reads the system and not your old theme. Three things usually need a line:

```dart
Widget scoped(BuildContext context, Widget? child) {
  final old = CupertinoTheme.of(context);
  return GlassScope(
    traits: GlassTraitsOverrideData(
      brightness: CupertinoTheme.brightnessOf(context),
    ),
    theme: GlassThemeData(
      primaryColor: old.primaryColor,
      fontFamily: 'Inter',
    ),
    child: child!,
  );
}
```

- **Brightness.** The glass is light or dark as the system is. If your app forces one, or has a
  switch for it, pass it as a trait. In a `MaterialApp` it is `Theme.of(context).brightness`.
- **Accent.** `primaryColor` colors prominent buttons, the selected tab, sliders and the cursor.
- **Font.** Text on glass is San Francisco on Apple's systems and the platform's font elsewhere,
  until you name one. The font of a `ThemeData`, or of a `DefaultTextStyle` around a control, does not
  reach the control's labels.

The scope also sets the style of plain `Text` and the color of plain `Icon`s below it. A Material
`Scaffold` sets its text again and does not notice, but its bare icons and its `IconButton`s turn black,
or white in dark mode. One line inside the scope gives them back the color of your theme, on every old
page at once. The bars, rows and buttons of glass keep theirs:

```dart {3}
MaterialApp(
  builder: (context, child) => GlassScope(
    child: IconTheme(data: Theme.of(context).iconTheme, child: child!),
  ),
  theme: materialTheme,
  home: const HomePage(),
)
```

## Move a page at a time

Push the new page with `GlassPageRoute`, from old code or new:

```dart
void openPlayback(BuildContext context) {
  Navigator.push(
    context,
    GlassPageRoute<void>(builder: (context) => const Player()),
  );
}
```

It slides over the old page, and a finger can swipe it back. Its back button is yours to add: a
`GlassNavigationBar` makes one by itself only when the page below is glass too. Over an old page, put
it in `leading`:

```dart
GlassNavigationBar(
  leading: [
    GlassBarItem(
      icon: const GlassBackChevron(),
      semanticLabel: GlassLocalizations.of(context).backButtonLabel,
      onPressed: () => Navigator.maybePop(context),
    ),
  ],
  title: const Text('Playback'),
)
```

Take it out once the page below has moved.

Named routes keep working if you build the route yourself:

```dart
Route<void>? onGenerateRoute(RouteSettings settings) => switch (settings.name) {
  '/player' => GlassPageRoute<void>(
    settings: settings,
    builder: (context) => const Player(),
  ),
  _ => null,
};
```

Glass pages that follow each other share one bar, whose buttons turn into each other as the pages
change. So move pages in the order people walk through them.

A page in a tab of a `GlassTabScaffold` or in a column of a `GlassSplitView` pushes them as well:
`Navigator.pushNamed` finds the routes of your app and shows the page in that tab. To cover the tab bar,
push on `Navigator.of(context, rootNavigator: true)`.

## Keep the old body

You can give a page its glass bar today and move what stands in it later. One thing differs:
the body of a `Scaffold` starts below its `AppBar`, and the content of a `GlassPageScaffold` fills the
page and runs under the bars. A `ListView` without a `padding` steps clear by itself. Anything else, a
`SingleChildScrollView` or a `Column`, starts at the top of the window, under the bar, and beside a sidebar
under that. Put a `SafeArea` around it:

```dart {5}
GlassPageScaffold(
  navigationBar: const GlassNavigationBar(title: Text('Accounts')),
  child: Material(
    type: MaterialType.transparency,
    child: SafeArea(child: oldBody),
  ),
)
```

The body then stands as it did under the `AppBar`, and is cut off at the bar as it scrolls. When you
come back to it, move the `SafeArea` inside the scroll view, right around what scrolls: the content then
passes under the glass, and a large title folds.

Look for code that asks `MediaQuery` for the window's width, too. Beside a sidebar the page has less room
than the window. A `LayoutBuilder` inside the `SafeArea` gives what is left.

## Keep Material on a glass page

A Material widget needs a `Material` above it, and a glass page has none: a `TextField` or a `ListTile`
throws `No Material widget found`. The transparent `Material` above is enough for those, in a glass sheet
too.

A drawer, a floating action button and a `SnackBar` belong to a `Scaffold`. Keep it, take its `AppBar`
out, and let the glass page be its body:

```dart
Scaffold(
  drawer: const Drawer(child: OldMenu()),
  body: Builder(
    builder: (context) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: const Text('Accounts'),
        leading: [
          GlassBarItem(
            icon: const Icon(Icons.menu),
            semanticLabel: 'Menu',
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ],
      ),
      child: oldBody,
    ),
  ),
)
```

It is a `Material` as well, so its fields and tiles work, and plain `Text` takes Material's style there.
Without a `Scaffold` of its own a glass page shows no snack bar: `ScaffoldMessenger` finds the old page
below and shows it there, out of sight. [A toast](widgets/toast) needs no `Scaffold`.

The slots of a `Scaffold` are Material's. A `GlassNavigationBar` as its `appBar` lies under the status bar,
and a `GlassTabBar` as its `bottomNavigationBar` lies on the home indicator: the first goes into a
`GlassPageScaffold`, the second into a `GlassFloatingTabBar` around the `Scaffold`.

## Or a control at a time

A glass control needs only the scope. A `GlassSwitch` works in a Material `ListTile`, and a
`GlassButton` floats over the map you already show. The functions work from old pages too:
`showGlassSheet`, `showGlassAlert` and the rest take any `BuildContext` under the navigator, and give
back a future as `showDialog` does.

Glass shows what is behind it, and a plain white page gives a `GlassButton` nothing to bend. Use
`GlassButton.prominent` there, or one of the flat kinds such as `GlassButton.tinted`.

## Keep your own tabs

`GlassTabScaffold` keeps a navigator for every tab. If your app does that already, take the bar
alone and float it over what you have:

```dart
GlassFloatingTabBar(
  tabBar: GlassTabBar(
    selectedIndex: tab,
    onDestinationSelected: (index) => setState(() => tab = index),
    destinations: const [
      GlassTabDestination(
        icon: Icon(CupertinoIcons.house),
        label: Text('Home'),
      ),
      GlassTabDestination(
        icon: Icon(CupertinoIcons.gear),
        label: Text('Settings'),
      ),
    ],
  ),
  child: IndexedStack(
    index: tab,
    children: [
      for (final (index, page) in const [HomePage(), SettingsPage()].indexed)
        TickerMode(enabled: index == tab, child: page),
    ],
  ),
)
```

The `TickerMode` stops the motion of a tab out of sight and tells the bar which page is in front: the one
whose scroll minimizes it and whose `hidesTabBar` counts.

The pages get the height of the bar as bottom padding, so a list ends above it.

## Flutter inside a native app

An app that adds Flutter to screens of its own can run several engines. Each reads the settings, the window
and the keyboard of the screen it shows on, under a `GlassScope` of its own.

- On Android an engine started without its plugins registered has no system edit menu.
- In an iOS app extension `GlassTraits.prefersReducedResourceUsage` stays off, since UIKit doesn't tell it there.

## Bring your tests along

`pumpAndSettle`, `tap`, `longPress` and `enterText` drive glass pages as they drive old ones. What an old test may
stumble over:

- **`main` waits now.** A test that calls your `main` has to `await` it, since `runApp` comes after
  `precacheGlass`. Pumping the app's widget is simpler.
- **`pageBack`** looks for the buttons of Material and Cupertino. Tap `find.backButton()`, which finds
  those and the one of a glass page.
- **`find.byTooltip`** finds no bar item. `find.glassBarItem('Search')` of
  [`apple_liquid_glass_test`](testing/overview) does, by its `semanticLabel`.
- **A title is there twice** where a tab and its page share it. Use `selectGlassTab` for the tab.

## What takes the place of what

Two pages list the widgets one by one, with what changes in each: [Coming from
Material](guide/from-material) and [Coming from Cupertino](guide/from-cupertino).

## With go_router

This is a whole `lib/main.dart`: a Material app with three tabs under a glass bar, a page that opens
inside a tab, a sheet, and one page that is still Material. It needs `go_router` and `material_ui`
beside [the packages](guide/install#add-the-packages). If your app still imports
`package:flutter/material.dart`, keep that line in place of `material_ui`.

```dart title="lib/main.dart" {7,16,60,73-77,87-89}
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await precacheGlass();
  runApp(const GardenApp());
}

const beds = {'Basil': 35, 'Mint': 80, 'Tomatoes': 41};
const tasks = {'Water': 'Two liters a bed.', 'Weed': 'Along the path.'};

final router = GoRouter(
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => GardenTabs(shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/',
              pageBuilder: (context, state) =>
                  glassPage(state, 'Beds', const BedsPage()),
              routes: [
                GoRoute(
                  path: 'bed/:name',
                  pageBuilder: (context, state) {
                    final name = state.pathParameters['name']!;
                    return glassPage(state, name, BedPage(name));
                  },
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/tasks',
              pageBuilder: (context, state) =>
                  glassPage(state, 'Tasks', const TasksPage()),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/settings',
              builder: (context, state) => const SettingsPage(),
            ),
          ],
        ),
      ],
    ),
  ],
);

Page<void> glassPage(GoRouterState state, String title, Widget child) =>
    GlassPage(key: state.pageKey, title: title, child: child);

class const GardenApp({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => MaterialApp.router(
    theme: ThemeData(colorSchemeSeed: Colors.green),
    darkTheme: ThemeData(
      colorSchemeSeed: Colors.green,
      brightness: Brightness.dark,
    ),
    routerConfig: router,
    builder: (context, child) {
      final theme = Theme.of(context);
      return GlassScope(
        traits: GlassTraitsOverrideData(brightness: theme.brightness),
        theme: GlassThemeData(primaryColor: theme.colorScheme.primary),
        child: child!,
      );
    },
  );
}

class const GardenTabs(final StatefulNavigationShell shell, {super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassFloatingTabBar(
    tabBar: GlassTabBar(
      selectedIndex: shell.currentIndex,
      onDestinationSelected: (index) =>
          shell.goBranch(index, initialLocation: index == shell.currentIndex),
      destinations: const [
        GlassTabDestination(icon: Icon(Icons.grass), label: Text('Beds')),
        GlassTabDestination(icon: Icon(Icons.checklist), label: Text('Tasks')),
        GlassTabDestination(icon: Icon(Icons.tune), label: Text('Settings')),
      ],
    ),
    child: shell,
  );
}

class const GardenList(
  final String title,
  final List<GlassListRow> rows, {
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: GlassNavigationBar(title: Text(title)),
    child: ListView(children: [GlassListSection(children: rows)]),
  );
}

class const BedsPage({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GardenList('Beds', [
    for (final name in beds.keys)
      GlassListRow(
        title: Text(name),
        accessories: const [GlassListAccessory.disclosureIndicator()],
        onPressed: () => context.go('/bed/$name'),
      ),
  ]);
}

class const BedPage(final String name, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GardenList(name, [
    GlassListRow(
      title: const Text('Soil moisture'),
      detail: Text('${beds[name]}%'),
    ),
  ]);
}

class const TasksPage({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GardenList('Tasks', [
    for (final MapEntry(key: task, value: hint) in tasks.entries)
      GlassListRow(
        title: Text(task),
        onPressed: () => showGlassSheet<void>(
          context: context,
          detents: const [GlassSheetDetent.medium],
          showDragHandle: true,
          builder: (context) => Center(child: Text(hint)),
        ),
      ),
  ]);
}

class const SettingsPage({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Settings')),
    body: ListView(children: const [AboutListTile(applicationName: 'Garden')]),
  );
}
```

- **The tabs.** `goBranch` shows a tab as you left it. Tap the tab you are on, and `initialLocation`
  takes it back to its first page. The bar takes `selectedIndex` from the shell, so a link to `/tasks`
  moves the bar as well.
- **The pages.** `GlassPage` is a `Page`, so it goes into `pageBuilder` in place of a `builder`. A
  swipe back pops the route, and the address follows. The page of a bed gets its back button by
  itself, because the page below is a `GlassPage` too, and a screen reader calls it by that page's
  `title`. While the page below is still an old one with a `builder`, add the button
  [as above](#move-a-page-at-a-time).
- **The key.** `state.pageKey` tells the navigator which route a page belongs to. Without it, going
  from one route to another changes the page in place and nothing slides.
- **The sheet.** It covers the tab bar, and the address stays `/tasks` while it is open.
  [A sheet can have an address too](widgets/sheet#open-it-by-route).
- **The old page.** Settings stays as it was. Its `ListView` ends above the bar by itself.

[With a router](guide/router) goes on from here: tabs that become a sidebar, a zoom, an alert with an
address, and what comes back after a restart.

## When it is all glass

Once no page needs Material or Cupertino, a `GlassApp` can take the place of the old app. The scope, the
toaster and the wait in `main` go with it, and `theme` and `traits` move from the
scope to the app.
There is no hurry, and nothing breaks if you never do it.
