---
title: Input regions
names: ActivateInput, ActivationEvent, AdjustInput, ContextMenuInput, DismissInput, InputCapture, InputKind, InputPort, InputRegion, InputSource, Interaction, InteractionEvent, InteractionInput, InteractionRole, InteractionSession, InteractionUpdate, InteractionVerdict, LongPressArmEvent, LongPressInput, LongPressStartEvent, PointerAcceptedInput, PointerCancelInput, PointerCancelReason, PointerDownInput, PointerHoverInput, PointerMoveInput, PointerScaleInput, PointerScrollInput, PointerUpInput, PressReach, ReadingMirror, ScrollThrough, ScrubChangeEvent, SessionOutput, TouchInput, ValueCommand
---

# Input regions

InputRegion turns touches, the mouse, keys and screen reader actions into the input of the gestures you give it, and settles which one gets the finger.

*Recording: A round glass shutter over a mountain lake. A tap saves a photo. A finger that stays down turns the white disc into a red square and films until it leaves.*

```dart
late final List<Interaction> _interactions = [
  PressInteraction(
    onHighlightChanged: (t, {required highlighted}) => withSpring(
      Spring.snappy,
      () => _scale.target = highlighted ? 0.86 : 1,
    ),
    onTap: (t) => _say('Photo saved'),
  ),
  LongPressInteraction(
    onStart: (t) => _film(1, 'Filming'),
    onCommit: (t) => _film(0, 'Film saved'),
    onCancel: (t) => _film(0, 'Tap or hold'),
  ),
];
```

The whole demo: [`motion_input/shutter.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_input/shutter.dart).

## Give a box its input

The library's own controls bring their input with them. For a control you draw yourself, put an
`InputRegion` around it. The region holds a list of interactions, one per gesture. The shutter above
has two: a press and a hold. Nothing in it times the hold or checks whether the press still counts.
Each `Interaction` watches the finger for itself, and the region cancels the press the moment the hold
is recognized.

```dart
InputRegion(
  interactions: _interactions,
  semantics: const SemanticsProperties(label: 'Shutter', button: true),
  child: const ShutterFace(),
)
```

`SemanticsProperties` is Flutter's and comes from `package:flutter/semantics.dart`, not from its
`widgets.dart`.

Keep the list in a `late final` field of your `State`. An interaction remembers the touch it is
following, as a Flutter `GestureRecognizer` does. If a build does make a new list with the same kinds
in the same order, the region takes it over once no touch is under way. Any other list ends the touch at
once.

One region covers every way in:

- **Pointers.** The finger, the mouse and the stylus, each input stamped with its own time.
- **Keys.** Space and Enter activate the focused region, and the arrow keys change its value. Tab stops
  only at a region that has one of these to do. Space and Enter come from the shortcuts of a
  `WidgetsApp`, which every app widget builds.
- **Screen readers.** `semantics` says what the region is. What it can do comes from its interactions.
- **States.** The region writes `pressed`, `dragged`, `hovered` and `focused` into the
  `statesController` you give it, so your look can follow them.
- **Haptics.** `feedback` picks one for an event, and only a pointer's events play it.

A region whose interactions take no pointer lets touches through to what lies below, its child
included. A region with `enabled: false` hears nothing, and turning it off ends a touch that is under
way. The [gestures page](motion/gestures) has the interactions that come with the library.

Parameters of `InputRegion`:

- `interactions`: `List<Interaction>`, required. The interactions; when two recognize on one input, the first wins.
- `child`: `Widget`, required. The widget the region covers.
- `statesController`: `WidgetStatesController?`. Where the region publishes its states, or null.
- `states`: `Set<WidgetState>`, by default `const {}`. What the region's control says of itself, such as selected: never disabled, which is `enabled`, nor a state input keeps.
- `isFocused`: `bool?`. Whether the focused state shows, for a control whose focus is not the region's, such as a text field's editor; null shows the region's own focus while the keyboard is in use.
- `feedback`: `MotionHaptic? Function(InteractionEvent event)?`. The haptic for an event, or null for none.
- `enabled`: `bool`, by default `true`. Whether the region takes input; disabling it ends a touch.
- `mouseCursor`: `MouseCursor?`. The cursor over the region, or null for the default.
- `focusNode`: `FocusNode?`. The region's focus node, or null for its own.
- `autofocus`: `bool`, by default `false`. Whether the region takes focus when it first appears.
- `semantics`: `SemanticsProperties?`. What accessibility reads for the region, or null for a node with only what the region does: the properties of a `Semantics` widget, written on the region's own node, whose rectangle is the region's hit area.
- `port`: `InputPort?`. Where touches handed on from another region arrive, or null.
- `reach`: `PressReach`, by default `PressReach.box`. Where the region takes pointers and where a press on it holds the finger, stamped on every touch's `PointerDownInput.reach`.
- `adjustRange`: `ValueListenable<AdjustRange>?`. Which ways the value of a region that adjusts can move now, or null when it always can.
- `adjustGrows`: `VerticalDirection`, by default `VerticalDirection.up`. Which way along the vertical the region's value grows, for its arrow keys: up, as a slider's, so the up arrow raises it; down, as a list's next row lies below, so the down arrow does.

## Take a finger beyond the body

A 28 point heart is hard to hit. `PressReach` makes the target larger than the picture: this one takes
a finger anywhere in the inner 44 point square, and keeps the press while the finger stays within 40
points of the body.

*Recording: A small glass heart inside two outlined squares. A tap at the corner of the inner square turns it on. A press that slides out stays lit up to the outer square and goes dark past it.*

```dart
InputRegion(
  interactions: _interactions,
  statesController: widgetStates,
  reach: _reach,
  semantics: SemanticsProperties(label: 'Like', toggled: _liked),
  child: withStates(
    (context, states) => GlassSurface(
      glass: states.contains(WidgetState.pressed)
          ? const Glass.regular(tint: Color(0xFFFF2D55))
          : const Glass.regular(),
      child: SizedBox.square(
        dimension: 28,
        child: Icon(
          _liked ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
          size: 16,
        ),
      ),
    ),
  ),
),
```

The whole demo: [`motion_input/reach.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_input/reach.dart).

