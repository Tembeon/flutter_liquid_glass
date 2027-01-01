---
title: Popover
words: bubble, coach mark
names: GlassAnchor, GlassPopoverAdaptation, GlassPopoverAdaptsTo, GlassPopoverArrowDirection, GlassPopoverBackground, GlassPopoverBackgroundBuilder, GlassPopoverDetails, GlassPopoverStyle, RawGlassPopover, glassPopoverRoute, showGlassPopover
---

# Popover

A bubble of glass that points at what it is about. Reach for it to show details or a few controls beside a button, without leaving the page.

*Recording: A tap on a round glass pin over a city photo grows a glass bubble out of it, with a cinema's name, tonight's show and a Book a seat button, which closes it.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const CinemaPin({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Align(
    alignment: const Alignment(-0.1, 0.72),
    child: Builder(
      builder: (pin) => GlassButton(
        semanticLabel: 'Old cinema',
        onPressed: () => showGlassPopover<void>(
          context: pin,
          anchor: GlassAnchor.context(pin),
          builder: (context) => const Cinema(),
        ),
        child: const Icon(CupertinoIcons.film),
      ),
    ),
  );
}

class const Cinema({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 290,
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const GlassDefaultTextStyle(
            role: GlassTextRole.headline,
            child: Text('Old cinema'),
          ),
          const SizedBox(height: 6),
          const Text('Two halls and a bar. Tonight at 20:15, 34 seats left.'),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: GlassButton.prominent(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Book a seat'),
            ),
          ),
        ],
      ),
    ),
  );
}
```

## Use it

`showGlassPopover` needs a `builder` for the content and an `anchor` to point at.
`GlassAnchor.context` takes the context of the button itself, so wrap the button in a `Builder`, as the
demo does. The arrow then follows the button when the layout moves it, as when the window changes size.
Call it from a tap or later: the button has to be laid out already.

The popover grows out of the tip of its arrow and goes back into it. `Navigator.pop` closes it with a
result, which the returned future completes with. A tap beside it, Escape, Android's back, or a scroll
of the page close it with null. A finger that drags the page beside it does both at once: the popover goes
as the page begins to scroll, and the page scrolls on.

The popover goes on the app's outermost navigator. Its glass comes from a `GlassScope`
[above that navigator](guide/scope#put-it-above-the-navigator); with none there it draws flat.

## Decide what a phone shows

A popover has little room on an upright phone, so there the same call opens a full-height sheet. Pass
`GlassPopoverAdaptation.none` for a popover on every screen. This is one button in a wide window:

*Recording: In a wide window a tap on a bookmark button at the top right opens a glass popover under it with a list of bookmarks. A tap on one closes it.*

```dart
Widget build(BuildContext context) => Align(
  alignment: const Alignment(0.86, -0.86),
  child: Builder(
    builder: (button) => GlassButton(
      semanticLabel: 'Bookmarks',
      onPressed: () => showGlassPopover<void>(
        context: button,
        anchor: GlassAnchor.context(button),
        builder: (context) => const Bookmarks(),
      ),
      child: const Icon(CupertinoIcons.bookmark),
    ),
  ),
);
```

The whole demo: [`popover/adapts.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/popover/adapts.dart).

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

Values of `GlassPopoverArrowDirection`:

- `down`: The popover sits above its source; the arrow points down.
- `up`: The popover sits below its source; the arrow points up.
- `left`: The popover sits to the right of its source; the arrow points left.
- `right`: The popover sits to the left of its source; the arrow points right.

An open popover goes along with an anchor that moves, such as a button in a page that scrolls. Above a button that nears
the top it is squeezed until 87 points of it are left, then stands below the button, and leaves the screen with it.
Scroll back, and it goes above again once it fits there whole.

Content of a new size takes the popover with it on a spring, to another side if that shows more of it, its arrow drawing
in and growing out again. With Reduce Motion it stands there at once.

If a side hasn't the room, the popover is squeezed into it, so let tall content
scroll. With `canOverlapAnchor` it keeps its size and slides over the anchor.

## Point at something else

The other anchors are for what has no context of its own: `GlassAnchor.rect` takes a rectangle of
the window, `GlassAnchor.source` a `MotionSource` that some other widget holds, and `GlassAnchor.text` a
range of a text field, or its caret. `GlassAnchor.context` also takes a `rect` inside the widget, for one bar of a chart.

```dart
GlassAnchor.rect(wordOnPage)
```

A button of a navigation bar or a toolbar is such a place: the bar draws it, and its `onPressed` gets no
context. Give the item a `MotionSource` as its `zoomSource`, and the popover the same one through
`GlassAnchor.source`.

An anchor that leaves the page while the popover is up keeps its last place.

