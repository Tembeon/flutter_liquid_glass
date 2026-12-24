---
title: Navigation bar
words: AppBar, SliverAppBar, CupertinoNavigationBar, large title, header
---

# Navigation bar

The bar at the top of a page. Its title can be large and fold as the page scrolls, and its buttons share capsules of glass that change shape from page to page.

*Recording: A large title folds into the bar as an album scrolls. A tap on Select turns two buttons into one tinted Done, and another tap turns them back.*

## Use it

Pass a `GlassNavigationBar` to the `navigationBar` of a `GlassPageScaffold`. The bar has a title in
the middle and items on both sides:

- `title` stands in the row. `largeTitle` stands below it and folds into it.
- `leading` and `trailing` take [bar items](widgets/bar-items): buttons, menus and spacers.

Icons next to each other share one capsule of glass, and a text button has one of its own. When the
list changes, the capsules change with it: they split, merge and stretch, and an item that stays moves
to its new place. You rebuild with the new list and the bar works out the rest.

The bar has no background. Its page scrolls under it, and the page draws an edge effect there that keeps
the title readable, and folds the large title as the content scrolls.

## Pick a title

*Recording: A list switches a notebook's bar between a title in the row, a title with a line under it, a large title, a large title with a line under it and a large title in the row.*

A large title is 34 point bold and makes the bar 52 points taller, and both grow with the system's
text size. As the page scrolls it slides under the bar, and a small copy rises into the row. If `title` is null the copy shows the same
words. Pass both when the row needs a shorter name.

- `subtitle` sets a second line under the title in the row. The title shrinks to 15 points to make
  room. Under a large title it shows once that has folded.
- `largeSubtitle` sets one under the large title and makes the bar 19 points taller again.
- `largeTitleInBar` puts the large title in the row, at the leading side, where it takes no extra
  height and does not fold. Use it where height is short. `largeSubtitle` and `titleMenu` don't show
  with it.