`PressReach.minimumHit` grows the box about its center and never shrinks it. `PressReach.holdMargin`
counts from the body, not from the larger target. The library's own glass buttons take a finger in 44
points, the smallest target Apple's guidelines ask for, and hold it for 70 points, which is measured.

The extra area has to lie inside the parent, because Flutter asks a parent before it asks a child. Put
the region in a box that leaves the room, or give the padding to the region's own child.

## Who gets the finger

A region joins Flutter's gesture arena like any recognizer, and only for a touch one of its
interactions accepts. An interaction then does one of three things. It waits. It claims, and the
region holds the touch against everything around it. Or it recognizes its gesture, and the region's
other interactions are cancelled for the rest of the touch.

*Recording: A list of glass trip cards over dunes. A sideways drag pulls one card along and lets it spring back. An upward drag that starts on a card scrolls the list.*

```dart
class const TripCard({
  required final String city,
  required final String time,
  super.key,
}) extends StatefulWidget {
  @override
  State<TripCard> createState() => _TripCardState();
}

class _TripCardState() extends State<TripCard> {
  final _x = MotionValue<double>(0);
  late final List<Interaction> _interactions = [
    DragInteraction(
      axis: Axis.horizontal,
      onUpdate: (drag) => _x.target = drag.translation.dx,
      onEnd: (drag) {
        _x.velocity = drag.velocity.dx;
        withSpring(Spring.bouncy, () => _x.target = 0);
      },
      onCancel: (t) => withSpring(Spring.smooth, () => _x.target = 0),
    ),
  ];

  @override
  Widget build(BuildContext context) => InputRegion(
    interactions: _interactions,
    child: MotionTransition(
      translateX: _x,
      child: GlassSurface(
        shape: const LiquidRoundedSuperellipse(radius: 20),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            spacing: 12,
            children: [
              const Icon(CupertinoIcons.airplane, size: 20),
              Expanded(child: Text(widget.city)),
              Text(widget.time),
            ],
          ),
        ),
      ),
    ),
  );
}
```

