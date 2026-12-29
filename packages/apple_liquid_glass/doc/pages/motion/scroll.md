---
title: Moving with a scroll
words: snap to item, mouse wheel, snapping list, scrollTargetBehavior, viewAligned, parallax, carousel, CarouselView, collapsing header, scroll animation
names: MotionFollow, MotionScroll, MotionScrollPhase, MotionScrollPlace, MotionScrollPosed, PagingPhysics, RenderMotionFollowMixin, ScrollDeceleration, ScrollGlide, ScrollHandoff, ScrollHandoffController, ScrollHandoffRegion, ScrollStep, ScrollToTopCurve, SliverJumpList, SnapScrollPhysics, WheelScrollPhysics, WholePixelScrollPhysics, followsMotion, revealOffsetOf, scrollOffsetOf
---

# Moving with a scroll

Read a scroll view as a motion, so headers, backgrounds and bars follow the content in the frame it moves in.

*Recording: A page about a mountain trail scrolls. Its tall photo shrinks into a slim, blurred bar and the big title into a small one; scrolled back past the top, the photo stretches.*

```dart
final _scroll = MotionScroll();

late final _height = _scroll.select(
  (scroll) => math.max(_short, _tall - (scroll.metrics?.pixels ?? 0)),
);
late final _title = _scroll.select((_) {
  final gone = Ramp.fraction(_height.value, _tall, _short);
  return MotionPose(scale: 1 - 0.42 * gone, offset: Offset(0, 6 * gone));
});
late final _mist = _scroll.select(
  (_) => 9 * Ramp.fraction(_height.value, 200, _short),
);

@override
Widget build(BuildContext context) => MotionScope(
  motion: _scroll,
  child: NotificationListener<Notification>(
    onNotification: _scroll.handle,
    child: Stack(
      children: [
        ListView(
          padding: const EdgeInsets.only(top: _tall),
          children: [for (var km = 1; km < 13; km++) _Stage(km)],
        ),
        MotionDriven(
          template: () => SizedBox(height: _height.value),
          child: _Header(title: _title, mist: _mist),
        ),
      ],
    ),
  ),
);
```

The whole demo: [`motion_scroll/header.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_scroll/header.dart).

The height of the photo, its blur and the size of the title all come from one number: how far the
page is scrolled. `MotionScroll` gives you the scroll as a motion. Anything you can say about it is a
line of `select`, and moves without a build.

## Hear a scroll view

Make a `MotionScroll`, put its `handle` above the scroll view and hold it in a `MotionScope`:

```dart
final scroll = MotionScroll();
late final titleOpacity = scroll.select(
  (scroll) => Ramp.fraction(scroll.metrics?.pixels ?? 0, 40, 90),
);

Widget build(BuildContext context) => MotionScope(
  motion: scroll,
  child: NotificationListener<Notification>(
    onNotification: scroll.handle,
    child: Stack(
      children: [
        ListView(children: rows),
        MotionTransition(opacity: titleOpacity, child: title),
      ],
    ),
  ),
);
```

There is no `ScrollController` in it, so it works with a list that you don't own. It hears the
outermost scroll view under the listener; to follow an inner one, pass a `predicate`.

Write `NotificationListener<Notification>`, as above. A listener of `ScrollNotification` hears
nothing until the first scroll, since the size of the content comes in a notification of another type.

`metrics` is Flutter's `ScrollMetrics`: `pixels` is how far the content is scrolled and
`maxScrollExtent` where it ends. With bouncing physics `pixels` goes below 0 while the content is
pulled past the top. `metrics` is null until the first layout. `position` is the `ScrollPosition`
itself, for when you want to scroll the view.

The selections run in the frame the content moves in, before it paints. A header can't lag behind.

## Know who moves it

`phase` says what the content is doing:

Values of `MotionScrollPhase`:

- `idle`: At rest.
- `dragging`: A finger drags the content, or holds it after a drag.
- `decelerating`: The content glides on after a finger let go of it.
- `programmatic`: The app moves the content: `animateTo`, `jumpTo`, a scroll to the top.

`MotionScrollPhase.byUser` covers the two that a person causes, which is what a bar that shrinks on
the way down asks for: it shouldn't shrink because the app jumped to a message.

`glideTarget` is where a glide will end, known from the glide's second step and null when nothing glides.
Decide then whether a header will be open or closed, and let it move along with the content. A header that waits for the end of the scroll and corrects itself afterwards always looks late.

## Let an item look different by its place

A card that is largest in the middle, a photo that lags behind its frame, a row that fades as it leaves: here
it is the items themselves that change, each by where it stands. `MotionScrollPosed` goes around the item, and
`poseAt` says how it looks at a place:

*Recording: Record covers in a row that snaps. The one in the middle stands large and upright, and those beside it turn away, shrink and fade as they slide out.*

```dart
@override
Widget build(BuildContext context) => PageView.builder(
  controller: _pages,
  itemCount: _photos.length,
  itemBuilder: (context, i) => MotionScrollPosed(
    poseAt: (place) => MotionPose(
      scale: 1 - 0.38 * place.away,
      rotation: 0.16 * place.center,
      opacity: 1 - 0.6 * place.away,
    ),
    child: _Cover(_photos[i]),
  ),
);
```

The whole demo: [`motion_scroll/carousel.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_scroll/carousel.dart).

