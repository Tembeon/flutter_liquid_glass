---
title: With a router
words: go_router, auto_route, StatefulShellRoute, deep link, Navigator 2, state restoration, Hero
---

# With a router

Tabs with a stack each, a photo that zooms, a sheet and an alert with addresses of their own, on go_router. What stays open while the router moves, and what comes back after a restart.

A router builds its navigators from lists of `Page`s, and [`GlassPage`](widgets/page-route) is one.
So every route returns a `GlassPage` from its `pageBuilder`, and the pushes, the shared bar, the swipe
back and the addresses follow from that.

If your app is a Material app that moves to glass a page at a time, begin with
[In an app you already have](guide/existing-app#with-go_router). This page is about an app whose pages
are glass.

## A whole app

It has two tabs. Each one keeps its stack of pages, and in a wide window they stand in a sidebar. It
needs `go_router` beside [the packages](guide/install#add-the-packages).

```dart title="lib/main.dart"
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await precacheGlass();
  runApp(const HerbariumApp());
}

const plants = ['Fern', 'Moss', 'Sage'];

final rootKey = GlobalKey<NavigatorState>();

final router = GoRouter(
  navigatorKey: rootKey,
  initialLocation: '/plants',
  routes: [
    StatefulShellRoute(
      builder: (context, state, shell) => shell,
      navigatorContainerBuilder: (context, shell, stacks) =>
          HerbariumTabs(shell: shell, stacks: stacks),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/plants',
              pageBuilder: (context, state) =>
                  glassPage(state, 'Plants', const PlantsPage()),
              routes: [
                GoRoute(
                  path: ':name',
                  pageBuilder: (context, state) {
                    final name = state.pathParameters['name']!;
                    return glassPage(
                      state,
                      name,
                      PlantPage(name),
                      source: pictureOf(name),
                    );
                  },
                  routes: [
                    GoRoute(
                      path: 'care',
                      parentNavigatorKey: rootKey,
                      pageBuilder: (context, state) => SheetPage(
                        key: ValueKey(state.matchedLocation),
                        child: const CareSheet(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/settings',
              pageBuilder: (context, state) =>
                  glassPage(state, 'Settings', const SettingsPage()),
              routes: [
                GoRoute(
                  path: 'reset',
                  parentNavigatorKey: rootKey,
                  pageBuilder: (context, state) =>
                      ResetAlertPage(key: state.pageKey),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);

Page<void> glassPage(
  GoRouterState state,
  String title,
  Widget child, {
  MotionSource? source,
}) => GlassPage(
  key: ValueKey(state.matchedLocation),
  title: title,
  source: source,
  child: child,
);

final _pictures = <String, MotionSource>{};

MotionSource pictureOf(String plant) =>
    _pictures[plant] ??= MotionSource(debugLabel: plant);

class const HerbariumApp({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => WidgetsApp.router(
    color: const Color(0xFF34C759),
    routerConfig: router,
    builder: (context, child) => GlassScope(child: child!),
  );
}

class const HerbariumTabs({
  required final StatefulNavigationShell shell,
  required final List<Widget> stacks,
  super.key,
}) extends StatefulWidget {
  @override
  State<HerbariumTabs> createState() => _HerbariumTabsState();
}

class _HerbariumTabsState extends State<HerbariumTabs> {
  static const _ids = ['plants', 'settings'];

  late final _tabs = GlassTabController(
    initialTab: _ids[widget.shell.currentIndex],
  )..addListener(_picked);

  // A tap on a tab goes to the router.
  void _picked() {
    final index = _ids.indexOf(_tabs.selectedTab!);
    if (index != widget.shell.currentIndex) widget.shell.goBranch(index);
  }

  // A link goes to the tab bar.
  @override
  void didUpdateWidget(HerbariumTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    _tabs.selectedTab = _ids[widget.shell.currentIndex];
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  GlassTab _tab(int index, IconData icon, String label) => GlassTab(
    id: _ids[index],
    icon: Icon(icon),
    label: Text(label),
    onReselected: () => widget.shell.goBranch(index, initialLocation: true),
    builder: (context) => widget.stacks[index],
  );

  @override
  Widget build(BuildContext context) => GlassTabScaffold(
    controller: _tabs,
    tabs: [
      _tab(0, CupertinoIcons.tree, 'Plants'),
      _tab(1, CupertinoIcons.gear, 'Settings'),
    ],
  );
}

class const PlantsPage({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: const GlassNavigationBar(largeTitle: Text('Plants')),
    child: GlassContentScroll(
      child: ListView(
        children: [
          for (final name in plants)
            GestureDetector(
              onTap: () => context.go('/plants/$name'),
              child: GlassZoomSource(
                source: pictureOf(name),
                child: Picture(name),
              ),
            ),
        ],
      ),
    ),
  );
}

class const PlantPage(final String name, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: Text(name),
      trailing: [
        GlassBarButton(
          icon: const Icon(CupertinoIcons.drop),
          semanticLabel: 'Care',
          onPressed: () => context.go('/plants/$name/care'),
        ),
      ],
    ),
    child: Center(child: Picture(name)),
  );
}

class const Picture(final String name, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 180,
    child: ColoredBox(
      color: const Color(0xFF4C8C4A),
      child: Center(child: Text(name)),
    ),
  );
}

class const CareSheet({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      const Center(child: Text('Water it once a week.'));
}

class const SettingsPage({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: const GlassNavigationBar(title: Text('Settings')),
    child: GlassContentScroll(
      child: ListView(
        children: [
          GlassListSection(
            children: [
              GlassListRow(
                title: const Text('Reset the herbarium'),
                onPressed: () => context.go('/settings/reset'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class const SheetPage({required final Widget child, super.key})
    extends Page<void> {
  @override
  Route<void> createRoute(BuildContext context) => glassSheetRoute(
    context: context,
    routeSettings: this,
    detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
    builder: (context) => child,
  );
}

class const ResetAlertPage({super.key}) extends Page<GlassAlertAction> {
  @override
  Route<GlassAlertAction> createRoute(BuildContext context) => glassAlertRoute(
    context: context,
    routeSettings: this,
    title: const Text('Reset the herbarium?'),
    actions: const [
      GlassAlertAction.cancel(child: Text('Cancel')),
      GlassAlertAction.destructive(child: Text('Reset')),
    ],
  );
}
```

## The tabs

A `StatefulShellRoute` with a `navigatorContainerBuilder` hands you the navigator of each branch as a
widget, and each becomes the `builder` of a `GlassTab`. The router says which tab shows, and the
`GlassTabController` passes that on in both directions: a tap calls `goBranch`, a link sets
`GlassTabController.selectedTab`.

`GlassTab.onReselected` is what a tap on the tab you are on does. Here the branch goes back to its first
page, and the address with it. Leave it out and that tap does nothing: the scaffold would clear pages
it holds itself, and here the router holds them.

If a bar at the bottom is all you want, take `StatefulShellRoute.indexedStack` and a
`GlassFloatingTabBar` around the shell, as in
[In an app you already have](guide/existing-app#with-go_router). That is less code. It has no
sidebar.

## Pages in a tab and over the tabs

A route inside a branch opens under the tab bar. Give it `parentNavigatorKey: rootKey` and its page
covers the bar.

Keep such a route below a route of the shell, as `care` is here. A route that stands beside the shell
takes its place: the tabs go, and what they kept goes with them. go_router also holds the shell by a
`GlobalKey`. If `context.go` leaves the shell and comes back while the first page still slides, a debug
build stops at "Duplicate GlobalKey detected". That happens with Material and Cupertino pages too.

The key says which page is which. With `state.matchedLocation` as the key, `context.go` from one plant to
another slides the new one in. With `state.pageKey`, which is the same for every plant, the open page
changes in place.

## Zoom

A `MotionSource` is an identity, so the list and the route have to hold the same one. `pictureOf` keeps
one for each plant. The list gives it to a `GlassZoomSource`, and the route to the `GlassPage`.

Don't send it as `extra`: a link has none. Looked up by the plant's name, the source is always there.
When its thumbnail isn't on the screen, as after a link from outside, the page slides in instead.

## A sheet or an alert with an address

`glassSheetRoute` and `glassAlertRoute` make the routes `showGlassSheet` and `showGlassAlert` push, and
a small `Page` puts one into the router's list. Pass the page itself as `routeSettings`, or the
navigator stops at an assertion.

A sheet closes by a drag down, a tap beside it or the back button, an alert by its actions. The address
then goes back to the page below. An alert's `onPressed` runs once the alert has closed, so
`context.go` is safe in it.

`glassPopoverRoute`, `glassActionSheetRoute` and `glassFullScreenRoute` work the same way. A popover
needs its anchor on the screen, so it makes a poor link.

## What stays open when the router moves

| Open | The router goes to another tab | The router replaces the page below it |
| --- | --- | --- |
| A sheet, an alert or a popover from a `show` function | Stays, over the new page | Goes |
| A sheet or an alert that is a page | Goes, unless the new address has it too | Goes |
| A menu | Goes with its tab | Goes |

So give a sheet an address when a link should close it. A swipe back that is under way ends when the
router takes the page away, and the page that comes takes the next touch.

## Ask before leaving

A `PopScope` in the page holds it still under a finger, as
[Ask before leaving](widgets/page-route#ask-before-leaving) shows. It cannot refuse a `context.go`.

The router's `onExit` can, and it is asked for a pop as well. For a swipe that is once the finger has
lifted, so the page follows the finger first and comes back if the answer is no. Use both where a link
may take the user off a page with something to lose.

## Bring it back after a restart

Flutter restores a page only when everything around it is restored too. Every part needs an id:

- the `restorationScopeId` of `WidgetsApp.router`, `GoRouter`, the `StatefulShellRoute` and each
  `StatefulShellBranch`
- `GlassTabScaffold.restorationId`
- the `restorationId` of every `GlassPage`, and of the shell's own page if you give the shell a
  `pageBuilder`
- the `restorationId` of what keeps a state in the page, such as a `ListView` or a `GlassTextField`

With one of the middle ones left out, the address still comes back, and what is inside that part starts
anew: lists at their top, fields empty.

## Hero

A `Hero` does not fly to a glass page or out of one. It flies on the animation of the page that moves,
and a glass page moves on springs. A Material page over a glass page still takes its heroes along. For
a thumbnail that becomes a page, use a `GlassZoomSource`. For one element that travels between two
pages, use [`Matched`](motion/matched).

## Other routers

Anything that takes a `Page` or a `Route` works. For auto_route, build the route yourself in a
`RouteType.custom`, and pass its page as the `settings`:

```dart
Route<T> glassRoute<T>(BuildContext context, Widget child, Page<T> page) =>
    GlassPageRoute<T>(settings: page, builder: (context) => child);
```

For a `Navigator` of your own with a list of pages, see
[Routers and page lists](widgets/page-route#routers-and-page-lists).
