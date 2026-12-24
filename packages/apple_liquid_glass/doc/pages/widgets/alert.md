---
title: Alert and action sheet
words: showDialog, AlertDialog, CupertinoAlertDialog, dialog, CupertinoActionSheet, action sheet, confirm
---

# Alert and action sheet

An alert stops the app with a question that needs an answer. An action sheet springs from a button and offers what to do with one thing.

*Recording: A tap on Delete trip dims the page and a glass alert settles in the middle. A finger that rests on Delete slides over to Cancel and lifts, and the alert fades.*

## Use it

`showGlassAlert` shows the alert over the whole window. It takes a `title`, a `message`, and a list of
`actions`, all optional, and returns a future of the answer:

- `GlassAlertAction` is a plain button. The alert answers with its `value`.
- `GlassAlertAction.destructive` is red, for what can't be undone.
- `GlassAlertCancel` is the way out, and answers null. Escape, Android's back and a screen reader's
  dismiss choose it for the user. In an alert without one they do nothing, and neither does a tap beside
  any alert, so give it at least one action.
- `GlassAlertCommand` has no value. Its `onPressed` is what it is for, and the alert answers null.

The answer has the type of the values. Give each action a case of an enum, and a `switch` that forgets
one does not compile:

```dart
final answer = await showGlassAlert(
  context: context,
  title: const Text('Save the draft?'),
  actions: const [
    GlassAlertAction(value: Draft.save, child: Text('Save')),
    GlassAlertAction.destructive(value: Draft.discard, child: Text('Discard')),
    GlassAlertCancel(child: Text('Cancel')),
  ],
);
switch (answer) {
  case Draft.save:
    save();
  case Draft.discard:
    discard();
  case null: // cancelled
}
```

An alert that only tells something has one button, a `GlassAlertCancel` that says OK.

An action with a value can have an `onPressed` too. Either way your code can show the next thing: the
future completes as the alert starts to fade, and `onPressed` runs once it has gone.

A `Navigator.pop` of yours closes the alert too. With a value it answers with that value and runs no
`onPressed`. Without one it counts as the cancel action, whose `onPressed` runs.