It needs no controller, no listener around the list and no width to multiply an index by. Items can differ in
size, be built lazily, and move because a row above them grew. The snapping is `PageView`'s own.

The `MotionScrollPlace` has two ways to say where the item is:

- `center` measures from the middle of the view: 0 there, -1 at the start, 1 at the end and further beyond them.
  `away` has no sign and stops at 1, for a look that doesn't care about the side.
- `phase` is 0 for as long as all of the item shows. It runs to -1 as the item leaves over the start, and to 1
  over the end.

```dart
MotionScrollPosed(
  poseAt: (place) => MotionPose(
    scale: 1 - 0.1 * place.phase.abs(),
    opacity: 1 - place.phase.abs(),
  ),
  child: row,
)
```

A pose moves its child by left and right, whichever way the list reads. `along` gives a move along the scroll,
which turns around with a list that runs from right to left. The photos here move against it:

*Recording: Postcards slide past sideways. The photo in each moves slower than its frame, as if it lay behind a window.*

```dart
@override
Widget build(BuildContext context) => ListView.separated(
  scrollDirection: Axis.horizontal,
  padding: const EdgeInsets.all(20),
  itemCount: _photos.length,
  separatorBuilder: (context, i) => const SizedBox(width: 16),
  itemBuilder: (context, i) => ClipRRect(
    borderRadius: BorderRadius.circular(22),
    child: SizedBox(
      width: 204,
      child: OverflowBox(
        maxWidth: 620,
        child: MotionScrollPosed(
          poseAt: (place) => MotionPose(
            offset: place.along(-110 * place.center),
          ),
          child: Image(
            image: _photos[i].image,
            width: 620,
            height: double.infinity,
            fit: BoxFit.cover,
          ),
        ),
      ),
    ),
  ),
);
```

