---
title: Scroll edge effects
words: status bar, fade under the bar
names: GlassBarScrollEdge, GlassScaffoldBar, GlassScrollEdgeBand, GlassScrollEdgeEffect, GlassScrollEdgeEffects, GlassScrollEdgeMask, GlassScrollEdgeMasked, RenderGlassScrollEdge, RenderGlassScrollEdgeMasked
---

# Scroll edge effects

The soft and the hard band that keep a bar readable while content scrolls under it. A page picks one by itself, and you can choose another, turn it off or draw your own.

*Recording: The same diary scrolls in two panes. On the left its lines and photos dissolve softly under the title, on the right they blur behind a thin film that ends in a hairline.*

Soft on the left, hard on the right, over the same content.

```dart
child: GlassContentScroll(
  edgeEffects: GlassScrollEdgeEffects(top: effect),
  child: ListView(
    children: [
      for (final (photo, line) in _days) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Text(line),
        ),
        Image(image: photo.image, height: 150, fit: BoxFit.cover),
      ],
    ],
  ),
),
```

The whole demo: [`scroll_edge/basic.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/scroll_edge/basic.dart).

[`image`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L14) is in a file beside this one.

iOS 27's bars have no background. The title stands on the page itself and the buttons are glass
capsules, so without help a line of text that scrolls up would run straight through the title. The
scroll edge effect is that help: a band under the bar where the content blurs and fades toward the
page's background.

## Use it

A `GlassPageScaffold` draws it by itself: the band appears when content lies under the bar and goes when
none does.

```dart
GlassPageScaffold(
  navigationBar: const GlassNavigationBar(title: Text('Diary')),
  child: ListView(children: days),
)
```

To choose the effect yourself, put the scroll view in a `GlassContentScroll` and set its `edgeEffects`.
Each edge has its own:

```dart
GlassContentScroll(
  edgeEffects: const GlassScrollEdgeEffects(top: .soft, bottom: .hidden),
  child: ListView(children: days),
)
```

The first demo shows two pages side by side, which takes a `Navigator` for each. The caution in
[Page scaffold](widgets/page-scaffold#use-it) says why.

## Soft or hard

Values of `GlassScrollEdgeEffect`:

- `automatic`: What UIKit picks for the bar at the edge: hard under a navigation bar and under a toolbar with something in it that stands on no glass, none under any other floating toolbar or tab bar, soft under any other bar or the status bar. In glass that floats over a page, hard behind a header pinned at its rim.
- `soft`: A light blur over a band reaching `GlassScrollEdgeBand.softReach` past the bar, fading into the background along it.
- `hard`: The thin film of a navigation bar: a blur with raised saturation over the bar's own band and a hairline at its edge.
- `hidden`: None.

**Hard** is the film of a navigation bar. It covers the bar's own band from edge to edge: a blur, a
little more saturation, half of the page's background over it (60 percent in dark) and a hairline of
one device pixel at the far side. The line says where the bar ends, which suits rows, tables and
long text, where the reader looks for the first whole line.

**Soft** has no line. Its blur is lighter and it lets go of the content gradually, over a band that
reaches 40 points past the bar. At the top it never ends lower than 120 points below the status bar,
so a tall bar gets less. It suits photos, maps and pages whose bar is only a button or two.

**Hidden** draws nothing. Use it where the content under the bar is yours to keep calm, such as a
photo that fills the screen under one glass button.

## What automatic picks

`GlassScrollEdgeEffect.automatic` is the default at both edges. It goes by the bar that stands
there:

| At the edge | Effect |
| --- | --- |
| A `GlassNavigationBar` | hard |
| A `GlassNavigationBar` with a `GlassSafeAreaBar` under it | hard, over both |
| A `GlassNavigationBar` with a [`backgroundBuilder`](widgets/navigation-bar#draw-the-capsules-and-the-background) | none, hard behind a pinned header |
| A floating `GlassToolbar` or tab bar | none |
| A `GlassToolbar` with an item on no glass (`sharesBackground: false`) | hard |
| Any other bar, or a `GlassSafeAreaBar` with no navigation bar | soft |
| No bar, only the status bar or the home indicator | soft |
| No bar, at the rim of [floating glass](#in-a-floating-panel) | none, hard behind a pinned header |

A floating toolbar gets none because its buttons sit on glass of their own, and the content is meant
to show through to the bottom of the screen. A line of text among them has no glass to keep the content
apart from it, so there the film of a navigation bar comes.

*Recording: Three panes with the same photos and a floating toolbar: untouched photos under it, a soft fade, and a hard film with a hairline.*

Automatic, soft and hard under a floating toolbar.

```dart
child: GlassContentScroll(
  edgeEffects: GlassScrollEdgeEffects(bottom: effect),
  child: ListView(
    children: [
      for (final photo in Photo.values)
        Image(image: photo.image, height: 180, fit: BoxFit.cover),
    ],
  ),
),
```

The whole demo: [`scroll_edge/toolbar.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/scroll_edge/toolbar.dart).

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

