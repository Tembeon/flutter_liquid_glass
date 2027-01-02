---
title: Toast
words: SnackBar, ScaffoldMessenger, notification, undo
names: GlassToast, GlassToastAction, GlassToastBackground, GlassToastBuilder, GlassToastContent, GlassToastDetails, GlassToastEntry, GlassToastMetrics, GlassToastStyle, GlassToaster, RawGlassToastAction, RawGlassToaster, showGlassToast
---

# Toast

A short notice that drops in at the top, says one thing, offers one action and leaves on its own.

*Recording: A photo fills the screen. A tap on the trash button moves on to the next one and a glass toast drops in at the top: Photo deleted, with Undo. Undo brings the photo back and the toast leaves.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const PhotoViewer({super.key}) extends StatefulWidget {
  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState() extends State<PhotoViewer> {
  final _photos = [Photo.coast, Photo.bloom, Photo.dunes, Photo.alpine];

  void _delete() {
    final photo = _photos.first;
    setState(() => _photos.remove(photo));
    showGlassToast(
      context: context,
      toast: GlassToast(
        icon: const Icon(CupertinoIcons.trash),
        title: const Text('Photo deleted'),
        action: GlassToastAction(
          onPressed: () => setState(() => _photos.insert(0, photo)),
          child: const Text('Undo'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        child: SizedBox.expand(
          key: ValueKey(_photos.first),
          child: Image(image: _photos.first.image, fit: BoxFit.cover),
        ),
      ),
      Align(
        alignment: const Alignment(0, 0.9),
        child: GlassButton(
          onPressed: _photos.length > 1 ? _delete : null,
          semanticLabel: 'Delete photo',
          child: const Icon(CupertinoIcons.trash),
        ),
      ),
    ],
  );
}
```

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

## Use it

Toasts show on a `GlassToaster`, and a `GlassApp` has one. In another app put one above the navigator
and under the `GlassScope`, so that a toast lands over sheets and alerts as well:

```dart {3}
CupertinoApp(
  builder: (context, child) =>
      GlassScope(child: GlassToaster(child: child!)),
  home: const HomePage(),
)
```

From then on `showGlassToast` works from any context under it, and throws where no toaster is above.
`toast` is what it shows, usually a `GlassToast`. The function returns the `GlassToastEntry` that
dismisses it.

- `title` is the one line everybody reads. `subtitle` adds a second, smaller one.
- `icon` stands before the text in the label's color. An icon with a color of its own keeps it. Pass
  a color of `GlassColors` through `resolveFrom(context)`: an `Icon` can't draw it unresolved, and
  asserts in debug.
- `action` stands at the end, or under the text where it would leave the text less than half the room.
  A `GlassToastAction` with an `onPressed` is a plain button that dismisses the toast and then calls
  you. For another look give it a widget of your own: keep it without glass, since a glass button on
  glass looks like a second toast, and dismiss the toast from it with `GlassToastEntry.of(context)`.

The toast belongs to the toaster and not to the page that showed it. A page can show one and pop in
the same tap, and the toast stays.

## Choose how long it stays

A toast leaves after five seconds. Pass a `duration` for another time, or null for a toast that
stays until somebody dismisses it. An upload that failed should wait for the person, and the news
that it worked shouldn't:

*Recording: Upload album is tapped. A toast with an orange mark says Upload stopped, 3 of 12 photos are still on this phone, and offers Try again. After a tap on it a toast with a green mark says 12 photos uploaded and leaves on its own.*

```dart
void _fail(BuildContext context) => showGlassToast(
  context: context,
  duration: null,
  toast: GlassToast(
    icon: Icon(
      CupertinoIcons.exclamationmark_triangle_fill,
      color: GlassColors.systemOrange.resolveFrom(context),
    ),
    title: const Text('Upload stopped'),
    subtitle: const Text('3 of 12 photos are still on this phone'),
    action: GlassToastAction(
      onPressed: () => _finish(context),
      child: const Text('Try again'),
    ),
  ),
);
```

The whole demo: [`toast/stays.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/toast/stays.dart).

The time stops while a mouse rests on the toast or a finger holds it, and starts from the beginning
once the last of them leaves. A swipe up, by a finger or by two on a trackpad, sends a toast away early if it moves the toast
16 points or ends faster than 300 points a second. A shorter drag springs back, and a drag down resists.

Other code takes a toast back through the entry `showGlassToast` returned. `dismiss` is safe to
call twice, or after the toast left by itself, and `isShown` turns false the moment it is dismissed:

```dart
final offline = showGlassToast(
  context: context,
  duration: null,
  toast: const GlassToast(title: Text('No connection')),
);
connection.then((_) => offline.dismiss());
```

You can show a toast from a `build`, and dismiss one from a `build` or a `dispose`. It counts at once
and draws in the next frame.

## Show several

*Recording: Four taps on Next step drop four toasts onto a stack, the newest on top. The fourth pushes the oldest out. Swipes up send the rest away one by one.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const Delivery({super.key}) extends StatefulWidget {
  @override
  State<Delivery> createState() => _DeliveryState();
}

class _DeliveryState() extends State<Delivery> {
  static const _news = [
    (CupertinoIcons.flame, 'In the oven'),
    (CupertinoIcons.bag, 'Packed'),
    (CupertinoIcons.car, 'On its way'),
    (CupertinoIcons.bell, 'At your door'),
  ];
  var _next = 0;

  void _tell() {
    final (icon, title) = _news[_next++ % _news.length];
    showGlassToast(
      context: context,
      toast: GlassToast(icon: Icon(icon), title: Text(title)),
    );
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.bottomCenter,
    child: GlassButton(onPressed: _tell, child: const Text('Next step')),
  );
}
```

New toasts land on top and move the others down. The toaster shows three at most, and a fourth sends
one away: the oldest that would have left on its own. If none of the three would, the oldest goes,
though its `duration` is null. A toast under a finger or the mouse is passed over, so an Undo doesn't
leave as it's pressed.

`GlassToaster.maxShown` changes the number and `alignment` the place. At the bottom of the screen a
toast stands above the keyboard but still leaves upward, so keep it near the top.
[Toasts of your own](#toasts-of-your-own) come and go at any edge.

## Keep the bars in reach

Toasts stand under the navigation bar of the page in sight, so its buttons work while a toast is up.
They move along when a page with another bar comes in, or a sheet with one:

- a navigation bar counts with its row: a large title is content, and a toast lies over it,
- a `GlassSafeAreaBar` under the row counts too,
- at the bottom it is the toolbar, the tab bar and a `GlassKeyboardBar`.

A bar of your own counts when a `GlassPageScaffold`, a `GlassSafeAreaBar` or a `GlassFloatingTabBar`
holds it. The toaster doesn't know of a bar you place another way, such as the `AppBar` of a Material
page: put a `GlassToaster` of its own around the content under that bar, and toasts shown from there
land on it.

## Change its colors and shape

`GlassToastStyle` takes colors, text styles and sizes:

*Recording: A wine red glass toast with cream text: Table for two, 19:30, Trattoria Ida, by the window, and a yellow Change action.*

```dart
static const _style = GlassToastStyle(
  backgroundColor: Color(0xCC7A1F3D),
  foregroundColor: Color(0xFFFFF1E3),
  subtitleColor: Color(0xFFF3B9A6),
  titleTextStyle: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
  metrics: GlassToastMetrics(
    cornerRadius: 16,
    iconSize: 26,
    iconGap: 14,
    verticalInset: 14,
  ),
);

@override
Widget build(BuildContext context) => GlassToast(
  style: _style,
  icon: const Icon(CupertinoIcons.calendar_badge_plus),
  title: const Text('Table for two, 19:30'),
  subtitle: const Text('Trattoria Ida, by the window'),
  action: GlassButton.plain(
    onPressed: () {},
    style: GlassButton.styleFrom(foregroundColor: const Color(0xFFFFD27D)),
    child: const Text('Change'),
  ),
);
```

The whole demo: [`toast/style.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/toast/style.dart).

`backgroundColor` tints the glass, so a color with some transparency keeps the photo behind it
visible. A null field falls through to the theme, then to the default.

Parameters of `GlassToastStyle`:

- `backgroundColor`: `Color?`. The tint of the toast's glass, or null for untinted glass, the default.
- `foregroundColor`: `Color?`. The icon and the title; the label of `GlassTheme.colorsOf` by default. A color in `titleTextStyle` wins over it for the title.
- `subtitleColor`: `Color?`. The subtitle; the secondary label of `GlassTheme.colorsOf` by default. A color in `subtitleTextStyle` wins over it.
- `titleTextStyle`: `TextStyle?`. The title, over the theme's subheadline style, 15 points; semibold by default.
- `subtitleTextStyle`: `TextStyle?`. The subtitle, over the theme's footnote style, 13 points regular.
- `metrics`: `GlassToastMetrics?`. The geometry of the toast's body and, in the theme's style, of the toaster's stack; null leaves it to the theme, then the defaults of `GlassToastMetrics`.
- `builder`: `GlassToastBuilder?`. Draws the whole toast, or null for the default look, a `GlassToastContent` on a `GlassToastBackground`.
- `motion`: `GlassPresentationMotionStyle?`. How toasts come and go, and make room for each other, in place of dropping in from half their height above; null for that.

`cornerRadius` is half the least height of a toast. That makes one line of text a capsule, and a toast
that wraps a rounded card.

Fields of `GlassToastMetrics`:

- `cornerRadius`: `double`. The radius of the body's corners, 22 by default: half the least height of a toast, so a toast of one line is a capsule.
- `iconSize`: `double`. The size of the icon at the default text size, 20 by default; it grows with the text size setting as the title does.
- `iconGap`: `double`. The space between the icon and the text, 10 by default.
- `actionGap`: `double`. The space between the text and the action, 8 by default.
- `leadingInset`: `double`. The space before the text of a toast without an icon, 20 by default.
- `leadingInsetWithIcon`: `double`. The space before the icon, 14 by default.
- `verticalInset`: `double`. The space above and below the text of a toast without an action, 12 by default.
- `actionInset`: `double`. The space above, after and below the content of a toast with an action, 4 by default.
- `trailingInset`: `double`. The space after the text of a toast without an action, 20 by default.
- `margin`: `double`. The space between the safe area's edges, or the bars there, and the stack, 8 by default.
- `gap`: `double`. The space between two toasts of the stack, 8 by default.
- `maxWidth`: `double`. The widest a toast of the stack grows, 400 by default.

Three of these belong to the whole stack: `margin`, `gap` and `maxWidth`. The toaster reads them
from the theme above it, and a single toast's style can't change them. Set them where the toaster is:

```dart
GlassScope(
  theme: const GlassThemeData(
    styles: [
      GlassToastStyle(
        metrics: GlassToastMetrics(margin: 16, gap: 4, maxWidth: 340),
      ),
    ],
  ),
  child: GlassToaster(child: child),
)
```

A toast that changes while it is up is a widget that rebuilds, such as a `ValueListenableBuilder`
around a `GlassToast`. The toast keeps its place and its time.

## Change how they come and go

`GlassToastStyle.motion` belongs to the stack as well. `open` moves a toast in and makes room for it,
`close` takes it away, and the `transition` says where it starts and ends:

```dart
const GlassToastStyle(
  motion: GlassPresentationMotionStyle(
    open: Spring.bouncy,
    transition: ContentTransition.pose(
      insert: MotionPose(offsetFraction: Offset(0, -1.5)),
    ),
  ),
)
```

A swipe up still dismisses a toast, and under Reduce Motion toasts fade in their place.

## Draw your own

`GlassToastStyle.builder` draws every `GlassToast` under its theme. The code that shows them stays as
it is, and so do the place, the motion, the swipe and the time:

*Recording: A strip of pink striped paper tape, torn at both ends and a little askew. On it a dark pin, the words Pinned to the board, Everyone in the studio sees it, and the button Unpin.*

```dart
static final _theme = GlassThemeData(
  styles: [
    GlassToastStyle(
      foregroundColor: const Color(0xFF2B2A33),
      subtitleColor: const Color(0xB32B2A33),
      metrics: const GlassToastMetrics(leadingInsetWithIcon: 22),
      builder: (context, details) => Transform.rotate(
        angle: -0.02,
        child: CustomPaint(
          painter: const Tape(Color(0xFFF7C6D9)),
          child: GlassToastContent(details: details),
        ),
      ),
    ),
  ],
);

@override
Widget build(BuildContext context) => GlassTheme(
  data: _theme,
  child: const GlassToast(
    icon: Icon(CupertinoIcons.pin_fill),
    title: Text('Pinned to the board'),
    subtitle: Text('Everyone in the studio sees it'),
    action: GlassToastAction(onPressed: _unpin, child: Text('Unpin')),
  ),
);
```

The whole demo: [`toast/parts.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/toast/parts.dart).

It gets a `GlassToastDetails`:

Fields of `GlassToastDetails`:

- `title`: `Widget`. What the toast says (`GlassToast.title`).
- `metrics`: `GlassToastMetrics`. The sizes the toast draws with.
- `style`: `GlassToastStyle`. The look the toast draws with: its own style over the theme's and the defaults.
- `icon`: `Widget?`. What stands before the text, or null for nothing (`GlassToast.icon`).
- `subtitle`: `Widget?`. What the toast adds under its title, or null for nothing (`GlassToast.subtitle`).
- `action`: `Widget?`. The toast's action, marked as one, or null for none (`GlassToast.action`).

The stock toast is a `GlassToastContent`, the texts with the icon and the action, on a
`GlassToastBackground`, its glass. The tape keeps the content, which still moves the action under a
long text, and leaves the glass. Both take the look of the toast they are drawn in, so one
builder in the theme serves toasts of several colors. Draw a toast from `title`, `icon`, `subtitle`
and `action` alone, and `action` still keeps it up for a screen reader.

### One toast of your own

`toast` may be any widget. The toaster drops it in, stacks it, times it and lets a finger
swipe it away. Here the ring around the undo arrow runs out with the time left to press it:

*Recording: Send is tapped. A glass toast says Sent to Ida beside a yellow ring with an undo arrow. The ring empties in three seconds and the toast leaves with it.*

```dart
/// A toast of an app's own: the ring around Unsend runs out with the time
/// left to press it.
class const UnsendToast({required final Duration within, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassSurface(
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 6, 6, 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          const GlassDefaultTextStyle(
            role: GlassTextRole.headline,
            child: Text('Sent to Ida'),
          ),
          GlassToastAction(
            child: GlassButton.plain(
              onPressed: GlassToastEntry.of(context).dismiss,
              semanticLabel: 'Unsend',
              child: TweenAnimationBuilder(
                tween: Tween<double>(begin: 1, end: 0),
                duration: within,
                builder: (context, left, _) =>
                    CustomPaint(painter: _Ring(left), size: const Size(34, 34)),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
```

The whole demo: [`toast/countdown.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/toast/countdown.dart).

Three things are yours to do:

- **Mark the action** with a `GlassToastAction` that has no `onPressed`. It keeps the toast on screen
  while a screen reader is in use, and `GlassToast` does it for its own `action`.
  `GlassToastEntry.hasAction` tells whether a toast has one.
- **Dismiss it.** `GlassToastEntry.of(context).dismiss()` sends the toast away from any widget inside
  it, as the ring above does.
- **Keep the time.** The toaster doesn't tell the content how long it has left, so give both the same
  duration. They part when a finger or a mouse holds the toast: the toaster's time stops and starts
  over, and the ring above runs on. The same happens with a screen reader in use, where the toast
  stays. Where the ring has to be exact, pass `duration: null` and call `dismiss` yourself when it is
  empty, unless `MediaQuery.accessibleNavigationOf` says that a screen reader is on.

As iOS draws it:

```dart
void _fail(BuildContext context) => showGlassToast(
  context: context,
  duration: null,
  toast: GlassToast(
    icon: Icon(
      CupertinoIcons.exclamationmark_triangle_fill,
      color: GlassColors.systemOrange.resolveFrom(context),
    ),
    title: const Text('Upload stopped'),
    subtitle: const Text('3 of 12 photos are still on this phone'),
    action: GlassToastAction(
      onPressed: () => _finish(context),
      child: const Text('Try again'),
    ),
  ),
);
```

Style:

```dart
static const _style = GlassToastStyle(
  backgroundColor: Color(0xCC7A1F3D),
  foregroundColor: Color(0xFFFFF1E3),
  subtitleColor: Color(0xFFF3B9A6),
  titleTextStyle: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
  metrics: GlassToastMetrics(
    cornerRadius: 16,
    iconSize: 26,
    iconGap: 14,
    verticalInset: 14,
  ),
);

@override
Widget build(BuildContext context) => GlassToast(
  style: _style,
  icon: const Icon(CupertinoIcons.calendar_badge_plus),
  title: const Text('Table for two, 19:30'),
  subtitle: const Text('Trattoria Ida, by the window'),
  action: GlassButton.plain(
    onPressed: () {},
    style: GlassButton.styleFrom(foregroundColor: const Color(0xFFFFD27D)),
    child: const Text('Change'),
  ),
);
```

Your parts:

```dart
static final _theme = GlassThemeData(
  styles: [
    GlassToastStyle(
      foregroundColor: const Color(0xFF2B2A33),
      subtitleColor: const Color(0xB32B2A33),
      metrics: const GlassToastMetrics(leadingInsetWithIcon: 22),
      builder: (context, details) => Transform.rotate(
        angle: -0.02,
        child: CustomPaint(
          painter: const Tape(Color(0xFFF7C6D9)),
          child: GlassToastContent(details: details),
        ),
      ),
    ),
  ],
);

@override
Widget build(BuildContext context) => GlassTheme(
  data: _theme,
  child: const GlassToast(
    icon: Icon(CupertinoIcons.pin_fill),
    title: Text('Pinned to the board'),
    subtitle: Text('Everyone in the studio sees it'),
    action: GlassToastAction(onPressed: _unpin, child: Text('Unpin')),
  ),
);
```

Raw:

```dart
/// Order slips at the bottom of a kitchen's screen: the next one lands on the
/// pile, and a swipe to the right sends one to the cook.
class const Kitchen({required final Widget child, super.key})
    extends StatelessWidget {
  static Widget _pile(BuildContext context, List<Widget> slips) => Stack(
    alignment: Alignment.bottomCenter,
    children: [
      for (final (place, slip) in slips.indexed.toList().reversed)
        Padding(
          padding: EdgeInsets.only(bottom: 20.0 * place),
          child: slip,
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => RawGlassToaster(
    alignment: Alignment.bottomCenter,
    margin: 18,
    maxShown: 4,
    dismissDirection: AxisDirection.right,
    planner: const LayoutPlanner.flip(
      animation: Spring.response(0.45, dampingRatio: 0.7),
      insert: MotionPose(offsetFraction: Offset(0, 1.4), rotation: 0.12),
      remove: MotionPose(offsetFraction: Offset(1.6, 0), rotation: 0.2),
    ),
    layoutBuilder: _pile,
    child: child,
  );
}
```

### Toasts of your own

*Recording: A green kitchen screen with a yellow button, New order. Three taps drop three cream paper slips on a pile at the bottom: Table 4, Table 9, Bar. Swipes to the right send them away from the top of the pile, and each turns as it leaves.*

```dart
/// Order slips at the bottom of a kitchen's screen: the next one lands on the
/// pile, and a swipe to the right sends one to the cook.
class const Kitchen({required final Widget child, super.key})
    extends StatelessWidget {
  static Widget _pile(BuildContext context, List<Widget> slips) => Stack(
    alignment: Alignment.bottomCenter,
    children: [
      for (final (place, slip) in slips.indexed.toList().reversed)
        Padding(
          padding: EdgeInsets.only(bottom: 20.0 * place),
          child: slip,
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => RawGlassToaster(
    alignment: Alignment.bottomCenter,
    margin: 18,
    maxShown: 4,
    dismissDirection: AxisDirection.right,
    planner: const LayoutPlanner.flip(
      animation: Spring.response(0.45, dampingRatio: 0.7),
      insert: MotionPose(offsetFraction: Offset(0, 1.4), rotation: 0.12),
      remove: MotionPose(offsetFraction: Offset(1.6, 0), rotation: 0.2),
    ),
    layoutBuilder: _pile,
    child: child,
  );
}
```

The whole demo: [`toast/raw.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/toast/raw.dart).

`RawGlassToaster` is the toaster without its look: no glass, no theme, and every rule of the stack
yours to set. `GlassToaster` is this core with the sizes and the motion of the theme's
`GlassToastStyle`. Import it from `package:apple_liquid_glass/raw.dart`, and put it where the other one
goes, above the navigator.

- `alignment` and `margin` place the stack. It still keeps clear of the bars and the keyboard at its
  edge.
- `dismissDirection` is the way a swipe sends a toast. Let it match the edge: down at the bottom,
  toward the near side in a corner.
- `planner` moves the toasts in, away and out of each other's way, as in any
  [`MotionLayout`](motion/layout).
- `layoutBuilder` lays them out, the newest first. The pile above is a `Stack`, and a row or a column
  with a `spacing` works too.

`RawGlassToaster.show` takes any widget. `showGlassToast` finds this toaster as well, and the
other way around: each shows on the nearest one above. Mark the button of a toast with a
`RawGlassToastAction`, and the toast stays while a screen reader is in use.

## Accessibility

- **Screen reader.** A toast is a live region: it is read as it shows, and it takes a dismiss action.
  A toast with an action stays until it is used or dismissed, as a `SnackBar` with an action does.
  One without leaves on time.
- **Keys.** A toast never takes the focus. Tab moves from the page to the toast's action and back.
- **Touches.** Nothing is dimmed or blocked. A tap beside a toast reaches the app.
- **Text size.** The icon grows with the text.

Don't put the only way to do something in a toast. It leaves, and whoever looked away has lost it.

## Test it

A test finds a toast by its text and presses its action like any other button. `dismissGlassToast`
swipes it away, up or the way its toaster names, and waits until it is gone:

```dart
testWidgets('a deleted letter can be let go', (tester) async {
  await tester.pumpWidget(
    GlassTestApp(
      builder: (context, page) => GlassToaster(child: page!),
      home: const Inbox(),
    ),
  );
  await tester.tap(find.text('Delete'));
  await tester.settleMotion();
  await tester.dismissGlassToast(find.byType(GlassToast));
  expect(find.text('Letter deleted'), findsNothing);
});
```

Pump `GlassToaster.duration` to see one leave by itself.

## Reference

iOS has no toast for apps to use. This one follows the glass capsules the system shows its own
notices in, and its sizes, springs and times are the package's. In Flutter the same job is done by
`ScaffoldMessenger` and its `SnackBar`.

Parameters of `GlassToast`:

- `title`: `Widget`, required. What the toast says, usually a [`Text`](https://api.flutter.dev/flutter/widgets/Text-class.html).
- `icon`: `Widget?`. What stands before the text, such as a symbol, or null for nothing.
- `subtitle`: `Widget?`. What the toast adds under its title, or null for nothing.
- `action`: `Widget?`. The toast's action, such as an undo, usually a `GlassToastAction`, or null for none.
- `style`: `GlassToastStyle?`. The look, over the theme's and the toast's defaults.

Parameters of `GlassToaster`:

- `child`: `Widget`, required. The app under the toasts.
- `alignment`: `AlignmentGeometry`, by default `Alignment.topCenter`. Where the toast stack aligns inside the padded area.
- `maxShown`: `int`, by default `3`. The most toasts shown at once; 3 by default.

### RawGlassToaster

Parameters of `RawGlassToaster`:

- `child`: `Widget`, required. The app under the toasts.
- `alignment`: `AlignmentGeometry`, by default `Alignment.topCenter`. Where the toasts stand in the room they are given.
- `maxShown`: `int`, by default `3`. The most toasts shown at once.
- `margin`: `double`, by default `0`. The space between the toasts and the edges of the safe area, or the bars there.
- `gap`: `double`, by default `0`. The space under each toast, a part of the box that `layoutBuilder` lays out and `planner` moves; 0 for a layout that spaces them itself.
- `maxWidth`: `double`, by default `double.infinity`. The widest the toasts grow.
- `minHeight`: `double`, by default `44`. The height of the lowest toast, by which the toaster knows the bars the toasts would touch: one further in than this, such as the bar of a sheet at half height, is none of them.
- `dismissDirection`: `AxisDirection`, by default `AxisDirection.up`. Which way a swipe dismisses a toast: a finger takes it that way freely, and any other way it resists.
- `planner`: `LayoutPlanner`, by default `ToastMotion.planner`. How toasts come, go and make room for each other.
- `layoutBuilder`: `MotionLayoutBuilder`. Lays the toasts out, the newest first; in a column by default, the newest at the top, which the oldest toasts run past where the room is too low.

- GlassToast: The look of a toast: an `icon`, a `title` with a `subtitle` under it, and an `action` at its end, on a body of glass.
- GlassToastAction: The action of the toast it stands in, such as an undo.
- GlassToastBackground: The body of a `GlassToast`, a part a `GlassToastStyle.builder` may keep: the glass `child` stands on.
- GlassToastBuilder: Draws a `GlassToast` from `GlassToastDetails`.
- GlassToastContent: What a `GlassToast` says, a part a `GlassToastStyle.builder` may keep: the icon, the title with the subtitle under it, and the action beside them or, where the text needs the room, under them.
- GlassToastDetails: What a `GlassToast` gives `GlassToastStyle.builder`: what it says and its look.
- GlassToastEntry: A toast that `RawGlassToaster.show` or `showGlassToast` showed.
- GlassToastMetrics: The geometry of a `GlassToast` and of the stack a `GlassToaster` shows toasts in.
- GlassToastStyle: The look of a `GlassToast`; a null field leaves it to the theme's style, then the default.
- GlassToaster: Where the toasts of `showGlassToast` show: over `child`, at the top center of its safe area.
- RawGlassToastAction: Marks `child` as the action of the toast it stands in, such as an undo: the toast then stays while a screen reader navigates, so that its user can reach it.
- RawGlassToaster: Where toasts show over `child`, with the behavior of a toaster and no look of its own: a toast is any widget, and a layout of the app's own stacks them.
- showGlassToast: Shows `toast` on the nearest `GlassToaster` above `context`, for `duration` or, when `duration` is null, until it is dismissed.
