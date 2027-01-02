---
title: Alert and action sheet
words: showDialog, AlertDialog, CupertinoAlertDialog, dialog, CupertinoActionSheet, action sheet, confirm, DialogAction, CupertinoDialogAction, ActionSheetAction, CupertinoActionSheetAction, SimpleDialog
names: GlassAlert, GlassAlertAction, GlassAlertActionBuilder, GlassAlertActionButton, GlassAlertActionDetails, GlassAlertActions, GlassAlertBackground, GlassAlertBackgroundBuilder, GlassAlertBackgroundDetails, GlassAlertBuilder, GlassAlertCancel, GlassAlertCommand, GlassAlertDetails, GlassAlertFields, GlassAlertForm, GlassAlertMetrics, GlassAlertStyle, GlassAlertTextField, RawGlassAlert, RawGlassAlertActions, RawGlassAlertActionsBuilder, RawGlassAlertActionsDetails, glassActionSheetRoute, glassAlertRoute, showGlassActionSheet, showGlassAlert, showGlassConfirmation
---

# Alert and action sheet

An alert stops the app with a question that needs an answer. An action sheet springs from a button and offers what to do with one thing.

*Recording: A tap on Delete trip dims the page and a glass alert settles in the middle. A finger that rests on Delete slides over to Cancel and lifts, and the alert fades.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class const DeleteTrip({super.key}) extends StatelessWidget {
  Future<void> _ask(BuildContext context) async {
    final delete = await showGlassAlert(
      context: context,
      title: const Text('Delete this trip?'),
      message: const Text('Its 48 photos stay in your library.'),
      actions: const [
        GlassAlertCancel(child: Text('Cancel')),
        GlassAlertAction(value: true, destructive: true, child: Text('Delete')),
      ],
    );
    if (delete ?? false) debugPrint('The trip is gone.');
  }

  @override
  Widget build(BuildContext context) => GlassButton(
    onPressed: () => _ask(context),
    child: const Text('Delete trip'),
  );
}
```

## Use it

`showGlassAlert` shows the alert over the whole window. It takes a `title`, a `message`, and a list of
`actions`, all optional, and returns a future of the answer:

- `GlassAlertAction` is a plain button. The alert answers with its `value`.
- `destructive: true` makes an action red, for what can't be undone.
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
    GlassAlertAction(
      value: Draft.discard,
      destructive: true,
      child: Text('Discard'),
    ),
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
future completes as the alert starts to fade, and `onPressed` runs once it has gone. Until then the page
takes no touch, so a second tap on the button does nothing.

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

```dart
void _ask(BuildContext context) => showGlassAlert(
  context: context,
  title: const Text('Save the drawing?'),
  message: const Text('You changed it 3 minutes ago.'),
  actions: [
    GlassAlertCommand(
      isDefaultAction: true,
      onPressed: _save,
      child: const Text('Save'),
    ),
    GlassAlertCommand(
      onPressed: _discard,
      destructive: true,
      child: const Text('Discard changes'),
    ),
    const GlassAlertCancel(child: Text('Keep drawing')),
  ],
);
```

The whole demo: [`alert/actions.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/alert/actions.dart).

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

```dart
Future<void> _create() async {
  _name.clear();
  final create = await showGlassAlert(
    context: context,
    title: const Text('New album'),
    message: const Text('Name it, you can change it later.'),
    textFields: [GlassAlertTextField(controller: _name, placeholder: 'Name')],
    actions: [
      const GlassAlertCancel(child: Text('Cancel')),
      GlassAlertAction(
        value: true,
        isDefaultAction: true,
        enabledListenable: _hasName,
        child: const Text('Create'),
      ),
    ],
  );
  if (create ?? false) debugPrint('Created ${_name.text}.');
}
```

