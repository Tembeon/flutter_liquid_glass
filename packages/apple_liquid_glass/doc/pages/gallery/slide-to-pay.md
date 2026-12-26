---
title: Slide to pay
words: slide to confirm, swipe to pay, slide to unlock, swipe button, wallet, card stack, stack of cards, fan out, bank card, payment, credit card
---

# Slide to pay

A hand of cards that fans out at a tap, and a payment that waits for a finger to slide a knob to the end of its track.

*Recording: A tap fans three bank cards out, a tap on the last one picks it and the hand closes. A finger slides a round knob along a glass track until it turns into a check mark, a toast says 42.50 paid, and the knob slides home.*

```dart
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/rendering.dart' show SemanticsProperties;
import 'package:flutter/widgets.dart';

class const PayCard(final String name, final String left, final Color color);

const wallet = [
  PayCard('Everyday', '2,846.50', Color(0xFFB4472A)),
  PayCard('Travel', '431.20', Color(0xFF2F5D50)),
  PayCard('Shared', '762.10', Color(0xFF4B4A6B)),
];

class const PayPage({super.key}) extends StatefulWidget {
  @override
  State<PayPage> createState() => _PayPageState();
}

class _PayPageState() extends State<PayPage> {
  var _card = 0;

  void _paid() => showGlassToast(
    context: context,
    toast: GlassToast(
      title: const Text('42.50 paid'),
      subtitle: Text('From ${wallet[_card].name}'),
    ),
  );

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: const GlassNavigationBar(title: Text('Pay')),
    child: GlassSafeAreaBar(
      edge: AxisDirection.down,
      bar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: SlideToConfirm(label: 'Slide to pay', onConfirmed: _paid),
      ),
      child: ListView(
        children: [
          CardHand(
            selected: _card,
            onSelected: (card) => setState(() => _card = card),
          ),
          GlassListSection(
            children: [
              const GlassListRow(
                title: Text('Corner Bakery'),
                detail: Text('42.50'),
              ),
              GlassListRow(
                title: const Text('From'),
                detail: Text(wallet[_card].name),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// The cards, one on the other. A tap fans them out, and a tap on one of
/// them picks it and gathers the hand again.
class const CardHand({
  required final int selected,
  required final ValueChanged<int> onSelected,
  super.key,
}) extends StatefulWidget {
  @override
  State<CardHand> createState() => _CardHandState();
}

class _CardHandState() extends State<CardHand> {
  var _open = false;

  MotionPose _poseOf(int i) {
    final away = (i - widget.selected).abs();
    if (!_open) {
      return MotionPose(
        offset: Offset(0, -10.0 * away),
        scale: 1 - 0.06 * away,
      );
    }
    final mirror = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    final side = (i - (wallet.length - 1) / 2) * mirror;
    return MotionPose(
      offset: Offset(side * 52, 14 * side * side - (away == 0 ? 20 : 0)),
      rotation: side * 0.17,
      scale: 0.75,
    );
  }

  // A key or a screen reader reaches a covered card too, and picks it at once.
  void _press(int i) {
    final fans = !_open && i == widget.selected;
    if (!fans) widget.onSelected(i);
    setState(() => _open = fans);
  }

  @override
  Widget build(BuildContext context) {
    int away(int i) => (i - widget.selected).abs();
    final order = [for (final (i, _) in wallet.indexed) i]
      ..sort((a, b) => away(b) - away(a));
    return SafeArea(
      top: false,
      bottom: false,
      minimum: const EdgeInsets.fromLTRB(24, 44, 24, 24),
      child: Center(
        child: SizedBox(
          width: 310,
          height: 195,
          child: Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              // The picked card comes last, over its neighbors.
              for (final i in order)
                MotionPosed(
                  key: ValueKey(i),
                  pose: _poseOf(i),
                  animation: const Spring(duration: 0.45, bounce: 0.25),
                  alignment: Alignment.bottomCenter,
                  child: RawGlassButton(
                    onPressed: () => _press(i),
                    isSelected: i == widget.selected,
                    semanticLabel: '${wallet[i].name}, ${wallet[i].left} left',
                    builder: (context, details) => GlassHighlightPaint(
                      statesListenable: details.statesListenable,
                      shape: const LiquidRoundedSuperellipse(radius: 22),
                      child: details.label,
                    ),
                    child: _Face(wallet[i]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class const _Face(final PayCard card) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: card.color,
      shadows: const [BoxShadow(color: Color(0x40000000), blurRadius: 14)],
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(22)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(20),
      // The print on a card keeps its size, as on a real one.
      child: MediaQuery.withNoTextScaling(
        child: DefaultTextStyle(
          style: GlassTheme.textStyleOf(
            context,
            GlassTextRole.title2,
          ).copyWith(color: const Color(0xFFFFFFFF)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(card.name), const Spacer(), Text(card.left)],
          ),
        ),
      ),
    ),
  );
}

/// A knob that has to reach the far end of its track. A key and a screen
/// reader, which cannot slide, confirm at once.
class const SlideToConfirm({
  required final String label,
  required final VoidCallback onConfirmed,
  super.key,
}) extends StatefulWidget {
  @override
  State<SlideToConfirm> createState() => _SlideToConfirmState();
}

class _SlideToConfirmState() extends State<SlideToConfirm> {
  static const _height = 64.0;
  static const _knob = 54.0;

  final _states = WidgetStatesController();
  var _travel = 0.0;
  var _done = false;

  final _way = MotionValue<double>(0);
  late final _shift = MotionSelection(
    () => Directionality.of(context) == TextDirection.rtl
        ? -_way.value
        : _way.value,
  );
  late final _hint = MotionSelection(
    () => (1 - 2 * _way.value / math.max(_travel, 1)).clamp(0.0, 1.0),
  );

  late final List<Interaction> _interactions = [
    DragInteraction(
      axis: Axis.horizontal,
      followsTextDirection: true,
      onUpdate: (drag) => _way.target = RubberBand(
        0,
        _travel,
        dimension: 12,
      ).apply(drag.translation.dx),
      onEnd: (drag) {
        _way.velocity = drag.velocity.dx;
        _way.value > _travel * 0.9 ? _confirm() : _back();
      },
      onCancel: (_) => _back(),
    ),
    CommandInteraction(onActivate: (_) => _confirm()),
  ];

  void _back() => withSpring(Spring.snappy, () => _way.target = 0);

  void _confirm() {
    setState(() => _done = true);
    withSpring(
      Spring.snappy,
      () => _way.target = _travel,
      onComplete: (arrived) {
        if (!arrived || !mounted) return;
        MotionHaptic.success.play(context);
        widget.onConfirmed();
        setState(() => _done = false);
        withSpring(Spring.smooth, () => _way.target = 0, delay: 0.6);
      },
    );
  }

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tint = GlassTheme.tintOf(context);
    return InputRegion(
      interactions: _interactions,
      statesController: _states,
      enabled: !_done,
      semantics: SemanticsProperties(label: widget.label, button: true),
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            _travel = constraints.maxWidth - _height;
            return GlassSurface(
              statesListenable: _states,
              child: SizedBox(
                height: _height,
                child: Stack(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: _height),
                      child: Center(
                        child: MotionTransition(
                          opacity: _hint,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(widget.label),
                          ),
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      start: (_height - _knob) / 2,
                      top: (_height - _knob) / 2,
                      width: _knob,
                      height: _knob,
                      child: MotionTransition(
                        translateX: _shift,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: tint,
                            shape: BoxShape.circle,
                          ),
                          child: MotionContentTransition(
                            child: Icon(
                              key: ValueKey(_done),
                              _done
                                  ? CupertinoIcons.checkmark
                                  : CupertinoIcons.chevron_forward,
                              color: GlassTheme.contentColorOf(context)(tint),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
```

