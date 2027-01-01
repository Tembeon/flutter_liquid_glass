---
title: Page transitions
words: MaterialPageRoute, CupertinoPageRoute, MaterialPage, Hero, swipe back, back gesture, container transform, PopScope, WillPopScope, prevent back, block back
names: GlassPage, GlassPageRoute, GlassPageStyle, GlassPresentationMotionStyle, GlassZoomSource, GlassZoomTarget
---

# Page transitions

Pushes pages that slide in under one shared bar, follow a finger back, or zoom out of the card that opened them.

*Recording: A tap on a trip card pushes its page. The add button leaves the bar, the More button stays, a back button and a toolbar appear. Then a finger drags the page back from the left edge and the bar turns back with it.*

```dart
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const TripsPage({super.key}) extends StatelessWidget {
  static const _trips = [
    (Photo.coast, 'Big Sur'),
    (Photo.dunes, 'Erg Chebbi'),
    (Photo.alpine, 'Dolomites'),
  ];

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      largeTitle: const Text('Trips'),
      trailing: [
        GlassBarItem(
          icon: const Icon(CupertinoIcons.add),
          semanticLabel: 'Add a trip',
          onPressed: () {},
        ),
        GlassBarItem(
          icon: const Icon(CupertinoIcons.ellipsis),
          semanticLabel: 'More',
          onPressed: () {},
        ),
      ],
    ),
    child: SafeArea(
      top: false,
      bottom: false,
      child: ListView(
        children: [
          for (final (photo, name) in _trips)
            GestureDetector(
              onTap: () => unawaited(
                Navigator.of(context).push(
                  GlassPageRoute<void>(
                    title: name,
                    builder: (context) => TripPage(photo, name),
                  ),
                ),
              ),
              child: TripCard(photo, name),
            ),
        ],
      ),
    ),
  );
}

class const TripPage(final Photo photo, final String name, {super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassTraitsOverride(
    data: const GlassTraitsOverrideData(brightness: Brightness.dark),
    child: GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: Text(name),
        trailing: [
          GlassBarItem(
            icon: const Icon(CupertinoIcons.ellipsis),
            semanticLabel: 'More',
            onPressed: () {},
          ),
        ],
      ),
      toolbar: GlassToolbar(
        items: [
          GlassBarItem(
            icon: const Icon(CupertinoIcons.map),
            semanticLabel: 'Map',
            onPressed: () {},
          ),
          const GlassBarSpacer.flexible(),
          GlassBarItem.prominent(
            label: const Text('Start'),
            onPressed: () {},
          ),
        ],
      ),
      child: SizedBox.expand(
        child: Image(image: photo.image, fit: BoxFit.cover),
      ),
    ),
  );
}

class const TripCard(final Photo photo, final String name, {super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
    child: ClipRSuperellipse(
      borderRadius: BorderRadius.circular(26),
      child: SizedBox(
        height: 200,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image(image: photo.image, fit: BoxFit.cover),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.center,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0x99000000)],
                ),
              ),
            ),
            Align(
              alignment: AlignmentDirectional.bottomStart,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  name,
                  style: const TextStyle(
                    color: Color(0xFFFFFFFF),
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
```

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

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

```dart
Future<void> _ask() async {
  final agreed = await showGlassConfirmation(
    context: context,
    title: const Text('Discard the changes?'),
    confirmLabel: const Text('Discard'),
    cancelLabel: const Text('Keep Editing'),
    destructive: true,
  );
  if (agreed && mounted) Navigator.of(context).pop();
}

@override
Widget build(BuildContext context) => PopScope(
  canPop: false,
  onPopInvokedWithResult: (popped, result) {
    if (!popped) unawaited(_ask());
  },
  child: _page(),
);
```