The whole demo: [`alert/text_field.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/alert/text_field.dart).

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

Parameters of `GlassAlertTextField`:

- `controller`: `TextEditingController?`. The text, or null for the field's own.
- `focusNode`: `FocusNode?`. The field's focus, or null for its own: an app moves the focus to a field with it, as after a check of what was typed. The first field takes the focus when the alert opens either way.
- `placeholder`: `String?`. What the empty field shows, and what accessibility reads after its value; null for nothing.
- `obscureText`: `bool`, by default `false`. Whether the text shows as dots, as a password does.
- `keyboardType`: `TextInputType?`. The keyboard, or null for text.
- `textInputAction`: `TextInputAction?`. The keyboard's action key, or null for the platform's default.
- `textCapitalization`: `TextCapitalization`, by default `TextCapitalization.sentences`. How the keyboard capitalizes what the user types.
- `autocorrect`: `bool`, by default `true`. Whether the keyboard corrects what the user types.
- `enableSuggestions`: `bool`, by default `true`. Whether the keyboard suggests words.
- `autofillHints`: `Iterable<String>?`. What the platform's autofill may fill the field with, or null.
- `inputFormatters`: `List<TextInputFormatter>?`. What the field passes its text through as the user edits it.
- `onChanged`: `ValueChanged<String>?`. Called with the text as the user edits it.
- `onSubmitted`: `ValueChanged<String>?`. Called with the text when the user submits it from the keyboard.
- `semanticLabel`: `String?`. What accessibility reads for the field, or null for its placeholder.

## Offer choices from a button

An action sheet is for choices about one thing: what to do with this photo, how to remove this song.
Hand `showGlassActionSheet` an `anchor` and it grows out of the button with an arrow that points at it.

*Recording: A tap on a round trash button makes a glass panel grow up out of it with two choices, one of them red. A tap beside it sends the panel back into the button.*

```dart
Future<void> _ask(BuildContext button) async {
  final removal = await showGlassActionSheet(
    context: button,
    anchor: GlassAnchor.context(button),
    message: const Text('Remove "Slow tide"?'),
    actions: const [
      GlassAlertAction(
        value: Removal.download,
        child: Text('Remove download'),
      ),
      GlassAlertAction(
        value: Removal.song,
        destructive: true,
        child: Text('Delete from library'),
      ),
      GlassAlertCancel(child: Text('Cancel')),
    ],
  );
  switch (removal) {
    case Removal.download:
      debugPrint('The song stays in the library.');
    case Removal.song:
      debugPrint('The song is gone.');
    case null:
  }
}

@override
Widget build(BuildContext context) => Builder(
  builder: (button) => GlassButton(
    semanticLabel: 'Remove',
    onPressed: () => _ask(button),
    child: const Icon(CupertinoIcons.trash),
  ),
);
```

The whole demo: [`alert/action_sheet.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/alert/action_sheet.dart).

`GlassAnchor.context` takes the context of the button itself, which is what the `Builder` is for. The
panel follows the button if the page moves, and stands on whichever side has room;
`permittedArrowDirections` narrows that down.

A bar item gives you no context. Give it a `MotionSource` as its `zoomSource` and point at that:

```dart
GlassBarItem(
  icon: const Icon(CupertinoIcons.trash),
  semanticLabel: 'Delete',
  zoomSource: trash,
  onPressed: () => showGlassActionSheet<bool>(
    context: context,
    anchor: GlassAnchor.source(trash),
    actions: const [
      GlassAlertAction(
        value: true,
        destructive: true,
        child: Text('Delete Photo'),
      ),
    ],
  ),
)
```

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
nobody has to scroll to answer.

Text grows with the system's setting, and the buttons with it. At the accessibility text sizes an alert
is 366 points wide, its buttons stand in a column, and a label too long for one line wraps.

On a phone with a fold, `anchorPoint` says which half of the screen to stand in, as it does for
Flutter's `showDialog`.

## Make it yours

As iOS draws it:

```dart
Future<void> _ask(BuildContext context) async {
  final delete = await showGlassAlert(
    context: context,
    title: const Text('Delete this trip?'),
    message: const Text('Its 48 photos stay in your library.'),
    actions: const [
      GlassAlertCancel(child: Text('Cancel')),
      GlassAlertAction(value: true, destructive: true, child: Text('Delete')),
    ],
  );
  if (delete ?? false) debugPrint('The trip is gone.');
}
```

Style:

```dart
static const _coral = Color(0xFFE5533D);

void _ask(BuildContext context) => showGlassAlert(
  context: context,
  title: const Text('Leave the queue?'),
  message: const Text('You are fourth in line.'),
  style: const GlassAlertStyle(
    titleTextStyle: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
    actionColor: _coral,
    defaultActionColor: Color(0xFFFFFFFF),
    defaultActionFillColor: _coral,
    metrics: GlassAlertMetrics(cornerRadius: 22, buttonHeight: 44),
  ),
  actions: const [
    GlassAlertCancel(child: Text('Leave')),
    GlassAlertAction(value: true, isDefaultAction: true, child: Text('Stay')),
  ],
);
```

Your parts:

```dart
void _ring(BuildContext context) => showGlassAlert(
  context: context,
  title: const Text('Eggs are done'),
  message: const Text('Six minutes, soft in the middle.'),
  style: GlassAlertStyle(
    builder: (context, details) => EggAlert(details: details),
  ),
  actions: const [
    GlassAlertAction(value: false, child: Text('One more')),
    GlassAlertAction(value: true, isDefaultAction: true, child: Text('Stop')),
  ],
);
```

Raw:

