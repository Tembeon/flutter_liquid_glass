---
title: Tooltip
words: hint, Tooltip, help tag
names: GlassTooltip, GlassTooltipBuilder, GlassTooltipConfiguration, GlassTooltipDetails, GlassTooltipMetrics, GlassTooltipPanel, GlassTooltipStyle, RawGlassTooltip, RawGlassTooltipBuilder, RawGlassTooltipClaim, RawGlassTooltipDetails, RawGlassTooltipScope
---

# Tooltip

Names what a mouse rests on, with the keys that do the same, and names it for screen readers too.

*Recording: A mouse rests on the pencil of a row of glass buttons and a small glass hint says Pencil P under it. It moves to the scissors, and after half a second the hint there says Cut out C.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/tooltip/_mouse.dart';

class const DrawingTools({super.key}) extends StatefulWidget {
  @override
  State<DrawingTools> createState() => _DrawingToolsState();
}

class _DrawingToolsState() extends State<DrawingTools> {
  static const _tools = [
    (CupertinoIcons.pencil, 'Pencil', 'P'),
    (CupertinoIcons.paintbrush, 'Brush', 'B'),
    (CupertinoIcons.scissors, 'Cut out', 'C'),
    (CupertinoIcons.eyedropper, 'Pick a color', 'I'),
  ];
  var _tool = 0;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 12,
    children: [
      for (final (i, (icon, name, key)) in _tools.indexed)
        GlassTooltip(
          message: name,
          shortcut: Text(key),
          child: GlassButton(
            onPressed: () => setState(() => _tool = i),
            isSelected: i == _tool,
            child: Icon(icon),
          ),
        ),
    ],
  );
}
```

## Use it

Wrap a control in `GlassTooltip` and give it a `message`. That names a button that shows only a
glyph, for the eye and for a screen reader, so the button needs no `semanticLabel` of its own.

`shortcut` follows the message in a quieter color. Write the keys there. The tooltip shows them and
binds nothing, so the shortcut itself is your app's. A [`KeyShortcut`](motion/keyboard#one-shortcut-everywhere)
is written by its `label` as the platform writes it: `shortcut: Text(archive.label)`.

The buttons of a [bar](widgets/bar-items#say-its-name-and-its-keys) take a `tooltip` of their own.

The hint shows half a second after a mouse comes onto the child, whether it rests there or moves on
it. It leaves at once when the mouse leaves or presses, and on Escape. After a press or Escape it waits
until the mouse has gone and come back. A finger never shows it. Don't put anything into a tooltip that somebody on a
phone needs to know.

The hint stands on the nearest `Overlay`, which every navigator brings. Above the navigator there is
none, so a tooltip on a toast throws the moment it would show.

## Name the parts of a drawing

A chart is one widget with many things in it. `configurationAt` gets the mouse's position in the
child and answers with a `GlassTooltipConfiguration`: what to say there, and the `rect` to stand
by. Return null where there is nothing to name.

*Recording: A mouse rests on a bar of a rainfall chart and the hint under it says October, 83 mm. It moves to July, and after half a second the hint there says July, 18 mm.*

```dart
static Rect _barOf(int month) {
  const slot = 26.0;
  final height = _size.height * _rain[month] / 100;
  return Rect.fromLTWH(
    month * slot + 3,
    _size.height - height,
    slot - 6,
    height,
  );
}

@override
Widget build(BuildContext context) => GlassTooltip(
  message: 'Rain by month',
  configurationAt: (position) {
    final month = position.dx ~/ 26;
    final bar = _barOf(month);
    if (position.dy < bar.top) return null;
    return GlassTooltipConfiguration(
      '${_months[month]}, ${_rain[month]} mm',
      rect: bar,
    );
  },
  child: const CustomPaint(size: _size, painter: _Chart(_barOf)),
);
```

The whole demo: [`tooltip/regions.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tooltip/regions.dart).

Moving to another region hides the hint and starts the wait again. Two answers are the same region
when their `message` and `rect` are equal, so return the rect of the bar and not one around the mouse:
a rect that follows the mouse starts the wait over with every move. The position and the rect always
count from the left, in right to left languages as well.

A rebuild of the tooltip asks `configurationAt` again where the mouse rests, so a hint over a live
chart keeps up with its numbers. A region that slides under a mouse that doesn't move, with no
rebuild, shows nothing until it does.