`CardHand` takes the card that is picked and says which one a tap picked. `SlideToConfirm` takes a label and
calls `onConfirmed` once the knob is at the end. Neither knows of the other, so copy the one you need.

## How it is built

### The hand

Each card has one look while the hand is closed and another while it is open. The look follows from two
values of the state, so it is worked out in the build:

[`blocks/slide_to_pay.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/slide_to_pay.dart)

```dart
MotionPose _poseOf(int i) {
  final away = (i - widget.selected).abs();
  if (!_open) {
    return MotionPose(
      offset: Offset(0, -10.0 * away),
      scale: 1 - 0.06 * away,
    );
  }
  final mirror = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
  final side = (i - (wallet.length - 1) / 2) * mirror;
  return MotionPose(
    offset: Offset(side * 52, 14 * side * side - (away == 0 ? 20 : 0)),
    rotation: side * 0.17,
    scale: 0.75,
  );
}
```

`MotionPosed` moves a card there whenever a build says another pose. A tap in the middle turns the cards
around at the speed they have, and there is no value to keep and nothing to dispose:

[`blocks/slide_to_pay.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/slide_to_pay.dart)

```dart
@override
Widget build(BuildContext context) {
  int away(int i) => (i - widget.selected).abs();
  final order = [for (final (i, _) in wallet.indexed) i]
    ..sort((a, b) => away(b) - away(a));
  return SafeArea(
    top: false,
    bottom: false,
    minimum: const EdgeInsets.fromLTRB(24, 44, 24, 24),
    child: Center(
      child: SizedBox(
        width: 310,
        height: 195,
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            // The picked card comes last, over its neighbors.
            for (final i in order)
              MotionPosed(
                key: ValueKey(i),
                pose: _poseOf(i),
                animation: const Spring(duration: 0.45, bounce: 0.25),
                alignment: Alignment.bottomCenter,
                child: RawGlassButton(
                  onPressed: () => _press(i),
                  isSelected: i == widget.selected,
                  semanticLabel: '${wallet[i].name}, ${wallet[i].left} left',
                  builder: (context, details) => GlassHighlightPaint(
                    statesListenable: details.statesListenable,
                    shape: const LiquidRoundedSuperellipse(radius: 22),
                    child: details.label,
                  ),
                  child: _Face(wallet[i]),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
```

