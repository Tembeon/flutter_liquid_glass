---
title: Swipe actions
words: Dismissible, Slidable, swipe to delete, swipeActions, swipe action with a menu, snooze
names: GlassSwipeAction, GlassSwipeActionBuilder, GlassSwipeActionButton, GlassSwipeActionDetails, GlassSwipeActions, GlassSwipeActionsController, GlassSwipeActionsMotionStyle, GlassSwipeActionsStyle, RawGlassSwipeActions, RawGlassSwipeGroup
---

# Swipe actions

Buttons behind a row that a sideways swipe uncovers. A longer swipe runs the first one.

*Recording: A letter in an inbox is swiped left and shows Flag and Delete, a tap closes it, and a long swipe to the right marks it read, then unread.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const InboxPage({super.key}) extends StatefulWidget {
  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState() extends State<InboxPage> {
  final _letters = [
    ('Ines Vale', 'The rehearsal moves to Thursday, same room.'),
    ('Harbor Library', 'Two of your books are due back on Friday.'),
    ('Tomas', 'Found the photo from the ferry, look at the sky.'),
    ('Bike workshop', 'Your wheel is true again. Open until six.'),
    ('Ana and Leo', 'Dinner at ours? Bring the small speaker.'),
  ];

  final _unread = {'Ines Vale', 'Tomas'};

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: const GlassNavigationBar(largeTitle: Text('Inbox')),
    child: ListView(
      children: [
        GlassListSection(
          ids: [for (final (sender, _) in _letters) sender],
          children: [
            for (final (sender, text) in _letters) _letter(sender, text),
          ],
        ),
      ],
    ),
  );

  Widget _letter(String sender, String text) {
    final unread = _unread.contains(sender);
    return GlassSwipeActions(
      leading: [
        GlassSwipeAction(
          title: unread ? 'Read' : 'Unread',
          icon: Icon(
            unread ? CupertinoIcons.envelope_open : CupertinoIcons.envelope,
          ),
          backgroundColor: GlassColors.systemBlue,
          onPressed: () => setState(
            () => unread ? _unread.remove(sender) : _unread.add(sender),
          ),
        ),
      ],
      trailing: [
        GlassSwipeAction(
          title: 'Delete',
          icon: const Icon(CupertinoIcons.trash),
          destructive: true,
          onPressed: () => withSpring(
            Spring.smooth,
            () => setState(
              () => _letters.removeWhere((letter) => letter.$1 == sender),
            ),
          ),
        ),
        GlassSwipeAction(
          title: 'Flag',
          icon: const Icon(CupertinoIcons.flag),
          backgroundColor: GlassColors.systemOrange,
          onPressed: () {},
        ),
      ],
      child: GlassListRow(
        title: Text(sender),
        subtitle: Text(text, maxLines: 2),
        accessories: [
          if (unread) const GlassListAccessory.custom(UnreadDot()),
        ],
        onPressed: () {},
      ),
    );
  }
}

class const UnreadDot({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: GlassDynamicColor.resolve(GlassColors.systemBlue, context),
      shape: BoxShape.circle,
    ),
    child: const SizedBox.square(dimension: 10),
  );
}
```

## Use it

Wrap a row in `GlassSwipeActions` and list the actions of each side. The first of a list stands at the
edge of the row, and a full swipe runs it.

- `trailing` shows on a swipe to the left. Delete, archive and flag live here.
- `leading` shows on a swipe to the right. It suits a toggle, such as read and unread.

Give either or both. In a right-to-left language the sides swap.

A `GlassSwipeAction` has a `title`, which a screen reader reads even when `showsTitle` hides it, and
an `onPressed`. `destructive` makes it red and asks for a longer full swipe. A row with no actions on
a side does not move that way. The finger is the page's then: over a row that has only `trailing`, a swipe
to the right takes the [page back](widgets/page-route#swipe-back).

The row follows the finger after 25 points. Let go while it moves faster than 50 points a second and
it settles the way it was going. Let go slower and it opens when more than half of the buttons show. A
tap on the open row, a touch elsewhere or a scroll closes it.

A swipe may begin on a button or a stepper in the row, which then hears no tap, and on a switch, unless
the finger rested on it for 0.1 seconds first. A control that a finger drags, a slider or a
[segmented control](widgets/segmented-control#inside-a-swiped-row) for one, keeps the finger that goes
along it.

Every [list section](widgets/list) keeps one of its rows open at a time. Rows that stand elsewhere
get the same from a `RawGlassSwipeGroup` around them.

## Decide what a full swipe does

A finger that keeps going past the buttons stretches the first action over the others. The phone
ticks, and letting go now runs it. Pulled back, it ticks again, and letting go opens or closes the row
as usual.

A full swipe is a pull over about half of the row, and over most of it for a destructive action. A finger
that started in the middle of the row cannot go that far: a destructive action also runs once the finger
comes near the far edge of the list, and the row goes the rest of the way by itself.

*Recording: A finger pulls a grocery row all the way to the left. The red Delete stretches across it, the finger lets go, and the row leaves the list.*

```dart
Widget build(BuildContext context) => GlassListSection(
  ids: [..._items],
  children: [
    for (final item in _items)
      GlassSwipeActions(
        trailing: [
          GlassSwipeAction(
            title: 'Delete',
            destructive: true,
            onPressed: () => withSpring(
              Spring.smooth,
              () => setState(() => _items.remove(item)),
            ),
          ),
        ],
        child: GlassListRow(title: Text(item)),
      ),
  ],
);
```

The whole demo: [`swipe_actions/full_swipe.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/swipe_actions/full_swipe.dart).

