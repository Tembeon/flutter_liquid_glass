---
title: Swipe actions
words: Dismissible, Slidable, swipe to delete, swipeActions
---

# Swipe actions

Buttons behind a row that a sideways swipe uncovers. A longer swipe runs the first one.

*Recording: A letter in an inbox is swiped left and shows Flag and Delete, a tap closes it, and a long swipe to the right marks it read, then unread.*

## Use it

Wrap a row in `GlassSwipeActions` and list the actions of each side. The first of a list stands at the
edge of the row, and a full swipe runs it.

- `trailing` shows on a swipe to the left. Delete, archive and flag live here.
- `leading` shows on a swipe to the right. It suits a toggle, such as read and unread.

`trailing` is required: a row with leading actions alone passes `trailing: const []`. In a
right-to-left language the sides swap.

A `GlassSwipeAction` has a `title`, which a screen reader reads even when `showsTitle` hides it, and
an `onPressed`. `destructive` makes it red and asks for a longer full swipe. A row with no actions on
a side does not move that way.

The row follows the finger after 25 points. Let go while it moves faster than 50 points a second and
it settles the way it was going. Let go slower and it opens when more than half of the buttons show. A
tap on the open row, a touch elsewhere or a scroll closes it.

Every [list section](widgets/list) keeps one of its rows open at a time. Rows that stand elsewhere
get the same from a `SwipeGroup` around them.

## Decide what a full swipe does

A finger that keeps going past the buttons stretches the first action over the others. The phone
ticks, and letting go now runs it. Pulled back, it ticks again, and letting go opens or closes the row
as usual.

A full swipe is a pull over about half of the row, and over most of it for a destructive action. A finger
that started in the middle of the row cannot go that far: a destructive action also runs once the finger
comes near the far edge of the list.

*Recording: A finger pulls a grocery row all the way to the left. The red Delete stretches across it, the finger lets go, and the row leaves the list.*

A `destructive` action on the trailing side sweeps the row away, because your app is about to remove
it. Take its id out of the section's `ids` inside `withSpring`: the button stretches over the row while the
rows below close the gap, after a full swipe and after a tap on the button alike. After any other action, a
flag for one, the row springs home by itself, and so it does after every action on the leading side.

Do that in `onPressed` itself. A tapped row starts to close as its action runs, so the button does not
stretch over one that your app takes out later, when a server has answered. To wait for the server, do it in
`confirm`, which holds the row where it is.

A quick flick only opens the row, however fast it is: the full swipe is reached by a finger that
stays down. Set `trailingFullSwipe` or `leadingFullSwipe` to false for a side whose first action
should always take a tap.

## Ask before it happens

`confirm` runs before `onPressed` and answers with a `Future<bool>`. An open row stays
open while it waits, and one that a trailing `destructive` action swept away stays away. After any other
full swipe the row springs home at once. Until the answer comes it takes no swipe and runs no other action.

*Recording: A long swipe on a diary entry opens an alert that asks whether to delete it. Keep closes the alert and the row slides back.*

True runs the action. False closes the row, and so does an error, which goes to
`FlutterError.reportError`.

## Give an action an icon

*Recording: Four open rows: an action with a title, one with an icon and a title, one with an icon alone, and a tall row whose icon stands above its title.*

The buttons of a side share one shape:

- When every action has an icon, they are capsules, up to 50 points tall. With `showsTitle: false`
  only the icon shows.
- When one of them is a title alone, they are all rounded rectangles that grow with the row, up to 80
  points tall.
- When every action shows an icon and a title and the row is tall enough, as one with a subtitle is,
  the titles go under the icons.

They share one width too, while the row has room for that. In a narrower row each takes its own, and
where even that is too wide, an action with an icon drops its title.

`backgroundColor` gives an action its own fill. Its label turns black or white, whichever reads on
that color, unless you set `foregroundColor`.

## Open a row from code

A `GlassSwipeActionsController` opens and closes the row it is given to, and tells its listeners which
side is open:

```dart
GlassSwipeActions(
  controller: controller,
  trailing: [GlassSwipeAction(title: 'Archive', onPressed: () {})],
  child: GlassListRow(
    title: const Text('Harbor Library'),
    accessories: [
      GlassListAccessory.custom(
        GlassButton(
          semanticLabel: 'More',
          onPressed: controller.open,
          child: const Icon(CupertinoIcons.ellipsis),
        ),
      ),
    ],
  ),
)
```

`GlassSwipeActionsController.open` takes a `GlassSwipeSide` and opens the trailing side without one.
It does nothing on a side without actions, and it fails an assert while no row has the controller.
`openSide` is null while the row is closed or closing. The app owns the controller and disposes it.

**In editing, use the minus** A list with an Edit button shows its deletes behind a red minus, which opens the same Delete. Give
  the row a `GlassListAccessory.delete` for that, see [Editing, moving and selecting
  rows](widgets/list-editing).

## Make it yours

`GlassSwipeActionsStyle` has the colors of the row and its buttons:

`revealColor` is the page behind the open row. A list section sets it to the color of its own page,
so set it yourself only where the page has another one.

A `builder` is a `GlassSwipeActionBuilder` and draws each action. It gets a
`GlassSwipeActionDetails`:

Your widget fills the room of the action, and its natural width decides how wide the side opens. The
row handles the tap, so don't put a button inside. `shown`, `fullSwiped`, `compact` and `statesListenable`
change without a rebuild: listen to them. To keep the stock button for some actions, return a
`GlassSwipeActionButton` with the same details.

### Change how they come in

Under a finger the actions open one after another, each as the row uncovers its place. When a flick or your
code opens the row, all of them scale in at once, as on iOS. `motion` has the springs for that, and a
`stagger` lets each set out a little after the one before:

```dart
const GlassSwipeActionsStyle(
  motion: GlassSwipeActionsMotionStyle(
    spring: Spring(duration: 0.4, bounce: 0.2),
    actionSpring: Spring.bouncy,
    stagger: Duration(milliseconds: 50),
  ),
)
```

`spring` moves the row, `actionSpring` the actions. The way the row follows a finger and where a full swipe
takes over stay as they are, and under Reduce Motion so do the springs.

For more than a scale, a builder follows `details.shown`: 0 while the action is away, 1 once all of it is there,
and past 1 on the swing of a bouncy spring. These actions are round and roll in:

```dart
Widget rolling(BuildContext context, GlassSwipeActionDetails details) =>
    MotionTransition(
      rotation: MotionSelection(() => 3 * (details.shown.value - 1)),
      child: Center(
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: details.action.backgroundColor,
            shape: BoxShape.circle,
          ),
          child: details.action.icon,
        ),
      ),
    );
```

`RawGlassSwipeActions` is the swipe without a look. Its `swipedColor` and `revealColor` paint nothing
until you set them, so it can stand over a photo, as the albums do.

## Accessibility

- **Screen reader.** The actions are custom actions of the row, by their titles, without a swipe.
  That is also how Full Keyboard Access on iOS reaches them.
- **Keys.** The buttons of an open row are Tab stops before the row itself, and Space or Enter presses
  them. Those of a closed row are not.
- **Text size.** Titles grow with the text, up to 17 points. At the accessibility sizes a row is tall
  enough for an icon with its title below it.
- **Haptics.** The full swipe plays a light impact as it takes hold and a selection tick as it lets
  go. A `MotionHapticScope` turns both off.

An action that is only behind a swipe is easy to miss. Offer it on the page the row opens too, or in
[a context menu](widgets/context-menu).

## Test it

```dart
testWidgets('a letter is deleted', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: InboxPage()));
  await tester.pickGlassSwipeAction(find.glassListRow('Tomas'), 'Delete');
  expect(find.text('Tomas'), findsNothing);
});
```

`pickGlassSwipeAction` swipes the row open and taps the action. `swipeGlassRow` only opens it, and
`closeGlassSwipeActions` closes it. The first two take a `side`, trailing by default.

## Reference

### GlassSwipeActions

### GlassSwipeAction

### RawGlassSwipeActions