A card is a `RawGlassButton`: the press, the keys and the semantics of a button, with the card for its look.

### The knob

The finger drives a `MotionValue`, from 0 to the length of the track:

[`blocks/slide_to_pay.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/slide_to_pay.dart)

```dart
final _way = MotionValue<double>(0);
late final _shift = MotionSelection(
  () => Directionality.of(context) == TextDirection.rtl
      ? -_way.value
      : _way.value,
);
late final _hint = MotionSelection(
  () => (1 - 2 * _way.value / math.max(_travel, 1)).clamp(0.0, 1.0),
);

late final List<Interaction> _interactions = [
  DragInteraction(
    axis: Axis.horizontal,
    followsTextDirection: true,
    onUpdate: (drag) => _way.target = RubberBand(
      0,
      _travel,
      dimension: 12,
    ).apply(drag.translation.dx),
    onEnd: (drag) {
      _way.velocity = drag.velocity.dx;
      _way.value > _travel * 0.9 ? _confirm() : _back();
    },
    onCancel: (_) => _back(),
  ),
  CommandInteraction(onActivate: (_) => _confirm()),
];

void _back() => withSpring(Spring.snappy, () => _way.target = 0);

void _confirm() {
  setState(() => _done = true);
  withSpring(
    Spring.snappy,
    () => _way.target = _travel,
    onComplete: (arrived) {
      if (!arrived || !mounted) return;
      MotionHaptic.success.play(context);
      widget.onConfirmed();
      setState(() => _done = false);
      withSpring(Spring.smooth, () => _way.target = 0, delay: 0.6);
    },
  );
}
```

- The `RubberBand` lets the knob give a little past the end.
- Let go early, and it springs back at the speed the finger had.
- The payment waits for the `onComplete` of the last stretch. It hears `true` only when the knob has arrived.

## Accessibility

A key and a screen reader cannot slide, so for them the track is a button. If a press by mistake would cost
your users money, ask [for a confirmation](widgets/alert) in `onActivate`, before `_confirm`.
In a right-to-left layout the knob starts at the right: `followsTextDirection` turns the drag around, and
`_shift` the drawing.

## Take it further

- To wait for a server, keep the knob at the end: leave out the way back and set `_done` to false when the
  answer is there.
- For a hold in place of a slide, take the [hold button](gallery/hold-button).
- To ask for the amount first, in steps, put a [navigator into a sheet](widgets/sheet#navigate-inside-it) and
  [check each form](widgets/text-field#check-a-form).

The parts of this page: [transitions](motion/transitions), [presses, drags and holds](motion/gestures),
[velocity and rubber bands](motion/follow) and [bars of your own](widgets/safe-area-bar).
