---
title: Pop-up button
words: DropdownButton, DropdownMenu, dropdown, combo box, select
names: GlassPopUpButton, GlassPopUpButtonBuilder, GlassPopUpButtonChevrons, GlassPopUpButtonDetails, GlassPopUpButtonStyle
---

# Pop-up button

Shows the chosen one of a few options and lets people change it in a menu that grows out of the button.

*Recording: A glass button reads Every week. A tap opens its menu with a check on that row, and a tap on Once a month closes it with the new title in the button. Then a finger holds, slides to Every week and lifts.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class const WateringPlan({super.key}) extends StatefulWidget {
  @override
  State<WateringPlan> createState() => _WateringPlanState();
}

class _WateringPlanState() extends State<WateringPlan> {
  var _days = 7;

  @override
  Widget build(BuildContext context) => GlassPopUpButton<int>(
    value: _days,
    onChanged: (days) => setState(() => _days = days),
    semanticLabel: 'Watering',
    menuChildren: const [
      GlassPopUpItem(value: 1, title: 'Every day'),
      GlassPopUpItem(value: 3, title: 'Every 3 days'),
      GlassPopUpItem(value: 7, title: 'Every week'),
      GlassPopUpItem(value: 30, title: 'Once a month'),
    ],
  );
}
```

## Use it

`GlassPopUpButton` is a [menu](widgets/menu) that keeps one choice. You give it the `value`, the
options and an `onChanged`:

- Each option is a `GlassPopUpItem` with a `value` of your type and a `title`.
- The option whose value equals `value` has the check, and its title is the button's label.
- `onChanged` gets the value of the row that was chosen, also when that row was already checked. Set
  `value` from it. Leave it null and the button is disabled.

Values are compared with `==`, so enums, numbers, strings and records work as they are. If no option
has the value, the button has no label, so make sure one does.

Everything a menu does works here too: hold the button, slide to an option and lift.

## When to use which

Use a pop-up button for one of three to about ten options, where seeing the current one is enough. For
two to four short options people switch between often, a
[segmented control](widgets/segmented-control) shows them all at once. For on and off, use a
[switch](widgets/switch).

## Put it in a list row

In settings a pop-up button stands at the end of a row and looks like text. Return a plain button from its
style's `builder`, and share a `GlassMenuController` with the row so the whole row opens the menu.

*Recording: A list section titled Alarm. A tap on the Sound row opens a menu out of its value, and First light replaces Harbor. Then the menu brings Harbor back.*

```dart
GlassListRow(
  title: const Text('Sound'),
  onPressed: _menu.open,
  accessories: [
    GlassListAccessory.custom(
      GlassPopUpButton<String>(
        controller: _menu,
        value: _sound,
        onChanged: (sound) => setState(() => _sound = sound),
        semanticLabel: 'Sound',
        menuChildren: [
          for (final sound in const ['Harbor', 'First light', 'Rain'])
            GlassPopUpItem(value: sound, title: sound),
        ],
        style: GlassPopUpButtonStyle(
          builder: (context, details) => GlassButton.plain(
            onPressed: details.onPressed,
            statesController: details.statesController,
            focusNode: details.focusNode,
            child: details.label,
          ),
        ),
      ),
    ),
  ],
),
```

The whole demo: [`pop_up_button/in_list.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/pop_up_button/in_list.dart).

## Group the options

Options can stand in a `GlassMenuSection` or behind a `GlassSubmenu`. The button finds the chosen one
wherever it is.

*Recording: A unit button opens a menu with a submenu By volume and a section By weight. Cups is chosen in the submenu and shows in the button. Then Grams is chosen again.*

```dart
Widget build(BuildContext context) => GlassPopUpButton<Unit>(
  value: _unit,
  onChanged: (unit) => setState(() => _unit = unit),
  semanticLabel: 'Unit',
  menuChildren: const [
    GlassSubmenu(
      title: 'By volume',
      icon: Icon(CupertinoIcons.lab_flask),
      children: [
        GlassPopUpItem(value: Unit.cups, title: 'Cups'),
        GlassPopUpItem(value: Unit.spoons, title: 'Spoons'),
        GlassPopUpItem(value: Unit.pinches, title: 'Pinches'),
      ],
    ),
    GlassMenuSection(
      title: 'By weight',
      children: [
        GlassPopUpItem(value: Unit.grams, title: 'Grams'),
        GlassPopUpItem(value: Unit.ounces, title: 'Ounces'),
      ],
    ),
  ],
);
```

The whole demo: [`pop_up_button/groups.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/pop_up_button/groups.dart).

Ordinary `GlassMenuItem` rows may stand among them, for something like "Add a unit". They run their
own `onPressed` and leave the value alone.

Options in a `GlassMenuDeferred` are unknown until it has loaded, so the button has no label while its
value is one of them. Put the current option outside the deferred group.

## Change the button

The look of both is in `style`, a `GlassPopUpButtonStyle`, or in the theme for every pop-up button of the app:
`buttonStyle` colors and sizes the glass button, `menuStyle` is the [menu](widgets/menu#make-it-yours)'s look
over that of the other menus, and `builder` returns another button. It gets the finished label with its
chevrons, and what a button needs to open the menu:

*Recording: Four pop-up buttons that read Normal: glass, gray, tinted, and plain text.*

```dart
_popUp(
  (context, details) => GlassButton.gray(
    onPressed: details.onPressed,
    statesController: details.statesController,
    focusNode: details.focusNode,
    child: details.label,
  ),
),
```

The whole demo: [`pop_up_button/buttons.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/pop_up_button/buttons.dart).

