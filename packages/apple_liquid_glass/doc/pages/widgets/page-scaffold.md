---
title: Page scaffold
words: Scaffold, CupertinoPageScaffold, sticky header, SliverPersistentHeader, resizeToAvoidBottomInset
---

# Page scaffold

Lays a page out between its navigation bar and its toolbar, follows the scroll, and keeps content clear of bars and keyboard.

*Recording: A page of trips scrolls up, its large title folds into the bar, and a tap on the status bar brings it back to the top.*

## Use it

`GlassPageScaffold` is one page of an app. Give it up to three things:

- `navigationBar`, usually a `GlassNavigationBar`.
- `toolbar`, usually a `GlassToolbar`.
- `child`, the content. The bars follow its scroll view by themselves.

The content fills the whole page and scrolls under both bars. The scaffold adds the bars' heights to
`MediaQuery` padding, so the first row starts below the navigation bar and the last one stops above
the toolbar.

A `ListView` takes that padding by itself, unless you give it a `padding` of its own. Put your
margins on the children instead. A `CustomScrollView` takes no padding, so wrap its slivers in a
`SliverSafeArea`:

```dart
GlassPageScaffold(
  navigationBar: const GlassNavigationBar(largeTitle: Text('Plants')),
  child: CustomScrollView(
    slivers: [
      SliverSafeArea(
        sliver: SliverList.builder(
          itemCount: 40,
          itemBuilder: (context, index) => GlassListRow(title: Text('Plant $index')),
        ),
      ),
    ],
  ),
)
```

The scaffold itself draws no glass. It fills the page with `backgroundColor`, which is the theme's
background, `GlassColors.systemBackground` if it sets none, unless the page stands in something with
a fill of its own, such as a sidebar. The glass is the bars' own, and they need a
[`GlassScope`](guide/scope) above the navigator for it. Without one they are flat.

Push the page as a [`GlassPageRoute`](widgets/page-route), and its bars turn into the bars of the
next page. On any other route they slide with the page.

**One scaffold to a page** The scaffolds on one `GlassPageRoute` share a single navigation bar and a single toolbar. With two
  of them, side by side or in an `IndexedStack`, the one that builds last fills the bars and the
  items of the other vanish, and no message names the cause. For tabs use a
  [`GlassTabScaffold`](widgets/tab-scaffold), for columns a
  [`GlassSplitView`](widgets/split-view): both give each part bars of its own. In a layout of
  yours, give each part a `Navigator` whose pages are `GlassPageRoute`s.

## How the page scrolls

The bars follow the page's scroll view: the outermost vertical one that passes under them. It needs no
`ScrollController` and no wrapper:

- A large title folds into the bar and comes back. Let go halfway and it springs to the nearer end.
- Content blurs and fades where it runs under a bar, so titles and icons stay readable. This is the
  edge effect.
- On iOS, a tap on the status bar scrolls to the top and expands a minimized tab bar.
- An iOS scroll indicator replaces the platform's scrollbar. Hold it to scrub through the page.

A text view, a wheel or a list that stands clear of the bars is left alone, and a page whose list makes
way for something else gets its large title back.

Put the scroll view in a `GlassContentScroll` to change any of this. It also says which scroll view to
follow where yours sits inside another one: each page of a `PageView` takes one of its own, and
`notificationPredicate` picks among nested ones. Outside a `GlassPageScaffold`, as on a page under a
`GlassFloatingTabBar`, it is what connects a scroll view to the bar.

Pass `onScrollToTop` to replace the scroll to the top. A chat might load older messages instead:

```dart
GlassContentScroll(
  onScrollToTop: loadOlder,
  child: ListView.builder(
    reverse: true,
    itemBuilder: (context, index) => GlassListRow(title: Text('Message $index')),
  ),
)
```

The edge effect follows the bar: hard under a navigation bar, soft under a bare status bar, none under
a floating toolbar or tab bar. Set `edgeEffects` to choose for yourself, and see [scroll
edges](widgets/scroll-edge) for what each one looks like.