The title is centered in the bar while it fits there. When the items on one side reach into the
middle, it moves to the room that is left and truncates. With less than 75 points left a long title
goes away, and only then do [items move into a menu](widgets/bar-items#when-the-room-runs-out). A
page with many items is better off with a large title.

## Move between pages

*Recording: A tap on a message pushes a page. Edit becomes a back button and a flag joins the pencil's capsule. A finger swipes back and the first capsules return.*

Pages pushed as a `GlassPageRoute` on one navigator share one bar. During a push the pages slide and
the bar stays: capsules turn into the next page's capsules and an item both pages have keeps its
place. During a swipe back they lean toward the page below as the finger moves, and finish when it
lets go.

iOS slides the bar away in 0.2 seconds when a page hides it, and can shrink it as the content scrolls
(`navigationBarMinimization`). Neither is here: a scaffold that loses its `navigationBar` shows without
it at once.

A page without a navigation bar slides the shared bar away with the page that has it. On any other
route a bar belongs to its page and slides with it.

A `GlassPageRoute` has one bar to give. Two scaffolds on it fill the same one, and the items of one
of them vanish: [Page scaffold](widgets/page-scaffold#use-it) says what to use instead.

### The back button

The bar adds a back button when the page right below is a `GlassPageRoute` too. Set
`automaticallyImplyLeading` to false to leave it out, or pass your own `leading`, which replaces it.
To show both, set `leadingSupplementsBackButton`.

Over any other page there is no back button, and that includes the `home` of a `MaterialApp` or a
`CupertinoApp`, which is a route of theirs. A swipe from the edge still goes back. Put the button in
yourself, with the stock chevron, until the page below has moved to `GlassPageRoute`:

```dart
GlassNavigationBar(
  title: const Text('Playback'),
  leading: [
    GlassBarItem(
      icon: const GlassBackChevron(),
      semanticLabel: GlassLocalizations.of(context).backButtonLabel,
      onPressed: () => Navigator.maybePop(context),
    ),
  ],
)
```

The automatic button is a chevron, and a screen reader hears the title of the page below: its bar's
title if that is a plain `Text`, or the `title` of its route. Pass `previousPageTitle` to name it
yourself and show the words beside the chevron; a title wider than 250 points leaves the chevron alone.
`backButtonDisplayMode` changes both:

- `GlassBackButtonDisplayMode.title`, the default, works as above.
- `GlassBackButtonDisplayMode.generic` and `GlassBackButtonDisplayMode.minimal` show the chevron
  alone and read as "Back". Use one when the page below has a title that helps nobody, such as a
  file name. There is no difference between the two.

## Open a menu from the title

*Recording: A tap on a document's title opens a menu with Rename, Move and Print.*

`titleMenu` puts a small chevron after the title and opens a menu from both. Use it for what concerns
the whole document: rename, move, duplicate. When the bar has no room left for the title, the entries
move to the top of the overflow menu. Under a large title the menu opens once that has folded, from
the title in the row.

## Put a control in the middle

*Recording: A chat's bar has a capsule in the middle with a portrait and a name.*

`titleItem` takes a bar item in place of the title and gives it the room between the sides, at least
75 points: when that gets short, the items beside it move into a menu first. Pass `title` too, since
the back button of the next page is named after it. The bar asserts if you combine it with
`titleMenu` or `largeTitleInBar`.

## Search in the bar

*Recording: A tap on the search field under a large title moves the field to the top of the page. Typing filters the list, and the close button brings the title back.*

`searchField` places a `GlassSearchField` under the title. On scroll the field folds first, then the
large title. When the field takes focus, the page rises, the field takes the bar's place and a close
button slides in beside it. The close button and Escape clear the field and end the search. A tap
elsewhere doesn't.

Give the field a `GlassSearchController` in place of a plain controller to open and close the search
from code, with `GlassSearchController.openView` and `GlassSearchController.closeView`.

For search at the bottom of the page, use the [toolbar's](widgets/toolbar#search-from-the-bottom).

## Fly a page's glass into the bar

*Recording: A card with a timer at the bottom of a recipe flies up into the bar and becomes a small button. A tap sends it back.*

A `GlassIsland` on the page can turn into a bar item. Give the island an `id` and the bar's namespace
from `GlassNavigationBar.maybeNamespaceOf`, and give the item a `ValueKey` of the same `id`. In the
build where one leaves and the other arrives, the glass travels between them.

The item has to stand alone in its capsule. A `titleItem` works too. The page has to be a
`GlassPageRoute`: on any other route the namespace is null and nothing travels.

## Make it yours

`GlassNavigationBar.styleFrom` builds a `GlassNavigationBarStyle` from plain colors. Fields you leave
out come from the theme. Set the style in `GlassThemeData.styles` to change every bar of an app.

The titles take their color from `foregroundColor`, like the items. A color inside
`titleTextStyle` or `largeTitleTextStyle` does nothing. For a title in another color than the items,
color the `Text` you pass.

`brightness` draws the bar dark or light on its own, for a page whose top is a dark photo. If the
page under it is light, give it a `backgroundColor` too, which reaches up under the status bar. The
clock and the battery beside it stay as your app set them: change those with Flutter's
`SystemUiOverlayStyle`.

`itemBuilder` draws the inside of each button. It keeps the capsule, the touch, the keys and the
morph. [Bar items](widgets/bar-items#draw-them-yourself) shows how. The back button goes through it as
well, with `GlassBarItemDetails.isBackButton` set, and its capsule takes the width of what you build:

```dart
GlassNavigationBar(
  title: const Text('Trip'),
  itemBuilder: (context, details) => details.isBackButton
      ? Icon(CupertinoIcons.arrow_left, color: details.foregroundColor)
      : details.child,
)
```

To draw the items of every bar your way, give the builder to the `GlassBarItemStyle` in the theme's bar
styles. A bar's own `itemBuilder` wins over it.

For a bar with nothing in common with this one, pass any `PreferredSizeWidget` to the scaffold's
`navigationBar`.

### Sizes

*Recording: A navigation bar and a toolbar with their sizes drawn on: capsules, gaps, side insets and distances from the edges.*

`GlassBarMetrics` holds the sizes of capsules and items. The bar picks a set for the device:
`GlassBarMetrics.navigation`, or `GlassBarMetrics.tallNavigation` on iPhone Duo. Pass changed ones in
the style, starting from a stock set:

```dart
GlassNavigationBar.styleFrom(
  metrics: GlassBarMetrics.navigation.copyWith(iconSize: 20, buttonGap: 20),
)
```

`capsuleHeight` changes the glass, and the row keeps its height. To line up a control of your own
with the bar, ask the bar for its measures instead of copying numbers:

- `GlassNavigationBar.heightOf` gives the height of the row: 54 points, 58 on iPhone Duo.
- `GlassNavigationBar.sideInsetOf` gives the distance from the side of the page: 16 points, 20 on
  iPhone Duo and on phones at least 414 points wide in portrait, 10 in an iPad or desktop window
  [wide enough to be regular](guide/environment).
- `GlassNavigationBar.itemPaddingOf` gives the insets of the items, for a widget that should stand
  where they do.
- `GlassNavigationBar.metricsOf` gives the metrics in use.

## Accessibility

- **Screen reader.** The title is a heading. Each item is one node over its 44 point target, and the
  bar reads before the page.
- **Keys.** Tab stops at each item in reading order and the arrow keys move between neighbors. Space
  and Enter press it. Command-[ goes back on iOS and macOS, Alt-Left elsewhere, also where your own
  `leading` stands in for the back button. With `automaticallyImplyLeading` false, or over a page
  that isn't a `GlassPageRoute`, the key does nothing.
- **Larger text.** The title and the labels grow with the system's text size until 17 point text is
  21 points, then stop, so the row keeps its height. A large title grows on, to 52 points at the third accessibility
  size, and the bar gets taller with it. One in the row grows from 34 points to 38 at most.
- **Right to left.** Leading is on the right, the chevron points right and the back swipe starts at
  the right edge.
- **Reduce Motion.** Titles swap at once.

## Test it

Find an item by its key, and drive the page's own back swipe:

```dart
testWidgets('a swipe goes back to the inbox', (tester) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(const GlassTestApp(home: InboxPage()));
  await tester.tap(find.text('Mira'));
  await tester.settleMotion();
  await tester.swipeGlassPageBack();
  expect(find.text('Library'), findsOneWidget);
});
```

`popGlassPage` presses the back button, and `startGlassPageBackSwipe` stops a swipe halfway, for a
golden of two bars in between.

## Reference