When its icons get lost over busy photos, ask for `soft` or `hard` at the bottom. The hard film then
ends 10 points above the toolbar, as measured on iOS, and the soft one lets go above that.

## When the band shows

What drives it is the position of the scroll view, and nothing else:

- At the top the band shows once content has gone under the bar by more than half a point. Under a
  large title that is after the title has folded away, since until then the title is what scrolls.
- At the bottom it shows as long as there is more content below, and fades out at the end of the
  list.
- It fades in and out on a spring of 0.35 seconds while a finger or a glide moves the content. A
  jump from code switches it in one frame, and a page that appears already scrolled shows it from the
  start.
- A list that grows from the bottom (`reverse: true`) works the same way: the top edge answers to the
  content above, the bottom edge to the content below. A horizontal scroll view gets no band.

**No band at all?** A page follows the outermost vertical scroll view that passes under its bar. One inside a `PageView`, or
on a page without a `GlassPageScaffold`, needs a `GlassContentScroll` of its own.

## Under a pinned header

A section header that pins under the bar makes the band longer by its own height, so the rows blur
under the header as they do under the bar. The header itself is drawn over the band and stays sharp,
with a hard edge as with a soft one. [Pin section headers](widgets/page-scaffold#pin-section-headers)
shows one.

In a list with such headers the band is part of the list: it goes where the list goes, and what you
stack over the list, such as a button near the bar, lies over the band too.

## On a sheet

In a floating sheet the page's background is the sheet's glass, so there is no color to fade
toward. The content itself fades out instead, and the glass shows through where it was.

*Recording: A half-height glass sheet over a photo of flowers. Its list fades out under the title Stops, where the sheet's glass shows.*

```dart
@override
Widget build(BuildContext context) => GlassPageScaffold(
  navigationBar: const GlassNavigationBar(title: Text('Stops')),
  child: ListView(
    children: [
      for (final stop in _stops) GlassListRow(title: Text(stop)),
    ],
  ),
);
```

The whole demo: [`scroll_edge/sheet.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/scroll_edge/sheet.dart).

`GlassContentScroll` does this by itself wherever it lies on glass. A scroll view you build from
the parts does it with two of them: a `GlassScrollEdgeMask`, which you hand to the bands through
`GlassScrollEdgeDetails.mask`, and a `GlassScrollEdgeMasked` around the content, whose
`RenderGlassScrollEdgeMasked` erases it under each band.

## In a floating panel

A list in glass of your own over the page, such as the suggestions above a message field, has no bar
at its ends. The rim of the glass cuts its rows as they are, with no fade and no blur, as iOS cuts a
table in a panel of glass:

```dart
GlassSurface(
  shape: const LiquidRoundedSuperellipse(radius: 24),
  child: GlassContentScroll(
    child: ListView(padding: EdgeInsets.zero, children: suggestions),
  ),
)
```

A section header that [pins](widgets/page-scaffold#pin-section-headers) at that rim does get a band,
since the rows would run through it. The hard one, which `automatic` picks, is as tall as the header.
The soft one reaches 40 points past it. Either is there only while a header is pinned.

What scrolls in a `GlassSurface`, a `GlassIsland` or a popover is not the page's scroll view. The
page's bars go on following the page, and a [`GlassSafeAreaBar`](widgets/safe-area-bar) in the panel belongs to the
panel: the rows fade under it as they do under a bar on a sheet.

## Tell a page about a bar of your own

Any `PreferredSizeWidget` can stand in a page's `navigationBar` or `toolbar` slot. The page keeps
its content clear of the preferred height and draws a soft edge under it. When that is not enough,
implement `GlassScaffoldBar` and answer for yourself:

*Recording: A list of train departures scrolls under a tall station sign, softly dissolving below its large type, and back.*

```dart
class const StationBar({required final String station, super.key})
    extends StatelessWidget
    implements GlassScaffoldBar {
  static const double _height = 76;

  @override
  Size get preferredSize => const Size.fromHeight(_height);

  @override
  double extentOf(BuildContext context) => _height;

  @override
  GlassBarScrollEdge get scrollEdge => GlassBarScrollEdge.plain;

  @override
  double scrolledUnderAfterOf(BuildContext context) => 0;

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: _height, child: _Sign(station));
}
```

The whole demo: [`scroll_edge/own_bar.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/scroll_edge/own_bar.dart).

