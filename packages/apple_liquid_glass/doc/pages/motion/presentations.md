---
title: Presentations of your own
names: DismissPolicy, DismissTrigger, InheritedThemeChain, PredictiveBack, Presentation, PresentationContext, PresentationEnvironment, PresentationHandle, PresentationLevel, PresentationOutline, PresentationPageRoute, PresentationPortal, PresentationPortalController, PresentationRoute, PresentationRouteMixin, Presented, PresentedProgress, PulledOpen, RenderLastPresented, keepTouch, showPresentation
---

# Presentations of your own

Show a card, a menu or a bar over the page on a motion you write, with the dim, focus, Back and dismissal of the library's own.

*Recording: A glass button reads Lake path. A tap grows it into a card with a photo while the page behind goes darker. A finger pulls the card down against a growing resistance, lets go, and it shrinks back into the button.*

```dart
void _show() => showPresentation<void>(
  context,
  PresentationRoute(
    presentation: Presentation<void, CardMotion>(
      source: _source,
      motion: (environment) => CardMotion(
        Alignment.center.inscribe(
          Size(math.min(environment.bounds.width - 40, 330), 300),
          Offset.zero & environment.bounds,
        ),
        clock: environment.clock,
      ),
      dim: (motion) => 0.3 * motion.shown.progress.clamp(0.0, 1.0),
      builder: (context, motion) => ParkCard(motion),
      semanticLabel: 'Lake path',
      barrierLabel: 'Close',
    ),
  ),
);
```