The alert goes on the app's outermost navigator, over every bar and tab. Its glass comes from a
`GlassScope` [above that navigator](guide/scope#put-it-above-the-navigator); with none there it draws
flat. While it is up, the accent of everything under it [turns gray](guide/colors).

## Ask yes or no

Most alerts ask before something is done. `showGlassConfirmation` is that alert, and its future gives true
or false:

```dart
final agreed = await showGlassConfirmation(
  context: context,
  title: const Text('Delete this trip?'),
  message: const Text('Its 48 photos stay in your library.'),
  confirmLabel: const Text('Delete'),
  destructive: true,
);
if (agreed) deleteTrip();
```

Every other way out gives false. Leave out `destructive` for a yes in the accent color that Return chooses,
and give it an `anchor` to have it grow out of the button that asked. The `confirm` of
[a swipe action](widgets/swipe-actions) takes its answer as it is.

## Name the way forward

`isDefaultAction` fills one button with the accent and sets its label semibold. It takes the keyboard
focus, so Return chooses it.

*Recording: An alert with three stacked buttons: a blue Save, a red Discard changes and Keep drawing. A finger slides down across them, each button changing its shade under it, and lifts on the last.*

Two actions stand side by side, with cancel first, when both labels fit half the width. Any other
number, or a longer label, makes a column with cancel at the bottom. You list them in the order that
reads best in code; the alert puts cancel in its place. A label that isn't a `Text` can't be measured
ahead, so it makes a column too.

The buttons are one target. A finger may land on one, slide to another and lift there, with a tick of
haptics at each change. Lift outside all of them and nothing is chosen.

A destructive action can be the default as well. It keeps its red label on a gray fill, in semibold.

## Disable an action

`enabled: false` grays an action out. When it depends on something that changes while the alert is up,
pass an `enabledListenable`, since the alert's content doesn't rebuild with your page.

A disabled cancel holds the alert: Escape and back wait until it is enabled.

## Ask for text

`textFields` puts one or more fields under the message. The first takes the focus as the alert opens,
so the keyboard comes up with it, and the alert stays clear of the keyboard.

*Recording: An alert asks for the name of a new album. While the field is empty its Create button is gray; a name typed in turns it blue, and a tap on it closes the alert.*

You own each `TextEditingController`, and read it after the alert has closed. The keyboard's Return key
only ends the typing. To make it answer the alert, give the field an `onSubmitted` that pops the alert
with a value. Two fields stand as one group, as a sign-in does:

```dart
showGlassAlert(
  context: context,
  title: const Text('Sign in to the library'),
  textFields: [
    GlassAlertTextField(controller: name, placeholder: 'Card number'),
    GlassAlertTextField(controller: code, placeholder: 'PIN', obscureText: true),
  ],
  actions: const [cancel, signIn],
)
```

A touch elsewhere on the alert leaves the keyboard up. The rest of what a field takes:

## Offer choices from a button

An action sheet is for choices about one thing: what to do with this photo, how to remove this song.
Hand `showGlassActionSheet` an `anchor` and it grows out of the button with an arrow that points at it.

*Recording: A tap on a round trash button makes a glass panel grow up out of it with two choices, one of them red. A tap beside it sends the panel back into the button.*

`GlassAnchor.context` takes the context of the button itself, which is what the `Builder` is for. The
panel follows the button if the page moves, and stands on whichever side has room;
`permittedArrowDirections` narrows that down.

It shows no cancel button, since a tap beside it cancels and the future gives null. List a
`GlassAlertCancel` when that tap has an `onPressed` to run, or when the sheet can also stand without an
`anchor`.

Without an `anchor` the action sheet stands in the middle of the window, looks like an alert and stacks
its actions in a column, cancel included. A tap on the dimmed page chooses cancel there too, or closes
the sheet when there is none.

For commands rather than a decision, a [menu](widgets/menu) is quicker: it opens under the finger.

## Long text and large text

An alert is 320 points wide, less on a screen that leaves no 20 points at its sides. Above and below it
stays 27 points inside the safe area. When it would be taller than that,
it scrolls as a whole, and the buttons stand at the end of the text. Keep the message short enough that
nobody has to scroll to answer. Text grows with the system's setting up to 2.4 times, and
the buttons with it, from 48 points tall to 72.

On a phone with a fold, `anchorPoint` says which half of the screen to stand in, as it does for
Flutter's `showDialog`.

## Make it yours

Pass it as `style` for one alert, or put it in `GlassThemeData.styles` and every alert and action sheet
takes it. The measures are a value of their own, so you can change one and keep the rest:

### Its own way in and out

`motion` replaces the fade and the settle: a spring or a curve for each way, and a
[transition](widgets/page-route#come-in-your-own-way) the alert wears.

```dart
const GlassAlertStyle(
  motion: GlassPresentationMotionStyle(
    open: Spring.response(0.45, dampingRatio: 0.72),
    transition: ContentTransition.slide(offset: Offset(0, 60)),
  ),
)
```

The page dims with the alert's progress either way, and under Reduce Motion the alert fades in its place.

### A body of your own

`GlassAlertStyle.builder` replaces everything inside the alert. The dimming, the place on the screen, the
scale it settles from and the closing stay, and you get a `GlassAlertDetails`:

Your body fades itself by `opacity`. The demo writes it into the frame of a `GlassSurface.live`, and what
stands on that glass fades with it. Leave the buttons to `GlassAlertActions` and the fields to
`GlassAlertFields`, which keep the slide between buttons, the keys and the order. If you draw your own,
call `onChosen` with the action.

The same builder serves both, and `GlassAlertDetails.form` tells you which one is asking:

### In a page

`GlassAlert` is the body by itself, for a card that doesn't stop anyone. It stands where you put it and
calls `onChosen` with the action, whose `value` is the answer. Nothing closes it and no `onPressed` runs:
what follows is up to you.
Its default action, or its first text field, still takes the focus as the card is first built.

*Recording: A glass card with the title Trains are late, a line of text and two buttons, Hide and Reroute, stands on a mountain photo.*

## Accessibility

- **Screen reader.** An alert is announced by its title, by its message where there is no title, or as
  "Alert" where there is neither. The page below is out of reach. An action sheet reads as a dialog, and
  the area beside it as a button that says "Dismiss action sheet".
- **Keys.** Tab and the arrows move between buttons, Return and Space choose, Escape cancels. The default
  action has the focus from the start, unless there is a text field, which takes it first.
- **Reduce Motion.** The alert fades in place, without settling from a larger size. An action sheet
  doesn't grow out of its button.
- **Right to left.** Side by side, cancel stands on the right.

## Test it

`apple_liquid_glass_test` chooses an action by its label and waits until the alert has gone:

```dart
testWidgets('a trip can be deleted', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: TripPage()));
  await tester.tap(find.text('Delete trip'));
  await tester.settleMotion();

  await tester.pickGlassAlertAction('Delete');
  expect(find.text('Delete trip'), findsNothing);
});
```

`dismissGlassPresentation` taps beside an action sheet.

## Reference

### showGlassConfirmation

### showGlassAlert

### showGlassActionSheet

### GlassAlertAction

### GlassAlertCancel

### GlassAlertCommand

`glassAlertRoute` and `glassActionSheetRoute` give the same two as routes, for a router or for
`Navigator.restorablePush`.