- `GlassScaffoldBar.extentOf` is how far the bar reaches into the page. A top bar counts from the top
  of its row, below the status bar. A floating bottom bar counts from the page's bottom edge and any
  other from the top of the home indicator's inset. It gets a `BuildContext`, so it can grow with the
  text size.
- `GlassScaffoldBar.scrollEdge` says what kind of bar it is, which is what `automatic` goes by.
- `GlassScaffoldBar.scrolledUnderAfterOf` is how far the content scrolls before it passes under the
  bar. Return the height of what your bar folds away first, or 0.
- `preferredSize` is still there for Flutter's own slots, such as a `Scaffold`'s.

Values of `GlassBarScrollEdge`:

- `navigation`: A navigation bar: a hard edge under it.
- `floating`: A bar floating over the content, as a toolbar or a tab bar: no edge, the content runs on under the bar's glass to the page's edge.
- `floatingBare`: A bar floating over the content with something in it that stands on no glass, such as a toolbar's text (`GlassBarItem.sharesBackground`): a hard edge under it, as the content would run through what has no glass.
- `filled`: A bar that draws a background of its own over the content, such as a navigation bar with a `GlassNavigationBarStyle.backgroundBuilder`: no edge under it, and a hard one behind the section headers pinned at its far side.
- `plain`: Any other bar: a soft edge under it.

A bar that only adds a row to a page that has a navigation bar already is easier to make with
[`GlassSafeAreaBar`](widgets/safe-area-bar).

## Draw the band yourself

The effect comes from the [renderer](guide/renderers), like all glass. The liquid and the fake
renderer blur the content, the flat one only fades it. To draw another band, override
`GlassRenderer.buildScrollEdge`:

*Recording: Photos scroll up into a screen of printed dots that grow until they cover the page behind the title.*

```dart
@override
Widget buildScrollEdge(
  BuildContext context,
  GlassScrollEdgeDetails details,
) => GlassScrollEdgeBand(
  details: details,
  paint: CustomPaint(painter: _Halftone(details)),
);
```

