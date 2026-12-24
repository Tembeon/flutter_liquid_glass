---
title: Popover
words: bubble, coach mark
---

# Popover

A bubble of glass that points at what it is about. Reach for it to show details or a few controls beside a button, without leaving the page.

*Recording: A tap on a round glass pin over a city photo grows a glass bubble out of it, with a cinema's name, tonight's show and a Book a seat button, which closes it.*

## Use it

`showGlassPopover` needs a `builder` for the content and an `anchor` to point at.
`GlassAnchor.context` takes the context of the button itself, so wrap the button in a `Builder`, as the
demo does. The arrow then follows the button when the layout moves it, as when the window changes size.
Call it from a tap or later: the button has to be laid out already.

The popover grows out of the tip of its arrow and goes back into it. `Navigator.pop` closes it with a
result, which the returned future completes with. A tap beside it, Escape, Android's back, or a scroll
of the list the button is in close it with null.

The popover goes on the app's outermost navigator. Its glass comes from a `GlassScope`
[above that navigator](guide/scope#put-it-above-the-navigator); with none there it draws flat.

## Decide what a phone shows

A popover has little room on an upright phone, so there the same call opens a full-height sheet. Pass
`GlassPopoverAdaptation.none` for a popover on every screen. This is one button in a wide window:

*Recording: In a wide window a tap on a bookmark button at the top right opens a glass popover under it with a list of bookmarks. A tap on one closes it.*

On a phone the same button opens this:

*Recording: On a phone the same button raises a full-height sheet with the same list and a close button.*

A drag down closes it, but almost none of the page is left to tap, so give the content a close button.
The sheet always holds the page back, whatever `modal` says.

`GlassPopoverAdaptation` decides for each compact direction. By default a window that is compact
across gets the sheet, and one that is only compact in height, a large phone held sideways, keeps the
popover. This turns both around:

```dart
showGlassPopover<void>(
  context: button,
  anchor: GlassAnchor.context(button),
  adaptation: const GlassPopoverAdaptation(
    compactWidth: GlassPopoverAdaptsTo.popover,
    compactHeight: GlassPopoverAdaptsTo.sheet,
  ),
  builder: (context) => const Bookmarks(),
)
```

The choice is made once, as it opens, from the size class where the button is. A narrow column of a
split view counts as compact.

## Give it a size

The popover is as large as its content, as far as the window allows: it stays inside the safe area, and at
least 10 points from the window's left and right. A `Column` with `MainAxisSize.min` in a `SizedBox` of some width is
the usual shape.

Content that takes all the room it gets, such as a list or a page scaffold, has no size of its own to
give. It gets the default size of a popover on iOS: 320 points where it would fill the width, 480 where it
would fill the height.

## Choose the side

The popover tries above the anchor, the trailing side, below, then the leading side. It centers on the
anchor there and takes the side where the window cuts off least of it, the earlier one when two are equal.
Then it slides into the window. Name the arrows you accept to narrow that down.
The names say where the arrow points, so `GlassPopoverArrowDirection.up` puts the popover below:

```dart
showGlassPopover<void>(
  context: button,
  anchor: GlassAnchor.context(button),
  permittedArrowDirections: {GlassPopoverArrowDirection.up},
  builder: (context) => const Bookmarks(),
)
```

An open popover keeps its side while its anchor moves. Only when another side would show more of it does it change, and
then it travels there, its arrow drawing in and growing out again. Content of a new size takes the popover with it on
the same spring. With Reduce Motion it stands there at once.

If a side hasn't the room, the popover is squeezed into it, so let tall content
scroll. With `canOverlapAnchor` it keeps its size and slides over the anchor.

## Point at something else

The other two anchors are for what has no context of its own: `GlassAnchor.rect` takes a rectangle of
the window, such as a word in a text, and `GlassAnchor.source` a `MotionSource` that some other widget
holds. `GlassAnchor.context` also takes a `rect` inside the widget, for one bar of a chart.

```dart
GlassAnchor.rect(wordOnPage)
```

An anchor that leaves the page while the popover is up keeps its last place.

## Keep the page in use

By default the page waits: a tap beside the popover closes it and does nothing else. With `modal: false`
the page stays live: touches beside the popover go to it and leave the popover up. Android's back and a
scroll of the list around the button still close it, and so does Escape until the focus moves to the page,
as a tap into a field there moves it. On a phone this needs
`GlassPopoverAdaptation.none` too, since the sheet covers the page.

*Recording: A glass pin on a dune photo is dragged across the window and back. The bubble that points at it follows and counts the distance.*

`isDismissible: false` keeps a modal popover up against a tap beside it, Escape and a scroll.
Android's back and your code still close it. `onDismissAttempt` runs for a tap beside it that was refused,
and when a `PopScope` in the content refuses to let it go.

## Make it yours

To change one popover, pass a `GlassPopoverStyle` as its `style`. For every popover of an app, put it in
`GlassThemeData.styles`. What you leave out comes from the theme's popover style, then from iOS.

`backgroundColor` tints the glass, so give it some transparency. On a phone the same color is the solid
background of the sheet, and the page shows through what is transparent. Ask
`GlassPopoverAdaptation.adaptsTo` which of the two it will be and choose the color by that:

```dart
final opens = const GlassPopoverAdaptation().adaptsTo(GlassEnvironment.of(button));
final style = GlassPopoverStyle(
  backgroundColor: opens == GlassPopoverAdaptsTo.popover
      ? const Color(0x6634C759)
      : const Color(0xFFE3F6E8),
);
```

`motion` changes how it comes and goes, with a spring for each way and a
[transition](widgets/page-route#come-in-your-own-way). The tip of the arrow stays the point it grows from
and turns about.

### Draw your own bubble

`backgroundBuilder` draws what stands under the content and its arrow. The popover still finds the side,
moves the arrow, follows the anchor and closes as before:

```dart
showGlassPopover<void>(
  context: button,
  anchor: GlassAnchor.context(button),
  style: GlassPopoverStyle(
    backgroundBuilder: (context, details) => MotionTransition(
      opacity: details.opacity,
      child: CustomPaint(painter: BubblePainter(details.shape.path)),
    ),
  ),
  builder: (context) => const Bookmarks(),
)
```

`PopoverShape.path` is the outline of the content and the arrow in one, in the coordinates of the box
you draw in. Fade what you draw by the details' `opacity`; the content fades by itself. To keep the glass
and add to it, put a `GlassPopoverBackground` in what you return. On a phone, where the popover is a sheet,
the sheet has its own background.

### Run it yourself

`RawGlassPopover` is the layout and the motion alone. It asks `backgroundBuilder` for the same background, and
you show it with a `Presentation` that runs its `PopoverMotion`, as the demo with the raw level does. For
glass, hand `PopoverShape.outline` to a `GlassSurface`. Here the content doesn't fade with the bubble by
itself: wrap it in a `MotionTransition`.

## Accessibility

- **Screen reader.** The popover reads as a dialog with your `semanticLabel`. While it is modal the page is
  out of reach, and the area beside it is a button that says "Dismiss popover".
- **Keys.** Focus moves into the popover, and Tab stays there while it is modal. Escape closes it.
- **Reduce Motion.** It fades where it stands, without growing out of the arrow.
- **Right to left.** The trailing side is the left one, and it is still tried before the leading side.

## Test it

```dart
testWidgets('a tap beside the bookmarks closes them', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: ReaderPage()));
  await tester.tap(find.bySemanticsLabel('Bookmarks'));
  await tester.settleMotion();
  expect(find.byType(Bookmarks), findsOneWidget);

  await tester.dismissGlassPresentation();
  expect(find.byType(Bookmarks), findsNothing);
});
```

`dismissGlassPresentation`, from `apple_liquid_glass_test`, closes the topmost popover, action sheet or
sheet the way a tap beside it does.

## Reference

`glassPopoverRoute` gives the same popover as a route. A route a system restore builds again has no
button to point at yet, so give it a `GlassAnchor.rect` from its arguments.