```dart
/// A signpost that swings down on its chains and asks where to go: true for the
/// summit, false for the valley, null for the way back.
Route<bool> crossroads() => PresentationRoute(
  presentation: Presentation<bool, AlertMotion>(
    motion: (environment) => AlertMotion(
      clock: environment.clock,
      openAnimation: const Spring.response(0.6, dampingRatio: 0.55),
      look: (progress) => MotionPose(
        offsetFraction: Offset(0, 1.2 * (progress - 1)),
        rotation: 0.16 * (1 - progress),
      ),
    ),
    dim: (motion) => 0.35 * motion.dimming,
    dismiss: DismissPolicy.allButOutside,
    semanticLabel: 'Crossroads',
    builder: (context, motion) => RawGlassAlert(
      motion: motion,
      alignment: Alignment.topCenter,
      pivot: Alignment.topCenter,
      child: RawGlassAlertActions<bool>(
        actions: const [
          GlassAlertAction(
            value: true,
            isDefaultAction: true,
            child: Text('Summit'),
          ),
          GlassAlertAction(value: false, child: Text('Valley')),
          GlassAlertCancel(child: Text('Turn back')),
        ],
        onChosen: (action) => Navigator.of(context).pop(action.value),
        builder: (context, details) => CustomPaint(
          painter: const _Chains(),
          child: Padding(
            padding: const EdgeInsets.only(top: 64),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: [
                details.button(
                  0,
                  child: Plank('Summit', details.states(0), points: 1),
                ),
                details.button(
                  1,
                  child: Plank('Valley', details.states(1), points: -1),
                ),
                details.button(2, child: Plank('Turn back', details.states(2))),
              ],
            ),
          ),
        ),
      ),
    ),
  ),
);
```

Fields of `GlassAlertStyle`:

- `backgroundColor`: `Color?`. The tint of the platter's glass, or of the popover's for an action sheet that shows as one; null for untinted glass, the default.
- `backgroundBuilder`: `GlassAlertBackgroundBuilder?`. Draws what the alert stands on, or null for the default glass, a `GlassAlertBackground`, which it may keep with something around it.
- `dimmingColor`: `Color?`. What the alert or the action sheet dims the page with at its full strength, alpha included; the theme's `GlassColorScheme.dimming` by default, else black at `GlassColors.dimmingOpacityOf`, 0.2 in light mode and 0.48 in dark.
- `motion`: `GlassPresentationMotionStyle?`. How the alert or the action sheet comes and goes in place of the measured fade and the shrink from 1.2 of its size; null for that.
- `titleTextStyle`: `TextStyle?`. The title, over the theme's headline style, 17 points in label, semibold above a message and regular alone.
- `messageTextStyle`: `TextStyle?`. The message, over the theme's subheadline style, 15 points in secondaryLabel, or in label under Increase Contrast, under a title, or its body style, 17 points in label, without one.
- `actionTextStyle`: `TextStyle?`. The action labels, over the theme's body style, 17 points, in medium.
- `actionColor`: `Color?`. The label of an action; label by default.
- `destructiveActionColor`: `Color?`. The label of a destructive action; the destructive color of `GlassTheme.colorsOf`, systemRed, by default.
- `defaultActionColor`: `Color?`. The label of the default action; by default the color that reads on `defaultActionFillColor`, as a prominent glass button's label (`GlassThemeData.primaryContrastingColor`, not measured on an alert).
- `actionFillColor`: `Color?`. The capsule behind an action; tertiarySystemFill by default.
- `defaultActionFillColor`: `Color?`. The capsule behind the default action; the theme's primary color, then systemBlue, by default.
- `metrics`: `GlassAlertMetrics?`. The geometry of the platter, its text, fields and buttons, and of its place on the screen; null leaves it to the theme, then `GlassAlertMetrics.ios`.
- `actionBuilder`: `GlassAlertActionBuilder?`. Draws an action's button, or null for the default capsule, a `GlassAlertActionButton`.
- `builder`: `GlassAlertBuilder?`. Builds the body in place of `GlassAlert`, or null for `GlassAlert`.

Pass it as `style` for one alert, or put it in `GlassThemeData.styles` and every alert and action sheet
takes it. The measures are a value of their own, so you can change one and keep the rest:

Fields of `GlassAlertMetrics`:

- `width`: `double`. The width of an alert's platter, 320 by default.
- `popoverWidth`: `double`. The width of an action sheet shown as a popover, 240 by default.
- `cornerRadius`: `double`. The radius of the platter's corners, 34 by default.
- `screenMargin`: `double`. The least space between the platter and the screen's sides, 20 by default: an engineering layout default, not measured. At the accessibility text sizes it is 18 at most, what a platter of 366 points leaves on an iPhone 16 Pro.
- `safeAreaInset`: `double`. How far inside the safe area an alert too tall for it stops, at its top and its bottom, 27 by default: 724 tall on an 874 point screen with insets of 62 and 34.
- `headerTop`: `double`. The space between the platter's top and its first text label, 22 by default.
- `textInset`: `double`. The space between the platter's sides and its text, 30 by default.
- `titleGap`: `double`. The space between the title and the message, 22 pixels at 3x by default.
- `headerBottom`: `double`. The space below the text when both a title and a message show, 13 pixels at 3x by default.
- `singleHeaderBottom`: `double`. The space below the text when a title or a message shows alone, 11 pixels at 3x by default.
- `buttonInset`: `double`. The space between the platter's sides and its buttons, and below the last button, 16 by default.
- `buttonHeight`: `double`. The height of a button at the default text size, 48 by default.
- `buttonGap`: `double`. The space between two buttons, 8 by default.
- `buttonTextInset`: `double`. The space between a button's sides and its label, 12 by default (UIKit layout captures).
- `fieldInset`: `double`. The space between the platter's sides and its group of text fields, 15 by default.
- `fieldsTop`: `double`. The space between the message and the first text field, 16.33 by default.
- `buttonsBelowFields`: `double`. The space between the last text field and the buttons, 20 by default.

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