The whole demo: [`motion_presentations/card.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_presentations/card.dart).

Look at [`showGlassSheet`](widgets/sheet), [`showGlassAlert`](widgets/alert) and
[`GlassMenuAnchor`](widgets/menu) first. This page is for the thing that is none of them.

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
| An alert or an action sheet, dismissed | Goes nowhere until it is gone, so a second tap on a button does nothing |
| Anything else dismissed: by a choice, Back, Escape, a tap outside, a drag far enough | Goes to what lies below |
| A presentation of yours whose motion leaves by itself | Goes to what lies below, unless it is `catchable` |

Alerts, menus and popovers don't move under a finger, so there is nothing to catch. A player that somebody
throws away and wants back is another matter. Set `Presentation.catchable`, and a motion that starts to leave
by itself keeps its presentation up until it is hidden, with its touches, its focus and its barrier.

To keep a second tap from the page as an alert does, set `Presentation.holdsTouchesUntilGone`.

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
it in sight, or `Presented.sourceShown` to bring it back by degrees while the card goes away somewhere else.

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
the `MotionSourceBox`. A pressed button or a page that recedes shows the source at another size than its own, so a
motion that draws a copy of it lays the copy out at `SourceGeometry.laidOutSize` and scales it to the rect: its text
then breaks where the source's does. A `MotionCopy` around the copy keeps what is in it
[in one place](motion/matched#draw-something-a-second-time). `SourceGeometry.opacity` is below 1 where the source stands in
something that fades, such as a page on its way out: a motion that draws itself as faint near the source goes with
that page and leaves nothing behind. The geometry is null once the source has left the tree, and the card then needs
another way out.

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

Parameters of `Presentation`:

- `motion`: `M Function(PresentationEnvironment environment)`, required. Makes the motion at the commit on the environment's clock, or hands over one on that clock the caller keeps for longer (a menu's lives with its anchor).
- `builder`: `Widget Function(BuildContext context, M motion)`, required. Builds the content over `motion`.
- `source`: `MotionSource?`. What the presentation grows out of, hidden while it shows.
- `dismiss`: `DismissPolicy`, by default `DismissPolicy.all`. Which user dismissals go through.
- `dim`: `double Function(M motion)?`. The opacity of the dim behind the content, 0 to 1; none when null.
- `dimColor`: `Color`, by default `const Color(0xFF000000)`. The color of the dim at opacity 1, black by default.
- `dimBuilder`: `WidgetBuilder?`. Builds the dim at opacity 1 in place of `dimColor`, filling the place the presentation shows in: a color that follows the theme while the presentation is up, or a gradient.
- `modal`: `bool Function(M motion)?`. Whether the presentation is modal now, so its barrier absorbs taps and hides what is below from screen readers; always when null.
- `dismissResult`: `T?`. What a dismissal without a result completes with, such as the value a picker opened with.
- `onDismissAttempt`: `void Function(DismissTrigger trigger)?`. Called when `dismiss` or a `PopScope` refused a dismissal, but not for an Escape that `dismiss` leaves out: the key goes on to what lies around the presentation.
- `onDismissed`: `void Function(T? result)?`. Called once the presentation has gone, with what it completed with, as UIKit calls a dismissal's completion: an alert runs the handler of the chosen action, or of its cancel action, here.
- `semanticLabel`: `String?`. The name screen readers announce for the content.
- `semanticLabelOf`: `String Function(BuildContext context)?`. Says the name of the content in place of `semanticLabel`, from the context the content stands in: a name out of the app's localizations, which follows its language while the presentation is up, as `WidgetsApp.onGenerateTitle` does for the app's title.
- `barrierLabel`: `String?`. What screen readers call the barrier behind the content while the presentation is modal and an outside tap may dismiss it, such as "Dismiss menu"; the barrier then offers that dismissal and comes after the content in the reading order.
- `barrierLabelOf`: `String Function(BuildContext context)?`. Says what screen readers call the barrier in place of `barrierLabel`, from the context the barrier stands in, so it follows the app's language while the presentation is up.
- `focusNode`: `FocusNode?`. The presentation's own node, which has the focus when nothing inside it does, so Escape reaches the presentation.
- `initialFocus`: `FocusNode?`. The node that takes the focus when the presentation opens, keyboard or not, such as the field of a sheet that asks for a name.
- `takesFocus`: `bool`, by default `true`. Whether the focus moves into the content as the presentation opens.
- `semanticsRole`: `SemanticsRole?`. What the content is to assistive technology: `SemanticsRole.dialog`, `SemanticsRole.alertDialog` or `SemanticsRole.menu` (whose children then must be menu items), set on the content's root; none when null.
- `dismissesOnScroll`: `bool`, by default `false`. Whether the presentation goes, as a menu of `RawMenuAnchor` does, when the nearest scrollable around where it was shown from starts to scroll: around a portal's anchor, or around the context a route was shown from with `showPresentation` (a route pushed otherwise has none).
- `catchable`: `bool`, by default `false`. Whether a finger can catch the content on its way out, as it can a sheet that somebody let go of.
- `dismissesOnOutsideTap`: `bool`, by default `false`. Whether a tap outside the content dismisses the presentation while it is not modal, as a tap outside a `RawMenuAnchor`'s menu closes it; the tap still reaches what it lands on.
- `holdsTouchesUntilGone`: `bool`, by default `false`. Whether the page below takes no touch until the presentation has gone, as under an alert, whose window keeps every touch while it fades out: a second tap on its button then reaches nothing.

The `motion` callback gets a `PresentationEnvironment` with the size to lay out in, the clock and the motion
preferences. It runs once for each time the thing is shown. Make the motion on that clock, as in
`HintMotion(clock: environment.clock)`. One made without it runs on the app's own clock, and an assertion stops
you as soon as a test or a `MotionClockScope` brings another.

`dim` and `modal` are read from the motion at every frame. While `modal` is true, a barrier takes every tap outside
the content, and Tab stays inside. Leave it out for a presentation that holds the page until it closes: the page
works again the moment it starts to leave. Give it for one the page can be used beside, as a sheet at half its
height that does not dim.

A screen reader says `semanticLabel` when the presentation opens, and `barrierLabel` for the area around it that
closes it. Without them both stay silent, so pass strings in the reader's language. `semanticLabelOf` and
`barrierLabelOf` take them from the context instead, and then they follow an app that changes its language while the
presentation is up.

## Show it

There are two ways up, and the touch decides between them.

`showPresentation` pushes a `PresentationRoute`. Its future completes with the result as soon as the thing starts
to leave, a `PopScope` inside is asked, and Back closes it. A route cancels the touches below, as every Flutter
route does, so it suits what a tap opens. Call `keepTouch` right before the push for a finger that goes on.

Write both types on the presentation you pass, the result and the motion: `Presentation<void, CardMotion>`. Left to
itself, Dart takes the motion for a plain `Presented`, and your builder can't read its values.

A `PresentationPortal` pushes nothing. The finger that opened it stays down and goes on into it:

*Recording: A finger rests on a round glass button with a heart outline. A glass bar with four icons springs up above it, the finger slides onto the star, which swells, and lifts. The bar shrinks away and the button shows the star.*

```dart
late final List<Interaction> _hold = [
  LongPressInteraction(
    duration: 0.3,
    onStart: (t) => _portal.present(),
  ).sequenced(FollowInteraction(_Finger(this))),
];

late final _bar = Presentation<void, ReactMotion>(
  motion: (environment) =>
      _open = ReactMotion(_barRect(), clock: environment.clock),
  builder: (context, motion) => ReactBar(motion),
  semanticLabel: 'Reactions',
);
```

The whole demo: [`motion_presentations/react.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_presentations/react.dart).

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