Screen readers read `message` for the whole child and none of the regions. If they matter, give each
one a `Semantics` node of its own.

## Turn it off

`enabled: false` shows no hint and still names the child for screen readers. Use it where the label
is already on the screen, such as a sidebar that is open and has titles beside its glyphs:

```dart
GlassTooltip(
  message: 'Archive',
  enabled: isCollapsed,
  child: archiveButton,
)
```

## Change its look

*Recording: A mouse rests on a glass button with a red microphone. The hint under it is dark blue with white text: Record a voice note, and Cmd R in pink.*

```dart
@override
Widget build(BuildContext context) => GlassTooltip(
  message: 'Record a voice note',
  shortcut: const Text('Cmd R'),
  style: const GlassTooltipStyle(
    backgroundColor: Color(0xF21B2440),
    textStyle: TextStyle(
      color: Color(0xFFFFFFFF),
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
    shortcutColor: Color(0xFFFFA7A0),
    waitDuration: Duration(milliseconds: 250),
    metrics: GlassTooltipMetrics(
      cornerRadius: 14,
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      gap: 10,
    ),
  ),
  child: GlassButton(
    onPressed: () {},
    child: Icon(
      CupertinoIcons.mic,
      color: GlassColors.systemRed.resolveFrom(context),
    ),
  ),
);
```

