---
title: Presentations of your own
---

# Presentations of your own

Show a card, a menu or a bar over the page on a motion you write, with the dim, focus, Back and dismissal of the library's own.

*Recording: A glass button reads Lake path. A tap grows it into a card with a photo while the page behind goes darker. A finger pulls the card down against a growing resistance, lets go, and it shrinks back into the button.*

Look at [`showGlassSheet`](widgets/sheet), [`showGlassAlert`](widgets/alert) and
[`GlassMenu`](widgets/menu) first. This page is for the thing that is none of them.

You write two classes. A motion says how it comes and goes, and a widget draws it. A `Presentation` ties
them together and brings the rest: the dimmed page, a barrier, focus, Escape, Back, and what a screen
reader needs.

## The motion

The motion of a presentation is a [`Motion`](motion/motions) with the `Presented` mixin, which asks for
three things:

```dart
final class HintMotion({super.clock}) extends Motion with Presented {
  late final shown = own(Presence(openAnimation: Spring.smooth));

  @override
  PresenceStatus get presence => shown.status;

  @override
  void open(double t) {
    advance(t);
    shown.open(t);
  }

  @override
  bool leave(double t) {
    advance(t);
    shown.leave(t);
    return true;
  }
}
```

`Presented.open` may come again while the thing is on its way out, and then it turns around where it is.
Return false from `Presented.leave` if nothing shows, and the presentation ends at once. It is removed when
`presence` is `PresenceStatus.hidden`.

If all you need is one number that goes up and down, extend `PresentedProgress`. It writes the three for
you and follows Android's back gesture:

```dart
final class HintMotion({super.clock}) extends PresentedProgress {
  this : super(openAnimation: Spring.smooth);

  double get rise => 40 * (1 - progress);
}
```

### Let a finger catch it

On the way in, everything takes a touch from its first frame. On the way out it depends on who sent it:

| Leaving | A touch |
| --- | --- |
| A sheet or a zoomed page that a finger let go of short of its dismissal, on its way back | Catches it where it is |
| Anything dismissed: by a choice, Back, Escape, a tap outside, a drag far enough | Goes to what lies below |
| A presentation of yours whose motion leaves by itself | Goes to what lies below, unless it is `catchable` |

Alerts, menus and popovers don't move under a finger, so there is nothing to catch. A player that somebody
throws away and wants back is another matter. Set `Presentation.catchable`, and a motion that starts to leave
by itself keeps its presentation up until it is hidden, with its touches, its focus and its barrier.

`PresentedProgress` has the two commands a finger needs. `PresentedProgress.hold` puts the progress where the
finger is, on the way in, at rest and on the way out. `PresentedProgress.release` lets go:

```dart
late final _drag = DragInteraction(
  axis: Axis.vertical,
  global: true,
  onStart: (drag) => _player.hold(drag.time, _from = _player.progress),
  onUpdate: (drag) =>
      _player.hold(drag.time, _from - drag.translation.dy / _travel),
  onEnd: (drag) {
    final speed = drag.heldStill ? 0.0 : -drag.velocity.dy / _travel;
    _player.release(
      drag.time,
      shown: Projection.normal.landing(_player.progress, speed) > 0.5,
      velocity: speed,
    );
  },
  onCancel: (t) => _player.release(t, shown: true),
);
```

The [player to pull up](gallery/pull-up-player) does this from its bar to the whole screen. A motion of
your own shape, without `PresentedProgress`, only has to answer `leaving` while it leaves, and
`opening` while a finger holds it. Back and Escape still call `leave`, and from there nothing catches it.

### Grow out of something

Add the `Sourced` mixin, give the `Presentation` a `MotionSource`, and wrap the button in a
`MotionSourceBox`. The motion then hears where the button is, before the first frame and whenever it moves.

`MotionSourceBox` hides the button while the card stands for it. Override `Presented.hidesSource` to keep
it in sight.

The card above does it with one `MotionRect` from the button's rect to its own:

```dart
@override
void sourceMoved(double t, SourceGeometry? geometry) {
  if (geometry == null) return;
  if (_home == null) _frame.snap(t, geometry.rect);
  _home = geometry.rect;
}
```

The rect is in the coordinates of the screen. `SourceGeometry.borderRadius` has the corners, as you gave them to
the `MotionSourceBox`. The geometry is null once the source has left the tree, and the card then needs another way
out.

### Follow the back gesture

`PredictiveBack` adds three methods for a system back gesture that shows where it leads.
`PredictiveBack.backMoved` gets a progress from 0 to 1, and `PredictiveBack.backEnded` tells you whether
the finger let it happen and how fast it went. A route calls them. In a portal, Back closes at once.

### Open under a finger

`PulledOpen` is the same for a finger that opens the presentation. `PulledOpen.pullMoved` gets how far the finger
has gone, `PulledOpen.pullOpens` answers whether a release opens it, and `PulledOpen.pullEnded` lets it go the rest
of the way. `presence` stays `PresenceStatus.opening` until then, or the shell takes the pull for done.

