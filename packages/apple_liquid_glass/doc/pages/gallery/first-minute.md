---
title: A first minute
words: onboarding, welcome, intro, introduction, walkthrough, morph, shape morph
---

# A first minute

Welcome pages that a finger scrubs through, under one body of glass that stays. It goes from a heart to a drop to a card, and turns back with the finger at any point.

*Recording: A heart of red glass over northern lights. A finger pulls the page aside, and the heart gives, loses its notch and is a teal drop by the time the next words stand still. Another pull widens the drop into a violet card with a moon on it. Two pulls back bring the drop and then the heart.*

```dart
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

/// What the glass is on one page: where, how large, in which outline and color.
class const Station({
  required final Alignment at,
  required final Size size,
  required final LiquidShape shape,
  required final Color tint,
  required final IconData icon,
}) {
  /// What it is on the way from [a] to [b].
  factory Station.lerp(Station a, Station b, double t) => Station(
    at: Alignment.lerp(a.at, b.at, t)!,
    size: Size.lerp(a.size, b.size, t)!,
    shape: ShapeBorder.lerp(a.shape, b.shape, t)! as LiquidShape,
    tint: Color.lerp(a.tint, b.tint, t)!,
    icon: t < 0.5 ? a.icon : b.icon,
  );
}

const _stations = [
  Station(
    at: Alignment(0, -0.3),
    size: Size(200, 190),
    shape: LiquidPathShape(_heart),
    tint: Color(0x80FF2D55),
    icon: CupertinoIcons.waveform_path_ecg,
  ),
  Station(
    at: Alignment(0.55, -0.55),
    size: Size(130, 170),
    shape: LiquidPathShape(_drop),
    tint: Color(0x8000C7BE),
    icon: CupertinoIcons.timer,
  ),
  Station(
    at: Alignment(0, -0.35),
    size: Size(280, 120),
    shape: LiquidRoundedSuperellipse(radius: 40),
    tint: Color(0x805856D6),
    icon: CupertinoIcons.moon_stars_fill,
  ),
];

Path _heart(Size size) {
  final Size(width: w, height: h) = size;
  return Path()
    ..moveTo(w / 2, h)
    ..cubicTo(-w * 0.35, h * 0.5, w * 0.1, -h * 0.25, w / 2, h * 0.2)
    ..cubicTo(w * 0.9, -h * 0.25, w * 1.35, h * 0.5, w / 2, h)
    ..close();
}

Path _drop(Size size) {
  final Size(width: w, height: h) = size;
  return Path()
    ..moveTo(w / 2, 0)
    ..cubicTo(w * 0.55, h * 0.2, w, h * 0.42, w, h * 0.66)
    ..arcToPoint(
      Offset(0, h * 0.66),
      radius: Radius.elliptical(w / 2, h * 0.34),
    )
    ..cubicTo(0, h * 0.42, w * 0.45, h * 0.2, w / 2, 0)
    ..close();
}

class const FirstMinute({required final VoidCallback onDone, super.key})
    extends StatefulWidget {
  @override
  State<FirstMinute> createState() => _FirstMinuteState();
}

class _FirstMinuteState() extends State<FirstMinute> {
  static const _words = [
    ('Your day has a pulse', 'See what moves it, hour by hour.'),
    ('Drink before you are thirsty', 'A tap when it has been too long.'),
    ('And sleep on it', 'The night counts as much as the run.'),
  ];

  final _pages = PageController();

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  final _scroll = MotionScroll();

  /// How far along the pages the finger is, from 0 to the last.
  late final _page = _scroll.select((scroll) {
    final metrics = scroll.metrics;
    if (metrics == null || metrics.viewportDimension == 0) return 0.0;
    return (metrics.pixels / metrics.viewportDimension).clamp(
      0.0,
      _stations.length - 1.0,
    );
  });

  late final _icon = MotionSelection(
    () => _stations[_page.value.round()].icon,
  );

  var _room = Size.zero;

  late final _frame = MotionSelection(() {
    final from = math.min(_page.value.floor(), _stations.length - 2);
    final way = _page.value - from;
    final now = Station.lerp(_stations[from], _stations[from + 1], way);
    // Between two pages it gives, wide and flat, as something soft that is
    // pulled along.
    final give = 0.14 * math.sin(math.pi * way);
    return GlassFrame(
      rect: now.at.inscribe(now.size, Offset.zero & _room),
      shape: now.shape,
      tint: now.tint,
      scaleX: 1 + give,
      scaleY: 1 - give,
    );
  });

  void _next() {
    if (_page.value.round() == _stations.length - 1) return widget.onDone();
    _pages.nextPage(
      duration: GlassPageScrollPhysics.turnFromCodeDuration,
      curve: GlassPageScrollPhysics.turnFromCodeCurve,
    );
  }

  Widget _glass() => IgnorePointer(
    child: GlassSurface.live(
      frame: _frame,
      child: Center(
        child: ValueListenableBuilder(
          valueListenable: _icon,
          builder: (context, icon, _) => MotionContentTransition(
            child: Icon(
              icon,
              key: ValueKey(icon),
              size: 56,
              color: const Color(0xFFFFFFFF),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => MotionScope(
    motion: _scroll,
    child: LayoutBuilder(
      builder: (context, constraints) {
        _room = constraints.biggest;
        return Stack(
          fit: StackFit.expand,
          children: [
            NotificationListener<Notification>(
              onNotification: _scroll.handle,
              child: GlassPageView(
                controller: _pages,
                indexDisplay: GlassPageIndexDisplay.never,
                children: [
                  for (final (title, text) in _words) _Words(title, text),
                ],
              ),
            ),
            _glass(),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: MediaQuery.paddingOf(
                  context,
                ).add(const EdgeInsets.all(24)),
                child: GlassButton(
                  onPressed: _next,
                  child: const Text('Continue'),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class const _Words(final String title, final String text)
    extends StatelessWidget {
  static const _white = Color(0xFFFFFFFF);

  @override
  Widget build(BuildContext context) => Align(
    alignment: const Alignment(0, 0.45),
    child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: GlassTheme.textStyleOf(
              context,
              GlassTextRole.title1,
            ).copyWith(color: _white, fontWeight: FontWeight.w700),
          ),
          Text(
            text,
            textAlign: TextAlign.center,
            style: GlassTheme.textStyleOf(
              context,
              GlassTextRole.body,
            ).copyWith(color: _white),
          ),
        ],
      ),
    ),
  );
}

class const _Page() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Image(image: Photo.aurora.image, fit: BoxFit.cover),
      FirstMinute(onDone: () {}),
    ],
  );
}
```

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

