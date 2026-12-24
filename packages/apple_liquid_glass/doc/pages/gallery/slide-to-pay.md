---
title: Slide to pay
words: slide to confirm, swipe to pay, slide to unlock, swipe button, wallet, card stack, stack of cards, fan out, bank card, payment
---

# Slide to pay

A hand of cards that fans out at a tap, and a payment that waits for a finger to slide a knob to the end of its track.

*Recording: A tap fans three bank cards out, a tap on the last one picks it and the hand closes. A finger slides a round knob along a glass track until it turns into a check mark, a toast says 42.50 paid, and the knob slides home.*

`CardHand` takes the card that is picked and says which one a tap picked. `SlideToConfirm` takes a label and
calls `onConfirmed` once the knob is at the end. Neither knows of the other, so copy the one you need.

## How it is built

### The hand

Each card has one look while the hand is closed and another while it is open. The look follows from two
values of the state, so it is worked out in the build:

`website/demos/lib/demos/blocks/slide_to_pay.dart`

`MotionPosed` moves a card there whenever a build says another pose. A tap in the middle turns the cards
around at the speed they have, and there is no value to keep and nothing to dispose:

`website/demos/lib/demos/blocks/slide_to_pay.dart`

A card is a `RawGlassButton`: the press, the keys and the semantics of a button, with the card for its look.

### The knob

The finger drives a `MotionValue`, from 0 to the length of the track:

`website/demos/lib/demos/blocks/slide_to_pay.dart`

- The `RubberBand` lets the knob give a little past the end.
- Let go early, and it springs back at the speed the finger had.
- The payment waits for the `completion` of the last stretch. It hears `true` only when the knob has arrived.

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