### Your own buttons and background

Two builders each take a part of the alert and leave the rest as it is. `actionBuilder` draws a button
and `backgroundBuilder` what the alert stands on. In the theme they draw every alert and action sheet of
the app:

```dart
GlassAlertStyle(
  backgroundBuilder: (context, details) => MotionTransition(
    opacity: details.opacity,
    child: const PaperCard(),
  ),
  actionBuilder: (context, details) => details.action.isCancel
      ? GlassAlertActionButton(details: details)
      : Stamp(states: details.statesListenable, child: details.action.child),
)
```

The alert still decides where a button stands, how wide it is and what a touch on it does. Two stand side
by side when their labels would fit in the style's text, and each is as tall as what you return. A button
gets these:

Fields of `GlassAlertActionDetails`:

- `action`: `GlassAlertAction<Object>`. The action the button chooses, with its label, `GlassAlertAction.child`, and whether it can be chosen now, `GlassAlertAction.isEnabled`.
- `statesListenable`: `ValueListenable<Set<WidgetState>>`. The button's states as they change: pressed, hovered, focused, disabled.
- `style`: `GlassAlertStyle`. The look the alert draws with: its own style over the theme's and the defaults.

The background fades by itself, since glass fades in its own way, and the text and the buttons fade
without it:

Fields of `GlassAlertBackgroundDetails`:

- `opacity`: `MotionSelection<double>`. How present the alert is, from 0 before it shows and once it has gone to 1, as it changes.
- `style`: `GlassAlertStyle`. The look the alert draws with: its own style over the theme's and the defaults, every field but the builders and the colors without a default set.
- `popoverShape`: `PopoverShape?`. The outline of the popover and its arrow as one body, in the background's box, for an action sheet that shows as a popover; null for an alert, whose background is its whole box in the corners of `GlassAlertMetrics.cornerRadius`.

An action sheet with an `anchor` stands in a popover. Its background is the popover's whole body, and
`popoverShape` has the outline with the arrow. `GlassAlertBackground` draws the stock glass for both, and
`GlassAlertActionButton` the stock button. Each takes a `style` for a look other than its alert's.

### A body of your own

`GlassAlertStyle.builder` replaces everything inside the alert. The dimming, the place on the screen, the
scale it settles from and the closing stay, and you get a `GlassAlertDetails`:

Fields of `GlassAlertDetails`:

- `actions`: `List<GlassAlertAction<Object>>`. The actions as the app gave them, in its order; `GlassAlertActions` orders and stands them as `form` says.
- `form`: `GlassAlertForm`. The form the presentation shows: `GlassAlertForm.popover` at an anchor.
- `opacity`: `MotionSelection<double>`. The presentation's opacity, from 0 hidden to 1 shown, which the default body fades its glass and content by; the presentation dims what lies under the body by it.
- `onChosen`: `ValueChanged<GlassAlertAction<Object>>`. Chooses one of `actions`: the presentation closes and completes with its value, then runs its `onPressed`. A disabled action is not chosen.
- `title`: `Widget?`. The title, or null for none.
- `message`: `Widget?`. The message, or null for none.
- `textFields`: `List<GlassAlertTextField>`. The text fields of an alert, in order; an action sheet has none.

Your body fades itself by `opacity`. The demo writes it into the frame of a `GlassSurface.live`, and what
stands on that glass fades with it. Leave the buttons to `GlassAlertActions` and the fields to
`GlassAlertFields`, which keep the slide between buttons, the keys and the order. If you draw your own,
call `onChosen` with the action.

The same builder serves both, and `GlassAlertDetails.form` tells you which one is asking:

Values of `GlassAlertForm`:

- `alert`: An alert: two actions whose labels fit stand side by side, the cancel action first; more, or longer ones, stand in a column, the cancel action last.
- `actionSheet`: An action sheet without an anchor: its actions stand in a column, the cancel action last.
- `popover`: An action sheet in a popover: its actions stand in a column without the cancel action, which a tap outside the popover chooses, and the body draws no platter and does not lift, since the popover is its glass.

### An alert of your own

*Recording: A tap on Walk on dims a mountain lake, and a signpost swings down from the top on two chains: a board that points right, Summit, one that points left, Valley, and Turn back. A finger slides up from the last board to the first, each tipping under it, and lifts. The sign swings up and the button reads Up to the summit.*