A `destructive` action on the trailing side sweeps the row away, because your app is about to remove
it. Take its id out of the section's `ids` inside `withSpring`: the button stretches over the row while the
rows below close the gap, after a full swipe and after a tap on the button alike. After any other action, a
flag for one, the row springs home by itself, and so it does after every action on the leading side.

A tap on a destructive button that leaves the row in the list shows that something went wrong: the row starts
out under the button, turns and comes back, as in a list on iOS. Only the first action of the side does that.

`destructive` is about the row and not about the color. An archive takes the row away as well, so it is
destructive with a `backgroundColor` of its own:

```dart
GlassSwipeAction(
  title: 'Archive',
  destructive: true,
  backgroundColor: GlassColors.systemIndigo,
  onPressed: () => withSpring(Spring.smooth, () => setState(() => letters.remove(letter))),
)
```

Do that in `onPressed` itself. A tapped row is on its way back as soon as its action has run, so the button does
not stretch over one that your app takes out later, when a server has answered. To wait for the server, do it in
`confirm`, which holds the row off its place.

A quick flick only opens the row, however fast it is: the full swipe is reached by a finger that
stays down. Set `trailingFullSwipe` or `leadingFullSwipe` to false for a side whose first action
should always take a tap.

## Ask before it happens

`confirm` runs before `onPressed` and answers with a `Future<bool>`. While it waits a `destructive` first action
on the trailing side keeps the row away, its button across the whole row, after a tap and after a full swipe
alike. A tap on any other action leaves the row open, and any other full swipe sends it home at once. Until the
answer comes the row takes no swipe and runs no other action.

*Recording: A long swipe on a diary entry opens an alert that asks whether to delete it. Keep closes the alert and the row slides back.*

```dart
Future<bool> _ask(String day) => showGlassConfirmation(
  context: context,
  title: Text('Delete "$day"?'),
  message: const Text('The photos of that day go with it.'),
  confirmLabel: const Text('Delete'),
  cancelLabel: const Text('Keep'),
  destructive: true,
);

Widget _day(String day) => GlassSwipeActions(
  trailing: [
    GlassSwipeAction(
      title: 'Delete',
      icon: const Icon(CupertinoIcons.trash),
      destructive: true,
      confirm: () => _ask(day),
      onPressed: () => withSpring(
        Spring.smooth,
        () => setState(() => _days.remove(day)),
      ),
    ),
  ],
  child: GlassListRow(title: Text(day)),
);
```