The whole demo: [`motion_input/claims.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_input/claims.dart).

The card asks for a horizontal drag, and the list around it scrolls vertically, so the direction of the
finger decides. Neither side knows about the other. This is how the common pairs end:

| Two that want the finger | Who gets it |
| --- | --- |
| A press in a scroll view | The scroll view, if the finger scrolls within 0.15 s of contact. The press never showed. After that the press lights up and holds the touch. A mouse that the scroll view doesn't follow presses at once. |
| The thumb of a slider in a scroll view | The thumb, from contact, whichever way the finger goes. In a sheet too, once it has gone 10 points. |
| A press with the `content` role in a scroll view | The same wait, but the scroll view can still take the finger later and the press is cancelled. |
| A drag across the scroll direction | The drag, once the finger has gone 10 points along its axis. |
| A drag along the scroll direction | The scroll view. The drag starts at 10 points and is cancelled at 18, where Flutter's scroll view takes the finger. |
| A drag along the axis of a scroll view inside its region | The scroll view, where the finger lands on it. Beside it the drag starts at 10 points. A [`ScrollHandoffRegion`](motion/scroll#let-a-list-pull-what-holds-it) hands the finger back at the content's start. |
| A button inside a region with a drag | The button, from contact. |
| The same, and the drag has `contendsWithControls` | The button lights up and a short tap still works. Past Flutter's touch slop, 18 points for a finger by default, the drag takes over. |
| A switch or a segmented control inside a region with such a drag along the other axis | The control, once the finger has gone 10 points along it. A sheet that goes up and down leaves a segmented control to a finger that goes sideways. |
| A control in a row with [swipe actions](widgets/swipe-actions) | The control, once the finger has gone 10 points along an axis in its `dragAxes` or down the list. Otherwise the row, after 25 points sideways. The row also has the finger of a `GlassStepper`, of a `GlassSegmentedControl.momentary` and of a `GlassSwitch` it did not hold first. |
| A control inside a hold with `contendsWithControls`, as in a context menu | The hold, if the finger rests until it is due. The control, once the finger drags it or strays from the hold, whatever scrolls or slides around them. |
| A drag or a pinch that fills a page, and the page's swipe back | On the page's edge the swipe, unless the finger goes along the edge or a second one lands. Anywhere else the drag. An interaction with the `control` role keeps its finger on the edge too. |
| A press and a hold in one region | Whichever recognizes first. If one input completes both, the first in the list. |
| A Flutter `GestureDetector` around a press | The press, because it claims the touch as soon as it hears it. |
| An interaction with the `observer` role | Everyone else as before. It hears the finger beside them. |

The wait of 0.15 s and the 10 points are measured, and stand in the code as
`InteractionSession.scrollDelay` and `InteractionSession.panHysteresis`. A tap shorter than the wait is
not lost: the press gets the down and the release together.

### The role says how to wait

Every interaction has an `InteractionRole`:

Values of `InteractionRole`:

- `control`: Hears the touch at once outside a scroll view and `InteractionSession.scrollDelay` after contact inside one, or as soon as the finger drags along one of its `Interaction.dragAxes` that the scroll view does not scroll, or at once there too where it does not wait for scrolls (`Interaction.waitsForScrolls`); its claims hold the touch against the scroll.
- `content`: Hears the touch as a control does, but its claims are ignored: a scroll that starts later takes the touch.
- `gesture`: Hears the touch at contact; its claims hold the touch.
- `observer`: Hears every pointer input of each touch on the region at once, at its stamp, outside the gesture arena: its claims are ignored, a gesture that takes the touch does not cancel it, and it hears the release or the platform's cancel however the arena decided.

`PressInteraction` is a control unless you say otherwise. Give it `InteractionRole.content` for a row
of a list, where a scroll should win even after the row lit up.

## Make one gesture wait for another

Two methods join interactions into one:

```dart
late final List<Interaction> _photo = [
  TapInteraction(count: 2, onTap: (t, at) => _like())
      .exclusively(TapInteraction(onTap: (t, at) => _open())),
];
```

`Interaction.exclusively` holds the second back until the first has failed. A single tap here opens the
photo 0.3 s after the finger left, when no second tap came. The time that `_open` hears is still the
release's.

Keys and screen readers don't tap twice. Space, Enter and a screen reader's tap go to the first of the
two, here `_like`, and reach `_open` only after a touch that ended as a single tap. Give people who use
them a button for each.

`Interaction.sequenced` runs one after the other: once the first recognizes, the next hears the rest
of the same touch, starting with a down where the finger is.

## Hand the finger to something new

A hold opens a bar, and the finger that opened it slides on to an icon. The bar was not there when the
finger came down, so Flutter would never send it that touch. An `InputPort` carries it across.

*Recording: A finger holds a round glass heart. A bar with five icons opens above it, the finger slides up to the sun, which grows under it, and lets go there, and the sun becomes the button's icon.*

```dart
final _port = InputPort();
late final List<Interaction> _hold = [
  LongPressInteraction(
    duration: 0.3,
    onStart: _bar.open,
  ).sequenced(_port.forward),
];
```

The whole demo: [`motion_input/hand_on.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/motion_input/hand_on.dart).