```dart
/// A signpost that swings down on its chains and asks where to go: true for the
/// summit, false for the valley, null for the way back.
Route<bool> crossroads() => PresentationRoute(
  presentation: Presentation<bool, AlertMotion>(
    motion: (environment) => AlertMotion(
      clock: environment.clock,
      openAnimation: const Spring.response(0.6, dampingRatio: 0.55),
      look: (progress) => MotionPose(
        offsetFraction: Offset(0, 1.2 * (progress - 1)),
        rotation: 0.16 * (1 - progress),
      ),
    ),
    dim: (motion) => 0.35 * motion.dimming,
    dismiss: DismissPolicy.allButOutside,
    semanticLabel: 'Crossroads',
    builder: (context, motion) => RawGlassAlert(
      motion: motion,
      alignment: Alignment.topCenter,
      pivot: Alignment.topCenter,
      child: RawGlassAlertActions<bool>(
        actions: const [
          GlassAlertAction(
            value: true,
            isDefaultAction: true,
            child: Text('Summit'),
          ),
          GlassAlertAction(value: false, child: Text('Valley')),
          GlassAlertCancel(child: Text('Turn back')),
        ],
        onChosen: (action) => Navigator.of(context).pop(action.value),
        builder: (context, details) => CustomPaint(
          painter: const _Chains(),
          child: Padding(
            padding: const EdgeInsets.only(top: 64),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: [
                details.button(
                  0,
                  child: Plank('Summit', details.states(0), points: 1),
                ),
                details.button(
                  1,
                  child: Plank('Valley', details.states(1), points: -1),
                ),
                details.button(2, child: Plank('Turn back', details.states(2))),
              ],
            ),
          ),
        ),
      ),
    ),
  ),
);
```

The whole demo: [`alert/raw.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/alert/raw.dart).

Two cores in `package:apple_liquid_glass/raw.dart` are the alert without its look. Each works without
the other.

`RawGlassAlert` is the place and the motion. It stands your body in the middle of the safe area, above
the keyboard and on one side of a fold, and moves it as an `AlertMotion` says: the measured fade and
settle, or a `look` of your own for each step of the way. Show it in a
[`Presentation`](motion/presentations), which dims the page and keeps its touches. Your body fades itself by
`motion.pose.opacity`, unless it comes from outside the screen, as the sign does.

`RawGlassAlertActions` is the input of the buttons. Its builder draws the whole body and puts a widget of
yours in the place of each action with `details.button`:

- One touch slides between them, over whatever stands between, with a tick at each change.
- Tab and the arrows go through them in the order of `actions`, and Return and Space choose. Set `arrows`
  to match a row. The default action has the focus from the start, unless `autofocus` is off.
- A screen reader reads the text of the action, where the button stands in the body.
- `details.states` says what each should show: pressed, hovered, focused or disabled.

It doesn't order the actions or close anything. `onChosen` gets the action, and the rest is yours, the
action's `onPressed` included. In a card on a page it works as well as in an alert.

### In a page

`GlassAlert` is the body by itself, for a card that doesn't stop anyone. It stands where you put it and
calls `onChosen` with the action, whose `value` is the answer. Nothing closes it and no `onPressed` runs:
what follows is up to you.
Its default action, or its first text field, still takes the focus as the card is first built.

*Recording: A glass card with the title Trains are late, a line of text and two buttons, Hide and Reroute, stands on a mountain photo.*

```dart
Widget build(BuildContext context) => GlassAlert(
  title: const Text('Trains are late'),
  message: const Text('Line 4 runs every 20 minutes until noon.'),
  actions: const [
    GlassAlertCancel(child: Text('Hide')),
    GlassAlertAction(
      value: 'Line 7',
      isDefaultAction: true,
      child: Text('Reroute'),
    ),
  ],
  onChosen: (action) => debugPrint(action.value ?? 'Hidden'),
);
```

The whole demo: [`alert/inline.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/alert/inline.dart).

## Accessibility

- **Screen reader.** An alert is announced by its title, by its message where there is no title, or as
  "Alert" where there is neither. The page below is out of reach. An action sheet reads as a dialog, and
  the area beside it as a button that says "Dismiss action sheet".
- **Keys.** Tab and the arrows move between buttons, Return and Space choose, Escape cancels. The default
  action has the focus from the start, unless there is a text field, which takes it first.
- **Reduce Motion.** The alert fades in place, without settling from a larger size. An action sheet
  doesn't grow out of its button.
- **Text size.** The text and the buttons grow all the way. A label too wide for its button draws
  smaller, down to 0.58 of its size, and at the accessibility text sizes it wraps at its full size.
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

Parameters of `showGlassConfirmation`:

- `context`: `BuildContext`, required. The `context` needs a [`Navigator`](https://api.flutter.dev/flutter/widgets/Navigator-class.html) above it, as any `WidgetsApp` gives.
- `title`: `Widget`, required. Pass a `title`, an optional `message` and the `actions`: a `GlassAlertAction` with its value for each answer, one with `GlassAlertAction.destructive` where it destroys data, `GlassAlertCancel` for the one that cancels, and `GlassAlertCommand` for a button that only acts.
- `confirmLabel`: `Widget`, required. `confirmLabel` says what is done, and `cancelLabel` what the other button says, `GlassLocalizations.cancelButtonLabel` unless given.
- `cancelLabel`: `Widget?`. `confirmLabel` says what is done, and `cancelLabel` what the other button says, `GlassLocalizations.cancelButtonLabel` unless given.
- `message`: `Widget?`. Pass a `title`, an optional `message` and the `actions`: a `GlassAlertAction` with its value for each answer, one with `GlassAlertAction.destructive` where it destroys data, `GlassAlertCancel` for the one that cancels, and `GlassAlertCommand` for a button that only acts.
- `destructive`: `bool`, by default `false`. With `destructive` the other is one with `GlassAlertAction.destructive`, for what cannot be undone, and without it the default action, which Return chooses.
- `anchor`: `GlassAnchor?`. With an `anchor`, the control that asks, it is a `showGlassActionSheet` that grows out of it, where a tap outside takes the place of the cancel button.
- `style`: `GlassAlertStyle?`. `style` changes its colors and its geometry, or builds a body of the app's own (`GlassAlertStyle.builder`).
- `routeSettings`: `RouteSettings?`. `routeSettings` names the route of either, as `showDialog`'s does.

### showGlassAlert

Parameters of `showGlassAlert`:

- `context`: `BuildContext`, required. The `context` needs a [`Navigator`](https://api.flutter.dev/flutter/widgets/Navigator-class.html) above it, as any `WidgetsApp` gives.
- `title`: `Widget?`. Pass a `title`, an optional `message` and the `actions`: a `GlassAlertAction` with its value for each answer, one with `GlassAlertAction.destructive` where it destroys data, `GlassAlertCancel` for the one that cancels, and `GlassAlertCommand` for a button that only acts.
- `message`: `Widget?`. Pass a `title`, an optional `message` and the `actions`: a `GlassAlertAction` with its value for each answer, one with `GlassAlertAction.destructive` where it destroys data, `GlassAlertCancel` for the one that cancels, and `GlassAlertCommand` for a button that only acts.
- `textFields`: `List<GlassAlertTextField>`, by default `const []`. `textFields` stand under the message as one group, a `GlassAlertTextField` a row, and the first takes the focus when the alert opens.
- `actions`: `List<GlassAlertAction<T>>`, by default `const []`. Pass a `title`, an optional `message` and the `actions`: a `GlassAlertAction` with its value for each answer, one with `GlassAlertAction.destructive` where it destroys data, `GlassAlertCancel` for the one that cancels, and `GlassAlertCommand` for a button that only acts.
- `style`: `GlassAlertStyle?`. `style` changes its colors and its geometry, or builds a body of the app's own (`GlassAlertStyle.builder`).
- `anchorPoint`: `Offset?`. On a view that a hinge or fold splits, the alert stands on the part closest to `anchorPoint`, in global coordinates, or without it on the left part, in either reading direction, as iOS places it, or on the lower one.
- `onDismissed`: `VoidCallback?`. `onDismissed` runs once the alert has gone, after the chosen action's `onPressed`, as the completion of UIKit's dismissal does, also when the app closed it with `Navigator.pop`.
- `routeSettings`: `RouteSettings?`. `routeSettings` names the alert's route, as `showDialog`'s does.
- `level`: `PresentationLevel`, by default `PresentationLevel.window`. With `level` at its default the alert covers the whole app, bars and tabs included.

### showGlassActionSheet

Parameters of `showGlassActionSheet`:

- `context`: `BuildContext`, required. The `context` needs a [`Navigator`](https://api.flutter.dev/flutter/widgets/Navigator-class.html) above it, as any `WidgetsApp` gives.
- `title`: `Widget?`. Pass a `title`, an optional `message` and the `actions`: a `GlassAlertAction` with its value for each answer, one with `GlassAlertAction.destructive` where it destroys data, `GlassAlertCancel` for the one that cancels, and `GlassAlertCommand` for a button that only acts.
- `message`: `Widget?`. Pass a `title`, an optional `message` and the `actions`: a `GlassAlertAction` with its value for each answer, one with `GlassAlertAction.destructive` where it destroys data, `GlassAlertCancel` for the one that cancels, and `GlassAlertCommand` for a button that only acts.
- `actions`: `List<GlassAlertAction<T>>`, by default `const []`. Pass a `title`, an optional `message` and the `actions`: a `GlassAlertAction` with its value for each answer, one with `GlassAlertAction.destructive` where it destroys data, `GlassAlertCancel` for the one that cancels, and `GlassAlertCommand` for a button that only acts.
- `anchor`: `GlassAnchor?`. With an `anchor`, usually the control that summoned it, the action sheet is a glass popover 240 points wide pointing at it, as iOS 27 presents one on an iPhone: it grows out of its arrow's tip and shrinks back into it, follows the anchor as `showGlassPopover` does, does not lift under a finger and leaves the cancel action out, which a tap outside chooses.
- `style`: `GlassAlertStyle?`. `style` changes its look as it changes an alert's.
- `anchorPoint`: `Offset?`. On a view that a hinge or fold splits, it stands on the part of its anchor, or without one, of `anchorPoint` as `showGlassAlert` places an alert.
- `permittedArrowDirections`: `Set<GlassPopoverArrowDirection>`, by default `GlassPopoverArrowDirection.any`. `permittedArrowDirections` says which ways its arrow may point, and so on which sides of the anchor it may stand: every one by default.
- `onDismissed`: `VoidCallback?`. `onDismissed` runs once it has gone, after the chosen action's `onPressed`, as `showGlassAlert`'s does.
- `routeSettings`: `RouteSettings?`. `routeSettings` names its route, as `showDialog`'s does.
- `level`: `PresentationLevel`, by default `PresentationLevel.window`. With `level` at its default the alert covers the whole app, bars and tabs included.

### GlassAlertAction

Parameters of `GlassAlertAction`:

- `value`: `T`, required. What the alert answers with when the user chooses this action; null for a `GlassAlertCancel` and a `GlassAlertCommand`, which have no value.
- `child`: `Widget`, required. The button's label.
- `onPressed`: `VoidCallback?`. Called once the alert has gone after the user chose this action, as UIKit calls an action's handler after the dismissal.
- `destructive`: `bool`, by default `false`. Whether the action destroys data: its label is red.
- `isDefaultAction`: `bool`, by default `false`. Whether this is the preferred action: its button is filled with the accent color, its label semibold, and it takes the focus when the alert opens, so Return chooses it.
- `enabled`: `bool`, by default `true`. Whether the button takes taps; a disabled one keeps its fill and draws its label in tertiary label color, and a disabled default one loses its accent fill.
- `enabledListenable`: `ValueListenable<bool>?`. Whether the button takes taps as it changes while the alert shows, in place of `enabled`: an OK that waits for a field's text (UIKit `isEnabled` set from a text field's handler).
- `statesController`: `WidgetStatesController?`. The button's states as it shows, for the app to follow: pressed while a finger holds it, hovered, focused while focus shows, and disabled while it takes no taps.
- `focusNode`: `FocusNode?`. The node the button takes focus with; null for one of the alert's own.

### GlassAlertCancel

Parameters of `GlassAlertCancel`:

- `child`: `Widget`, required. The button's label.
- `onPressed`: `VoidCallback?`. Called once the alert has gone after the user chose this action, as UIKit calls an action's handler after the dismissal.
- `isDefaultAction`: `bool`, by default `false`. Whether this is the preferred action: its button is filled with the accent color, its label semibold, and it takes the focus when the alert opens, so Return chooses it.
- `enabled`: `bool`, by default `true`. Whether the button takes taps; a disabled one keeps its fill and draws its label in tertiary label color, and a disabled default one loses its accent fill.
- `enabledListenable`: `ValueListenable<bool>?`. Whether the button takes taps as it changes while the alert shows, in place of `enabled`: an OK that waits for a field's text (UIKit `isEnabled` set from a text field's handler).
- `statesController`: `WidgetStatesController?`. The button's states as it shows, for the app to follow: pressed while a finger holds it, hovered, focused while focus shows, and disabled while it takes no taps.
- `focusNode`: `FocusNode?`. The node the button takes focus with; null for one of the alert's own.

### GlassAlertCommand

Parameters of `GlassAlertCommand`:

- `onPressed`: `VoidCallback`, required. Called once the alert has gone after the user chose this action, as UIKit calls an action's handler after the dismissal.
- `child`: `Widget`, required. The button's label.
- `destructive`: `bool`, by default `false`. Whether the action destroys data: its label is red.
- `isDefaultAction`: `bool`, by default `false`. Whether this is the preferred action: its button is filled with the accent color, its label semibold, and it takes the focus when the alert opens, so Return chooses it.
- `enabled`: `bool`, by default `true`. Whether the button takes taps; a disabled one keeps its fill and draws its label in tertiary label color, and a disabled default one loses its accent fill.
- `enabledListenable`: `ValueListenable<bool>?`. Whether the button takes taps as it changes while the alert shows, in place of `enabled`: an OK that waits for a field's text (UIKit `isEnabled` set from a text field's handler).
- `statesController`: `WidgetStatesController?`. The button's states as it shows, for the app to follow: pressed while a finger holds it, hovered, focused while focus shows, and disabled while it takes no taps.
- `focusNode`: `FocusNode?`. The node the button takes focus with; null for one of the alert's own.

