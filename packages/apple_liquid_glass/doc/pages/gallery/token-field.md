---
title: Token field
words: InputChip, tags input, recipients, autocomplete
---

# Token field

Names that turn into tokens in a text field, as in the To line of a mail, with suggestions below. Backspace marks the last one, then deletes it.

*Recording: Id is typed and the list below narrows to two people. A tap on Ida Holm turns her into a blue token. Pim and a comma make another one. A backspace marks it, a second one deletes it, and two taps delete Ida.*

`TokenField` is a class of its own: give it a label, the tokens and an `onChanged`. `NewMessage` shows
how a list of suggestions goes with it.

## How it is built

### Backspace in an empty field

A phone's keyboard sends no key for a backspace in an empty field, because nothing changes there. So the
field is never empty. An invisible character stands before the text, and when that goes, a person pressed
backspace at the start:

`website/demos/lib/demos/blocks/token_field.dart`

The first backspace marks the last token and the second deletes it, so one press too many costs no name.

### A wrap that ends in a field

The tokens and the field are children of one `Wrap` in a `MotionLayout`. The `IntrinsicWidth` keeps the
field as wide as its text, so it moves to the next line only once it has to:

`website/demos/lib/demos/blocks/token_field.dart`

The change runs in `withSpring`, and the callback's `setState` in the app is inside it. So the tokens
close up and the suggestions move too, those on the list's own spring:

`website/demos/lib/demos/blocks/token_field.dart`

## Accessibility

Each token is a button that reads as selected while it is marked, and has a "Remove" action of its own
for a screen reader. Return makes a token of what was typed, and the field keeps the focus.

## Take it further

- Check a token before it is added, and shake the field if it is no address:
  [Springs and curves](motion/springs) has the shake.
- Give a token a [menu](widgets/menu) with Copy and Remove in place of the second tap.

The widgets of this page: [text field](widgets/text-field), [button](widgets/button),
[list](widgets/list) and [layouts that animate](motion/layout).