The whole demo: [`page_route/ask_first.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/page_route/ask_first.dart).

In a list of pages, `GlassPage` takes the same answer itself, as `canPop` and `onPopInvoked`. The one who
owns the list then decides, and the page need not know:

```dart
GlassPage<void>(
  key: const ValueKey('draft'),
  canPop: saved,
  onPopInvoked: (didPop, result) {
    if (!didPop) askToDiscard();
  },
  child: const DraftPage(),
)
```

A page that refuses doesn't move under a finger either. No swipe begins on it, and
`onPopInvokedWithResult` isn't called for one. So set `canPop` to false only while there is something
to lose, or the swipe is gone for good.

## Come in your own way

A `GlassPageStyle` replaces the slide with a `ContentTransition`: what changes places is the page and the
one below. The new page comes in as the transition's incoming content does, the one below goes out as its
outgoing content does, and a pop runs both back.

*Recording: A tap on a chapter raises the next page from below while the list shrinks behind it. A finger pulls the page back from the edge, half way and home again, and a second swipe takes it away.*

```dart
static const _rise = GlassPageStyle(
  motion: GlassPresentationMotionStyle(
    open: Spring.response(0.5, dampingRatio: 0.86),
    close: Spring.response(0.4),
    transition: ContentTransition.pose(
      insert: MotionPose(offsetFraction: Offset(0, 1)),
      remove: MotionPose(scale: 0.88, opacity: 0.4),
    ),
  ),
);
```

The whole demo: [`page_route/transition.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/page_route/transition.dart).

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

Fields of `GlassPageStyle`:

- `motion`: `GlassPresentationMotionStyle?`. How the page comes and goes in place of iOS's slide.

An alert, a popover and the toasts take the same value as the `motion` of their style, and a
[full-screen page](widgets/full-screen) takes a transition through `GlassFullScreenTransition.content`:

Fields of `GlassPresentationMotionStyle`:

- `open`: `MotionAnimation?`. What it comes in on: a `Spring` or a `TimingCurve`.
- `close`: `MotionAnimation?`. What it leaves on.
- `transition`: `ContentTransition?`. How it looks on the way in, and back out the same way.

## Zoom out of a card

Give the route a `source` and the page grows out of a widget and shrinks back into it. Three
steps: make a `MotionSource` in your `State`, wrap the thumbnail in a `GlassZoomSource`, and pass the
same source to the route.

*Recording: A tap on a photo in a grid zooms it to a full page. A finger then pulls the page down, it shrinks under the finger, and lands back in its place in the grid.*

```dart
static const _corners = BorderRadius.all(Radius.circular(20));

final _sources = {for (final photo in Photo.values) photo: MotionSource()};

void _open(Photo photo) => unawaited(
  Navigator.of(context).push(
    GlassPageRoute<void>(
      source: _sources[photo],
      builder: (context) => PhotoPage(photo),
    ),
  ),
);

Widget _thumbnail(Photo photo) => GestureDetector(
  onTap: () => _open(photo),
  child: ClipRSuperellipse(
    borderRadius: _corners,
    child: GlassZoomSource(
      source: _sources[photo]!,
      borderRadius: _corners,
      child: Image(image: photo.image, fit: BoxFit.cover),
    ),
  ),
);
```