### RawGlassAlert

Parameters of `RawGlassAlert`:

- `motion`: `AlertMotion`, required. What moves the alert, which the presentation around it drives.
- `child`: `Widget`, required. The body, as large as it likes in the room it is given.
- `anchorPoint`: `Offset?`. The point, in global coordinates, whose part of a split view the alert stands on, or null for the left part or the lower one.
- `margin`: `EdgeInsets`, by default `EdgeInsets.zero`. The space between the alert and the edges of the safe area, or the keyboard.
- `alignment`: `AlignmentGeometry`, by default `Alignment.center`. Where the alert stands in the room it is given.
- `pivot`: `AlignmentGeometry`, by default `Alignment.center`. The point of the body its motion scales and turns it about.

### RawGlassAlertActions

Parameters of `RawGlassAlertActions`:

- `actions`: `List<GlassAlertAction<T>>`, required. The actions in the order Tab and the arrows go through their buttons.
- `onChosen`: `ValueChanged<GlassAlertAction<T>>`, required. Called with the action the user chooses; never with one that is not enabled.
- `builder`: `RawGlassAlertActionsBuilder`, required. Draws the body and the buttons in it.
- `arrows`: `InputZoneArrows`, by default `InputZoneArrows.vertical`. Which arrow keys go from a button to the next: up and down by default, for buttons in a column.
- `autofocus`: `bool`, by default `true`. Whether the enabled default action takes the focus when it is first built; off for a body with text fields, whose first takes it.
- `scrollPadding`: `EdgeInsets`, by default `EdgeInsets.zero`. The space kept around a button that scrolls into view.

