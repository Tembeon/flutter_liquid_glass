---
title: Hold to confirm
---

# Hold to confirm

A round glass button whose ring fills while a finger holds it, and which acts only once the ring is full.

*Recording: A finger lets go early and the ring runs back. Held again, the ring closes around the padlock, which opens and turns green.*

A tap does nothing here. Neither does a hold that ends early: the ring runs back and nothing
happened. It suits an action you would otherwise guard with an alert.

It stands on the raw level, on `RawGlassButton`, because a stock button acts when the finger leaves
and this one acts while the finger is still down. The core still brings the press, the lean, the
glow, the focus and the semantics. It also forgives a finger that drifts: the hold ends once the
finger is more than 70 points off the button, as a press does on iOS.

`HoldButton` isn't in the package. Copy it from the file at the end of this page.

## Worth taking

**Let the animation decide.** There is no timer. A `completion` hears `true` only if the value
arrived, and `false` if another change took it over first. Letting go is such a change, so an early
release cancels the action by itself. `TimingCurve` comes from
`package:apple_liquid_glass/motion.dart`, the button's core from `raw.dart` beside it, and the rest
from the package's main library:

```dart
withAnimation(
  TimingCurve.linear(duration: seconds),
  () => ring.target = 1,
  completion: (filled) {
    if (filled && held && mounted) onConfirmed();
  },
);
```

**Hear the press from the states.** The core writes `WidgetState.pressed` into the
`WidgetStatesController` it is given, so the look needs no gesture code of its own:

```dart
final held = states.value.contains(WidgetState.pressed);
```

**Leave a way in for those who cannot hold.** A key and a screen reader press the button without a
finger on it. For them `onPressed` acts at once, and after a finger it stays quiet:

```dart
onPressed: () {
  if (!held) onConfirmed();
},
```

`example/lib/looks/hold_button.dart`

See also: [Button](widgets/button), [Raw controls](widgets/raw), [MotionValue](motion/values),
[Water button](gallery/water-button).