The whole demo: [`scroll_edge/halftone.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/scroll_edge/halftone.dart).

`GlassScrollEdgeDetails` says what to draw, and `GlassScrollEdgeBand` lays your painter out where the
band belongs, 40 points longer for a soft one (`GlassScrollEdgeBand.softReach`):

Fields of `GlassScrollEdgeDetails`:

- `edge`: `AxisDirection`. The edge: [`AxisDirection.up`](https://api.flutter.dev/flutter/painting/AxisDirection.html#up) under a navigation bar, [`AxisDirection.down`](https://api.flutter.dev/flutter/painting/AxisDirection.html#down) over a toolbar.
- `hard`: `bool`. Whether the effect is UIKit's hard one, the thin film of a navigation bar: a blur with raised saturation and brightness over the bar's own band, a uniform fade toward `background` and a hairline at the bar's edge.
- `extent`: `double`. The distance from the scroll view's edge to the band's far edge: the bar's, or 10 points past a floating bar's at the bottom.
- `presence`: `ValueListenable<double>`. How present the effect is, 0 to 1; a renderer follows it below build.
- `background`: `Color`. What lies behind the content, resolved: the color the content fades toward under the bar.
- `systemExtent`: `double`. How much of `extent` the system's own bar takes at the edge: the status bar's height at the top of a full-screen scroll view, 0 elsewhere.
- `strength`: `ValueListenable<double>?`. How strong the effect is, 0 to 1, read as it paints: its blur, its saturation and brightness and its fade toward `background`, while its hairline is there whole; null for all of it. Less than that is the effect under a bar a finger brings back over the content.
- `reach`: `ValueListenable<double>?`. How far past `extent` the band reaches now, read as it paints: the height of a section header pinned under the bar, which UIKit's band grows by, less what of the bar the content has away; null for nothing past it.
- `mask`: `GlassScrollEdgeMask?`. The content the band lies over, when it fades that content toward what lies under it rather than toward `background`: a scroll view's content on glass. A band a `RenderGlassScrollEdge` draws fades it by its own fade.

`presence` changes on every frame of a fade. Listen to it from a painter's `repaint`, as the dots do,
and nothing rebuilds.

To add to the stock band instead, extend `RenderGlassScrollEdge`, the render object that paints the fade
and the hairline:

- `RenderGlassScrollEdge.bandAt` gives the whole recipe at a presence, a `LiquidGlassHardFrostBand` or a
  `LiquidGlassSoftFrostBand`: the blur's sigma, the fade and the line.
- `RenderGlassScrollEdge.fadeAt` is how much of the content the band takes at its edge, half in light and
  60 percent in dark. On glass the content itself fades by it.
- `RenderGlassScrollEdge.paintBand` is where you put layers of your own around the fade. The liquid
  renderer adds its blur there.
- `RenderGlassScrollEdge.updateBand` moves those layers to a new presence without a repaint. Return false
  when they need one.
- `RenderGlassScrollEdge.dropBand` lets go of them.

A band made this way also fades content on glass. A painter alone does not, so keep a renderer like
the one with the dots to pages, away from floating sheets.

## Accessibility

- **Reduce Transparency.** Both effects turn into the page's plain background over the bar, with the
  hairline and no blur. The soft one no longer reaches past the bar.
- **Reduce Motion.** The band switches on and off in one frame.
- **Touch and screen readers.** The band takes no touch and has no semantics.

## Test it

`scrollGlassContent` scrolls as a finger does, so the band comes in the way it does on a phone.
`expectGlassGolden` waits until it stands still:

```dart
testWidgets('the diary slides under its bar', (tester) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(const GlassTestApp(home: DiaryPage()));
  await tester.scrollGlassContent(find.byType(ListView), 200);
  await tester.expectGlassGolden(
    find.byType(DiaryPage),
    'goldens/diary_scrolled.png',
  );
});
```

`GlassTestApp` draws flat glass, so the picture shows the fade without the blur.
[Goldens](testing/goldens) has the way to draw the real thing.

## Reference

### GlassScrollEdgeEffects

Fields of `GlassScrollEdgeEffects`:

- `top`: `GlassScrollEdgeEffect`. The effect at the top edge.
- `bottom`: `GlassScrollEdgeEffect`. The effect at the bottom edge.

### GlassScrollEdgeBand

Parameters of `GlassScrollEdgeBand`:

- `details`: `GlassScrollEdgeDetails`, required. What to draw.
- `paint`: `Widget`, required. The render object widget that draws the band.

- GlassBarScrollEdge: How a page's scroll edge meets a bar, which picks the edge effect a `GlassContentScroll` draws there when its effect is `GlassScrollEdgeEffect.automatic`.
- GlassScaffoldBar: A bar a `GlassPageScaffold` places in its navigation bar or toolbar slot, pads its page by and gives an edge effect.
- GlassScrollEdgeBand: The band of a scroll edge effect as `details` describe it, laid out at its edge of the scroll view: the bar's extent, and for the soft effect `softReach` past it, no farther than `ScrollEdgeTuning.softPocket` past the system's own inset, but under Reduce Transparency, where both effects cover the bar alone.
- GlassScrollEdgeEffect: How a `GlassContentScroll` separates its content where it passes under a bar.
- GlassScrollEdgeEffects: The edge effects of the top and bottom edges of a `GlassContentScroll`.
- GlassScrollEdgeMask: The content a scroll view's bands lie over on glass, faded by each band toward what lies under the content rather than toward a color: a floating sheet's pocket shows the sheet's glass through the content scrolled under its bar (iOS 27.2).
- GlassScrollEdgeMasked: Paints [`child`](https://api.flutter.dev/flutter/widgets/SingleChildRenderObjectWidget/child.html) faded by the bands of `mask` that show over it; plainly without any of them, so content keeps its place whether it lies on glass.
- RenderGlassScrollEdge: The fade toward the background and the hairline of a scroll edge effect, faded as one by its presence through an opacity layer.
- RenderGlassScrollEdgeMasked: The render object of `GlassScrollEdgeMasked`: its child in one shader mask layer for each band of `mask` that shows, each erasing the child as far as it fades it, or in one layer of every fade where a renderer whose fills read the backdrop under the bands made one (`layerOfScrollEdgeFades`).
