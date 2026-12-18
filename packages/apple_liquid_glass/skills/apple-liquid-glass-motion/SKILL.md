---
name: apple-liquid-glass-motion
description: >-
  Use when animating anything in an app on apple_liquid_glass, or writing
  motion of its own on the package's motion libraries (MotionValue,
  withSpring, Spring, MotionTransition, InputRegion, DragInteraction,
  Motion, Presentation, Matched, ManualMotionClock): springs that keep their velocity when
  interrupted, gestures, custom presentations, Reduce Motion, and testing
  motion frame by frame.
---

# Motion

Every widget of `apple_liquid_glass` moves on its motion libraries:
`package:apple_liquid_glass/motion.dart`, built on Flutter alone. The main
import exports the part an app needs; `motion/animation.dart`,
`motion/input.dart`, `motion/widgets.dart`, `motion/presentation.dart` and
`motion/testing.dart` import on their own.

## Rules

- A value that moves is a `MotionValue<T>`. Change it inside
  `withSpring(spring, () => value.target = ...)` (or `withAnimation` with
  any `MotionAnimation`) to animate; setting `target` outside one jumps,
  which is what a value under a finger wants.
- An interrupted motion continues from where it is, at the speed it has.
  Never restart an animation from its start value or reset its velocity.
- On release, hand the finger's velocity to the value
  (`value.velocity = details.velocity`) before springing it home.
- Draw moving values with `MotionTransition` (offset, scale, rotation,
  opacity on one composited layer) or `MotionDriven`, not with `setState`
  per frame: a frame of motion rebuilds no widget.
- `MotionValue<double>.asAnimation` hands a value to Flutter's transitions,
  such as `FadeTransition`.
- Springs: `Spring(duration:, bounce:)` in SwiftUI's terms,
  `Spring.response(response, dampingRatio:)` in UIKit's,
  `Spring.mass(stiffness:, damping:)` physically, and the presets
  `Spring.smooth`, `Spring.snappy`, `Spring.bouncy`, `Spring.interactive`.
  `TimingCurve` for UIKit's curves.
- Reduce Motion: give a motion its alternative (`Spring(reduced: ...)`); a
  value moves on it while Reduce Motion is on. A `MotionValue` of its own
  reads the platform's setting (Reduce Motion or disabled animations). A
  `Motion` in a `MotionScope` reads the nearest `MotionTraitsOverride`
  instead, which is how a subtree or a test turns it on. In a build, read it
  with `MotionTraitsOverride.of(context).reduceMotion`.
- Gestures are interactions in an `InputRegion`: `PressInteraction`,
  `TapInteraction`, `LongPressInteraction`, `DragInteraction`,
  `FollowInteraction`, side by side, or combined with `exclusively` and
  `sequenced`. Keyboard and accessibility commands arrive on the same path
  as touches.
- A motion of several values is a `Motion` subclass that `own`s its parts
  (`Presence`, `MotionRect`, `MotionValue`, ...) and exposes reads through
  `select`, each a `MotionSelection` for `MotionTransition` or for
  `GlassSurface.live(frame: ...)`.
- A custom overlay is a `Presentation` of a `Motion` that mixes in
  `Presented`, shown with `showPresentation` on a `PresentationRoute`,
  `PresentationPageRoute` or `PresentationPortal`. The shells handle focus,
  Escape, Back and screen readers.
- A widget that flies to its new place when the tree moves it is `Matched`
  with an `id` in a `MotionNamespace` (SwiftUI's `matchedGeometryEffect`).
  Glass that merges and splits is `GlassContainer` and `GlassIsland`.
- Every value runs on one `MotionClock`. In tests drive it by hand with
  `ManualMotionClock` (`motion/testing.dart`), or with
  `apple_liquid_glass_test`'s `settleMotion` and `runMotionClock` in widget
  tests.

## Examples

A value that springs and turns around mid-flight, on the main import:

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class Grow extends StatefulWidget {
  const Grow({super.key});

  @override
  State<Grow> createState() => _GrowState();
}

class _GrowState extends State<Grow> {
  final _scale = MotionValue<double>(1);

  void _toggle() => withSpring(
    Spring.bouncy,
    () => _scale.target = _scale.target == 1 ? 1.5 : 1,
  );

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: _toggle,
    child: MotionTransition(
      scale: _scale,
      child: const SizedBox.square(
        dimension: 80,
        child: ColoredBox(color: Color(0xFF007AFF)),
      ),
    ),
  );
}
```

A puck that follows the finger and springs home with its velocity.
`InputRegion` and the interactions come from `motion.dart`:

```dart
import 'package:apple_liquid_glass/motion.dart';

class Puck extends StatefulWidget {
  const Puck({super.key});

  @override
  State<Puck> createState() => _PuckState();
}

class _PuckState extends State<Puck> {
  final _offset = MotionValue(Offset.zero);

  late final _drag = DragInteraction(
    onUpdate: (details) => _offset.target = details.translation,
    onEnd: (details) {
      _offset.velocity = details.velocity;
      withSpring(Spring.bouncy, () => _offset.target = Offset.zero);
    },
  );

  @override
  Widget build(BuildContext context) => InputRegion(
    interactions: [_drag],
    child: MotionTransition(
      offset: _offset,
      child: const SizedBox.square(
        dimension: 64,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Color(0xFFFF9500),
            shape: BoxShape.circle,
          ),
        ),
      ),
    ),
  );
}
```

A spring with a calmer alternative under Reduce Motion:

```dart
const settle = Spring(
  duration: 0.5,
  bounce: 0.3,
  reduced: Spring(duration: 0.3),
);

void moveTo(MotionValue<double> x, double to) =>
    withSpring(settle, () => x.target = to);
```

A custom presentation:

```dart
import 'package:apple_liquid_glass/motion.dart';

final class CardMotion extends Motion with Presented {
  CardMotion({super.clock});

  late final Presence _shown = own(Presence(openAnimation: Spring.snappy));

  late final MotionSelection<double> opacity = select((m) => m._shown.opacity);

  late final MotionSelection<double> scale = select(
    (m) => 0.9 + 0.1 * m._shown.progress,
  );

  @override
  PresenceStatus get presence => _shown.status;

  @override
  void open(double t) => _shown.open(t);

  @override
  bool leave(double t) {
    _shown.leave(t);
    return true;
  }
}

Future<void> showCard(BuildContext context) => showPresentation(
  context,
  PresentationRoute(
    presentation: Presentation<void, CardMotion>(
      motion: (environment) => CardMotion(clock: environment.clock),
      dim: (motion) => 0.3 * motion.opacity.value,
      semanticsLabel: 'Card',
      builder: (context, motion) => Center(
        child: MotionTransition(
          opacity: motion.opacity,
          scale: motion.scale,
          child: GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: const SizedBox(
              width: 240,
              height: 160,
              child: ColoredBox(color: Color(0xFFFFFFFF)),
            ),
          ),
        ),
      ),
    ),
  ),
);
```

A unit test on a clock that moves only when told to:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';

void main() {
  test('the width springs to 200', () {
    final clock = ManualMotionClock();
    final width = MotionValue<double>(100, clock: clock);
    withSpring(Spring.snappy, () => width.target = 200);

    clock.advanceTo(0.1);
    expect(width.value, greaterThan(100));

    clock.advanceTo(2);
    expect(width.value, closeTo(200, 1));
  });
}
```