`glassAlertRoute` and `glassActionSheetRoute` give the same two as routes, for a router or for
`Navigator.restorablePush`.

- GlassAlert: The body of an iOS 27 alert or action sheet: the platter with the title, the message, the text fields and the actions, without the presentation around it.
- GlassAlertAction: One button of an alert or an action sheet, and the `value` it answers with.
- GlassAlertActionBuilder: Draws the button of an action from `GlassAlertActionDetails`.
- GlassAlertActionButton: The button of an action of an alert or an action sheet, the default look and a part a `GlassAlertStyle.actionBuilder` may keep: a capsule with the action's label.
- GlassAlertActionDetails: What an alert or an action sheet gives `GlassAlertStyle.actionBuilder`.
- GlassAlertActions: The buttons of an alert or an action sheet, ordered, stood and answering as iOS 27's do.
- GlassAlertBackground: The glass of an alert or an action sheet, the default background and a part a `GlassAlertStyle.backgroundBuilder` may keep: a platter in the corners of `GlassAlertMetrics.cornerRadius`, or a popover with its arrow.
- GlassAlertBackgroundBuilder: Draws what an alert stands on from `GlassAlertBackgroundDetails`.
- GlassAlertBackgroundDetails: What an alert or an action sheet gives `GlassAlertStyle.backgroundBuilder`.
- GlassAlertBuilder: Builds the body of an alert or an action sheet from `GlassAlertDetails`.
- GlassAlertCancel: The way out of an alert or an action sheet, which answers null.
- GlassAlertCommand: A button of an alert or an action sheet that only acts: its `onPressed` runs once the alert has gone, and the alert answers null, as it does when it is cancelled.
- GlassAlertDetails: What `showGlassAlert` and `showGlassActionSheet` give the builder of their body.
- GlassAlertFields: The text fields of an alert: one group of 48 point rows, taller around a line that larger text grows (not measured), each on its own fill, the group's outer corners round and the joints square, a hairline under every row but the last; the first takes the focus when the group is first built, as UIKit's raises the keyboard.
- GlassAlertForm: The form of an alert's body: how its actions stand, and whether it draws a platter of its own.
- GlassAlertMetrics: The geometry of an iOS 27 alert and action sheet: the platter, its text, its text fields and its buttons; iOS's by default.
- GlassAlertStyle: The look of alerts and action sheets; a null field leaves it to the theme's style, then the default.
- GlassAlertTextField: A text field of an alert: one row of the group of fields under the message.
- RawGlassAlert: The place and the motion of an iOS 27 alert around `child`, a body of the app's own: in the middle of the screen above the keyboard, coming in and leaving as `motion` runs.
- RawGlassAlertActions: The buttons of an alert or an action sheet with the behavior of iOS's and no look of its own: one touch that slides from a button to another, the keys and a screen reader.
- RawGlassAlertActionsBuilder: Builds what the buttons of a `RawGlassAlertActions` stand in.
- RawGlassAlertActionsDetails: What a `RawGlassAlertActions` gives its builder: what makes the buttons of an app's widgets.
- glassActionSheetRoute: The route `showGlassActionSheet` pushes, for a navigator that restores it: build it in the static builder `Navigator.restorablePush` takes, as `glassAlertRoute` is built, and the action sheet comes back after the app is restarted.
- glassAlertRoute: The route `showGlassAlert` pushes, for a navigator that restores it: build it in the static builder `Navigator.restorablePush` takes, and the alert comes back after the app is restarted.
- showGlassActionSheet: Shows an iOS 27 action sheet and completes with the value of the action chosen.
- showGlassAlert: Shows an iOS 27 alert and completes with the value of the action chosen.
- showGlassConfirmation: Asks before something is done, and completes with whether the user agreed.
