---
title: Matched geometry
words: fly to cart, add to cart animation, flying emoji, confetti, Hero, shared element
names: MatchMembership, MatchParticipant, MatchPolicy, MatchRole, Matched, MatchedParticipant, MatchedZoom, MatchedZoomPart, MatchedZoomScope, MotionCopy, MotionNamespace, MotionNamespaceScope, MotionRect, MotionSource, MotionSourceBox, MotionSourceView, RectAnimation, RectVelocity, SourceGeometry, Sourced, showMotionFlight
---

# Matched geometry

Give two widgets the same id and the one that appears flies in from where the other one was, across lists, pages and overlays.

*Recording: Four record covers on a shelf. A tapped one grows into the player above, while the one that played shrinks back into its gap, even when a second tap comes halfway.*

```dart
Widget _cover(Photo record, {required double corner}) => Matched(
  key: ValueKey(record),
  id: record,
  namespace: _shelf,
  child: ClipRRect(
    borderRadius: BorderRadius.circular(corner),
    child: Image(image: record.image, fit: BoxFit.cover),
  ),
);

void _play(Photo record) => withSpring(
  const Spring(duration: 0.55, bounce: 0.2),
  () => setState(() => _playing = record),
);

@override
Widget build(BuildContext context) => Column(
  mainAxisSize: MainAxisSize.min,
  children: [
    SizedBox.square(dimension: 178, child: _cover(_playing, corner: 24)),
    const SizedBox(height: 12),
    MotionContentTransition(
      child: _Title(_records[_playing]!, key: ValueKey(_playing)),
    ),
    const SizedBox(height: 18),
    Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        for (final record in _records.keys)
          GestureDetector(
            onTap: () => _play(record),
            child: _Slot(
              child: record == _playing ? null : _cover(record, corner: 10),
            ),
          ),
      ],
    ),
  ],
);
```

The whole demo: [`matched/player.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/matched/player.dart).

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

A cover on the shelf and the cover in the player are two widgets in two places. `Matched` gives them
one identity. When the build that a tap causes has the record in the player and no longer on the
shelf, the player's cover is drawn at the shelf first and flies to its own frame from there.

It is `Hero` for changes inside a page. It also works between routes and into overlays, and it can
be turned around in flight: the record goes on from where it is, at the speed it has.

For things that stay in the tree and only change their place in it, use a
[MotionLayout](motion/layout). A `Matched` flies when another one takes the id over, not when it is
laid out somewhere else itself.

## Give it an id

Wrap both places in a `Matched` with the same `id` and the same `namespace`:

- The `id` is anything with a good `==`, such as the id of your record.
- The `MotionNamespace` keeps the ids of one part of the app apart from the others. Make one, keep it
  in a `State`, and pass it, or put a `MotionNamespaceScope` around the subtree. Without either, all
  share `MotionNamespace.global`. A page you push isn't below the scope of the page it came from, so
  pass it the namespace; `showPresentation` takes the scope along.

The one place doesn't have to go when the other comes. As long as the player has the record, a cover
left on the shelf paints nothing and takes no touches. When the player goes, the record flies back
to it. But if it does go, the other has to come in the same build. An id that nobody holds for a
frame is forgotten, and the next cover to take it appears in its place without a flight.

The child is laid out at its own size and scaled into the flying frame, round corners and all. Width
and height are scaled apart, so give both places the same proportions, or a child that can take being
stretched on the way.

Two `Matched` that take turns at the same spot of the tree need different keys. Otherwise Flutter
updates one into the other, and there is no second place to fly from. The covers above use the
record for it.

## Parts of a page that zooms

When a page [zooms out of a widget](widgets/page-route#zoom-out-of-a-card), a `Matched` in the
`GlassZoomSource` and one with the same `id` on the page are one part. It doesn't fly on a spring of
its own: it stands as far between its two places as the zoom has come. So a cover grows with the page
that a finger pulls open, turns back with it, and shrinks home with it. On a page that a finger drags
away it stays in its place until the finger lets go. Full-screen pages and sheets that zoom do the
same. [A player to pull up](gallery/pull-up-player) shows it.

Your own presentation does it with a `MatchedZoom`, which takes a progress from 0 to 1. Put a
`MatchedZoomScope` around the source, the copy of its look that you draw, and the page, each with its
`MatchedZoomPart`. The look is a [`MotionCopy`](#draw-something-a-second-time) by that.

## One thing that moves between many

A selection that slides from tab to tab is the same idea with a single id. An empty `Matched` behind
the selected label holds the place. The pill lies under the whole row, so it never covers a label,
and follows wherever the id goes:

*Recording: A yellow pill behind the selected of four seasons slides to the one that is tapped, stretching to its width.*

```dart
final _namespace = MotionNamespace();

Widget _tab(String season) => GestureDetector(
  onTap: () => withSpring(
    const Spring(duration: 0.45, bounce: 0.3),
    () => setState(() => _season = season),
  ),
  child: Stack(
    children: [
      if (season == _season)
        Positioned.fill(
          child: Matched(
            id: 'selection',
            namespace: _namespace,
          ),
        ),
      _Label(season),
    ],
  ),
);

@override
Widget build(BuildContext context) => Stack(
  children: [
    Matched(
      id: 'selection',
      namespace: _namespace,
      role: MatchRole.follower,
      child: const _Pill(),
    ),
    Row(
      mainAxisSize: MainAxisSize.min,
      children: [for (final season in _seasons) _tab(season)],
    ),
  ],
);
```

The whole demo: [`matched/tabs.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/matched/tabs.dart).

