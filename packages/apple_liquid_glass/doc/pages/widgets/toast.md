---
title: Toast
words: SnackBar, ScaffoldMessenger, notification, undo
---

# Toast

A short notice that drops in at the top, says one thing, offers one action and leaves on its own.

*Recording: A photo fills the screen. A tap on the trash button moves on to the next one and a glass toast drops in at the top: Photo deleted, with Undo. Undo brings the photo back and the toast leaves.*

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

The time stops while a mouse rests on the toast or a finger holds it, and starts from the beginning
once they leave. A swipe up, by a finger or by two on a trackpad, sends a toast away early if it moves the toast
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

New toasts land on top and move the others down. The toaster shows three at most, and a fourth sends
one away: the oldest that would have left on its own. If none of the three would, the oldest goes,
though its `duration` is null.

`GlassToaster.maxShown` changes the number and `alignment` the place. At the bottom of the screen a
toast stands above the keyboard but still leaves upward, so keep it near the top.

## Change its colors and shape

`GlassToastStyle` takes colors, text styles and sizes:

*Recording: A wine red glass toast with cream text: Table for two, 19:30, Trattoria Ida, by the window, and a yellow Change action.*

`backgroundColor` tints the glass, so a color with some transparency keeps the photo behind it
visible. A null field falls through to the theme, then to the default.

`cornerRadius` is half the least height of a toast. That makes one line of text a capsule, and a toast
that wraps a rounded card.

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

`toast` may be any widget. The toaster drops it in, stacks it, times it and lets a finger
swipe it away. Here the ring around the undo arrow runs out with the time left to press it:

*Recording: Send is tapped. A glass toast says Sent to Ida beside a yellow ring with an undo arrow. The ring empties in three seconds and the toast leaves with it.*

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
swipes it up and waits until it is gone:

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