The whole demo: [`swipe_actions/confirm.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/swipe_actions/confirm.dart).

True runs the action. False brings the row back and closes it, and so does an error, which goes to
`FlutterError.reportError`.

### Ask with a menu

A menu can grow out of the button itself. `confirm` holds the row while it is open:

*Recording: A letter is swiped left and shows Snooze. A tap on the button grows it into a glass menu with This evening, Tomorrow and Next week. Tomorrow is tapped, the menu flows back into the button and the letter leaves the list.*

```dart
/// A letter whose swipe action asks for a time in a menu out of its button.
class const SnoozeRow(
  final String from,
  final String subject, {
  required final ValueChanged<String> onSnoozed,
  super.key,
}) extends StatefulWidget {
  @override
  State<SnoozeRow> createState() => _SnoozeRowState();
}

class _SnoozeRowState() extends State<SnoozeRow> {
  static const _times = ['This evening', 'Tomorrow', 'Next week'];

  final _row = GlassSwipeActionsController();
  final _menu = GlassMenuController();
  Completer<bool>? _asked;
  String? _until;

  /// Holds the row where it is until a time is picked, or none.
  Future<bool> _ask() async {
    _until = null;
    // A screen reader asks a closed row, which has no button for a menu.
    if (_row.openSide == null) {
      _until = await showGlassActionSheet<String>(
        context: context,
        anchor: GlassAnchor.context(context),
        title: const Text('Snooze until'),
        actions: [
          for (final time in _times)
            GlassAlertAction(value: time, child: Text(time)),
          const GlassAlertCancel(child: Text('Cancel')),
        ],
      );
      return _until != null;
    }
    _menu.open();
    return await (_asked = Completer()).future;
  }

  void _closed() {
    _asked?.complete(_until != null);
    _asked = null;
  }

  late final _style = GlassSwipeActionsStyle(
    builder: (context, details) => GlassMenuAnchor(
      controller: _menu,
      menuChildren: [
        for (final time in _times)
          GlassMenuItem(title: time, onPressed: () => _until = time),
      ],
      onClose: _closed,
      child: GlassSwipeActionButton(details: details),
    ),
  );

  @override
  void dispose() {
    _row.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GlassSwipeActions(
    controller: _row,
    style: _style,
    trailing: [
      GlassSwipeAction(
        title: 'Snooze',
        icon: const Icon(CupertinoIcons.clock_fill),
        backgroundColor: GlassColors.systemIndigo,
        confirm: _ask,
        onPressed: () => widget.onSnoozed(_until!),
      ),
    ],
    child: GlassListRow(
      title: Text(widget.from),
      subtitle: Text(widget.subject),
    ),
  );
}
```

The whole demo: [`swipe_actions/menu.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/swipe_actions/menu.dart).

The [builder](#make-it-yours) puts a `GlassMenuAnchor` around the stock button, and `confirm` opens it and answers
once it has closed. In a row with several actions, do that for the one whose `details.action` it is. Such an
action is not `destructive`, though it takes the letter away: a destructive one would stretch over the row under
its own menu.

There is a button only while the row is open. A screen reader runs an action on a closed row, so there the same
question comes as an [action sheet](widgets/alert#offer-choices-from-a-button), which needs no more than the row.

## Give an action an icon

*Recording: Four open rows: an action with a title, one with an icon and a title, one with an icon alone, and a tall row whose icon stands above its title.*

```dart
Widget build(BuildContext context) => Column(
  mainAxisSize: MainAxisSize.min,
  children: [
    _row(_rows[0], 'A title'),
    _row(_rows[1], 'An icon and a title', icon: _icon),
    _row(_rows[2], 'An icon alone', icon: _icon, showsTitle: false),
    _row(_rows[3], 'A tall row,\nthe title below', icon: _icon),
  ],
);
```

The whole demo: [`swipe_actions/looks.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/swipe_actions/looks.dart).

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

As iOS draws it:

```dart
return GlassSwipeActions(
  leading: [
    GlassSwipeAction(
      title: unread ? 'Read' : 'Unread',
      icon: Icon(
        unread ? CupertinoIcons.envelope_open : CupertinoIcons.envelope,
      ),
      backgroundColor: GlassColors.systemBlue,
      onPressed: () => setState(
        () => unread ? _unread.remove(sender) : _unread.add(sender),
      ),
    ),
  ],
  trailing: [
    GlassSwipeAction(
      title: 'Delete',
      icon: const Icon(CupertinoIcons.trash),
      destructive: true,
      onPressed: () => withSpring(
        Spring.smooth,
        () => setState(
          () => _letters.removeWhere((letter) => letter.$1 == sender),
        ),
      ),
    ),
    GlassSwipeAction(
      title: 'Flag',
      icon: const Icon(CupertinoIcons.flag),
      backgroundColor: GlassColors.systemOrange,
      onPressed: () {},
    ),
  ],
  child: GlassListRow(
    title: Text(sender),
    subtitle: Text(text, maxLines: 2),
    accessories: [
      if (unread) const GlassListAccessory.custom(UnreadDot()),
    ],
    onPressed: () {},
  ),
);
```

Style:

```dart
Widget build(BuildContext context) => GlassTheme(
  data: const GlassThemeData(
    styles: [
      GlassSwipeActionsStyle(
        swipedColor: Color(0xFFE9D3B4),
        backgroundColor: Color(0xFF7A4E2D),
        destructiveBackgroundColor: Color(0xFFB3361E),
        foregroundColor: Color(0xFFFFF3E0),
        textStyle: TextStyle(fontWeight: FontWeight.w700),
      ),
    ],
  ),
  child: GlassListSection(
    children: [
      for (final book in ['The Overstory', 'Piranesi', 'Stoner'])
        GlassSwipeActions(
          trailing: [
            GlassSwipeAction(
              title: 'Remove',
              destructive: true,
              onPressed: () {},
            ),
            GlassSwipeAction(
              title: 'Lend',
              icon: const Icon(CupertinoIcons.person),
              onPressed: () {},
            ),
          ],
          child: GlassListRow(title: Text(book)),
        ),
    ],
  ),
);
```

Your parts:

```dart
class const SquareAction(
  final GlassSwipeActionDetails details, {
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final action = details.action;
    final color = action.destructive
        ? const Color(0xFFE5484D)
        : const Color(0xFF3E63DD);
    return ValueListenableBuilder(
      valueListenable: details.fullSwiped,
      builder: (context, stretched, _) => DecoratedBox(
        decoration: BoxDecoration(
          color: color.withValues(alpha: stretched ? 1 : 0.16),
          borderRadius: BorderRadius.circular(12),
        ),
        child: SizedBox(
          width: 64,
          child: IconTheme(
            data: IconThemeData(
              color: stretched ? const Color(0xFFFFFFFF) : color,
              size: 24,
            ),
            child: Center(child: action.icon),
          ),
        ),
      ),
    );
  }
}
```

Raw:

```dart
class const AlbumCard(
  final String title,
  final Photo photo, {
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => RawGlassSwipeActions(
    trailingFullSwipe: false,
    trailing: [
      GlassSwipeAction(
        title: 'Share',
        icon: const Icon(CupertinoIcons.share),
        onPressed: () {},
      ),
      GlassSwipeAction(
        title: 'Favorite',
        icon: const Icon(CupertinoIcons.heart),
        onPressed: () {},
      ),
    ],
    actionBuilder: (context, details) => Center(
      child: GlassSurface.interactive(
        statesListenable: details.statesListenable,
        child: SizedBox.square(
          dimension: 60,
          child: Center(child: details.action.icon),
        ),
      ),
    ),
    child: ClipRSuperellipse(
      borderRadius: BorderRadius.circular(28),
      child: SizedBox(
        height: 128,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image(image: photo.image, fit: BoxFit.cover),
            Positioned(left: 20, bottom: 14, child: Text(title, style: _title)),
          ],
        ),
      ),
    ),
  );
```

`GlassSwipeActionsStyle` has the colors of the row and its buttons:

Fields of `GlassSwipeActionsStyle`:

- `swipedColor`: `Color?`. What a swiped row is drawn on, until it starts home: systemGray5 by default.
- `revealColor`: `Color?`. What shows behind the open strip: the page's background, as UIKit cuts the card there. A list section sets its page's (systemGroupedBackground, systemBackground in a plain list) where the theme sets none; outside a section it is systemGroupedBackground. A `GlassColorScheme.background` takes the place of both.
- `backgroundColor`: `Color?`. The fill of an action that does not destroy: systemGray3 by default.
- `destructiveBackgroundColor`: `Color?`. The fill of a destructive action: the destructive color of `GlassTheme.colorsOf`, systemRed, by default.
- `foregroundColor`: `Color?`. The color of an action's label on the style's fills: white by default. On an action's own `GlassSwipeAction.backgroundColor`, and on a `GlassColorScheme.destructive` of the app's, the label takes white or black, whichever reads on it.
- `textStyle`: `TextStyle?`. The title's style, before the text size setting scales it: the footnote role by default.
- `focusColor`: `Color?`. The ring around an action focused from the keyboard, and inside the edge of a row that holds no control to focus; null derives it from systemBlue as Flutter's Cupertino controls do, and a transparent color draws none.
- `hoverColor`: `Color?`. What a mouse over an action adds to it; null for a pressed glass's wash, and a transparent color shows none.
- `builder`: `GlassSwipeActionBuilder?`. Builds each action in place of `GlassSwipeActionButton`; the row then draws its actions with no other field but `swipedColor` and `revealColor`, and by `motion`.
- `motion`: `GlassSwipeActionsMotionStyle?`. The springs the row and its actions move on in place of the measured ones.

`revealColor` is the page behind the open row. A list section sets it to the color of its own page,
so set it yourself only where the page has another one.

A `builder` is a `GlassSwipeActionBuilder` and draws each action. It gets a
`GlassSwipeActionDetails`:

Fields of `GlassSwipeActionDetails`:

- `action`: `GlassSwipeAction`. The action to build.
- `actions`: `List<GlassSwipeAction>`. The actions of `action`'s side, the first outermost, which a look sizes its buttons by.
- `index`: `int`. Which of `actions` this is: 0 is the first, outermost at the row's edge.
- `side`: `GlassSwipeSide`. The side the action stands on.
- `statesListenable`: `ValueListenable<Set<WidgetState>>`. The action's states as they change: pressed, hovered and focused.
- `shown`: `ValueListenable<double>`. How much of the action shows, in every frame: 0 gone, 1 all of it, and past 1 on the overshoot of a bouncy spring.
- `fullSwiped`: `ValueListenable<bool>`. Whether a full swipe stretches the action past the others: the first of its side, once the swipe passes the commit and while the release performs it, as long as the row stands past the side's strip. A pressed action that sweeps the row off its place (`GlassSwipeAction.destructive`) stretches as one a full swipe performs.
- `compact`: `ValueListenable<bool>`. Whether the row is too narrow for the actions of this side at their own widths, so each stands as narrow as it goes: its least intrinsic width.

Your widget fills the room of the action, and its natural width decides how wide the side opens. The row scales
it in and fades it as the side opens. The row handles the tap, so don't put a button inside. `shown`,
`fullSwiped`, `compact` and `statesListenable` change without a rebuild: listen to them. To keep the stock button
for some actions, return a `GlassSwipeActionButton` with the same details.

### Change how they come in

Under a finger the actions scale in one after another, each as the row uncovers its place. When a flick or your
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

`spring` moves the row once the finger lets go, `actionSpring` the actions, under the finger too. The way the row
follows a finger and where a full swipe takes over stay as they are, and under Reduce Motion so do the springs.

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
- **Keys.** The context menu key or Shift+F10 opens the focused row on its trailing actions, and pressed
  again on its leading ones. A row with [a context menu](widgets/context-menu) opens that instead, so
  list the actions there too. A row that takes no press and holds no control is a Tab stop as well, for
  these keys. iOS has no key for this: the choice is the package's own.
- **Focus.** A row that opens under the keyboard, by these keys or from its minus, gives the focus to its
  first button. The buttons of an open row are Tab stops before the row itself, and Space or Enter presses
  them. Escape closes the row and gives the focus back.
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

Parameters of `GlassSwipeActions`:

- `child`: `Widget`, required. The row.
- `trailing`: `List<GlassSwipeAction>`, by default `const []`. The trailing actions, the first at the trailing edge.
- `leading`: `List<GlassSwipeAction>`, by default `const []`. The leading actions, the first at the leading edge.
- `trailingFullSwipe`: `bool`, by default `true`. Whether a full swipe performs the first trailing action: a `GlassSwipeAction.destructive` one sweeps the row off, for the app to remove, and any other sends it home.
- `leadingFullSwipe`: `bool`, by default `true`. Whether a full swipe performs the first leading action.
- `controller`: `GlassSwipeActionsController?`. Opens and closes the row from code and hears which side is open, or null.
- `statesController`: `WidgetStatesController?`. Where the row publishes its states (dragged), or null.
- `style`: `GlassSwipeActionsStyle?`. The row's look over the theme's; null leaves it to the theme, then the defaults.

### GlassSwipeAction

Parameters of `GlassSwipeAction`:

- `title`: `String`, required. What the action is called: its label, after its `icon` when it has one unless `showsTitle` is false, and what accessibility reads.
- `onPressed`: `VoidCallback`, required. Called when the action is pressed, performed by a full swipe or by accessibility, once `confirm` answers true where there is one.
- `confirm`: `Future<bool> Function()?`. Asked before the action runs, or null to run it at once.
- `icon`: `Widget?`. Shown before `title`, usually an [`Icon`](https://api.flutter.dev/flutter/widgets/Icon-class.html): the button is then a capsule 12 + 20 + 4 + the title's width + 12 points wide, the icon centered in a 20 point room, as UIKit draws an action with an image and a title.
- `showsTitle`: `bool`, by default `true`. Whether an action with an `icon` shows its `title` beside it; false draws the icon alone in a capsule 60 points wide, as UIKit draws an action with an image and no title.
- `destructive`: `bool`, by default `false`. Whether the action destroys, as a delete does (UIKit `.destructive`), and so takes its row away.
- `backgroundColor`: `Color?`. The action's fill, over the look's: systemRed for a destructive action, systemGray3 otherwise, by default.
- `foregroundColor`: `Color?`. The color of the action's label, over the look's: by default white on the system fills, as UIKit draws it, and on a `backgroundColor` of the app's white or black, whichever reads on it (the prominent glass button's rule, not measured on an action).

### RawGlassSwipeActions

Parameters of `RawGlassSwipeActions`:

- `actionBuilder`: `GlassSwipeActionBuilder`, required. Builds each action, of either side, at the size the row gives it: the action's whole place, or, for one a full swipe stretches, as wide as it stands at the moment.
- `child`: `Widget`, required. The row.
- `trailing`: `List<GlassSwipeAction>`, by default `const []`. The trailing actions, the first at the trailing edge.
- `leading`: `List<GlassSwipeAction>`, by default `const []`. The leading actions, the first at the leading edge.
- `trailingFullSwipe`: `bool`, by default `true`. Whether a full swipe performs the first trailing action: a `GlassSwipeAction.destructive` one sweeps the row off, for the app to remove, and any other sends it home.
- `leadingFullSwipe`: `bool`, by default `true`. Whether a full swipe performs the first leading action.
- `swipedColor`: `Color?`. What a swiped row is drawn on, until it starts home, or null for nothing.
- `revealColor`: `Color?`. What shows behind the open strip, or null for what lies under the row.
- `focusDecoration`: `Decoration?`. What is drawn over the row, and moves with it, while the row is a Tab stop of its own and has the focus; null for nothing.
- `spring`: `Spring?`. The spring the row opens, closes and settles on in place of the measured one, unless Reduce Motion is on; null for that.
- `actionSpring`: `Spring?`. The spring the actions scale on, under a finger and as the row opens and closes, in place of the measured ones, unless Reduce Motion is on; null for those.
- `stagger`: `Duration`, by default `Duration.zero`. The time between two actions that scale in as the row opens, the outermost first, unless Reduce Motion is on; none by default, as on iOS.
- `controller`: `GlassSwipeActionsController?`. Opens and closes the row from code and hears which side is open, or null.
- `statesController`: `WidgetStatesController?`. Where the row publishes its states, or null.

- GlassSwipeAction: One swipe action of a row.
- GlassSwipeActionBuilder: Builds one action of a swiped row from `details`; it runs when the row builds, from the first touch on the row or its first opening on, not when the action's states change.
- GlassSwipeActionButton: An action of a `GlassSwipeActions` row in UIKit 27.2's look, the part a `GlassSwipeActionsStyle.builder` may keep: its fill on a rounded rectangle (beside a title alone) or a capsule, its label centered, or, on a destructive action stretched by a full swipe, at its edge toward the row; an action with an icon and a title also stands its title beneath its icon where the room calls for it.
- GlassSwipeActionDetails: What a `GlassSwipeActionBuilder` builds an action from.
- GlassSwipeActions: A row that a finger swipes sideways to show its actions: `trailing` toward its trailing edge, `leading` toward its leading edge.
- GlassSwipeActionsController: Opens and closes a swiped row from code, and tells which of its sides is open.
- GlassSwipeActionsMotionStyle: The springs a swiped row and its actions move on in place of the measured iOS 27 ones; a null field leaves it to the theme's style, then the measured motion.
- GlassSwipeActionsStyle: The look of a `GlassSwipeActions` row, like Flutter's `ButtonStyle`.
- RawGlassSwipeActions: A row that a finger swipes sideways to show its actions, with the behavior of iOS 27's swipe actions and no look of its own beyond the colors it is given: `actionBuilder` draws each action.
- RawGlassSwipeGroup: The swiped rows of one list section, of which one is open at a time: a `RawGlassSwipeActions` in `child` that starts to open closes the one open before it.