The content moves by whole pixels under a finger, as on iOS, which lets glass on a card scroll along as it was
drawn. A list with physics of its own, such as `BouncingScrollPhysics`, needs
[`WholePixelScrollPhysics`](motion/scroll#scroll-by-whole-pixels) over them to do the same.

Set `showsIndicators` to false to hide the indicators. Change `indicatorsFlashTrigger` to flash
them, for example when new rows arrive below the last visible one.

## Let a photo stretch as the page is pulled

*Recording: A trip page with a photo from edge to edge under its bar. A finger pulls the page down and the photo grows with it, then springs back as the finger lifts.*

A `CustomScrollView` starts at the top of the screen, under the bar, so a photo as its first sliver runs
from edge to edge. To have it grow with a pull, give Flutter's `SliverPersistentHeader` a delegate with a
`stretchConfiguration`: past the start of the list it lays the header out taller, its top on the screen,
and an image with `BoxFit.cover` zooms. Fill the header with a `SizedBox.expand`, as here, since a
header only says how much room there is. Only the header is laid out again, and only while the list is past
its start.

The room above the list is there on iOS and macOS, where a list goes past its ends. Android stretches the
whole list by itself.

## Pin section headers

*Recording: A diary scrolls and each month's header stops under the bar until the next month pushes it away.*

`GlassPinnedSection` holds a `header` over its `slivers`. The header stops at the edge of the
navigation bar, and that edge rises as the large title folds. The next section pushes the header out,
and it fades as it goes.

Two things keep a pinned header readable, and the demo does both:

- Paint the page's background behind the header, because the rows pass under it.
- Set a soft top edge in `edgeEffects`. The effect grows by the header's height while a header is
  pinned and lies over the header too, and the hard one washes its text out.

Outside a page the header pins at the top of the scroll view, with no edge effect.

## Hide the tab bar

*Recording: A tap opens a photo. The tab bar fades out and the photo's toolbar takes its place, then a swipe back returns it.*

`hidesTabBar` fades a floating tab bar while this page shows. It stays away under a dialog, a menu or a
sheet over the page, and comes back when another page covers it, unless that one hides it too. A page
that starts with `hidesTabBar` is laid out without the tab bar's room from its first frame. The page
below keeps that room, so nothing jumps when you swipe back.

You can also change it while the page shows. The tab bar draws over a page's own toolbar, so a page
that enters a selecting mode hides the one to show the other.

The tab bar can also turn into a control of the page, such as a chat's message field. Place that
control with `GlassTabBar.maybeSlotOf`.

## Keep clear of the keyboard

*Recording: A tap on a text field raises the keyboard and scrolls the field above it. A drag down puts the keyboard away.*

The content ends at the top of the keyboard, and Flutter scrolls the focused field into what is
left. The navigation bar stays. The toolbar and the tab bar stay at the bottom of the page, under
the keyboard.

`keyboardDismissBehavior` on `GlassContentScroll` says what a drag does to the keyboard:

- `GlassKeyboardDismissBehavior.manual`, the default, leaves it up.
- `GlassKeyboardDismissBehavior.onDrag` puts it away when a finger starts to scroll. Scrolling from
  code doesn't.
- `GlassKeyboardDismissBehavior.interactive` lets the keyboard follow the finger down on iOS, under a
  `GlassScope` or a `GlassPlatformScope`. Elsewhere it acts as `onDrag`.

Set `resizeToAvoidBottomInset` to false on a page whose content keeps clear by itself, such as one
with a `GlassKeyboardBar`.

## Put in a bar of your own

*Recording: A capsule of glass at the bottom of an article fills as the article scrolls.*

Both slots take any `PreferredSizeWidget`. The scaffold adds its preferred height to the content's
padding and gives the content a soft edge under it. A top bar starts below the status bar and a bottom
one ends above the system's inset, so neither needs a `SafeArea`.

A bar can read the page. `GlassContentScroll.maybeFollowedOf` gives the scroll the bars follow, and
`GlassContentScroll.maybeStatusBarTapsOf` tells when the status bar was tapped, before the content
moves. Both work in a bar you place in a slot. An item of a `GlassNavigationBar` or a `GlassToolbar`
can't use them: on a `GlassPageRoute` the bars, and the items in them, are built above the page.

Implement `GlassScaffoldBar` when a preferred size is not enough: a height that depends on the
context, another edge effect, or a height that changes with the scroll.

## Accessibility

- **Screen reader.** The page reads as the navigation bar, then the content, then the toolbar, though
  the bars draw on top.
- **Reduce Motion.** Edge effects switch on and off at once instead of fading.

## Test it

`apple_liquid_glass_test` drags the content as a finger does and waits until the bars rest. A positive
distance scrolls down, and one longer than the content stops at its end. `hitTestable` keeps only what
a finger could reach, so a row under a toolbar button fails the test:

```dart
testWidgets('the last trip stops above the toolbar', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: TripsPage()));
  await tester.scrollGlassContent(find.byType(ListView), 1000);
  expect(find.text('Chicago').hitTestable(), findsOneWidget);
});
```

## Reference