The hold is sequenced with `InputPort.forward`. The bar's `InputZones` names the same port, and so
could an `InputRegion`. The button keeps the touch, so nothing is cancelled when the bar appears over
it. Inputs that come before the bar is built wait for it with their times unchanged. If the finger
leaves before then, they are dropped.

The receiver places a touch by where it stood when the touch was handed over, and doesn't look again.
A bar that scales or slides in as a whole would miss its zones. So let the bar grow inside its
`InputZones`, as the demo does, and move the zones with `frameOf`.

## Listen to the whole view

`InputCapture` hears touches wherever they land. Use it to close a bubble when a finger comes down, or
to catch a touch that lands before your menu is there to take it. It stays out of the arena, so what
lies under the finger works as before.

```dart
late final _anywhere = InputCapture(
  context: context,
  interactions: [
    PressInteraction(
      onHighlightChanged: (t, {required highlighted}) {
        if (highlighted) _close();
      },
    ),
  ],
);

void _show() => _anywhere.arm();

void _close() {
  _anywhere.disarm();
  _hide();
}
```

It hears nothing until `InputCapture.arm`, and then each new touch, one at a time, until
`InputCapture.disarm`. A touch that has begun still runs to its end. A touch on the bubble itself counts
too, so compare positions if that one should not close it. They are global, and the region an
interaction sees is the whole view. Call `InputCapture.dispose` with your state.

## Lay a control over a scroll view

A button that floats over a list in a `Stack` stops the list: with the mouse pointer on the button, the
wheel and two fingers on a trackpad do nothing. `ScrollThrough` lets them through.

```dart
final _scroll = ScrollController();

Widget _messages(List<Widget> rows) => ScrollThrough(
  overlay: Align(
    alignment: Alignment.bottomRight,
    child: GlassButton(
      onPressed: () => _scroll.jumpTo(0),
      child: const Text('Latest'),
    ),
  ),
  child: ListView(controller: _scroll, reverse: true, children: rows),
);
```

The button keeps its touches, its clicks and its hovering, and a finger that lands on it doesn't scroll.
A sheet or a page around the two still knows that a list lies there, so two fingers over the button
scroll the list and leave the sheet where it is. `GlassSectionIndex` lays its strip over your list this
way. Leave a control that turns with the wheel itself in a `Stack`, or the list scrolls along.

Parameters of `ScrollThrough`:

- `overlay`: `Widget`, required. What lies on top, as a button in an [`Align`](https://api.flutter.dev/flutter/widgets/Align-class.html).
- `child`: `Widget`, required. What lies under it and scrolls.

## Write a gesture of your own

An interaction is a class that answers one input at a time. This one recognizes rubbing, a finger that
turns back four times, to erase a sketch:

```dart
final class RubInteraction({required final VoidCallback onRub}) extends Interaction {
  double? _turn;
  var _direction = 0.0;
  var _turns = 0;

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput() when accepts(input):
        _turn = input.position.dx;
        _direction = 0;
        _turns = 0;
      case PointerMoveInput(:final position):
        final travel = position.dx - (_turn ?? position.dx);
        if (travel.abs() < 12) break;
        _turn = position.dx;
        if (travel.sign == _direction) break;
        _direction = travel.sign;
        if (++_turns != 5) break;
        onRub();
        return const InteractionUpdate(verdict: InteractionVerdict.recognized);
      case PointerUpInput() || PointerCancelInput():
        return const InteractionUpdate(fails: true);
      default:
    }
    return InteractionUpdate.none;
  }
}
```

The first stroke counts as a turn too, so the fifth is the fourth time back.

The `InteractionUpdate` is the whole answer:

- `InteractionUpdate.verdict` says what the input made of the gesture.
- `InteractionUpdate.fails` gives up, which lets an interaction joined with `exclusively` start.
- `InteractionUpdate.events` lists what happened, for `feedback` to answer.

Values of `InteractionVerdict`:

- `none`: It has not taken the touch.
- `claimed`: It holds the touch against other gestures, as a tap waiting for its second tap does.
- `recognized`: It recognized its gesture: it holds the touch, and the others in its region stop hearing it.

An event is a class that extends `InteractionEvent`. Write one for whatever your gesture has to say, as the
[knob](motion/own-control) does for a step. The library's own:

| Event | Comes from |
| --- | --- |
| `ActivationEvent` | A tap, a click, Space or Enter, or a screen reader's tap |
| `LongPressArmEvent` | A hold after which a release already counts |
| `LongPressStartEvent` | A hold that went the whole way |
| `ScrubChangeEvent` | A finger that slides onto the next of several [zones](motion/keyboard) |

More members matter once a gesture has a clock or a look. `Interaction.nextDue` names the time of the
next thing that happens without input, and `Interaction.advance` runs it. That is how a hold fires while
the finger lies still. `Interaction.pressed` and `Interaction.dragged` put the region in those states.
A control that follows a finger along one axis names it in `Interaction.dragAxes`. Inside a scroll view
that goes the other way, it then hears the touch after 10 points of travel and doesn't wait out the
0.15 s. A small handle that a finger only lands on to move it, as a slider's thumb, answers
`Interaction.waitsForScrolls` with false: it hears the touch at contact, and no scroll begins there.
Inside a gesture that has `contendsWithControls` and doesn't go along that axis, its claim holds the
touch after the same 10 points.

A gesture of your own that takes the finger from the controls inside its region overrides
`Interaction.contendsWithControls`. A control inside keeps a drag along an axis that isn't among its
`Interaction.contestedAxes`, which are its `dragAxes` unless it says otherwise. A gesture that takes the finger
only from controls that a drag doesn't move answers with an empty set there. If it can give the finger up on a
move, it says for which in `Interaction.contendsAt`, since the controls inside hear the move first.

A gesture of your own that fills a page should leave the page's edge to the swipe back. Before it
recognizes, it asks `PointerDownInput.waitsForGestureAround` of the down it was given, and waits while that
is true. `Interaction.goesBeforeDrags` is the other side, for a page of your own.

A page that a swipe down closes shares the finger with the lists on it. As the finger lands,
`PointerDownInput.innerScrollDirections` says which ways it can still scroll what lies under it: a list
at its top leaves out down. Answer `Interaction.goesBeforeScrolls` with true for the axis of a swipe
that the lists have no use for. Your gesture then hears each move before they do, and a fast flick,
which passes everyone's slop in one move, is yours and not theirs.

### What it can hear

`Interaction.takes` lists the kinds of input that should arrive. The default is pointers alone. A
two-finger pan of a trackpad arrives as a touch whose `PointerDownInput.isTrackpadPan` is true, and only
where `InputKind.trackpadPan` is on the list and `dragAxes` names an axis to follow it along.

Values of `InputKind`:

- `pointer`: Touches, the mouse and the stylus: `PointerDownInput` and the inputs of its touch.
- `trackpadPan`: Two-finger pans of a trackpad, as the inputs of a touch whose down is one (`PointerDownInput.isTrackpadPan`): a drag follows them, a press does not.
- `wheel`: The scroll wheel, as `PointerScrollInput`s.
- `fingers`: Every finger on the region at once, as the inputs of several touches: any other interaction hears one touch at a time.
- `pinch`: Every finger on the region at once, as `fingers`, and with them the pinch and the turn of a trackpad (`PointerMoveInput.scale`) and the wheel that zooms (`PointerScaleInput`).
- `activation`: Space, Enter and the accessibility tap, as `ActivateInput`s.
- `adjustment`: The value keys of `AdjustValueIntent.defaultShortcuts` and the accessibility increase and decrease, as `AdjustInput`s.
- `contextMenu`: A request for the context menu that comes without a pointer (the keys of `ContextMenuIntent.defaultShortcuts`), as a `ContextMenuInput`.
- `longPress`: The accessibility long press, as a `LongPressInput`.
- `dismiss`: The accessibility dismiss (`SemanticsAction.dismiss`, the escape gesture of VoiceOver), as a `DismissInput`.

For a gesture of several fingers, take `InputKind.pointer` and `InputKind.fingers` together, or `InputKind.pinch` in
place of the second where a trackpad's pinch and a zooming wheel belong to it too. With the first alone a second finger
is turned away, and with the other alone no finger arrives at all. Each finger then comes with its own
`TouchInput.pointer`, so keep them in a map.

A region with `InputKind.wheel` on a list keeps the wheel from the scroll views around it. Give back what
isn't yours in `Interaction.acceptsScroll`: the calendar takes what scrolls sideways, and the page around it
still scrolls up and down. A scroll view inside the region hears the wheel first, unless
`Interaction.goesBeforeScrolls` is true for its axis: a picker turns its rows that way.

Each input is a value with a `time` in seconds and a source, an `InputSource`. Leave a `default` in
your switch, since kinds may be added.

Subtypes of `InteractionInput`:

- TouchInput: An input of one touch, from its `PointerDownInput` to its `PointerUpInput` or `PointerCancelInput`: the touch of `pointer`.
- PointerHoverInput: The mouse moved over the region, or left it.
- PointerScrollInput: A scroll wheel scrolled over the region, or a trackpad where the platform reports its scrolls as a wheel's, as the web does.
- PointerScaleInput: The scroll wheel turned over the region while Control was held, Command on Apple platforms too, or a trackpad pinched where the platform reports it as such a wheel's, as the web does.
- ActivateInput: The region was activated without a touch.
- AdjustInput: The region's value was asked to step without a touch: by a key or an accessibility action.
- LongPressInput: The region was long pressed without a touch: by an assistive action.
- DismissInput: The region was asked to dismiss what it shows without a touch: by an assistive action.
- ContextMenuInput: The region was asked for its context menu without a pointer: a key of `ContextMenuIntent.defaultShortcuts` or an app's own key for it.

`PointerDownInput` knows the most. `PointerDownInput.contactTime` is when the finger touched, even if
the region waited for a scroll view before it passed the touch on. Its `ReadingMirror` flips a touch in a
right-to-left layout, so one gesture serves both directions.

### What a trackpad does where

Flutter hears the start and the end of a two-finger pan in an app. A browser tells it of a wheel that
turns, with no word of fingers that lift, so on the web nothing can be swiped that way: a list would lose
its scroll to a row, or a row would delete on a guess. On Windows it depends on the trackpad's driver.

| Two fingers over | In an app | On the web, or with a mouse wheel |
| --- | --- | --- |
| A list | Scrolls | Scrolls |
| A row with actions, a page, a toast | Swipes it | Nothing. Drag it with the button held |
| A calendar's months | Drags them | Turns a month or more a scroll, sideways |
| A sheet | Moves it, or scrolls its list | Scrolls its list. Drag the sheet with the button held |
| A `GlassPageView` | Turns the page | Turns a page a step, sideways or with Shift held |
| A `GlassSliverRefreshControl` | Refreshes | Nothing. Give the page a reload button |
| Your own `DragInteraction` | Drags | Nothing. The button held drags |

A `PointerCancelInput` says why the touch ended:

Values of `PointerCancelReason`:

- `platform`: The platform cancelled it, or its region left the tree, was hidden or was given other interactions.
- `taken`: Another gesture, such as a scroll, took it.
- `disabled`: The region was disabled.

## Test a gesture without widgets

An `InteractionSession` is the region's judgment without the region: who hears what, the wait, the
claims. It takes the same inputs and has no clock of its own, so a test states the times.

```dart
test('a press in a list lights up after 0.15 s', () {
  var pressed = false;
  final session = InteractionSession([
    PressInteraction(
      onHighlightChanged: (t, {required highlighted}) => pressed = highlighted,
    ),
  ]);
  session.handle(
    const PointerDownInput(
      time: 0,
      pointer: 1,
      position: Offset(20, 20),
      regionSize: Size(200, 44),
      scrollAxes: {Axis.vertical},
    ),
  );
  session.advance(0.1);
  expect(pressed, isFalse);

  session.advance(0.15);
  expect(pressed, isTrue);
});
```

`scrollAxes` puts the row in a vertical list. Leave it out and the press lights up at once.

`InteractionSession.handle` answers with a `SessionOutput`: what the region would tell the arena, and
the events. `InteractionSession.nextDue` is the next time worth calling `advance` at.

**Every input carries its time** A callback's `t` is when the finger did it, on the clock of the nearest `MotionClockScope`, not when
  the frame ran. Pass it on to your motion and a late frame changes nothing in the result.

## All names

- ActivateInput: The region was activated without a touch.
- ActivationEvent: The region was activated: a tap, a click or an activation input.
- AdjustInput: The region's value was asked to step without a touch: by a key or an accessibility action.
- ContextMenuInput: The region was asked for its context menu without a pointer: a key of `ContextMenuIntent.defaultShortcuts` or an app's own key for it.
- DismissInput: The region was asked to dismiss what it shows without a touch: by an assistive action.
- InputCapture: Takes the touches that land where no input host of a control lies yet, anywhere in the view of its context, while it is `armed`.
- InputKind: A kind of input an `Interaction` takes (`Interaction.takes`).
- InputPort: Where the rest of a touch goes after a hand-off: a receiving region in another subtree or an overlay (`InputRegion(port:)`).
- InputRegion: Turns pointer, keyboard, hover and accessibility input into the input of its `interactions`.
- InputSource: Where an input came from: the device or the system path that sent it.
- Interaction: One way a region answers input, such as a press, a long press, a drag, a tap, a dwell or a followed pointer, without widgets, clocks or I/O.
- InteractionEvent: Something an interaction did at a modelled time, which a control may answer with a haptic.
- InteractionInput: One stamped input to an `InteractionSession`, at `time` on the motion clock.
- InteractionRole: How a region takes part in a touch that may also scroll.
- InteractionSession: One region's input policy without widgets: who hears which input when, the scroll delay, claims and loss.
- InteractionUpdate: What an interaction made of an input.
- InteractionVerdict: How far an interaction has taken a touch, each one holding what the one before it holds.
- LongPressArmEvent: A long press with an arming stage armed: a release from now on recognizes it (`LongPressInteraction.armAfter`).
- LongPressInput: The region was long pressed without a touch: by an assistive action.
- LongPressStartEvent: A long press was recognized.
- PointerAcceptedInput: The gesture arena gave the region the touch of `pointer`: no other gesture competes for it any more.
- PointerCancelInput: A tracked pointer ended without a release.
- PointerCancelReason: Why a touch ended without a release.
- PointerDownInput: A pointer touched the region, or two fingers on a trackpad began to pan over it (`isTrackpadPan`).
- PointerHoverInput: The mouse moved over the region, or left it.
- PointerMoveInput: A tracked pointer moved.
- PointerScaleInput: The scroll wheel turned over the region while Control was held, Command on Apple platforms too, or a trackpad pinched where the platform reports it as such a wheel's, as the web does.
- PointerScrollInput: A scroll wheel scrolled over the region, or a trackpad where the platform reports its scrolls as a wheel's, as the web does.
- PointerUpInput: A tracked pointer lifted.
- PressReach: Where a press counts: the area a region takes a finger in, and how far beyond its body the finger may stray and still count as inside.
- ReadingMirror: How the inputs of one touch are heard where its travel follows the reading direction, so a control laid out left to right reads its travel the same both ways.
- ScrollThrough: Lays `overlay` over `child`, and lets the scroll wheel and two fingers on a trackpad through it to the scroll views in `child`.
- ScrubChangeEvent: A finger that slides across the targets of a control moved onto another one: what `InputZones(slides:)` reports to its feedback for each zone the finger slides onto, never for the one it lands on.
- SessionOutput: What a session made of an input: whether the region holds or gives up the touch, and the interactions' events.
- TouchInput: An input of one touch, from its `PointerDownInput` to its `PointerUpInput` or `PointerCancelInput`: the touch of `pointer`.
- ValueCommand: A step a keyboard key or an accessibility action asks of a value: what a slider, a stepper or a page control does with the keys of `AdjustValueIntent.defaultShortcuts`.