No position is measured and no index is multiplied by a width, so every label can have a width of its
own. The pill is stretched to the frame like any other child, and its round ends with it.

## Choose who leads

As a rule the newest `Matched` of an id owns it, and one that lost it stays hidden until the id comes
back. `role` says something else:

Values of `MatchRole`:

- `automatic`: Owns the identity while it is the latest owner attached: a new owner takes it and flies from where the identity was, and the one it took it from paints nothing until the identity comes back to it.
- `source`: Owns the identity ahead of `automatic` participants.
- `follower`: Paints its child at the identity's geometry, wherever its owner is or flies, and never owns it.

The pill above is a follower. Use a source where several that would own the id stay on the screen and
one of them should win. Two sources of one id are an error.

## Change the flight

A flight runs on the spring of the change, or on `Spring.smooth` when the change names none, so a
bare `setState` flies too. A `MatchPolicy` sets another default, for each part of the frame if you
like. It is the `policy` of the place that is flown to:

```dart
const arc = MatchPolicy(
  animation: RectAnimation(
    center: Spring(duration: 0.55, bounce: 0.25),
    width: Spring.smooth,
    height: Spring(duration: 0.4),
  ),
);
```

`RectAnimation` moves the center, the width and the height by themselves, each with a delay of its
own. A width or a height you leave out goes with the center. `RectAnimation.all` uses one animation
for all three. A change inside `withoutAnimation` cuts.

A person who prefers cross-fades, which is the default under Reduce Motion, gets no flight: the child
fades in at its new place, and the old one fades out if it is still there. See
[Reduce Motion](motion/reduce-motion).

`MotionRect` is a rect that moves this way in a [motion of your own](motion/motions). `own` it,
send it on with `retarget` and read it with `valueAt`; its speed is a `RectVelocity`, one for the
center and one for the size.

## Scroll while it flies

A flight belongs to the place it goes to. If that place is in a list and the list scrolls, the flight
goes along and still lands on it. At rest a `Matched` costs nothing: its child is painted where it
is, as if it weren't there.

The child takes touches at its new place from the start, not where it is drawn on the way. Set
`hitPolicy` to `MotionHitPolicy.drawn` for one that a finger should catch in flight.

## Send one more thing across

A cheer flies from its button to a friend's count, a coin into the purse, and the button stays. Nothing changes its
place there, so there is nothing to match. `showMotionFlight` sends a widget of its own from one `MotionSource` to
another, over all that lies between:

*Recording: Two friends in a list with a count beside their names. A tap on the orange thumb sends a second thumb in an arc to the count, which bounces and goes up by one. Three quick taps send three on their way at once.*

```dart
final _hands = MotionSource();
final _count = MotionSource();
late var _cheers = widget.cheers;

void _cheer() => showMotionFlight(
  context,
  from: _hands,
  to: _count,
  rise: 56,
  poseAt: (way) => MotionPose(
    scale: 1 + 1.6 * way * (1 - way),
    rotation: -0.8 * way * (1 - way),
    opacity: 1 - Ramp.fraction(way, 0.85, 1),
  ),
  onArrived: () => setState(() => _cheers++),
  child: const Hands(),
);

Widget _counted(TextStyle style) => MotionSourceBox(
  source: _count,
  child: MotionReaction(
    trigger: _cheers,
    effect: const BounceSymbolEffect(),
    haptic: MotionHaptic.softImpact,
    child: MotionNumericText('$_cheers', style: style),
  ),
);

Widget _button() => GlassButton.gray(
  onPressed: _cheer,
  semanticLabel: 'Cheer ${widget.name}',
  child: MotionSourceBox(source: _hands, child: const Hands()),
);
```