The source starts it: `MotionSource.pullOpen` runs your push and gives you the motion to move. For a page, a
[`GlassZoomSource`](widgets/page-route#open-it-by-a-finger) with a `pullToOpen` does all of this.

## The presentation

The `motion` callback gets a `PresentationEnvironment` with the size to lay out in, the clock and the motion
preferences. It runs once for each time the thing is shown. Make the motion on that clock, as in
`HintMotion(clock: environment.clock)`. One made without it runs on the app's own clock, and an assertion stops
you as soon as a test or a `MotionClockScope` brings another.

`dim` and `modal` are read from the motion at every frame. While `modal` is true, a barrier takes every tap outside
the content, and Tab stays inside. Leave it out for a presentation that holds the page until it closes: the page
works again the moment it starts to leave. Give it for one the page can be used beside, as a sheet at half its
height that does not dim.

A screen reader says `semanticsLabel` when the presentation opens, and `barrierLabel` for the area around it that
closes it. Without them both stay silent, so pass strings in the reader's language.

## Show it

There are two ways up, and the touch decides between them.

`showPresentation` pushes a `PresentationRoute`. Its future completes with the result as soon as the thing starts
to leave, a `PopScope` inside is asked, and Back closes it. A route cancels the touches below, as every Flutter
route does, so it suits what a tap opens. Call `keepTouch` right before the push for a finger that goes on.

Write both types on the presentation you pass, the result and the motion: `Presentation<void, CardMotion>`. Left to
itself, Dart takes the motion for a plain `Presented`, and your builder can't read its values.

A `PresentationPortal` pushes nothing. The finger that opened it stays down and goes on into it:

*Recording: A finger rests on a round glass button with a heart outline. A glass bar with four icons springs up above it, the finger slides onto the star, which swells, and lifts. The bar shrinks away and the button shows the star.*

The hold hands its touch to a `PointerFollower` with `Interaction.sequenced`, and that one moves over the
icons. `PresentationPortalController.present` opens the bar, or brings it back if it was leaving.

| | Route | Portal |
| --- | --- | --- |
| The touch that opened it | Cancelled, or goes on after `keepTouch` | Goes on |
| A `PopScope` inside | Asked | Not asked |
| A result | The future of `showPresentation` | `Presentation.onDismissed` |
| Read by a screen reader | As a page of its own | Right after the button |

A portal hides nothing below it, modal or not: the page goes on drawing, and a screen reader still reads it.
A `PresentationRoute` takes the page away from the screen reader and goes on drawing it. Where yours covers the page
whole, show it with a [`PresentationPageRoute`](#where-it-goes): the page below then stops drawing.

The route takes the presentation and what every Flutter route takes:

The portal stands in your tree, around the thing it opens from:

### Where it goes

The `level` says how far up. `PresentationLevel.window`, the default, is above every bar and tab of the app.
`PresentationLevel.page` is the nearest navigator, for something that belongs to one tab.

`PresentationContext` holds presentations inside a part of the window, such as one column of a split view.
It needs a `Navigator` of its own inside.

To present a whole page this way, extend `PresentationPageRoute` and describe its `presentation`. It counts
as a page for the navigator and its observers. [A page of your own](#a-page-that-comes-its-own-way) is one.
`PresentationRouteMixin` brings the same dismissal and focus
to a `ModalRoute` of your own.

### A page that comes its own way

A zoomed page has iOS's springs and the corners of a rounded box. A brand with another shape and another spring
writes the page's motion, which is `PresentedProgress` with `Sourced` for the control it comes from and
`PulledOpen` for the finger that opens it:

*Recording: Three plates of colored glass with two cut corners stand at the foot of a dark page. A finger pulls the middle one up, its glass grows into a page under the finger, and lets go. The days on the page scroll, then a finger pulls the page back down into its plate.*

`website/demos/lib/demos/blocks/poured_page.dart`

The route says what the page is. `GlassPresentationBoundary`, from `package:apple_liquid_glass/surfaces.dart`,
starts the content afresh: its text and its glass take nothing from what lay around the control:

`website/demos/lib/demos/blocks/poured_page.dart`

The control needs no gesture of its own. A [`GlassZoomSource`](widgets/page-route#open-it-by-a-finger) opens
any route that grows out of its `source`, by a tap, a key, a screen reader and a pull, and a motion with
`PulledOpen` follows that pull:

`website/demos/lib/demos/blocks/poured_page.dart`

[A page poured from its button](gallery/poured-page) has the rest: the glass that hands over to the page, and
the list that pulls it back.

## Close it

Every way out has a name:

`DismissPolicy` lists the ones that work. `DismissPolicy.allButOutside` fits a form that a stray tap should
not throw away. `DismissTrigger.programmatic` always works, and asks no `PopScope` either.

Content closes its own presentation through `PresentationHandle.of`, with a result if there is one. A button that
has done its work, such as Save, is `programmatic`: a `PopScope` that guards unsaved changes must not stop it.

```dart
GlassButton(
  onPressed: () => PresentationHandle.of(
    context,
  ).dismiss(DismissTrigger.programmatic, 'saved'),
  child: const Text('Save'),
)
```

A drag that closes it passes `DismissTrigger.interaction`, which the policy and a `PopScope` may refuse. In a route
the drag calls `PresentationHandle.beginInteraction` when it starts and `PresentationHandle.endInteraction` when it
ends. A page that was covered whole is not painted at all, and this is what brings it back.

If the policy or a `PopScope` refuses, `Presentation.onVeto` hears which trigger it was. Shake the card
there, so the reader sees that the tap arrived. An Escape the policy leaves out is no dismissal at all: the
key goes on to what lies around the presentation, and `onVeto` hears nothing.

## For shells you write yourself

Two tools the library's own presentations stand on:

- `RenderLastPresented` is a mixin for a render box. `RenderLastPresented.lastPresented` answers with the rect
  where the box was last painted. After a rebuild has moved the box, its flight to the new place can start
  where the reader saw it, which is how [`Matched`](motion/matched) does it.
- `InheritedThemeChain` is for a scope of your own whose value builds on the one around it, such as a text
  scale of 1.2 inside one of 1.5. A route shows its content elsewhere in the tree, and
  `InheritedThemeChain.wrap` puts each of those scopes around it again, in order.

## All names
