---
title: Page transitions
words: MaterialPageRoute, CupertinoPageRoute, MaterialPage, Hero, swipe back, back gesture, container transform
---

# Page transitions

Pushes pages that slide in under one shared bar, follow a finger back, or zoom out of the card that opened them.

*Recording: A tap on a trip card pushes its page. The add button leaves the bar, the More button stays, a back button and a toolbar appear. Then a finger drags the page back from the left edge and the bar turns back with it.*

## Use it

`GlassPageRoute` is a `PageRoute`, so you push it as you push a `CupertinoPageRoute`. When the page
below is a glass page too, the new page's `GlassNavigationBar` adds the back button by itself. Over
any other route, such as the `home` of a `MaterialApp`, it adds none:
[In an app you already have](guide/existing-app) shows how to put one in.

- `builder` builds the page, usually a `GlassPageScaffold`.
- `title` names the page. A screen reader announces it as the page opens, and it stands in for the
  bar's title when the back button of the next page needs a name.

In a `GlassApp` it is the transition of every page: named routes and `home` use it too. A `WidgetsApp`
of your own takes it as its `pageRouteBuilder`:

```dart {2-3}
WidgetsApp(
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(settings: settings, builder: builder),
  color: brand,
  builder: (context, child) => GlassScope(child: child!),
  home: const HomePage(),
)
```

`GlassScope` goes above the navigator, in `builder`, so pages, sheets and menus all draw their glass
under it.

## Bars that turn into each other

The glass pages of a navigator share one bar. While the pages slide under it, its capsules stay in
place and change into those of the next page. The bar decides what stays by looking at each item:

1. Items with the same `key` are the same item.
2. Without keys, items whose `Icon` shows the same glyph are.
3. Without an icon, items whose `Text` has the same words are.

An item both pages have keeps its place or travels to its new one. The rest fade, and the capsule
around them grows or shrinks to fit. In the demo above the More button is on both pages, so it never
leaves the screen. Where two items mean the same thing and look different, or show an image in place
of an `Icon`, give both the same key:

```dart
GlassNavigationBar(
  title: const Text('Trips'),
  trailing: [
    GlassBarItem(
      key: const ValueKey('save'),
      icon: const Icon(CupertinoIcons.heart),
      semanticLabel: 'Save',
      onPressed: open,
    ),
  ],
)
```

A `GlassBarCustomItem` matches nothing on another page until it has a key. Where one of the two
pages has no navigation bar, the whole bar slides aside with the page.

Alerts, sheets and menus pushed after the page cover the bar. [Navigation bar](widgets/navigation-bar)
has the bar itself, and [Bar items](widgets/bar-items) what goes in it.

## Swipe back

A finger takes the page back from anywhere on it, and the page follows it one to one:

- **From the leading edge** the swipe begins after 15 points. The edge is about a tenth of a phone's
  portrait width, and 13 points on tablets and desktops. The swipe goes before a map, a canvas or a card
  that follows a finger there, and gives the finger up once it moves along the edge.
- **From anywhere else** it begins after 30 points, and only within about 40 degrees of level. A
  slider, a carousel or a list that claims the touch first keeps it.
- **On a trackpad** two fingers swipe as a finger does away from the edge, wherever the pointer is.

Let go and the page goes by where it would be 0.35 seconds later at the finger's speed. Past half its
width, or 187.5 points where that is less, it pops. So a short flick is enough, and a finger that
comes to rest short of that mark puts the page back. While it returns, a finger can catch it again.
Once it is leaving, it cannot be caught.

The back button doesn't wait for a push to end: a pop during the slide turns the page around where it
is. A swipe does wait, until the page has arrived.