The whole demo: [`matched/cheer.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/matched/cheer.dart).

- `onArrived` is the moment to change your data. A [`MotionReaction`](motion/transitions#answer-a-change-with-a-movement)
  around the place lets it answer.
- Both places may move meanwhile, as in a list that scrolls. What flies goes along.
- `rise` bends the way up, or down below 0. `poseAt` says how the thing looks at each part of it, and fades it out at
  the end if you leave it away.
- It is a picture of what happened. Touches go through it and a screen reader doesn't hear of it, so the count has to
  tell the same.
- Where one of the places is off the screen it arrives at once, and under Reduce Motion it shows at its end and fades.

A `MotionSourceBox` goes around each place, as under [Open something from a widget](#open-something-from-a-widget).

## Take part with more than a child

A glass surface flies better when its shape changes than when its picture is scaled, which is how a
`GlassIsland` flies. Give `Matched` a `participant` to draw the flight yourself:

```dart
final class CardParticipant extends MatchedParticipant {
  CardParticipant(this.card);

  final CardMotion card;

  @override
  bool get drawsFlight => true;

  @override
  bool get fades => false;

  @override
  void presentedChanged(SourceGeometry? local) =>
      card.place(local?.rect, local?.borderRadius);
}
```

`MatchedParticipant.presentedChanged` hears the frame in your own coordinates, with its corners and
its speed, before each paint of the flight, and `null` once it is home. Set values from it, not
state. The corners fly from the `borderRadius` of the one `Matched` to that of the other, so give
both theirs. `MatchedParticipant.fades` is false because this card doesn't draw the opacity of a
cross-fade, so it appears at once where the others fade.

Three more tell you of coming and going:

- `MatchedParticipant.appearFrom` answers where the thing comes from when no other participant has
  it. Without an answer it is there at once.
- `MatchedParticipant.departed` hears, as yours leaves the tree with the id, where it stood and on what
  animation the change runs.
- `MatchedParticipant.taken` follows if another one took the id over in that frame.

Keep the participant in your `State`, since a new one leaves the identity and joins again. Set `away`
to give the id up while the widget stays in the tree.

A render object can join without the widget: extend `MatchParticipant` and keep a
`MatchMembership`, which joins, leaves and tells you where to draw.

## Open something from a widget

Menus, zoomed pages and full screens grow out of the button or the picture that opened them. They
don't need an id. Wrap the origin in a `MotionSourceBox` and hand its `MotionSource` to whatever you
present:

```dart
final source = MotionSource();

Widget build(BuildContext context) => MotionSourceBox(
  source: source,
  borderRadius: BorderRadius.circular(18),
  child: thumbnail,
);
```

While the presentation is up it leases the source: the original isn't painted, and still takes
touches, so a finger that opened a menu can go on. `MotionSource.geometry` is the `SourceGeometry` of
the box right now, its rect in global coordinates and its corners, or `null` while the box isn't laid
out. For corners that only layout knows, such as those of a capsule, `measureBorderRadius` gets the
render box of the source and answers them.

A control that paints its own parts can show a source without a box, with a `MotionSourceView` that
answers where the part is painted, and paint as much of the part as `MotionSource.shown` says. The motion
of a presentation you write mixes in `Sourced` and hears in `sourceMoved` where its source has gone.
[Presenting over a page](motion/presentations) uses all of it.

## Draw something a second time

A presentation that starts as its source builds the source's child once more, to fade it into something
else. An id or a `MotionSourceBox` in that child would then be in two places. Put a `MotionCopy` around the
second one:

```dart
MotionCopy(child: SizedBox.fromSize(size: geometry.laidOutSize, child: card))
```

It draws as before, and the first one still says where the thing is: a page grows out of there, and an id
flies from there. A focus node that you gave a control in the child stays with the first one too, where the keyboard
finds it. The controls of the package that build a widget of yours twice do it themselves: a tab bar and a
segmented control for what their lens shows, a navigation bar for a large title in its row, a `GlassContextMenu` for
the view it lifts, and a zooming page.

Set `MotionCopy.standsIn` where the copy is what the thing has become. A card that you lift off the page is where the
finger holds it, not in the gap it left. Only the focus nodes stay behind.

A copy is mostly a picture, and no key should reach a control in it. Put an `ExcludeFocus` around it, beside an
`IgnorePointer` and an `ExcludeSemantics`. Flutter's own `Focus` and `TextField` take a node they are given along to
the copy, and the first one is left without it. Give those none in a child that is drawn twice.

## Reference

### Matched

Parameters of `Matched`:

- `id`: `Object`, required. The identity, equal by `==`.
- `namespace`: `MotionNamespace?`. The space of `id`, or null for the `MotionNamespaceScope`'s.
- `role`: `MatchRole`, by default `MatchRole.automatic`. What this participant does with the identity.
- `policy`: `MatchPolicy`, by default `const MatchPolicy()`. How the identity flies to this participant when it takes it.
- `borderRadius`: `BorderRadiusGeometry`, by default `BorderRadius.zero`. The corners of this participant, which a flight turns from and to.
- `participant`: `MatchedParticipant?`. What this box takes part as, or null for a participant that moves its child to the identity: one that answers how the identity comes in and goes, or draws its flight itself (`MatchedParticipant.drawsFlight`).
- `hitPolicy`: `MotionHitPolicy`, by default `MotionHitPolicy.model`. Where the child takes touches while the identity flies or cross-fades here: by default where layout put it, as UIKit hit-tests a view's model layer during an animation.
- `semanticsPolicy`: `MotionSemanticsPolicy`, by default `MotionSemanticsPolicy.everyFrame`. When accessibility reads the child while the identity flies here: by default where it is drawn, in every frame.
- `child`: `Widget?`. The widget below this widget in the tree.

### MotionSourceBox

Parameters of `MotionSourceBox`:

- `source`: `MotionSource`, required. The source shown.
- `borderRadius`: `BorderRadiusGeometry`, by default `BorderRadius.zero`. The source's corners.
- `measureBorderRadius`: `BorderRadius? Function(RenderBox box)?`. Measures the source's corners where only layout tells them, as those of a capsule in [`child`](https://api.flutter.dev/flutter/widgets/SingleChildRenderObjectWidget/child.html): given the render box of this widget, laid out, each time a presentation asks where the source is. Where it answers null, or is null, the corners are `borderRadius`.
- `child`: `Widget?`. The widget below this widget in the tree.

### MotionCopy

Parameters of `MotionCopy`:

- `child`: `Widget`, required. What is built a second time.
- `enabled`: `bool`, by default `true`. Whether `child` is a copy. False keeps the widget in the tree, and with it the state in `child`, where a build turns into the only one; in a copy around this one `child` stays a copy.
- `standsIn`: `bool`, by default `false`. Whether the copy has taken the place of what it copies, as a card that is lifted off its page: what is in `child` says where it is, as anywhere, and leaves to the first build only what one of the two can have.
- `leasedShown`: `ValueListenable<double>?`. How much of a `MotionSource` in `child` shows in the copy while a presentation leases it, from 0 to 1; null for none, as in its other places.

- MatchMembership: A `MatchParticipant`'s place in the identity it takes part in, from `MatchMembership.join` to `leave`.
- MatchParticipant: A participant of a matched identity that is no box of its own, such as one shape among those a render object draws: it says where it is and draws the identity where its `MatchMembership` presents it.
- MatchPolicy: How a matched identity's geometry moves when its owner changes: the animations its rect and corners fly on.
- MatchRole: What a `Matched` does with its identity.
- Matched: Gives [`child`](https://api.flutter.dev/flutter/widgets/SingleChildRenderObjectWidget/child.html) an identity, `id` in `namespace`, that its geometry keeps across the tree: when another `Matched` with the same identity appears, it takes the identity and flies from where this one was presented to where it is laid out.
- MatchedParticipant: What a `Matched` takes part in its identity as: its box says where it is laid out, presented and shown, and a subclass answers what `MatchParticipant` leaves open, how the identity comes in and goes.
- MatchedZoom: The parts a zoom's source and its page share, such as a cover and a title: each `Matched` of the `MatchedZoomPart.look` and the one of the same identity in the `MatchedZoomPart.page` stand at one place, `progress` of the way from the first to the second.
- MatchedZoomPart: Which part of a zoom a `MatchedZoomScope` holds.
- MatchedZoomScope: Puts `child` in a zoom out of `source`, as the `part` it is.
- MotionCopy: Marks `child` as a copy: a second build of what stands elsewhere, as a presentation draws its source once more while that fades into something else.
- MotionNamespace: A space of identities for `Matched`: the same id in two namespaces is two identities.
- MotionNamespaceScope: Gives the `Matched` widgets below it a `namespace` of their own.
- MotionRect: A rect on a `RectAnimation`: its center, width and height each on their own animation.
- MotionSource: The identity of what a presentation grows out of, held like a `LayerLink`: a `MotionSourceBox` or a zone of an `InputZones` host (`InputZonesController.sourceOf`) shows it, a presentation leases it.
- MotionSourceBox: Shows `source` around [`child`](https://api.flutter.dev/flutter/widgets/SingleChildRenderObjectWidget/child.html): it reports where the source is and paints nothing while a presentation leases it.
- MotionSourceView: A view of a `MotionSource`: it shows where the source is and hides while a presentation leases it.
- RectAnimation: The animations of a rect, per axis: the center on one, the width and the height on their own (a pulse that swells one axis, a height that settles as it is measured).
- RectVelocity: How fast a rect moves, per second: its `center` and its `size`, each axis on its own.
- SourceGeometry: A place on screen and how it moves: where a presentation grows from, where a matched identity is presented.
- Sourced: A motion that grows out of a source and back into it: the shell tells it where the source is when it commits and in every frame's resolve phase after that, before paint.
- showMotionFlight: Sends `child` from one place to another, over everything between them: a cheer that flies from a button to a friend's count, a coin into a purse, a thing into the bag.