Fields of `GlassPopUpButtonDetails`:

- `onPressed`: `VoidCallback?`. Opens the menu, or null while the button is disabled.
- `label`: `Widget`. The chosen value's title with the pop-up chevrons after it, in the text style of the button around it.
- `title`: `String`. The chosen value's title by itself, for a label of the app's own, which may keep the chevrons (`GlassPopUpButtonChevrons`); empty while no option of the menu has the value.
- `style`: `GlassPopUpButtonStyle`. The look the button draws with: its own style over the theme's.
- `statesController`: `WidgetStatesController?`. The pop-up's `GlassPopUpButton.statesController`, for the button to take.
- `focusNode`: `FocusNode?`. The pop-up's `GlassPopUpButton.focusNode`, for the button to take.

Pass all of them on. Without `statesController` and `focusNode` the button still works, but the ones
you gave the pop-up button hear nothing.

A button of yours may leave `label` out and draw `title` its own way. `GlassPopUpButtonChevrons` are the
chevrons alone, in the color and size of the text beside them:

```dart
GlassPopUpButtonStyle(
  builder: (context, details) => GlassButton.tinted(
    onPressed: details.onPressed,
    statesController: details.statesController,
    focusNode: details.focusNode,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [Text(details.title), const GlassPopUpButtonChevrons()],
    ),
  ),
)
```

Fields of `GlassPopUpButtonStyle`:

- `buttonStyle`: `GlassButtonStyle?`. The look of the default button, over the theme's `GlassButtonStyle`.
- `menuStyle`: `GlassMenuStyle?`. The look of the menu the button opens, over the theme's `GlassMenuStyle`.
- `builder`: `GlassPopUpButtonBuilder?`. Builds the button in place of a `GlassButton` around `GlassPopUpButtonDetails.label`, which it may keep: one of iOS's other buttons, such as `GlassButton.gray`, or a control of the app's own.

## Accessibility

- **Screen reader.** The button reads the chosen title. A title alone rarely says what is being chosen.
  Where no text beside the button does, set the label of the button itself in the `builder`, such as
  "Watering, every week". The open menu takes that name too, or its own from `semanticLabel`, and is called
  "Menu" with neither.
- **Keys.** Space and Enter open the menu, and the keys inside are those of a
  [menu](widgets/menu#accessibility).
- **Checks.** The chosen option reads as checked.
- **Text size.** The title grows with the text, and one too long for its place goes on in the next line,
  as the label of any [button](widgets/button#accessibility).

## Test it

```dart
testWidgets('watering can be set to daily', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: PlantPage()));
  await tester.pickGlassMenuItem(find.text('Every week'), 'Every day');
  expect(find.text('Every day'), findsOneWidget);
});
```

## Reference

Parameters of `GlassPopUpButton`:

- `value`: `T`, required. The chosen value; the option that holds it shows on the button.
- `menuChildren`: `List<GlassMenuEntry>`, required. The menu's entries, among them `GlassPopUpItem`s of `T`.
- `onChanged`: `ValueChanged<T>?`, required. Called with the value of an option chosen from the menu; null disables the button.
- `style`: `GlassPopUpButtonStyle?`. The look of the button and of its menu, over the theme's.
- `menuOrder`: `GlassMenuOrder`, by default `GlassMenuOrder.automatic`. The order of the menu's entries when opening upward or downward.
- `controller`: `GlassMenuController?`. Opens and closes the button's menu from code, or null.
- `onOpen`: `VoidCallback?`. Called when the menu starts to show.
- `onClose`: `VoidCallback?`. Called when the menu has gone.
- `semanticLabel`: `String?`. What the menu is called for screen readers; null takes the button's own `semanticLabel`, or `GlassLocalizations.menuLabel` where it has none.
- `statesController`: `WidgetStatesController?`. The states of the button, which `GlassPopUpButtonStyle.builder` is given to hand to its control; the default `GlassButton` takes it. The app's to dispose.
- `focusNode`: `FocusNode?`. The focus node of the button, which `GlassPopUpButtonStyle.builder` is given to hand to its control; the default `GlassButton` takes it. The app's to dispose.

### GlassPopUpItem

Parameters of `GlassPopUpItem`:

- `value`: `T`, required. What the row stands for.
- `title`: `String`, required. The row's title; on a pop-up button, also the button's label while `value` is chosen.
- `subtitle`: `String?`. A second line under the title in the secondary color.
- `icon`: `Widget?`. The leading glyph, usually an [`Icon`](https://api.flutter.dev/flutter/widgets/Icon-class.html), if any; drawn at the menu's icon size in the row's text color unless it sets its own.
- `enabled`: `bool`, by default `true`. Whether the row can be chosen.

- GlassPopUpButton: A button that shows its chosen value and opens a menu of the others.
- GlassPopUpButtonBuilder: Builds the button of a `GlassPopUpButton` from `details`: its label and what opens the menu.
- GlassPopUpButtonChevrons: The chevrons of a pop-up button, a part a `GlassPopUpButtonStyle.builder` may keep beside a label of its own: one points up and one down, in the color of the text beside them and as large with it.
- GlassPopUpButtonDetails: What a `GlassPopUpButtonBuilder` builds the button from.
- GlassPopUpButtonStyle: The look of a `GlassPopUpButton`; a null field leaves it to the theme's style, then the default.