The whole demo: [`motion_scroll/parallax.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_scroll/parallax.dart).

[`image`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L14) is in a file beside this one.

Under Reduce Motion an item wears the opacity of its pose and nothing else.

Something that flies over a list, such as a photo on its way to a row, has to go along when the list
scrolls. `scrollOffsetOf` adds up how far the scroll views around a render object have scrolled. Add
it to a point on the screen and you have the point in the content, which a scroll doesn't move. Keep
the flight there, and take the offset away again when you paint. `Matched` does this for its own
flights.

To scroll a part of the content into view yourself, such as the row the arrow keys reach, jump to
`revealOffsetOf`: the nearest offset at which it shows clear of the bars over the list. Its `rect` picks a
part of a tall box, such as one line of a text.

## Let a list pull what holds it

A card with a list in it, a player with its lyrics, a page that a pull past its top opens a drawer over: one
finger scrolls the content, and at the content's start it goes on to move what lies around. A scroll view takes
every drag along its axis that lands on it, so a `DragInteraction` around it hears nothing.

A `ScrollHandoffRegion` around the card hands those drags on. Give it the drag that already moves the card by its
header:

```dart
class const PulledCard({
  required final Widget header,
  required final List<Widget> rows,
  super.key,
}) extends StatefulWidget {
  @override
  State<PulledCard> createState() => _PulledCardState();
}

class _PulledCardState() extends State<PulledCard> {
  final _down = MotionValue<double>(0);
  var _from = 0.0;

  late final _pull = DragInteraction(
    axis: Axis.vertical,
    onStart: (drag) => _from = _down.value,
    onUpdate: (drag) => _down.target =
        (_from + drag.translation.dy).clamp(0, double.infinity),
    onEnd: (drag) {
      _down.velocity = drag.velocity.dy;
      withSpring(Spring.snappy, () => _down.target = 0);
    },
  );
  late final _handoff = ScrollHandoff.drag(
    _pull,
    isAway: () => _down.value > 0,
  );

  @override
  Widget build(BuildContext context) => MotionTransition(
    translateY: _down,
    child: ScrollHandoffRegion(
      handoff: _handoff,
      child: InputRegion(
        interactions: [_pull],
        child: Column(
          children: [
            widget.header,
            Expanded(child: ListView(children: widget.rows)),
          ],
        ),
      ),
    ),
  );
}
```

- A finger that moves toward the start of content that stands there pulls. On its way back the card comes home
  first, and then the content scrolls again.
- `isAway` answers whether the card is out of its place. While it is, a finger on the list moves the card wherever
  the list stands, so a card that still flies home can be caught by its content.
- A list the app scrolls or takes away under the finger cancels the pull: the drag's `onCancel` hears it, or its
  `onEnd`, at no speed, where it has none.
- The drag's callbacks get the travel and the velocity along the scroll's axis, in the finger's own directions, and
  no positions.

It makes no difference which `controller` a scroll view has, or how deep in the card it lies. The nearest region
along its axis has its drags, so a region with `ScrollHandoff.none` around one list leaves that list its own, as a
refresh indicator in it needs. Where one list alone pulls, a `ScrollHandoffController.drag` as its `controller`
does the same with no region.

A sheet of the package moves by the same region. For rules of your own, such as a card that grows before its
content scrolls up, extend `ScrollHandoff`. At every move it answers how much of it the container takes, and the
content scrolls by the rest: a fast finger brings a list to its start in the middle of a move.

## Paint from a motion

A render object can hear motion values by itself. With `RenderMotionFollowMixin` it names in
`motionFollow.hear` what it listens to, and the mixin listens while the object is attached and
`following` is on. The widget sets `following` to `followsMotion(context)`, which is false where
tickers are muted:

```dart
class const Dim({
  required final ValueListenable<double> amount,
  super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderDim createRenderObject(BuildContext context) =>
      RenderDim(amount)..following = followsMotion(context);

  @override
  void updateRenderObject(BuildContext context, RenderDim renderObject) =>
      renderObject
        ..amount = amount
        ..following = followsMotion(context);
}

class RenderDim(var ValueListenable<double> _amount)
    extends RenderProxyBox
    with RenderMotionFollowMixin {
  this {
    motionFollow.hear([(_amount, markNeedsPaint)]);
  }

  set amount(ValueListenable<double> value) {
    _amount = value;
    motionFollow.hear([(_amount, markNeedsPaint)]);
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final shade = Color.fromRGBO(0, 0, 0, _amount.value);
    context.canvas.drawRect(offset & size, Paint()..color = shade);
  }
}
```

An object that moves its child through `applyPaintTransform` tells a screen reader of it with
`markNeedsSemanticsAtRest`, in the same callback as `markNeedsPaint`. The child is then read where it
comes to rest, and twice a second on a longer way.

An element or a `State` keeps a `MotionFollow` for the same job, and calls its `attach` and `detach`:
`MotionFollow.render` hears in time for paint, and `MotionFollow.widget` outside the build, where
`setState` is allowed.

## Scroll by the same laws

These are the numbers behind a native scroll, for a surface you scroll yourself: a canvas, a map, a
wheel. All are measured on iOS.

- `ScrollDeceleration` slows a flick down. `ScrollDeceleration.normal` is a list's,
  `ScrollDeceleration.fast` stops sooner. `landingOffset` says where it will stop. `step` advances an
  offset and a speed by the seconds you give it, bounces at the ends unless you turn that off, and
  returns a `ScrollStep`.
- `PagingPhysics` picks the page a release goes to. Faster than 300 points a second turns the page,
  slower goes to the nearer one. `PagingPhysics.defaultSpring` takes it there.
- `ScrollToTopCurve` is the way back up at a tap on the status bar. It covers half of any distance in
  0.07 s and nine tenths in 0.24 s, and takes the rest of its 1.6 s to settle.

```dart
void scrollToTop() => controller.animateTo(
  0,
  duration: ScrollToTopCurve.duration,
  curve: const ScrollToTopCurve(),
);
```

```dart
const physics = PagingPhysics();
final page = physics.targetPage(
  offset: 410,
  velocity: 120,
  pageExtent: 390,
  pageCount: 5,
);
```

## Jump across thousands of rows

Flutter's `SliverList` lays out every row between where the scroll was and where it goes. By hand that is a
few rows a frame. By a jump from the first to the last of 5,000 it is all of them, and the app stands still
for seconds. `SliverJumpList` takes the same delegate or builder and starts anew at the row that should stand
there, by the mean height of the rows it has:

```dart
CustomScrollView(
  controller: scroll,
  slivers: [
    SliverJumpList.builder(
      itemCount: entries.length,
      itemBuilder: (context, index) => EntryRow(entries[index]),
    ),
  ],
)
```

While all of it is out of view it holds no row either, only its length, so a page of many lists builds the ones
you see. `SliverList` keeps a row of each.

`GlassSliverListSection`, `SliverMotionList` and `RawGlassList` do so already. Where all rows have one height,
Flutter's `SliverFixedExtentList` knows each place exactly.

## Rest on an item

A `PageView` turns one page at a throw. In a strip of days, photos or cards a hard throw should pass many, slow down
as a list does, and still come to rest with one in its place:

*Recording: A strip of days slides under a lens of clear glass that stands still. A throw sends a week past; they slow down and one comes to rest in the lens, larger than the others. A throw back does the same.*

```dart
@override
Widget build(BuildContext context) => SizedBox(
  height: 92,
  child: LayoutBuilder(
    builder: (context, constraints) => Stack(
      alignment: Alignment.center,
      children: [
        ListView.builder(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          physics: const SnapScrollPhysics(extent: _day),
          // The first day and the last one reach the lens too.
          padding: EdgeInsets.symmetric(
            horizontal: math.max(0, (constraints.maxWidth - _day) / 2),
          ),
          itemExtent: _day,
          itemCount: 31,
          itemBuilder: (context, index) => MotionScrollPosed(
            poseAt: (place) {
              final near = 1 - (place.center.abs() * 5).clamp(0.0, 1.0);
              return MotionPose(
                scale: 0.85 + 0.3 * near,
                opacity: 0.55 + 0.45 * near,
              );
            },
            child: _Day(name: _names[index % 7], date: index + 1),
          ),
        ),
        const IgnorePointer(
          child: GlassSurface(
            glass: Glass.clear(),
            shape: LiquidRoundedSuperellipse(radius: 26),
            child: SizedBox(width: _day + 8, height: 88),
          ),
        ),
      ],
    ),
  ),
);
```

The whole demo: [`motion_scroll/week.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_scroll/week.dart).

`SnapScrollPhysics` takes the distance from one item to the next. The throw goes as far as it would without it, give
or take half an item. The offset at rest is a whole number of extents, so the padding decides where an item stands: in
the middle of the view here, at its start with none. `MotionScroll.glideTarget` knows the item from the glide's second
step.

- It answers a throw. The way past an end and back is still that of the physics it stands over, the platform's own
  unless you give a `parent`.
- A mouse wheel goes to the next item with a step of any length. Steps close after each other, as two fingers on a
  trackpad make on the web, go to the item nearest to where they add up to. Physics of your own that rest on something
  get this from `WheelScrollPhysics`.

## Scroll by whole pixels

Flutter moves a list by fractions of a pixel, and iOS by whole ones. Glass cares: on a card that scrolls along
with it, a whole step shows the picture of the frame before, so the glass is moved and not drawn. A fraction
of a step changes every pixel under it.

The scroll views of a `GlassPageScaffold`, a `GlassContentScroll` and a `GlassPageView` move by whole pixels already. Give any
other one `WholePixelScrollPhysics`, over the physics it had:

```dart
ListView(
  physics: const WholePixelScrollPhysics(parent: BouncingScrollPhysics()),
  children: rows,
)
```

A list with physics of its own that answer a drag, such as `BouncingScrollPhysics`, keeps to those alone, inside
one of these too. So wrap them there as well.

What a finger moves short of a pixel counts toward its next step, and the content is never more than half a
pixel off the finger. `jumpTo`, `animateTo` and a mouse wheel move the content as they say.
[Keep glass for what floats](guide/performance#keep-glass-for-what-floats) has what it saves.

## Reference

### MotionScrollPosed

Parameters of `MotionScrollPosed`:

- `poseAt`: `MotionPose Function(MotionScrollPlace place)`, required. How the child looks at a place.
- `axis`: `Axis?`. The axis of the scroll view it follows, the nearest one's when null.
- `alignment`: `AlignmentGeometry`, by default `Alignment.center`. The point the child scales and turns about.
- `child`: `Widget?`. The widget below this widget in the tree.

### MotionScroll

Parameters of `MotionScroll`:

- `predicate`: `ScrollNotificationPredicate`, by default `defaultScrollNotificationPredicate`. Which scroll notifications the motion follows.
- `clock`: `MotionClock?`. The clock that steps the root on screen; the ambient forms of its values read it too.

- MotionFollow: What a host hears of its motion: each listenable of its heard list by its callback, while the host is attached and `following`.
- MotionScroll: One scroll view as a motion: its metrics and phase as signals written as its notifications arrive, so a selection over it (a large title's fade, a bar that minimizes, an edge effect) follows the content without a listener of its own.
- MotionScrollPhase: What a scroll view's content is doing.
- MotionScrollPlace: Where a `MotionScrollPosed` stands in its scroll view, along the way it scrolls: before is where the content starts, the top of a list and the right of a row that reads from right to left.
- MotionScrollPosed: Draws [`child`](https://api.flutter.dev/flutter/widgets/SingleChildRenderObjectWidget/child.html) in the pose `poseAt` gives it for where it stands in the scroll view around it: a card that grows as it nears the middle, a photo that lags behind its frame, a row that fades as it leaves.
- PagingPhysics: UIKit `UIScrollView.isPagingEnabled` and `UIPageViewController` page target selection and settling spring.
- RenderMotionFollowMixin: A render object that hears its motion through `motionFollow` while it is attached and `following`: the follow attaches after the render object and detaches before it.
- ScrollDeceleration: UIKit `UIScrollView` exponential deceleration and unified edge-bounce physics (`UIScrollView.DecelerationRate`).
- ScrollGlide: A throw that comes to rest on the stop it is sent to: it leaves at the speed the value has and slows down as a scroll view does, at the rate that ends it there.
- ScrollHandoff: What a drag of a scroll view asks of the container around it, which it moves in place of the content: a sheet that comes down once its list is at the top, a player that a flick of its lyrics puts away.
- ScrollHandoffController: The controller of a scroll view whose drags move what lies around it: one finger pulls the container, and on the way back scrolls the content.
- ScrollHandoffRegion: Hands the drags of the scroll views in `child` to the container around them, whatever controller each has: one of its own, that of a route in a nested navigator, or a coordinator's, as in a `NestedScrollView`.
- ScrollStep: Result of a single `ScrollDeceleration.step`.
- ScrollToTopCurve: UIKit's status-bar tap scroll-to-top curve (`UIScrollView.scrollsToTop`).
- SliverJumpList: A [`SliverList`](https://api.flutter.dev/flutter/widgets/SliverList-class.html) that a jump across thousands of rows does not lay out all of.
- SnapScrollPhysics: Scroll physics that let a scroll run out as any list does, and rest with an item in its place: a week of days under a lens that stands still, a strip of photos, a row of cards.
- WheelScrollPhysics: Scroll physics that rest on items or pages, and that a mouse wheel moves on from one to the next.
- WholePixelScrollPhysics: Scroll physics that move the content by whole device pixels, on the physics they stand over.
- followsMotion: Whether what is built at `context` follows its motion: false under a muted `TickerMode`, where a host stops hearing its motion so that nothing it shows keeps the clock stepping, and reads it again when the ticker runs again.
- revealOffsetOf: The offset nearest to `from`, where `position` is when null, that shows `box` clear of the bars over its scroll view, which cover `covered` of it.
- scrollOffsetOf: How far the scroll views `node` is in have scrolled their content from its start, `node` itself included where it is one, up to `ancestor` (left out) or the view when null.