A row that scrolls out of a lazy list hasn't left: the list keeps it while the popover is up, as it keeps one whose
text field has the focus, and the popover goes off the screen with the row and comes back with it. A list with
`addAutomaticKeepAlives: false` lets the row go, and the popover stays where it was last.

## Keep the page in use

By default the page waits: a tap beside the popover closes it and does nothing else. With `modal: false`
the page stays live: touches beside the popover go to it, and the popover stays up while the page scrolls.
Android's back still closes it, and so does Escape until the focus moves to the page,
as a tap into a field there moves it. On a phone this needs
`GlassPopoverAdaptation.none` too, since the sheet covers the page.

*Recording: A glass pin on a dune photo is dragged across the window and back. The bubble that points at it follows and counts the distance.*

```dart
void _showDistance(BuildContext pin) => showGlassPopover<void>(
  context: pin,
  anchor: GlassAnchor.context(pin),
  modal: false,
  builder: (context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
    child: ValueListenableBuilder(
      valueListenable: _camp,
      builder: (context, camp, _) => Text(
        '${(camp.distance / 90).toStringAsFixed(1)} km from the well',
      ),
    ),
  ),
);
```

The whole demo: [`popover/live.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/popover/live.dart).

`isDismissible: false` keeps a modal popover up against a tap beside it, Escape and a scroll.
Android's back and your code still close it. `onDismissAttempt` runs for a tap beside it that was refused,
and when a `PopScope` in the content refuses to let it go.

## Let people type on

Names after an at sign and commands after a slash show while somebody types. Such a popover points at the
text, holds no page and leaves the focus where it is:

```dart
PresentationRoute<void> showNames(BuildContext context, TextRange mention) {
  final names = glassPopoverRoute<void>(
    context: context,
    anchor: GlassAnchor.text(noteFocus, range: mention),
    adaptation: GlassPopoverAdaptation.none,
    modal: false,
    takesFocus: false,
    isDismissible: false,
    builder: (context) => const People(),
  );
  showPresentation(context, names).ignore();
  return names;
}
```

- `GlassAnchor.text` takes the focus node you gave the field. With the `range` of the word that opened it
  the popover stands still while the word grows; without one it follows the caret.
- `takesFocus: false` keeps the keyboard up and the keys in the text, Escape too. A tap in the popover leaves
  the text its focus.
- It stays up when the page scrolls to the caret. You close it when the word ends or no name fits:
  `names.dismiss(DismissTrigger.programmatic)`. `isDismissible: false` leaves that to you alone.
- Between the word and the keyboard there is little room: let the content scroll.
- The arrow keys and Return belong to the text as well. Take them in a `Focus` around the field while the popover
  shows, as the [note editor](gallery/note-editor) does.

`showPresentation` and `DismissTrigger` come from `package:apple_liquid_glass/motion.dart`.

## Make it yours

As iOS draws it:

```dart
Widget build(BuildContext context) => Align(
  alignment: const Alignment(-0.1, 0.72),
  child: Builder(
    builder: (pin) => GlassButton(
      semanticLabel: 'Old cinema',
      onPressed: () => showGlassPopover<void>(
        context: pin,
        anchor: GlassAnchor.context(pin),
        builder: (context) => const Cinema(),
      ),
      child: const Icon(CupertinoIcons.film),
    ),
  ),
);
```

Style:

```dart
void _show(BuildContext leaf) => showGlassPopover<void>(
  context: leaf,
  anchor: GlassAnchor.context(leaf),
  adaptation: GlassPopoverAdaptation.none,
  style: const GlassPopoverStyle(
    backgroundColor: Color(0x662FA866),
    textStyle: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
  ),
  builder: (context) => const SizedBox(
    width: 240,
    child: Padding(
      padding: EdgeInsets.all(20),
      child: Text('This fern likes morning light and damp soil.'),
    ),
  ),
);
```

Raw:

```dart
PresentationRoute<void> _speechRoute(GlassAnchor anchor) => PresentationRoute(
  presentation: Presentation<void, PopoverMotion>(
    motion: (environment) => PopoverMotion(clock: environment.clock),
    builder: (context, motion) => RawGlassPopover(
      anchor: anchor,
      motion: motion,
      backgroundBuilder: (context, details) => MotionTransition(
        opacity: details.opacity,
        child: CustomPaint(painter: _Speech(details.shape)),
      ),
      child: MotionTransition(
        opacity: motion.select((motion) => motion.opacity),
        child: const Speech('Pieces of eight, please.'),
      ),
    ),
  ),
);

class const _Speech(final PopoverShape shape) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => canvas
    ..drawPath(shape.path, Paint()..color = const Color(0xFFFFE066))
    ..drawPath(
      shape.path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0xFF20201C),
    );

  @override
  bool shouldRepaint(_Speech oldDelegate) => shape != oldDelegate.shape;
}
```

To change one popover, pass a `GlassPopoverStyle` as its `style`. For every popover of an app, put it in
`GlassThemeData.styles`. What you leave out comes from the theme's popover style, then from iOS.

Fields of `GlassPopoverStyle`:

- `textStyle`: `TextStyle?`. The default text of the content, over 17 points in label.
- `backgroundColor`: `Color?`. The tint of the popover's glass, or null for untinted glass (`popoverPresentationController.backgroundColor`); on a phone, where the popover presents as a sheet, the sheet's background.
- `dimmingColor`: `Color?`. What the popover dims the page with at its full strength, alpha included; null for nothing, as iOS's, whatever the theme's `GlassColorScheme.dimming`.
- `motion`: `GlassPresentationMotionStyle?`. How the popover comes and goes in place of growing out of its arrow's tip and shrinking back into it; null for that.
- `margin`: `EdgeInsetsGeometry?`. How much further in from the screen's sides the popover keeps, past the 10 points it always keeps and the safe area, as UIKit's `popoverLayoutMargins` does; none by default.
- `backgroundBuilder`: `GlassPopoverBackgroundBuilder?`. Builds what stands under the content and its arrow in place of `GlassPopoverBackground`, which it may keep, such as a speech bubble of the app's own drawn along the details' shape.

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

The cards of a [list](widgets/list) are solid in a popover, as on a page. Put a
[`GlassMaterialScope`](glass/content#fill-a-cell-without-covering-the-glass) around the content and they let the glass
through. The sheet of a phone does that by itself, so add it only for the popover:

```dart
final opens = const GlassPopoverAdaptation().adaptsTo(GlassEnvironment.of(button));
showGlassPopover<void>(
  context: button,
  anchor: GlassAnchor.context(button),
  builder: (context) => opens == GlassPopoverAdaptsTo.popover
      ? const GlassMaterialScope(
          glass: AlwaysStoppedAnimation(1),
          child: Bookmarks(),
        )
      : const Bookmarks(),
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

Fields of `GlassPopoverDetails`:

- `shape`: `PopoverShape`. The outline of the popover's content and arrow as one body, in the glass's box, which is the shape's `PopoverShape.bounds` in size.
- `opacity`: `MotionSelection<double>`. How present the popover is: 0 before it shows and once it has gone.

`PopoverShape.path` is the outline of the content and the arrow in one, in the coordinates of the box
you draw in. Fade what you draw by the details' `opacity`; the content fades by itself. To keep the glass
and add to it, put a `GlassPopoverBackground` in what you return. On a phone, where the popover is a sheet,
the sheet has its own background.

### Run it yourself

`RawGlassPopover` is the layout and the motion alone. It asks `backgroundBuilder` for the same background, and
you show it with a `Presentation` that runs its `PopoverMotion`, as the demo with the raw level does. For
glass, hand `PopoverShape.outline` to a `GlassSurface`. Here the content doesn't fade with the bubble by
itself: wrap it in a `MotionTransition`.

Parameters of `RawGlassPopover`:

- `anchor`: `GlassAnchor`, required. Where the popover points.
- `motion`: `PopoverMotion`, required. The popover's motion: its scale about the arrow's tip and its opacity.
- `backgroundBuilder`: `GlassPopoverBackgroundBuilder`, required. Builds the popover's glass.
- `child`: `Widget`, required. The popover's content.
- `permittedArrowDirections`: `Set<GlassPopoverArrowDirection>`, by default `GlassPopoverArrowDirection.any`. The sides of the anchor the popover may sit on, as the arrow points from them.
- `canOverlapAnchor`: `bool`, by default `false`. Whether a popover no side holds keeps its size over the anchor rather than being squeezed beside or below it (UIKit `canOverlapSourceViewRect`).
- `maxWidth`: `double?`. The widest the content may be, or null for the popover's box less the safe area, at least 10 points a side, and `margin`.
- `defaultContentSize`: `Size?`, by default `PopoverMotion.defaultContentSize`. The size of the content along a side where it takes all the room it is offered, however much, or null to lay it out within the room alone.
- `margin`: `EdgeInsets`, by default `EdgeInsets.zero`. How much further in from the box's sides the popover keeps, past the 10 points it always keeps or the larger safe area, and the keyboard (UIKit `popoverLayoutMargins`).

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

Parameters of `showGlassPopover`:

- `context`: `BuildContext`, required. The size class is the one at `context`, the presenter's, as UIKit adapts a popover by its presenter's traits: shown from a split view's column narrower than `GlassEnvironment.regularWidthFrom`, or from a form sheet, whose content is compact across, the popover adapts too.
- `builder`: `WidgetBuilder`, required. Shows `builder`'s content in an iOS 27 popover next to its source and completes with the result it is closed with.
- `anchor`: `GlassAnchor`, required. It points at `anchor` and follows it in the frame it moves, as the anchor's widget reflows or slides with a page; an anchor whose widget leaves keeps the popover where it pointed.
- `adaptation`: `GlassPopoverAdaptation`, by default `const GlassPopoverAdaptation()`. Where the window is compact, `adaptation` decides per axis what the popover presents as (`GlassPopoverAdaptation`): by default a sheet at its large detent where the window is compact across (`GlassEnvironment.horizontalSizeClass`: a phone in portrait, a narrow window on a tablet), as UIKit adapts one in a horizontally compact environment, and the popover where it is compact only in height (the Plus and Pro Max in landscape).
- `permittedArrowDirections`: `Set<GlassPopoverArrowDirection>`, by default `GlassPopoverArrowDirection.any`. `permittedArrowDirections` limits it to the sides whose arrow points one of these ways.
- `canOverlapAnchor`: `bool`, by default `false`. It goes to the side that keeps most of it, and where that is too small is squeezed into the room beside or below the source, or with `canOverlapAnchor` keeps its size and covers the source (UIKit `canOverlapSourceViewRect`, false by default.
- `style`: `GlassPopoverStyle?`. `style` sets the text of the content, the tint of the glass and the margin over the theme's, and takes a builder for another background (`GlassPopoverStyle`).
- `semanticLabel`: `String?`. Screen readers hear a dialog, named by `semanticLabel` when given, and find the dimming as `GlassLocalizations.popoverDismissLabel`.
- `modal`: `bool`, by default `true`. With `modal` false the page below stays live, as UIKit's `passthroughViews` let it be: touches outside reach the page and leave the popover up, as a scroll of the page does.
- `takesFocus`: `bool`, by default `true`. With `takesFocus` false beside it the focus stays where it is, so the user types on while the popover shows: names to complete, at a `GlassAnchor.text`.
- `isDismissible`: `bool`, by default `true`. With `isDismissible` false only Back and `Navigator.pop` close it, as UIKit's `isModalInPresentation` keeps it up: a tap outside leaves it up and calls `onDismissAttempt`, as `presentationControllerDidAttemptToDismiss` is called, and neither Escape, a screen reader's dismiss nor a scroll is offered.
- `onDismissAttempt`: `VoidCallback?`. With `isDismissible` false only Back and `Navigator.pop` close it, as UIKit's `isModalInPresentation` keeps it up: a tap outside leaves it up and calls `onDismissAttempt`, as `presentationControllerDidAttemptToDismiss` is called, and neither Escape, a screen reader's dismiss nor a scroll is offered. A `PopScope` in it that vetoes calls `onDismissAttempt` too.
- `onDismissed`: `VoidCallback?`. `onDismissed` runs once the popover has gone, however it closed, as the completion of UIKit's dismissal does.
- `routeSettings`: `RouteSettings?`. `routeSettings` names the route, the sheet's too, as `showDialog`'s does.
- `level`: `PresentationLevel`, by default `PresentationLevel.window`. With `level` at its default the sheet covers the whole app, bars and tabs included.

`glassPopoverRoute` gives the same popover as a route. A route a system restore builds again has no
button to point at yet, so give it a `GlassAnchor.rect` from its arguments.

- GlassAnchor: Where an anchored presentation, such as a popover, points: a widget, a rect on the screen, a source a control shows, or the text of a field.
- GlassPopoverAdaptation: How a popover adapts where its presenter's window is compact, per axis.
- GlassPopoverAdaptsTo: What a popover presents as where its presenter's window is compact.
- GlassPopoverArrowDirection: The edge of a popover that points at its source.
- GlassPopoverBackground: A glass popover's background, the default one and a part a `GlassPopoverStyle.backgroundBuilder` may keep: glass in the outline of the content and its arrow, tinted `color`.
- GlassPopoverBackgroundBuilder: Builds a popover's glass from `GlassPopoverDetails`.
- GlassPopoverDetails: What a `RawGlassPopover` gives the builder of its glass.
- GlassPopoverStyle: The look of popovers; a null field leaves it to the theme's style, then the default.
- RawGlassPopover: The core of an iOS 27 popover: lays out `child` next to its `anchor` as UIKit places a popover, joins an arrow to it, and draws the glass `backgroundBuilder` builds under it, both growing out of the arrow's tip as `motion` runs.
- glassPopoverRoute: The route `showGlassPopover` pushes, for a navigator that restores it: build it in the static builder `Navigator.restorablePush` takes, and the popover comes back after the app is restarted.
- showGlassPopover: Shows `builder`'s content in an iOS 27 popover next to its source and completes with the result it is closed with.