The whole demo: [`page_route/zoom.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/page_route/zoom.dart).

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

The page fades in over the thumbnail as it grows, and the page below dims and steps back a little.
`borderRadius` is the thumbnail's own corner radius, so the page's corners start from it. A glass
control as the child, such as a `GlassButton`, brings its corners along. Clip around the
`GlassZoomSource`, never inside it: the page stretches the child over itself as it grows, and a clip
inside would show its own rounded corners there.

The growing page is soon taller than the stretched child, which stays at its top. Give the source of a card
the card's color as `backgroundColor`, and it fills the rest until the page has faded in there, and as the page
fades out on its way back. Without one the page below shows through there for a moment, which suits a photo or glass.

```dart {3}
GlassZoomSource(
  source: source,
  backgroundColor: GlassColors.secondarySystemGroupedBackground,
  borderRadius: BorderRadius.circular(16),
  child: const Text('Dear all'),
)
```

Make one `MotionSource` per thumbnail and keep it: it is an identity, like a `LayerLink`. If its
thumbnail is not on the screen when you push, because the list scrolled it away or a link opened the
page, the page slides in instead. That choice holds for the life of the page.

The source hides while its page shows over it. It still takes its space and its taps. A page that stands beside its
source, as a detail beside a list, leaves it alone.

On its way back the page goes along with its thumbnail when the list scrolls or places its cards anew. If the
thumbnail goes meanwhile, the page lands where it was. If it was gone before, the page shrinks to the middle of the
screen and fades out. Tap the thumbnail again before the page is back and a new page grows out of it: the one on its
way back is gone in that frame.

Another thumbnail may show the source by the time the page goes back, as where a photo viewer turned to the next
photo. The page then goes back into that one. Its picture fades in over the page, and the first one does not show
again.

Parameters of `GlassZoomSource`:

- `source`: `MotionSource`, required. The source the page is pushed or the sheet shown with.
- `child`: `Widget`, required. The widget the page grows out of and lands in; the zoom draws it while it crossfades into the page.
- `borderRadius`: `BorderRadiusGeometry`, by default `BorderRadius.zero`. The source's corners, which the zoom's corners turn from into the display's; a glass control as `child` gives its own in their place.
- `backgroundColor`: `Color?`. The color `child` stands on, as a card's; null for a source with none, as glass or a photo.
- `isPreview`: `bool`, by default `false`. Whether `child` is a context menu's lifted preview, which a page pushed with `source` commits out of as UIKit commits a tapped preview: the preview fills the growing container and fades out over its first 0.14 s while the screen behind gives way to the page's background, in place of the zoom's crossfade and dim. `GlassContextMenu` marks its own preview; an app's own preview marks it here.
- `openRoute`: `ValueGetter<Route<Object?>>?`. Makes the route that the source opens as a button: a `GlassPageRoute`, a `glassFullScreenRoute` or a `glassSheetRoute`, with `source` as its source. Null for a source that something else opens, such as the button around it.
- `pullToOpen`: `AxisDirection?`. The way on the screen a finger pulls the source to open it, such as [`AxisDirection.up`](https://api.flutter.dev/flutter/painting/AxisDirection.html#up) for a mini player at the bottom; null for a source that opens on a tap alone. It needs `openRoute`.

### Keep the photo in its place

On the page the stretched child lies at the top, as the cover of the page that opens under it. Where the page
shows the same photo elsewhere, wrap that one in a `GlassZoomTarget`. The zoom then keeps one over the other, and
a single photo grows and shrinks. A square thumbnail that shows the middle of a photo lies over that middle.

All of the photo counts, also what goes past the page's edges. So the target goes inside what crops the photo:

```dart {4}
FittedBox(
  fit: BoxFit.cover,
  clipBehavior: Clip.antiAlias,
  child: GlassZoomTarget(child: Image(image: photo.image)),
)
```

Crop with `Clip.antiAlias`. `Clip.hardEdge` cuts at whole pixels, so a page that zooms shows a thin line of its
ground beside the photo.

In a pager wrap each photo. The zoom goes by the one that shows most, also while the pages still turn. The
[photo viewer](gallery/photo-viewer) does that.

### Open it by a finger

With `openRoute` the source opens the page itself: on a tap, with Space or Enter, and for a screen
reader, which reads it as one button. With `pullToOpen` a finger pulls the page out of it too:

```dart {5-6}
GlassZoomSource(
  source: source,
  borderRadius: BorderRadius.circular(28),
  // The way on the screen that the finger goes.
  pullToOpen: AxisDirection.up,
  openRoute: () => GlassPageRoute<void>(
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

`openRoute` returns any route that grows out of the source: `glassFullScreenRoute` for a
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
page instead, and so does a swipe back from the first of several pages side by side. It makes no
difference who holds the `controller`: a list, a chat that grows from the bottom and a text view all
hand on the swipe they have nothing left to scroll for. A list in a
[`ScrollHandoffRegion`](motion/scroll#let-a-list-pull-what-holds-it) of the page, which pulls what holds it,
keeps its swipes.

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

```dart
final _compose = MotionSource();

GlassBarItem _composeItem() => GlassBarItem.prominent(
  icon: const Icon(CupertinoIcons.square_pencil),
  semanticLabel: 'New entry',
  zoomSource: _compose,
  onPressed: () => unawaited(
    Navigator.of(context).push(
      GlassPageRoute<void>(
        source: _compose,
        builder: (context) => const EntryPage(),
      ),
    ),
  ),
);
```

The whole demo: [`page_route/bar_zoom.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/page_route/bar_zoom.dart).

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

Parameters of `GlassPage`:

- `child`: `Widget`, required. What the page shows.
- `title`: `String?`. The page's name (`GlassPageRoute.title`).
- `source`: `MotionSource?`. The source the page zooms out of and back into (`GlassPageRoute.source`), or null for a page that slides in.
- `zoomDismissShouldBegin`: `ValueGetter<bool>?`. Asked as a gesture would start to shrink a zoomed page (`GlassPageRoute.zoomDismissShouldBegin`).
- `zoomDimmingColor`: `Color?`. The dim over the page underneath a zoomed page (`GlassPageRoute.zoomDimmingColor`).
- `style`: `GlassPageStyle?`. How the page comes and goes (`GlassPageRoute.style`).
- `requestFocus`: `bool?`. Whether the page takes the focus when it is pushed (`GlassPageRoute.requestFocus`).
- `traversalEdgeBehavior`: `TraversalEdgeBehavior?`. What Tab does at the page's edges (`GlassPageRoute.traversalEdgeBehavior`).
- `directionalTraversalEdgeBehavior`: `TraversalEdgeBehavior?`. What the arrow keys do at the page's edges ([`GlassPageRoute.directionalTraversalEdgeBehavior`](https://api.flutter.dev/flutter/widgets/ModalRoute/directionalTraversalEdgeBehavior.html)).
- `name`: `String?`. The name of the route (e.g., "/settings").
- `arguments`: `Object?`. The arguments passed to this route.
- `restorationId`: `String?`. Restoration ID to save and restore the state of the [`Route`](https://api.flutter.dev/flutter/widgets/Route-class.html) configured by this page.
- `canPop`: `bool`, by default `true`. When false, blocks the associated route from being popped.
- `onPopInvoked`: `PopInvokedWithResultCallback<T>`. Called after a pop on the associated route was handled.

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
- **Reduce Motion.** A zoomed page fades in and out in place and its source stays where it is. A push and
  a pop each go by the setting as it is then, so a page that zoomed in fades out if the reader has turned
  it on meanwhile. A finger still zooms the page, since it is moving it, and the page below dims under it
  but stays where it is.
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

Parameters of `GlassPageRoute`:

- `builder`: `WidgetBuilder`, required. Builds the page.
- `title`: `String?`. The page's name: what screen readers announce as it opens, and what they read for the back button of a page above when this page's navigation bar has no text title (Flutter: `CupertinoPageRoute.title`).
- `source`: `MotionSource?`. The source the page zooms out of and back into, shown by a `GlassZoomSource`, or a `GlassBarButton.zoomSource`, or null for a page that slides in.
- `zoomDismissShouldBegin`: `ValueGetter<bool>?`. Asked as a finger's drag or a pinch would start to shrink a zoomed page; false keeps the page where it is, as UIKit's `ZoomOptions.interactiveDismissShouldBegin` does.
- `zoomDimmingColor`: `Color?`. The dim over the page underneath a zoomed page at full strength, as UIKit's `ZoomOptions.dimmingColor`; null for the theme's `GlassColorScheme.dimming`, else black at 15 percent.
- `style`: `GlassPageStyle?`. How the page comes and goes, over the theme's style and iOS's slide; a page that zooms out of a `source` keeps its zoom.
- `settings`: `RouteSettings?`. The settings for this route.
- `requestFocus`: `bool?`. When the route state is updated, request focus if the current route is at the top.
- `traversalEdgeBehavior`: `TraversalEdgeBehavior?`. Controls the transfer of focus beyond the first and the last items of a [`FocusScopeNode`](https://api.flutter.dev/flutter/widgets/FocusScopeNode-class.html).
- `directionalTraversalEdgeBehavior`: `TraversalEdgeBehavior?`. Controls the directional transfer of focus beyond the first and the last items of a [`FocusScopeNode`](https://api.flutter.dev/flutter/widgets/FocusScopeNode-class.html).

`GlassPageRoute` extends `PresentationPageRoute`, the motion library's route for a page that moves
on springs. Extend that one for a transition of your own:
[Presentations](motion/presentations).

- GlassPage: A page of a navigator's page list: an iOS 27 page that slides in, or zooms out of a `source`, as a `GlassPageRoute` does.
- GlassPageRoute: An iOS 27 page pushed onto a navigator: it slides in over the page below, which moves aside and dims under it.
- GlassPageStyle: The look of a page's way in and out: of a `GlassPageRoute` and a `GlassPage`, a null field leaving it to the theme's style, then iOS's slide.
- GlassPresentationMotionStyle: How a page, an alert or a popover comes and goes, in place of iOS's; a null field leaves it to the theme's style, then the measured motion.
- GlassZoomSource: The widget a `GlassPageRoute` or a sheet with a `source` grows out of when it is shown and lands in when it goes (`showGlassSheet`).
- GlassZoomTarget: The part of a page that shows what the `GlassZoomSource` it grows out of does, such as the photo in the middle of a viewer: the zoom keeps the two one over the other.