The whole demo: [`tooltip/style.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tooltip/style.dart).

`GlassTooltipStyle` belongs in the theme more often than on one tooltip, so that every hint of an app
looks and waits the same.

Parameters of `GlassTooltipStyle`:

- `backgroundColor`: `Color?`. The tint of the panel's glass, or null for untinted glass, the default.
- `textStyle`: `TextStyle?`. The panel's text, the message and the shortcut, over the theme's footnote style, 13 points regular; its color is the message's.
- `shortcutColor`: `Color?`. The shortcut; the secondary label of `GlassTheme.colorsOf` by default.
- `waitDuration`: `Duration?`. How long a mouse is over the child, moving or still, before the hint shows, half a second by default.
- `metrics`: `GlassTooltipMetrics?`. The geometry of the panel and of its place; null leaves it to the theme, then the defaults of `GlassTooltipMetrics`.
- `builder`: `GlassTooltipBuilder?`. Builds the panel in place of the default glass panel (`GlassTooltipPanel`), or null for the default.

Fields of `GlassTooltipMetrics`:

- `cornerRadius`: `double`. The radius of the panel's corners, 10 by default.
- `padding`: `EdgeInsetsGeometry`. The space around the panel's text, 10 across and 6 down by default.
- `shortcutGap`: `double`. The space between the message and the shortcut, 12 by default.
- `maxWidth`: `double`. The widest the panel grows, 320 by default.
- `gap`: `double`. The space between the child and the panel, 6 by default.
- `margin`: `double`. The least space between the panel and the edges of the safe area, 8 by default.

## Make it yours

`GlassTooltipStyle.builder` draws the whole panel. The tooltip keeps the wait, the place and the
name for screen readers, and your panel lets the mouse through as the glass one does.

As iOS draws it:

```dart
class const DrawingTools({super.key}) extends StatefulWidget {
  @override
  State<DrawingTools> createState() => _DrawingToolsState();
}

class _DrawingToolsState() extends State<DrawingTools> {
  static const _tools = [
    (CupertinoIcons.pencil, 'Pencil', 'P'),
    (CupertinoIcons.paintbrush, 'Brush', 'B'),
    (CupertinoIcons.scissors, 'Cut out', 'C'),
    (CupertinoIcons.eyedropper, 'Pick a color', 'I'),
  ];
  var _tool = 0;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 12,
    children: [
      for (final (i, (icon, name, key)) in _tools.indexed)
        GlassTooltip(
          message: name,
          shortcut: Text(key),
          child: GlassButton(
            onPressed: () => setState(() => _tool = i),
            isSelected: i == _tool,
            child: Icon(icon),
          ),
        ),
    ],
  );
}
```

Style:

```dart
@override
Widget build(BuildContext context) => GlassTooltip(
  message: 'Record a voice note',
  shortcut: const Text('Cmd R'),
  style: const GlassTooltipStyle(
    backgroundColor: Color(0xF21B2440),
    textStyle: TextStyle(
      color: Color(0xFFFFFFFF),
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
    shortcutColor: Color(0xFFFFA7A0),
    waitDuration: Duration(milliseconds: 250),
    metrics: GlassTooltipMetrics(
      cornerRadius: 14,
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      gap: 10,
    ),
  ),
  child: GlassButton(
    onPressed: () {},
    child: Icon(
      CupertinoIcons.mic,
      color: GlassColors.systemRed.resolveFrom(context),
    ),
  ),
);
```

Your parts:

```dart
/// A tooltip that shows its shortcut as the key to press.
class const KeycapHint({
  required final GlassTooltipDetails details,
  super.key,
}) extends StatelessWidget {
  static const _ink = Color(0xFF26221C);

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Bubble(const Color(0xFFFFD84D), tail: details.anchor),
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 9, 9),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 10,
        children: [
          Text(
            details.message,
            style: const TextStyle(
              color: _ink,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (details.shortcut case final key?)
            DecoratedBox(
              decoration: const BoxDecoration(
                color: Color(0xFFFFFBEF),
                borderRadius: BorderRadius.all(Radius.circular(6)),
                boxShadow: [BoxShadow(color: _ink, offset: Offset(0, 3))],
                border: Border.fromBorderSide(
                  BorderSide(color: _ink, width: 1.5),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                child: DefaultTextStyle.merge(
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                  child: key,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
```

Raw:

```dart
static GlassTooltipConfiguration? _ticketAt(Offset position) {
  final row = position.dy ~/ _step;
  final seat = position.dx ~/ _step;
  final place = _seatOf(row, seat);
  if (!place.contains(position)) return null;
  return GlassTooltipConfiguration(
    'Row ${_rows[row]}, seat ${seat + 1}',
    rect: place,
    shortcut: Text(row < 2 ? '24.00' : '16.00'),
  );
}

@override
Widget build(BuildContext context) => RawGlassTooltip(
  message: 'Plan of the hall',
  configurationAt: _ticketAt,
  waitDuration: const Duration(milliseconds: 200),
  gap: 12,
  margin: 16,
  builder: (context, details) => Ticket(
    seat: details.anchor,
    title: details.message,
    price: details.shortcut!,
  ),
  child: const CustomPaint(
    size: Size(_seats * _step, 4 * _step),
    painter: _Hall(),
  ),
);
```

The builder gets a `GlassTooltipDetails`:

Fields of `GlassTooltipDetails`:

- `metrics`: `GlassTooltipMetrics`. The tooltip's geometry: the tooltip places the panel by its `GlassTooltipMetrics.gap`, `GlassTooltipMetrics.margin` and `GlassTooltipMetrics.maxWidth`, and the panel draws by the rest.
- `style`: `GlassTooltipStyle`. The look the tooltip draws with: its own style over the theme's and the defaults.

The stock panel is `GlassTooltipPanel`. Keep it and put something around it, such as a picture of what
the button does. It takes the colors and the text of the tooltip it stands in, so one builder in the
theme serves tooltips of several looks:

```dart
GlassTooltipStyle(
  builder: (context, details) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      ToolPreview(details.message),
      GlassTooltipPanel(details: details),
    ],
  ),
)
```

Without it you draw the whole panel. Of the metrics, `gap`, `margin` and `maxWidth` still place it.
`cornerRadius`, `padding` and `shortcutGap` are yours to read or to ignore, and so are the colors and
the text style in `details.style`.

The panel stands below its child, or above it where the room below runs out, and slides inward at a
side edge of the window. `anchor` says where the child is in the panel's own box, so a tail points at
it in all of these cases. The tooltip doesn't build the panel again while the child scrolls: a
`CustomPainter` listens to `anchor` through `inFrame`, as the yellow bubble does.

[`tooltip/parts.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tooltip/parts.dart)

```dart
// It listens to where the button is, and draws its tail toward it.
class _Bubble(final Color color, {required final ValueListenable<Rect> tail})
    extends CustomPainter {
  this : super(repaint: tail.inFrame);

  @override
  void paint(Canvas canvas, Size size) {
    final button = tail.value.center;
    final x = button.dx.clamp(18.0, size.width - 18);
    final (foot, tip, half) = button.dy < 0
        ? (1.0, -7.0, 8)
        : (size.height - 1, size.height + 7, -8);
    final bubble = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(9)),
      )
      ..addPolygon([
        Offset(x - half, foot),
        Offset(x, tip),
        Offset(x + half, foot),
      ], true);
    canvas
      ..drawShadow(bubble, const Color(0xFF000000), 4, false)
      ..drawPath(bubble, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Bubble oldDelegate) =>
      color != oldDelegate.color || tail != oldDelegate.tail;
}
```

### A tooltip of your own

*Recording: The plan of a small hall, two rows of red seats and two of orange. A mouse rests on a seat and a cream paper ticket with punched sides points at it: Row A, seat 3, 24.00. At the last seat and at the first the ticket stays inside the window, and its point stays on the seat.*

```dart
static GlassTooltipConfiguration? _ticketAt(Offset position) {
  final row = position.dy ~/ _step;
  final seat = position.dx ~/ _step;
  final place = _seatOf(row, seat);
  if (!place.contains(position)) return null;
  return GlassTooltipConfiguration(
    'Row ${_rows[row]}, seat ${seat + 1}',
    rect: place,
    shortcut: Text(row < 2 ? '24.00' : '16.00'),
  );
}

@override
Widget build(BuildContext context) => RawGlassTooltip(
  message: 'Plan of the hall',
  configurationAt: _ticketAt,
  waitDuration: const Duration(milliseconds: 200),
  gap: 12,
  margin: 16,
  builder: (context, details) => Ticket(
    seat: details.anchor,
    title: details.message,
    price: details.shortcut!,
  ),
  child: const CustomPaint(
    size: Size(_seats * _step, 4 * _step),
    painter: _Hall(),
  ),
);
```

The whole demo: [`tooltip/raw.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/tooltip/raw.dart).

`RawGlassTooltip` is the tooltip without its look. It waits, stands by its child or a region of it, and
leaves when it should. `GlassTooltip` is this core with the glass panel on it. Import it from
`package:apple_liquid_glass/raw.dart`.

It takes the wait and the sizes as arguments, and there is no theme behind them: `gap` and `margin` are 0
until you set them. `message` may be null for a child that says itself what its parts are; the hints
then come from `configurationAt` alone. The panel gets the text style of the place where the child
stands.

### Write another tooltip

If you want a hint that behaves in a different way, one that a tap opens say, you can still name
controls the way this one does. A glass button makes a semantics node of its own, so a label on a widget around it lands on a
node that nobody visits. `RawGlassTooltipScope` hands the message down, and the control under it puts it
on its own node:

```dart
class Hint extends StatefulWidget {
  const Hint({required this.message, required this.child, super.key});

  final String message;
  final Widget child;

  @override
  State<Hint> createState() => _HintState();
}

class _HintState extends State<Hint> {
  final _claims = ValueNotifier(0);

  @override
  void dispose() {
    _claims.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _claims,
    builder: (context, claims, child) =>
        Semantics(tooltip: claims == 0 ? widget.message : null, child: child),
    child: RawGlassTooltipScope(
      message: widget.message,
      claims: _claims,
      child: widget.child,
    ),
  );
}
```

`claims` counts the controls that took the message. While it is above zero your widget says nothing
itself, or the name would be read twice.

`RawGlassButton`, `RawGlassListRow`, `RawGlassSelector`, `RawGlassSwitch`, `RawGlassSlider` and
`GlassMenuAnchor` take the message. A control of yours with its own semantics node does it too, once its state mixes in
`RawGlassTooltipClaim`:

```dart
class _DialState extends State<Dial> with RawGlassTooltipClaim {
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    tooltip: tooltip,
    child: const CustomPaint(size: Size.square(64)),
  );
}
```

## Accessibility

- **Screen reader.** `message` is read as the tooltip of the child, whether the hint shows or not.
  The hint itself is hidden from screen readers.
- **Keys.** The hint takes no focus and adds no stop for Tab. It does not show for keyboard focus.
- **Mouse.** Every click, scroll and drag reaches what lies under the hint, and the child gets each
  touch it would get without a tooltip.
- **Text size.** The text grows with the setting, and wraps at `maxWidth`.

The child gets no layer of its own, so glass beside it is drawn as before.

## Test it

`GlassTester.showGlassTooltip` rests a mouse on a widget, waits as long as the tooltip's style says and returns
the mouse. Move it away to take the hint down:

```dart
testWidgets('the brush names its key', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: Editor()));
  final mouse = await tester.showGlassTooltip(find.byIcon(CupertinoIcons.paintbrush));
  expect(find.text('B'), findsOneWidget);

  await mouse.moveTo(Offset.zero);
  await tester.pump();
  expect(find.text('B'), findsNothing);
});
```

Pass `at` for a point in the child, as `configurationAt` gets it.

## Reference

UIKit calls this `UIToolTipInteraction`, SwiftUI `help(_:)` and Flutter `Tooltip`. The wait, the
sizes and the place are the package's: nothing here is measured on iOS.

Parameters of `GlassTooltip`:

- `message`: `String`, required. What the hint says, and what screen readers read as the tooltip of `child`.
- `child`: `Widget`, required. What the hint names.
- `shortcut`: `Widget?`. What follows the message in the hint, such as the keys of the command, in the style's `GlassTooltipStyle.shortcutColor`, the secondary label by default; null for none. It follows the message of every region `configurationAt` gives without a shortcut of its own.
- `enabled`: `bool`, by default `true`. Whether a resting mouse shows the hint; screen readers read `message` either way.
- `style`: `GlassTooltipStyle?`. The look, over the theme's and the tooltip's defaults.
- `configurationAt`: `GlassTooltipConfiguration? Function(Offset position)?`. The hint for the region of `child` at a mouse's position, in `child`'s own box, or null for no hint there; with no function the hint says `message` for the whole of `child`.

### RawGlassTooltip

Parameters of `RawGlassTooltip`:

- `builder`: `RawGlassTooltipBuilder`, required. Builds the panel: its look, and its size by what it holds.
- `child`: `Widget`, required. What the hint is over.
- `message`: `String?`. What the hint says, and what screen readers read as the tooltip of `child`; null for a child that says itself what its parts are, whose hints come from `configurationAt` alone.
- `shortcut`: `Widget?`. What follows the message in the hint, such as the keys of the command, or null for none. It follows the message of every region `configurationAt` gives without a shortcut of its own.
- `enabled`: `bool`, by default `true`. Whether a resting mouse shows the hint; screen readers read `message` either way.
- `waitDuration`: `Duration`, by default `tooltipWait`. How long a mouse is over `child`, moving or still, before the hint shows.
- `gap`: `double`, by default `0`. The space between `child`, or the region of it, and the panel.
- `margin`: `double`, by default `0`. The least space between the panel and the edges of the safe area.
- `maxWidth`: `double`, by default `double.infinity`. The widest the panel grows.
- `configurationAt`: `GlassTooltipConfiguration? Function(Offset position)?`. The hint for the region of `child` at a mouse's position, in `child`'s own box, or null for no hint there; with no function the hint says `message` for the whole of `child`.

- GlassTooltip: A hint that names `child` while a mouse is over it.
- GlassTooltipBuilder: Builds the panel of a `GlassTooltip` from `GlassTooltipDetails`.
- GlassTooltipConfiguration: What a tooltip shows over one region of its child: a message and the rect the hint stands by.
- GlassTooltipDetails: What a `GlassTooltip` gives the builder of its panel: what the tooltip's core gives (`RawGlassTooltipDetails`) and its look.
- GlassTooltipMetrics: The geometry of a `GlassTooltip`: its panel and where the panel stands.
- GlassTooltipPanel: A glass tooltip's panel, the default look and a part a `GlassTooltipStyle.builder` may keep: the message and the shortcut in a row on a small panel of glass.
- GlassTooltipStyle: The look of a `GlassTooltip`; a null field leaves it to the theme's style, then the default.
- RawGlassTooltip: A hint over `child` with the behavior of a tooltip and no look of its own: `builder` draws the panel.
- RawGlassTooltipBuilder: Builds the panel of a `RawGlassTooltip` from `RawGlassTooltipDetails`.
- RawGlassTooltipClaim: Takes the message of the `RawGlassTooltipScope` around a control as its own, counted while it stands there.
- RawGlassTooltipDetails: What a `RawGlassTooltip` gives the builder of its panel.
- RawGlassTooltipScope: The message a tooltip names its child with, for a control under it that reads it as its own tooltip: a glass button's semantics node is its own, and a tooltip around it would name a node the screen reader passes by.