**Android** The predictive back gesture slides the page with the finger too. It pops the page when the gesture
  commits and returns it when the gesture is cancelled. A page that [zoomed
  out](#zoom-out-of-a-card) of a card doesn't follow the gesture, and shrinks back when it commits.

## Ask before leaving

The back button, Escape, Android's back and a screen reader's dismiss go through the page's
`PopScope`. If it refuses, the page stays and you get `onPopInvokedWithResult`, where you can ask.
`Navigator.pop` doesn't ask: call `Navigator.maybePop` from a button of your own.

*Recording: A tap on the back button of a recipe page opens an alert that asks whether to discard the changes. Keep Editing closes it.*

A page that refuses doesn't move under a finger either. No swipe begins on it, and
`onPopInvokedWithResult` isn't called for one. So set `canPop` to false only while there is something
to lose, or the swipe is gone for good.

## Come in your own way

A `GlassPageStyle` replaces the slide with a `ContentTransition`: what changes places is the page and the
one below. The new page comes in as the transition's incoming content does, the one below goes out as its
outgoing content does, and a pop runs both back.

*Recording: A tap on a chapter raises the next page from below while the list shrinks behind it. A finger pulls the page back from the edge, half way and home again, and a second swipe takes it away.*

`ContentTransition.fade`, `ContentTransition.blurReplace`, `ContentTransition.scale` and
`ContentTransition.slide` are there to take. `ContentTransition.pose` is made of two looks, as in the demo:
`insert` is where a new page starts, `remove` where the old one ends. For a look that isn't a straight
line between two poses, extend `ContentTransition` and answer a pose for each moment:

```dart
// The old page is gone before the new one shows.
final class FadeThrough extends ContentTransition {
  const FadeThrough();

  @override
  MotionPose poseAt(double progress, {required bool incoming}) => MotionPose(
    opacity: (incoming ? 2 * progress - 1 : 1 - 2 * progress).clamp(0, 1),
    scale: incoming ? 0.96 + 0.04 * progress : 1,
  );
}
```

What a page of iOS's does stays. A swipe takes the page back, along the transition, as far as the finger
has crossed the screen, and lets it return or go by the same rule. Android's back gesture does too. A pop
in the middle of a push turns around where the page is. The bar's capsules still change in their place, and
the page below keeps its state. Offsets across the screen are mirrored in a right-to-left language, and
under Reduce Motion the pages cross-fade.

Put the style in the theme to change every page, or pass it as the `style` of one `GlassPageRoute` or
`GlassPage`. A page reads it as it is pushed. One with a `source` keeps its zoom.

An alert, a popover and the toasts take the same value as the `motion` of their style, and a
[full-screen page](widgets/full-screen) takes a transition through `GlassFullScreenTransition.content`:

## Zoom out of a card

Give the route a `source` and the page grows out of a widget and shrinks back into it. Three
steps: make a `MotionSource` in your `State`, wrap the thumbnail in a `GlassZoomSource`, and pass the
same source to the route.

*Recording: A tap on a photo in a grid zooms it to a full page. A finger then pulls the page down, it shrinks under the finger, and lands back in its place in the grid.*

The thumbnail crossfades into the page as it grows, and the page below dims and steps back a little.
`borderRadius` is the thumbnail's own corner radius, so the page's corners start from it. A glass
control as the child, such as a `GlassButton`, brings its corners along. Clip around the
`GlassZoomSource`, never inside it: the page stretches the child over itself as it grows, and a clip
inside would show its own rounded corners there.

Make one `MotionSource` per thumbnail and keep it: it is an identity, like a `LayerLink`. If its
thumbnail is not on the screen when you push, because the list scrolled it away or a link opened the
page, the page slides in instead. That choice holds for the life of the page.

The source hides while its page shows. It still takes its space and its taps.

### Open it by a finger

With `onOpen` the source opens the page itself: on a tap, with Space or Enter, and for a screen
reader, which reads it as one button. With `pullToOpen` a finger pulls the page out of it too:

```dart {5-6}
GlassZoomSource(
  source: source,
  borderRadius: BorderRadius.circular(28),
  // The way on the screen that the finger goes.
  pullToOpen: AxisDirection.up,
  onOpen: () => GlassPageRoute<void>(
    source: source,
    builder: (context) => const PlayerPage(),
  ),
  child: const MiniPlayer(),
)
```

The page is pushed as soon as the finger leans that way, and the same touch moves it. The finger can
turn back at any moment and take the page home. On release the page opens if the finger went 150
points, a tenth of a second of its speed included. A finger on its way back closes it, unless the page
is nearly open. One that rested before it lifted has no speed, so the page stays with whichever side
of the 150 points it is on.

Buttons in the source keep their taps and leave a pull to the source. A scroll view that scrolls the
same way keeps its swipes, whether it is in the source or around it.

`onOpen` returns any route that grows out of the source: `glassFullScreenRoute` for a
[full-screen page](widgets/full-screen), or `glassSheetRoute` for a [sheet](widgets/sheet). They
follow the finger too.
A [route of your own](motion/presentations#a-page-that-comes-its-own-way) works as well: it follows the finger
where its motion has `PulledOpen`.
[A player to pull up](gallery/pull-up-player) is a whole mini player built this way.

### Pull it back

A zoomed page has more ways out than a sliding one:

- **Drag down**, or toward the trailing side and a little down, and the page shrinks under the finger.
  It goes back into its source when the drag, with a tenth of a second of its speed, passes 150
  points. Each of the two directions takes a slant of 22.5 degrees: a drag halfway between them does
  nothing.
- **Drag from the leading edge** inward, at any slant. This one passes at 200 points.
- **Pinch in** with two fingers. The page goes when you let go under half its size, or 200 points
  lower.

None of them has to wait for the page to arrive: a finger takes it on its way in, where it is.

A page that scrolls keeps its scrolling. A swipe down that begins with the list at its top shrinks the
page instead, as long as that list is the page's primary scroll view. A list with a `controller` of
its own keeps every swipe along its axis, and so does one on a desktop platform until you set its
`primary` to true.

Return false from `zoomDismissShouldBegin` while the page needs those gestures itself:

```dart {3}
GlassPageRoute<void>(
  source: source,
  zoomDismissShouldBegin: () => !cropping,
  zoomDimmingColor: const Color(0x66000000),
  builder: (context) => PhotoPage(photo),
)
```

`zoomDimmingColor` is the dim over the page below: the theme's `GlassColorScheme.dimming`, or black at
15 percent, unless you set it.

### Zoom out of a bar button

Bar items have a `zoomSource` of their own, because the shared bar draws them. Pass the source there
instead of wrapping the item:

*Recording: A tap on the pencil button in a toolbar grows it into a new entry's page. A tap on Done shrinks the page back into the button.*

The same source works for `showGlassSheet` and `showGlassFullScreen`, so a card or a button can grow
into a [sheet](widgets/sheet) or a [full screen cover](widgets/full-screen) as well.

## Routers and page lists

`GlassPage` is the same transition as a `Page`, for a `Navigator` that builds its stack from a list
and for the routers on top of one. A new page at the end of the list pushes, and one you take out
pops.

```dart
class Album extends StatefulWidget {
  const Album({super.key});

  @override
  State<Album> createState() => _AlbumState();
}

class _AlbumState extends State<Album> {
  Photograph? _open;

  @override
  Widget build(BuildContext context) => Navigator(
    pages: [
      GlassPage(
        key: const ValueKey('album'),
        title: 'Album',
        child: AlbumPage(onOpen: (photo) => setState(() => _open = photo)),
      ),
      if (_open case final photo?)
        GlassPage(
          key: ValueKey(photo.id),
          title: photo.name,
          child: PhotoPage(photo),
        ),
    ],
    onDidRemovePage: (page) {
      if (page.key == ValueKey(_open?.id)) setState(() => _open = null);
    },
  );
}
```

Clear your state in `onDidRemovePage`: a swipe or the back button takes a page out without asking
your code first.

Give every page a `key`. A page with the key it had before updates in place, with its new `child`,
`zoomDismissShouldBegin` and `zoomDimmingColor`. Its `title` and `source` stay those it was pushed
with.

With go_router, return a `GlassPage` from `pageBuilder`.
[With a router](guide/router) has a whole app around it, with tabs, a zoom, a sheet and an alert:

```dart
GoRoute(
  path: '/photos/:id',
  pageBuilder: (context, state) => GlassPage<void>(
    key: state.pageKey,
    child: PhotoPage(photoOf(state.pathParameters['id']!)),
  ),
)
```

`state.pageKey` is the same for every photo, so `context.go` from one to another updates the open page
in place. `context.push` slides a new one over it.

## In a tab, or over the tabs

Each tab of a `GlassTabScaffold` has a navigator of its own. `Navigator.of` finds the one
around `context`, so a push from a page in a tab slides in above that tab's page and leaves the tab
bar. To cover the tab bar as well, push on the root:

```dart
Navigator.of(context, rootNavigator: true).push(
  GlassPageRoute<void>(builder: (context) => const DetailPage()),
)
```

[Tab scaffold](widgets/tab-scaffold) has more on a stack for each tab, and
[Split view](widgets/split-view) on a stack in one of two columns.

## Accessibility

- **Screen reader.** Each page is a route of its own, named by `title`. Its dismiss gesture pops the
  page.
- **Keys.** Escape pops. `traversalEdgeBehavior` says what Tab does past the page's last widget,
  `directionalTraversalEdgeBehavior` the same for the arrow keys, and `requestFocus` whether the page
  takes the focus as it opens. Null follows the navigator.
- **Reduce Motion.** A zoomed page fades in and out in place and its source stays where it is.
- **Prefer Cross-Fade Transitions.** iOS offers this setting under Reduce Motion. Pages then
  cross-fade over half a second in place of sliding. A swipe back still slides the page, since a
  finger is moving it. No other platform reports the setting, so there every sliding page cross-fades
  while Reduce Motion is on.
- **Right to left.** Pages come from the left, and the leading edge is the right one.

## Test it

`apple_liquid_glass_test` pops pages as a user does, and waits until the page below rests:

```dart
testWidgets('a photo goes back into the album', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: HomePage()));
  await tester.tap(find.byType(GlassZoomSource).first);
  await tester.settleMotion();
  expect(find.byType(PhotoPage), findsOneWidget);

  await tester.dragGlassZoomClosed(find.byType(PhotoPage));
  expect(find.byType(PhotoPage), findsNothing);
});
```

`GlassTestApp` pushes every route as a `GlassPageRoute`. `popGlassPage` taps the back button,
`swipeGlassPageBack` swipes from the edge, and `startGlassPageBackSwipe` leaves the finger on the page at
a share of the way, for a test of what shows halfway.

## Reference

`GlassPageRoute` extends `PresentationPageRoute`, the motion library's route for a page that moves
on springs. Extend that one for a transition of your own:
[Presentations](motion/presentations).