What a portal shows leaves with the page it stands on: as that is popped, or as another page comes over it, the
portal calls `Presented.leaveWithPage`, which is the motion's own `leave` until you override it. Do so where closing
back into the source looks wrong while the source slides away: a menu fades where it stands, and its button comes back
on the page by as much.

In a tab the next page comes in the tab's own navigator, and what a portal shows lies above that one. It goes under
the page all the same: the library's pages, and those of any `PageRoute`, cut it where they cover it. A page
[drawn by its own motion](#a-page-that-comes-its-own-way) fades it out by the progress of a `PresentedProgress`. To
have it cut along the edge of such a page, let the render object that draws the page implement `PresentationOutline`:
`PresentationOutline.container` is where the page is, `PresentationOutline.solid` the part of it that hides what is
below, and `PresentationOutline.faded` how far the rest of it has come in.

The dim is not cut: it lies over the page and the bars of the tabs alike, and goes with the close. Only a page that
grows out of its source, as one opened from what a context menu lifted, stays clear of it.

A route stays up when its page goes, which is right for an alert or a sheet. For what your own control opens, such as
a dropdown or a calendar, pass `leavesWithPlace: true`: the route then leaves with its page as a portal does, and also
when the control's tab is left or the control itself is removed.

The route takes the presentation and what every Flutter route takes:

Parameters of `PresentationRoute`:

- `presentation`: `Presentation<T, Presented>`, required. The presentation the route shows.
- `leavesWithPlace`: `bool`, by default `false`. Whether the presentation is dismissed as the place it was shown from goes: what a control opens by itself, as its menu or its calendar, is of no use without the control. False by default, as for what an app presents.
- `settings`: `RouteSettings?`. The settings for this route.
- `requestFocus`: `bool?`. When the route state is updated, request focus if the current route is at the top.
- `traversalEdgeBehavior`: `TraversalEdgeBehavior?`. Controls the transfer of focus beyond the first and the last items of a [`FocusScopeNode`](https://api.flutter.dev/flutter/widgets/FocusScopeNode-class.html).
- `directionalTraversalEdgeBehavior`: `TraversalEdgeBehavior?`. Controls the directional transfer of focus beyond the first and the last items of a [`FocusScopeNode`](https://api.flutter.dev/flutter/widgets/FocusScopeNode-class.html).

The portal stands in your tree, around the thing it opens from:

Parameters of `PresentationPortal`:

- `controller`: `PresentationPortalController`, required. Presents and dismisses.
- `presentation`: `Presentation<Object?, Presented>`, required. What is presented.
- `child`: `Widget`, required. What the portal sits on: the source of the presentation.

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

[`blocks/poured_page.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/poured_page.dart)

```dart
/// A page that is poured out of a plate, and pulled back into it.
final class PourMotion(final Size screen, {super.clock})
    extends PresentedProgress
    with Sourced, PulledOpen {
  this : super(openAnimation: _spring);

  Rect? _plate;
  double _travel = 0;

  /// How far a finger goes from the plate to the whole page.
  double get reach => screen.height * 0.5;

  @override
  void sourceMoved(double t, SourceGeometry? geometry) {
    if (geometry == null) return;
    advance(t);
    _plate = geometry.rect;
    changed();
  }

  bool get _fades => traits.reduceMotion && !isHeld;

  Rect get body => _fades
      ? Offset.zero & screen
      : Rect.lerp(_plate, Offset.zero & screen, progress)!;

  double get corner => lerpDouble(14, 0, _fades ? 1 : opacity)!;

  /// How the page is drawn, laid out for the whole screen, to be as wide as the
  /// [body] and stand at its top.
  MotionPose get pose =>
      MotionPose(offset: body.topLeft, scale: body.width / screen.width);

  /// How far the page covers the glass, all of it while that is still small.
  double get page =>
      _fades ? opacity : const Ramp(start: 0.15, end: 0.5).at(opacity);

  bool get showsGlass => !_fades && page < 1;

  double get label => _fades ? 0 : 1 - Ramp.fraction(opacity, 0, 0.25);

  // The finger that opens it.
  @override
  bool isPulled = false;

  @override
  bool pullStarted(double t, AxisDirection direction) {
    hold(t, 0);
    return isPulled = true;
  }

  @override
  void pullMoved(double t, double travel) =>
      hold(t, ((_travel = travel) / reach).clamp(0, 1));

  @override
  bool pullOpens(double velocity) =>
      Projection.fast.landing(_travel, velocity) > 90;

  @override
  void pullEnded(double t) {
    isPulled = false;
    release(t, shown: true);
  }

  @override
  bool leave(double t) {
    isPulled = false;
    return super.leave(t);
  }
}
```

The route says what the page is. `GlassPresentationBoundary`, from `package:apple_liquid_glass/surfaces.dart`,
starts the content afresh: its text and its glass take nothing from what lay around the control:

[`blocks/poured_page.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/poured_page.dart)

```dart
class PourRoute({
  required final MotionSource source,
  required final Habit habit,
}) extends PresentationPageRoute<void> {
  @override
  late final presentation = Presentation<void, PourMotion>(
    source: source,
    motion: (environment) =>
        PourMotion(environment.bounds, clock: environment.clock),
    dim: (motion) => 0.6 * motion.opacity,
    semanticLabel: habit.title,
    builder: (context, motion) => GlassPresentationBoundary(
      level: GlassInterfaceLevel.base,
      child: PouredPage(motion: motion, habit: habit),
    ),
  );
}
```

The control needs no gesture of its own. A [`GlassZoomSource`](widgets/page-route#open-it-by-a-finger) opens
any route that grows out of its `source`, by a tap, a key, a screen reader and a pull, and a motion with
`PulledOpen` follows that pull:

[`blocks/poured_page.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/poured_page.dart)

```dart
class const HabitPlate(final Habit habit, {super.key}) extends StatefulWidget {
  @override
  State<HabitPlate> createState() => _HabitPlateState();
}

class _HabitPlateState() extends State<HabitPlate> {
  final _source = MotionSource();

  @override
  Widget build(BuildContext context) => GlassZoomSource(
    source: _source,
    pullToOpen: AxisDirection.up,
    openRoute: () => PourRoute(source: _source, habit: widget.habit),
    child: GlassSurface.interactive(
      shape: const LiquidPathShape(_plate),
      glass: Glass.regular(tint: widget.habit.color),
      child: SizedBox(
        height: 76,
        width: double.infinity,
        child: Center(child: PlateLabel(widget.habit)),
      ),
    ),
  );
}
```

[A page poured from its button](gallery/poured-page) has the rest: the glass that hands over to the page, and
the list that pulls it back.

## Close it

Every way out has a name:

Values of `DismissTrigger`:

- `outsideTap`: A tap outside the content, on the barrier or on what the presentation counts as outside.
- `scroll`: A scroll of what the presentation was shown from, for a presentation that asks for it (`Presentation.dismissesOnScroll`).
- `escape`: The Escape key (`DismissIntent`).
- `back`: The back button, Android back or `Navigator.maybePop`.
- `accessibility`: A screen reader's dismiss action.
- `interaction`: A gesture of the presentation's own, such as a drag down.
- `programmatic`: Code: `Navigator.pop` or `PresentationRoute.dismiss` with no checks.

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
the drag calls `PresentationHandle.beginInteraction` when the finger takes the content, and
`PresentationHandle.endInteraction` when it lets go, last of all. A page that was covered whole is not painted at
all, and this is what brings it back: it stays until the content is at rest again or gone.

If the policy or a `PopScope` refuses, `Presentation.onDismissAttempt` hears which trigger it was. Shake the card
there, so the reader sees that the tap arrived. An Escape the policy leaves out is no dismissal at all: the
key goes on to what lies around the presentation, and `onDismissAttempt` hears nothing.

## For shells you write yourself

Two tools the library's own presentations stand on:

- `RenderLastPresented` is a mixin for a render box. `RenderLastPresented.lastPresented` answers with the rect
  where the box was last painted. After a rebuild has moved the box, its flight to the new place can start
  where the reader saw it, which is how [`Matched`](motion/matched) does it.
- `InheritedThemeChain` is for a scope of your own whose value builds on the one around it, such as a text
  scale of 1.2 inside one of 1.5. A route shows its content elsewhere in the tree, and
  `InheritedThemeChain.wrap` puts each of those scopes around it again, in order.

## All names

- DismissPolicy: Which user dismissals a presentation lets through, before the content's `PopScope`s are asked.
- DismissTrigger: What asked a presentation to go.
- InheritedThemeChain: What a nested scope sets, linked to what each enclosing scope of its kind sets, so its [`InheritedTheme.wrap`](https://api.flutter.dev/flutter/widgets/InheritedTheme/wrap.html) carries every one of them into a presentation and leaves the scopes the presentation already sees live.
- PredictiveBack: A presented motion that Android's predictive back gesture drives, as a drag of the content that dismisses it does: the shell hands it the gesture's progress while the finger moves, then commits or cancels.
- Presentation: A presentation: the motion it plays and the content over it.
- PresentationContext: Marks a subtree that presentations from inside it stay within, such as an embedded device frame or a split view's column: a window presentation goes to the outermost navigator inside the context, so the context holds a [`Navigator`](https://api.flutter.dev/flutter/widgets/Navigator-class.html) of its own.
- PresentationEnvironment: Where and how big a presentation may be, read from the place it shows in when it commits.
- PresentationHandle: The content's hold on its shell: how the content of a presentation dismisses it, asks whether a dismissal would go through, shows what is below while a gesture of its own moves it, and learns that it closes.
- PresentationLevel: Where a presentation goes.
- PresentationOutline: A render object that draws a page in an outline of its own as the page comes and goes, such as the card of one that slides or the container of one that grows.
- PresentationPageRoute: A page whose motion lives in its content, such as a page that zooms out of its source.
- PresentationPortal: The overlay shell: the `presentation` shows over `child` on the overlay `PresentationContext` names for a portal, with the dismissal policy, dim, barrier, focus, Escape, Back and the screen reader's dismiss of a route, but nothing is pushed, so the touch that presented it is never cancelled: a hold that opens a context menu keeps its finger on the rows.
- PresentationPortalController: Presents and dismisses the presentation of a `PresentationPortal`.
- PresentationRoute: A presented route whose motion lives in its content: a sheet, an alert, a popover, a menu.
- PresentationRouteMixin: Lifecycle, dismissal gating, focus restoration, and predictive-back behavior shared by `PresentationRoute` and `PresentationPageRoute`.
- Presented: What a presentation shell needs from the motion it presents: where it stands, and the two commands, at stamped times.
- PresentedProgress: A presentation that rides one progress from 0, hidden, to 1, shown.
- PulledOpen: A presented motion that a finger opens: the pull that shows the presentation goes on into it, and may turn back at any moment.
- RenderLastPresented: A box that knows where it was presented: each paint keeps the transform from the box to its nearest repaint boundary and the box's size, and `lastPresented` puts them on screen.
- keepTouch: Lets the touch of `pointer` go on while routes come and go on the navigators around `context`: for a finger that opens a route and then moves it, as it pulls a page out of its source.
- showPresentation: Presents `route` from `context` at `level` and completes with its result.