The words are pages, and the glass is not on any of them. It lies over all three and asks how far they are turned.
`Photo` is this site's set of pictures. Put an image of yours in its place.

## How it is built

### Say what it is on each page

[`blocks/first_minute.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/first_minute.dart)

```dart
/// What the glass is on one page: where, how large, in which outline and color.
class const Station({
  required final Alignment at,
  required final Size size,
  required final LiquidShape shape,
  required final Color tint,
  required final IconData icon,
}) {
  /// What it is on the way from [a] to [b].
  factory Station.lerp(Station a, Station b, double t) => Station(
    at: Alignment.lerp(a.at, b.at, t)!,
    size: Size.lerp(a.size, b.size, t)!,
    shape: ShapeBorder.lerp(a.shape, b.shape, t)! as LiquidShape,
    tint: Color.lerp(a.tint, b.tint, t)!,
    icon: t < 0.5 ? a.icon : b.icon,
  );
}

const _stations = [
  Station(
    at: Alignment(0, -0.3),
    size: Size(200, 190),
    shape: LiquidPathShape(_heart),
    tint: Color(0x80FF2D55),
    icon: CupertinoIcons.waveform_path_ecg,
  ),
  Station(
    at: Alignment(0.55, -0.55),
    size: Size(130, 170),
    shape: LiquidPathShape(_drop),
    tint: Color(0x8000C7BE),
    icon: CupertinoIcons.timer,
  ),
  Station(
    at: Alignment(0, -0.35),
    size: Size(280, 120),
    shape: LiquidRoundedSuperellipse(radius: 40),
    tint: Color(0x805856D6),
    icon: CupertinoIcons.moon_stars_fill,
  ),
];
```

Each page has a place, a size, an outline and a color for the glass. `Station.lerp` finds what lies between two.
`ShapeBorder.lerp` turns [any outline into any other](renderer/path-shapes#turn-one-outline-into-another): a path into a
path, and a path into a rounded card.

Keep the functions of the paths at the top level. A closure made in `build` is a new outline each time, and the glass
measures it again.

### Let the pages drive it

[`blocks/first_minute.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/first_minute.dart)

```dart
final _scroll = MotionScroll();

/// How far along the pages the finger is, from 0 to the last.
late final _page = _scroll.select((scroll) {
  final metrics = scroll.metrics;
  if (metrics == null || metrics.viewportDimension == 0) return 0.0;
  return (metrics.pixels / metrics.viewportDimension).clamp(
    0.0,
    _stations.length - 1.0,
  );
});

late final _icon = MotionSelection(
  () => _stations[_page.value.round()].icon,
);

var _room = Size.zero;

late final _frame = MotionSelection(() {
  final from = math.min(_page.value.floor(), _stations.length - 2);
  final way = _page.value - from;
  final now = Station.lerp(_stations[from], _stations[from + 1], way);
  // Between two pages it gives, wide and flat, as something soft that is
  // pulled along.
  final give = 0.14 * math.sin(math.pi * way);
  return GlassFrame(
    rect: now.at.inscribe(now.size, Offset.zero & _room),
    shape: now.shape,
    tint: now.tint,
    scaleX: 1 + give,
    scaleY: 1 - give,
  );
});
```

A [`MotionScroll`](motion/scroll) hears the `GlassPageView`, and `_page` is where it stands, 1.4 on the way from the
second page to the third. The frame is worked out from that number and from nothing else. So the glass is under the
finger, not behind it: it stops when the finger rests, turns back with it, and lands as the page does.

`give` is one line that makes it soft. It widens and flattens between two pages and is itself again on each.

Nothing is built while a finger scrubs. The icon is swapped once, as the page passes the middle.

## What it costs

An outline that changes is measured anew in every frame, which a shape with round corners is not. One body of this size
is fine. For several, keep to `LiquidRoundedSuperellipse`s, whose radii change for nothing.

## Accessibility

- The glass is a picture and takes no touches. The words say it all, so there is nothing to read out for it.
- The words scroll where the text is too large for the page.
- Under Reduce Motion the glass still follows a finger, since that is the finger's own movement. Leave `give` out there if
  you like: `GlassTraits.of(context).reduceMotion` tells.

## Take it further

- Let the last page end in [a button that is held](gallery/hold-button).
- Put a [dial](motion/gestures#turn) on a page, for a goal. A finger that rests on it a moment turns it, and a quick
  swipe across it still turns the page.
- Give each station a `Glass` of its own, and cross from regular to clear with `Glass.lerp`.

The parts of this page: [page view](widgets/page-view), [GlassSurface](glass/surface),
[outlines](glass/outlines) and [moving with a scroll](motion/scroll).
