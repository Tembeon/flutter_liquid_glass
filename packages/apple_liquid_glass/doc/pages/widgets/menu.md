---
title: Menu
words: PopupMenuButton, MenuAnchor, CupertinoMenuAnchor, menu background, menu background color, submenu, MenuButton, PopupMenuItem, CheckedPopupMenuItem, MenuItemButton, showMenu
names: GlassMenuAnchor, GlassMenuAnchorChildBuilder, GlassMenuBackground, GlassMenuBackgroundBuilder, GlassMenuBackgroundDetails, GlassMenuCard, GlassMenuCheckmark, GlassMenuController, GlassMenuDeferred, GlassMenuDivider, GlassMenuElementSize, GlassMenuEntry, GlassMenuHeaderBuilder, GlassMenuHeaderDetails, GlassMenuHighlight, GlassMenuHighlightBuilder, GlassMenuHighlightDetails, GlassMenuItem, GlassMenuItemState, GlassMenuLayoutDelegate, GlassMenuMetrics, GlassMenuMotionStyle, GlassMenuRow, GlassMenuRowBuilder, GlassMenuRowDetails, GlassMenuRowsLayout, GlassMenuSection, GlassMenuSectionHeader, GlassMenuSelection, GlassMenuStyle, GlassMenuSubmenuHeader, GlassMenuSubmenuHeaderBuilder, GlassMenuSubmenuHeaderDetails, GlassMenuSubmenuHeaderFrame, GlassMenuWidget, GlassPopUpItem, GlassSubmenu, RawGlassMenuAnchor, RawGlassMenuBackgroundBuilder, RawGlassMenuBackgroundDetails, RawGlassMenuElementBuilder, RawGlassMenuElementDetails, RawGlassMenuHeaderBuilder, RawGlassMenuHeaderDetails, RawGlassMenuHighlightBuilder, RawGlassMenuHighlightDetails, RawGlassMenuLayerBuilder, RawGlassMenuRowBuilder, RawGlassMenuRowDetails, RawGlassMenuScrollbarBuilder, RawGlassMenuScrollbarDetails, RawGlassMenuSourceGlassBuilder, RawGlassMenuSubmenuHeaderBuilder, RawGlassMenuSubmenuHeaderDetails
---

# Menu

A list of actions that grows out of the control that opens it. A finger can open it, slide to an item and choose it in one movement.

*Recording: A finger holds a glass button, the menu grows out of it, and the finger slides down to Favorite and lifts. A heart appears in the button. A tap opens the menu again and Unfavorite takes the heart away.*

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const PhotoMenu({super.key}) extends StatefulWidget {
  @override
  State<PhotoMenu> createState() => _PhotoMenuState();
}

class _PhotoMenuState() extends State<PhotoMenu> {
  var _favorite = false;

  @override
  Widget build(BuildContext context) => GlassMenuAnchor(
    menuChildren: [
      GlassMenuItem(
        title: 'Share',
        icon: const Icon(CupertinoIcons.share),
        onPressed: () {},
      ),
      GlassMenuItem(
        title: 'Duplicate',
        icon: const Icon(CupertinoIcons.plus_square_on_square),
        onPressed: () {},
      ),
      GlassMenuItem(
        title: _favorite ? 'Unfavorite' : 'Favorite',
        icon: Icon(
          _favorite ? CupertinoIcons.heart_slash : CupertinoIcons.heart,
        ),
        onPressed: () => setState(() => _favorite = !_favorite),
      ),
      GlassMenuItem(
        title: 'Delete',
        icon: const Icon(CupertinoIcons.trash),
        destructive: true,
        onPressed: () {},
      ),
    ],
    builder: (context, controller, child) => GlassButton(
      onPressed: controller.open,
      style: const GlassButtonStyle(controlSize: GlassControlSize.large),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          const Text('Day 3'),
          Icon(
            _favorite ? CupertinoIcons.heart_fill : CupertinoIcons.ellipsis,
          ),
        ],
      ),
    ),
  );
}
```

## Use it

`GlassMenuAnchor` wraps the control that opens the menu. `menuChildren` are the rows, and `builder`
builds the control:

- Pass `controller.open` to the control's `onPressed`, and a tap opens the menu.
- Pass any other callback, and a tap runs it. The menu then opens on a hold.
- Leave the builder out and give a `child`. The menu opens on a hold.

The rows are values, so build them from your state in `build` as you would widgets. An item's
`onPressed` runs first and the menu closes after it. A title that changes in that frame rides back
into the button with the closing glass, as the heart does above.

To open or close a menu from elsewhere, give the anchor a `GlassMenuController` and call its `open`
and `close`:

```dart "controller: menu" "menu.open"
CallbackShortcuts(
  bindings: {const SingleActivator(LogicalKeyboardKey.f10): menu.open},
  child: GlassMenuAnchor(
    controller: menu,
    menuChildren: sortItems,
    builder: (context, controller, child) => GlassButton(
      onPressed: controller.open,
      child: const Text('Sort'),
    ),
  ),
)
```

A menu pushes no route. It shows on the app's root overlay, above bars and sheets. To keep it inside
part of the screen, put a `PresentationContext` with a navigator of its own around that part.

## One piece of glass

The button and its menu are one glass body. As the menu leaves, a neck joins the two until it
stretches thin and lets go. As it closes, the menu flows back into the button.

A `GlassButton` or a `RawGlassButton` hands the menu its own glass, so the menu starts in the
button's shape and tint, and the button's label fades on it. Around any other control, such as an
icon or a line of text, the menu grows untinted glass from the control's box. The open menu is untinted
either way, and [Color the glass](#color-the-glass) shows what an app can do about it.

The button is off the screen while its menu is open, and the menu draws it live in its place. If the
page scrolls or the button changes meanwhile, the menu closes onto the button where it then is.

The menu opens downward from a button in the upper half of the safe area and upward from one in the
lower half. It covers the button and is centered on it. Where that would bring it within 8 points of a
side of the safe area, it lines up with the button's nearer edge instead.

An open menu closes when the window changes its size or its safe area, as in a rotation. The keyboard
coming or going leaves it open.

## Hold, slide, lift

A tap opens the menu when the finger leaves. A finger that stays opens it after 0.22 seconds and
keeps going: it slides over the rows with a selection tick on each, and the row it lifts from is
chosen. Lift without leaving the button and the menu stays open for a second touch.

- A button smaller than 44 x 44 points takes a finger anywhere in that square around it. A tap still
  counts when the finger drifts up to 70 points outside.
- A finger dragged past the edge of the open menu pulls the glass after it.
- A touch outside closes the menu, and so does Back. Nothing under that touch gets a tap.
- In a list, a finger that holds the button belongs to the menu, and the list doesn't scroll.

The hold, the reach and the timing are measured on iOS 27.

## Say what an item does

A `GlassMenuItem` has a `title`, and can have a `subtitle`, an `icon` on its leading side and a
state. Set `destructive` for what can't be undone: the row turns red. Set `enabled` to false to dim a
row people should know about, and `hidden` to leave one out.

An item without an `onPressed` is not dimmed, unlike a Flutter button. It closes the menu and runs
nothing.

`GlassMenuSection` groups items. The gap between two groups is 21 points with a hairline in it, and a
section's `title` stands above its rows in small text. For a line between rows without a group, put a
`GlassMenuDivider` between them. It draws nothing inside a section.

*Recording: An open menu with three cells across its top, Scan, Pin and Lock, then a section titled Recipe with Move to folder and a dimmed Print.*

```dart
GlassMenuSection(
  elementSize: GlassMenuElementSize.medium,
  children: [
    for (final (title, icon) in const [
      ('Scan', CupertinoIcons.doc_text_viewfinder),
      ('Pin', CupertinoIcons.pin),
      ('Lock', CupertinoIcons.lock),
    ])
      GlassMenuItem(title: title, icon: Icon(icon), onPressed: () {}),
  ],
),
GlassMenuSection(
  title: 'Recipe',
  children: [
    GlassMenuItem(
      title: 'Move to folder',
      subtitle: 'Soups and stews',
      icon: const Icon(CupertinoIcons.folder),
      onPressed: () {},
    ),
    const GlassMenuItem(
      title: 'Print',
      icon: Icon(CupertinoIcons.printer),
      enabled: false,
    ),
  ],
),
```

The whole demo: [`menu/medium_cells.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/menu/medium_cells.dart).

Titles wrap to three lines, and a section's `maxTitleLines` changes that for its rows. The header of an
open submenu wraps as the row it came out of. A group none of whose items has an `icon` has no column
for icons.

### Order

A menu that opens upward turns its rows around, so the first one is still the one next to the button.
That is `GlassMenuOrder.automatic`, and it suits a list of actions. Use `GlassMenuOrder.fixed` where
the order carries meaning, such as text sizes from small to large.

Values of `GlassMenuOrder`:

- `automatic`: The first entry sits next to the button: a button's menu that opens upward reverses its entries, as UIKit's button menus do. A context menu keeps its order above its preview, as UIKit's does (iOS 27.2).
- `priority`: The first entry sits next to the button or the preview: a menu that opens upward reverses its entries.
- `fixed`: The entries keep their order whichever way the menu opens.

## Give an item keys

`shortcut` is the [`KeyShortcut`](motion/keyboard#one-shortcut-everywhere) that does the same as the row:

```dart
GlassMenuItem(
  title: 'Archive',
  shortcut: const KeyShortcut(LogicalKeyboardKey.keyE, command: true),
  onPressed: archive,
)
```

On macOS, Windows and Linux the row shows it at its end, ⌘E or Ctrl+E, and its title wraps before it. On iOS
and Android, whose menus show no keys, a screen reader still reads them.

The menu also answers the keys, so don't bind them once more:

- While it is open, they run the item and close the menu, as a click does.
- A `GlassMenuAnchor`'s keys and those of a bar button's menu work while the menu is closed too, wherever the
  focus is in the page.
- Those of a [menu for every row](widgets/list#give-every-row-a-menu) around a
  [`GlassListSelection`](widgets/list-editing#select-with-a-mouse-and-keys) act on the selected rows, while the
  list has the focus.
- A single `GlassContextMenu` answers only while it is open. Two photos on a page would want the same keys.

An item that is disabled or hidden answers nothing.

## Show what is on

An item's `state` draws a check or a dash before its title. As soon as one row has a mark, all rows
of the list move over to make room for it.

*Recording: A Layers menu with Traffic checked. A tap checks Cycling, a tap on All layers checks the rest and turns its own dash into a check, and two taps take Cycling and Transit off again.*

```dart
GlassMenuItemState get _all => _shown.isEmpty
    ? GlassMenuItemState.off
    : _shown.length == _layers.length
    ? GlassMenuItemState.on
    : GlassMenuItemState.mixed;

List<GlassMenuEntry> _menu() => [
  GlassMenuItem(
    title: 'All layers',
    state: _all,
    keepsMenuOpen: true,
    onPressed: () => setState(
      _all == GlassMenuItemState.on
          ? _shown.clear
          : () => _shown.addAll(_layers),
    ),
  ),
  const GlassMenuDivider(),
  for (final layer in _layers)
    GlassMenuItem(
      title: layer,
      state: _shown.contains(layer)
          ? GlassMenuItemState.on
          : GlassMenuItemState.off,
      keepsMenuOpen: true,
      onPressed: () => setState(() {
        if (!_shown.remove(layer)) _shown.add(layer);
      }),
    ),
];
```

The whole demo: [`menu/checkmarks.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/menu/checkmarks.dart).

`keepsMenuOpen` leaves the menu open after a tap, for rows people set several of. The menu holds no
state: change yours, rebuild, and the open menu shows it. Rows you add or remove make it grow or
shrink on a spring. The menu knows a row again by its title: the keyboard focus, an open submenu and a
row just tapped stay with it as others come in above.

Values of `GlassMenuItemState`:

- `off`: No mark.
- `on`: A checkmark in the selection column.
- `mixed`: A dash in the selection column.

Where only one item of a group can be on, set `singleSelection` on the section. It keeps the column
for the check even while nothing is checked. If choosing is all the menu does, use a
[pop-up button](widgets/pop-up-button) and get the checks for free.

A button that chooses a value but shows something else, such as an icon, takes the same options: put
`GlassPopUpItem` rows in a `GlassMenuAnchor` and give its `selection` a `GlassMenuSelection` of their
type, such as `GlassMenuSelection<TextDirection>`. Without a `selection` those rows fail an assert in
debug and are dimmed in release.

## Open a second card

A `GlassSubmenu` is a row that opens a card over the menu. Tap it, or rest a sliding finger on it for
0.53 seconds, and slide on into the card without lifting.

*Recording: A finger holds the Trips button, slides to Sort by and rests there. A card with Date, Name and Distance opens under it, and the finger slides on to Name and lifts.*

```dart
GlassSubmenu(
  title: 'Sort by',
  subtitle: _sort,
  icon: const Icon(CupertinoIcons.arrow_up_arrow_down),
  children: [
    GlassMenuSection(
      singleSelection: true,
      children: [
        for (final sort in const ['Date', 'Name', 'Distance'])
          GlassMenuItem(
            title: sort,
            state: sort == _sort
                ? GlassMenuItemState.on
                : GlassMenuItemState.off,
            onPressed: () => setState(() => _sort = sort),
          ),
      ],
    ),
  ],
),
```

The whole demo: [`menu/submenu.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/menu/submenu.dart).

The card's header, a tap on the menu behind it, or Escape goes back. Its `subtitle` is a good place
for the current choice, so people can read it without opening the card. Submenus nest, and choosing an
item in any of them closes the whole menu, unless the item has `keepsMenuOpen`.

## Lay out small actions in a row

`elementSize` turns the first items of a section into cells. `GlassMenuElementSize.small` puts four
icons across and `GlassMenuElementSize.medium` three icons with a label under each. Only the first
line becomes cells, so a fifth small item is an ordinary row.

A section with `palette` set is one line of swatches or symbols. Its checked item stands on a plate,
and `iconColor` gives each its own color.

*Recording: A Letter menu with four icon cells across the top and five flags in a row. Taps choose the blue flag, then the orange one.*

```dart
List<GlassMenuEntry> _menu() => [
  GlassMenuSection(
    elementSize: GlassMenuElementSize.small,
    children: [
      for (final (title, icon) in const [
        ('Reply', CupertinoIcons.arrowshape_turn_up_left),
        ('Reply all', CupertinoIcons.arrowshape_turn_up_left_2),
        ('Forward', CupertinoIcons.arrowshape_turn_up_right),
        ('Archive', CupertinoIcons.archivebox),
      ])
        GlassMenuItem(title: title, icon: Icon(icon), onPressed: () {}),
    ],
  ),
  GlassMenuSection(
    palette: true,
    children: [
      for (final MapEntry(key: name, value: color) in _flags.entries)
        GlassMenuItem(
          title: name,
          icon: const Icon(CupertinoIcons.flag_fill),
          iconColor: GlassDynamicColor.resolve(color, context),
          state: name == _flag
              ? GlassMenuItemState.on
              : GlassMenuItemState.off,
          keepsMenuOpen: true,
          onPressed: () => setState(() => _flag = name),
        ),
    ],
  ),
  GlassMenuItem(
    title: 'Mute this thread',
    icon: const Icon(CupertinoIcons.bell_slash),
    onPressed: () {},
  ),
];
```

The whole demo: [`menu/cells.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/menu/cells.dart).

Small and medium cells draw no check. Give such an item a `selectedIcon`, and it stands in for `icon`
while the item is on.

Give every cell a `title` even where it shows only an icon: it is what a screen reader says.

Values of `GlassMenuElementSize`:

- `small`: Icon-only cells, four across (58.5 x 51.67 pt).
- `medium`: Icon over a 12 pt label, three across (78 x 77 pt).
- `large`: Full-width rows.

## Let a long menu scroll

A menu is at most 520 points tall, less where the safe area is shorter. A longer one scrolls, and a
row under the finger that starts to scroll isn't chosen. `maxHeight` in the style's metrics makes it
scroll sooner, here at 300 points.

A submenu's card has the same limit and scrolls the same way, under a header that stays in place. About
ten rows fit in it.

*Recording: A long menu of cities under the headers Europe, Asia and Oceania scrolls under a finger.*

```dart
Widget build(BuildContext context) => GlassMenuAnchor(
  style: const GlassMenuStyle(metrics: GlassMenuMetrics(maxHeight: 300)),
  menuChildren: [
    for (final (region, cities) in const [
      ('Europe', ['Lisbon', 'London', 'Madrid', 'Oslo', 'Paris', 'Rome']),
      ('Asia', ['Hanoi', 'Osaka', 'Seoul', 'Taipei', 'Tokyo']),
      ('Oceania', ['Auckland', 'Perth', 'Sydney']),
    ])
      GlassMenuSection(
        title: region,
        children: [
          for (final city in cities)
            GlassMenuItem(title: city, onPressed: () {}),
        ],
      ),
  ],
  builder: (context, controller, child) => GlassButton(
    onPressed: controller.open,
    child: const Text('Add a city'),
  ),
);
```

The whole demo: [`menu/scrolling.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/menu/scrolling.dart).

People have to read a menu before they can use it. Past ten rows or so, a
[sheet](widgets/sheet) with a list and a search field is easier on them.

## Load rows as the menu opens

`GlassMenuDeferred` shows a loading row, calls your function and puts what it returns in the row's
place. The call comes as soon as a finger touches the button, before the menu shows. A group inside a
submenu loads when its card opens. In a section of cells the loading row stands under them.

*Recording: A Play on menu opens with This phone and a loading row. After a moment the menu grows to show three speakers.*

```dart
static Future<List<GlassMenuEntry>> _nearby() async {
  await Future<void>.delayed(const Duration(milliseconds: 1400));
  return [
    for (final (room, state) in const [
      ('Kitchen', 'Playing'),
      ('Workshop', 'Idle'),
      ('Balcony', 'Idle'),
    ])
      GlassMenuItem(
        title: room,
        subtitle: state,
        icon: const Icon(CupertinoIcons.hifispeaker),
        onPressed: () {},
      ),
  ];
}

@override
Widget build(BuildContext context) => GlassMenuAnchor(
  menuChildren: [
    GlassMenuItem(
      title: 'This phone',
      icon: const Icon(CupertinoIcons.device_phone_portrait),
      onPressed: () {},
    ),
    const GlassMenuDivider(),
    const GlassMenuDeferred(
      _nearby,
      cache: false,
      loadingTitle: 'Looking around',
    ),
  ],
  builder: (context, controller, child) => GlassButton(
    onPressed: controller.open,
    child: const Text('Play on'),
  ),
);
```

The whole demo: [`menu/deferred.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/menu/deferred.dart).

The answer is kept for the next open. Set `cache` to false to ask each time. The menu tells one
deferred group from another by its function, so a closure written in `build` needs an `id`, or every
rebuild starts the load again.

A load that throws reports to `FlutterError` and counts as an empty answer, which is kept like any
other. Catch what can fail, return a disabled item that says so, and set `cache` to false so the next
open tries again.

## Put a control in a menu

`GlassMenuWidget` is a row with a widget of yours in it, 16 points in from each side. It takes its own
touches: the menu neither highlights the row nor closes for it.

*Recording: A Table lamp menu with Reading, Dinner and a slider. A tap on Reading moves the slider up, then a finger drags it back down.*

```dart
GlassMenuWidget(
  id: #light,
  builder: (context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    child: ValueListenableBuilder(
      valueListenable: _light,
      builder: (context, light, _) => GlassSlider(
        value: light,
        animated: true,
        semanticLabel: 'Brightness',
        onChanged: (light) => _light.value = light,
      ),
    ),
  ),
),
```

The whole demo: [`menu/slider.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/menu/slider.dart).

## Make it yours

What a menu draws are builders you can replace, one part or all of them. Its motion is one object,
`MenuMotion`, described with the [motion laws](motion/laws-presentations).

As iOS draws it:

```dart
class const PhotoMenu({super.key}) extends StatefulWidget {
  @override
  State<PhotoMenu> createState() => _PhotoMenuState();
}

class _PhotoMenuState() extends State<PhotoMenu> {
  var _favorite = false;

  @override
  Widget build(BuildContext context) => GlassMenuAnchor(
    menuChildren: [
      GlassMenuItem(
        title: 'Share',
        icon: const Icon(CupertinoIcons.share),
        onPressed: () {},
      ),
      GlassMenuItem(
        title: 'Duplicate',
        icon: const Icon(CupertinoIcons.plus_square_on_square),
        onPressed: () {},
      ),
      GlassMenuItem(
        title: _favorite ? 'Unfavorite' : 'Favorite',
        icon: Icon(
          _favorite ? CupertinoIcons.heart_slash : CupertinoIcons.heart,
        ),
        onPressed: () => setState(() => _favorite = !_favorite),
      ),
      GlassMenuItem(
        title: 'Delete',
        icon: const Icon(CupertinoIcons.trash),
        destructive: true,
        onPressed: () {},
      ),
    ],
    builder: (context, controller, child) => GlassButton(
      onPressed: controller.open,
      style: const GlassButtonStyle(controlSize: GlassControlSize.large),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          const Text('Day 3'),
          Icon(
            _favorite ? CupertinoIcons.heart_fill : CupertinoIcons.ellipsis,
          ),
        ],
      ),
    ),
  );
}
```

Style:

```dart
static const _plum = GlassDynamicColor.withBrightness(
  color: Color(0xFF4A1D8C),
  darkColor: Color(0xFFEFE4FF),
);
static const _rose = GlassDynamicColor.withBrightness(
  color: Color(0xFFB4235A),
  darkColor: Color(0xFFFFC2D6),
);

@override
Widget build(BuildContext context) => GlassMenuAnchor(
  style: const GlassMenuStyle(
    textStyle: TextStyle(
      color: _plum,
      fontSize: 17,
      fontWeight: FontWeight.w600,
    ),
    highlightColor: Color(0x598E5BD0),
    separatorColor: Color(0x998E5BD0),
    destructiveColor: _rose,
  ),
```

Your parts:

```dart
const _ink = Color(0xFF4A3420);
const _rule = Color(0xFFC9703F);

Widget _paper(BuildContext context, GlassMenuBackgroundDetails details) =>
    CustomPaint(painter: _Paper(details.frame));

class _Paper(final ValueListenable<GlassFrame> frame) extends CustomPainter {
  this : super(repaint: frame.inFrame);

  @override
  void paint(Canvas canvas, Size size) {
    final frame = this.frame.value;
    final edge = GlassBody.of(frame, size).edgeInBox;
    Paint ink(Color color) =>
        Paint()..color = color.withValues(alpha: color.a * frame.opacity);
    canvas
      ..drawPath(
        edge.shift(const Offset(0, 3)),
        ink(const Color(0x59000000))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      )
      ..drawPath(edge, ink(const Color(0xFFFBF1DC)))
      ..drawPath(
        edge,
        ink(_rule)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_Paper oldDelegate) => oldDelegate.frame != frame;
}

Widget _band(BuildContext context, GlassMenuSubmenuHeaderDetails details) =>
    Stack(
      fit: StackFit.expand,
      children: [
        MotionDriven(
          template: () => Opacity(opacity: details.frame.value.chevronTurn),
          child: const ColoredBox(color: Color(0x59C9703F)),
        ),
        GlassMenuSubmenuHeader(details: details),
      ],
    );

const _recipe = GlassMenuStyle(
  textStyle: TextStyle(color: _ink, fontWeight: FontWeight.w500),
  highlightColor: Color(0x33C9703F),
  separatorColor: Color(0x66C9703F),
  metrics: GlassMenuMetrics(cornerRadius: 14),
  backgroundBuilder: _paper,
  submenuHeaderBuilder: _band,
);
```

Raw:

```dart
final class PersonItem(final Person person, {super.state, super.onPressed})
    extends GlassMenuItem {
  this : super(title: person.name);
}

class const WateringTurn({super.key}) extends StatefulWidget {
  @override
  State<WateringTurn> createState() => _WateringTurnState();
}

class _WateringTurnState() extends State<WateringTurn> {
  var _turn = people.first;

  @override
  Widget build(BuildContext context) => RawGlassMenuAnchor(
    menuChildren: [
      for (final person in people)
        PersonItem(
          person,
          state: person == _turn
              ? GlassMenuItemState.on
              : GlassMenuItemState.off,
          onPressed: () => setState(() => _turn = person),
        ),
    ],
    layout: const FacesLayout(),
    rowBuilder: (context, details) => switch (details.entry) {
      PersonItem(:final person) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 4,
        children: [Face(person, size: 52), Text(person.name)],
      ),
      _ => const SizedBox.shrink(),
    },
    highlightBuilder: (context, details) =>
        CustomPaint(painter: Sun(details.rrect)),
    backgroundBuilder: (context, details) =>
        CustomPaint(painter: Sticker(details.frame)),
    textStyle: const TextStyle(
      color: ink,
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
    builder: (context, controller, child) => RawGlassButton(
      onPressed: controller.open,
      semanticLabel: 'Watering today: ${_turn.name}',
      builder: (context, details) => CustomPaint(
        painter: Sticker(details.body),
        child: details.label,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 18, 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [Face(_turn, size: 36), Text('${_turn.name} waters')],
        ),
      ),
    ),
  );
}

/// Three faces in a row, each in a cell of its own.
class const FacesLayout() extends GlassMenuLayoutDelegate {
  static const _perRow = 3;
  static const _cell = Size(88, 96);
  static const _inset = 10.0;

  @override
  GlassMenuMetrics get metrics =>
      GlassMenuMetrics(width: _cell.width * _perRow + 2 * _inset);

  @override
  MenuLayout layOut(GlassMenuCard card) {
    final faces = card.specs.whereType<MenuRowSpec>().toList();
    final columns = card.textDirection == TextDirection.rtl
        ? const [2, 1, 0]
        : const [0, 1, 2];
    Rect at(int i) =>
        Offset(
          _inset + _cell.width * columns[i % _perRow],
          _inset + _cell.height * (i ~/ _perRow),
        ) &
        _cell;
    return MenuLayout(
      width: metrics.width,
      height: _cell.height * (faces.length / _perRow).ceil() + 2 * _inset,
      elements: [
        for (final (i, face) in faces.indexed)
          MenuPlaced(
            kind: MenuPlacedKind.medium,
            rect: at(i),
            entry: face.entry,
            target: i,
          ),
      ],
      targets: [
        for (final (i, face) in faces.indexed)
          MenuTarget(rect: at(i), entry: face.entry, element: i),
      ],
    );
  }

  @override
  RRect highlightOf(MenuTarget target, MenuPlaced? element) =>
      RRect.fromRectAndRadius(
        target.rect.deflate(4),
        const Radius.circular(20),
      );

  @override
  bool shouldRelayout(FacesLayout oldLayout) => false;
}
```

Set a `GlassMenuStyle` on one anchor with `style`, or on every menu of the app through the theme. A brand
usually needs three colors, each for light and dark: titles and icons, the plate under the finger, and what
can't be undone.

```dart
GlassScope(
  theme: const GlassThemeData(
    styles: [
      GlassMenuStyle(
        textStyle: TextStyle(
          color: GlassDynamicColor.withBrightness(
            color: Color(0xFF17483A),
            darkColor: Color(0xFFD6F2E6),
          ),
        ),
        highlightColor: GlassDynamicColor.withBrightness(
          color: Color(0x332E7D6B),
          darkColor: Color(0x4D7FD1B9),
        ),
        destructiveColor: GlassDynamicColor.withBrightness(
          color: Color(0xFFB4235A),
          darkColor: Color(0xFFFF9DBD),
        ),
      ),
    ],
  ),
  child: app,
)
```

What you leave out stays as iOS has it, the size and weight of the text included.

Fields of `GlassMenuStyle`:

- `backgroundColor`: `Color?`. The tint of the glass of a menu and its submenus, or null for untinted glass, the default.
- `dimmingColor`: `Color?`. What a context menu dims the page with at its full strength, alpha included; the theme's `GlassColorScheme.dimming` by default, else black at `GlassColors.dimmingOpacityOf`, 0.2 in light mode and 0.48 in dark.
- `textStyle`: `TextStyle?`. The row titles, whose color also draws row glyphs, over the default 17 points in label at 96 percent.
- `destructiveColor`: `Color?`. The titles and glyphs of destructive rows; the destructive color of `GlassTheme.colorsOf`, systemRed, by default.
- `highlightColor`: `Color?`. The pill under the highlighted row.
- `secondaryColor`: `Color?`. Subtitles and section headers; secondaryLabel by default.
- `disabledColor`: `Color?`. Disabled rows and the loading row; tertiaryLabel by default.
- `separatorColor`: `Color?`. The hairline between groups of rows.
- `paletteSelectionColor`: `Color?`. The platter under the selected palette cell.
- `metrics`: `GlassMenuMetrics?`. The layout of the menu's inside: its width, its rows, its header, its separators and its cells; `GlassMenuMetrics.ios`, the measured iOS 27 menu, by default.
- `rowBuilder`: `GlassMenuRowBuilder?`. Builds a row or a cell of an item or a submenu in place of `GlassMenuRow`.
- `headerBuilder`: `GlassMenuHeaderBuilder?`. Builds a section's header in place of `GlassMenuSectionHeader`.
- `submenuHeaderBuilder`: `GlassMenuSubmenuHeaderBuilder?`. Builds the header of a submenu's card in place of `GlassMenuSubmenuHeader`: the title that grows out of the submenu's row and turns bold, the chevron that turns to go back and the separator under them.
- `highlightBuilder`: `GlassMenuHighlightBuilder?`. Builds the highlight under the highlighted row in place of `GlassMenuHighlight`.
- `backgroundBuilder`: `GlassMenuBackgroundBuilder?`. Builds what the menu and the cards of its submenus lie on in place of `GlassMenuBackground`, such as paper of the app's own.
- `motion`: `GlassMenuMotionStyle?`. The springs and the hold the menu moves on in place of the measured ones.

### Color the glass

An open menu is untinted, as on iOS, and one that grows out of a prominent button loses the button's tint as
the label fades. `backgroundColor` tints the glass of a menu and its submenus instead. A translucent color
keeps some of what lies behind:

```dart
GlassMenuAnchor(
  style: const GlassMenuStyle(backgroundColor: Color(0x668E5BD0)),
  menuChildren: [GlassMenuItem(title: 'By name', onPressed: () {})],
  builder: (context, controller, child) =>
      GlassButton(onPressed: controller.open, child: const Text('Sort')),
)
```

### Put it on paper

`backgroundBuilder` draws what the menu lies on in place of glass, and what each submenu's card does:

*Recording: A glass button reads Lemon cake. A tap melts it into a menu on cream paper with a thin orange edge. The row Change servings opens its card, whose title lies on a darker band, and a tap on Four closes the menu into the glass button.*

```dart
const _ink = Color(0xFF4A3420);
const _rule = Color(0xFFC9703F);

Widget _paper(BuildContext context, GlassMenuBackgroundDetails details) =>
    CustomPaint(painter: _Paper(details.frame));

class _Paper(final ValueListenable<GlassFrame> frame) extends CustomPainter {
  this : super(repaint: frame.inFrame);

  @override
  void paint(Canvas canvas, Size size) {
    final frame = this.frame.value;
    final edge = GlassBody.of(frame, size).edgeInBox;
    Paint ink(Color color) =>
        Paint()..color = color.withValues(alpha: color.a * frame.opacity);
    canvas
      ..drawPath(
        edge.shift(const Offset(0, 3)),
        ink(const Color(0x59000000))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      )
      ..drawPath(edge, ink(const Color(0xFFFBF1DC)))
      ..drawPath(
        edge,
        ink(_rule)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_Paper oldDelegate) => oldDelegate.frame != frame;
}

Widget _band(BuildContext context, GlassMenuSubmenuHeaderDetails details) =>
    Stack(
      fit: StackFit.expand,
      children: [
        MotionDriven(
          template: () => Opacity(opacity: details.frame.value.chevronTurn),
          child: const ColoredBox(color: Color(0x59C9703F)),
        ),
        GlassMenuSubmenuHeader(details: details),
      ],
    );

const _recipe = GlassMenuStyle(
  textStyle: TextStyle(color: _ink, fontWeight: FontWeight.w500),
  highlightColor: Color(0x33C9703F),
  separatorColor: Color(0x66C9703F),
  metrics: GlassMenuMetrics(cornerRadius: 14),
  backgroundBuilder: _paper,
  submenuHeaderBuilder: _band,
);
```

The whole demo: [`menu/paper.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/menu/paper.dart).

The builder runs once. What moves is `frame`, a listenable of the menu's body: its outline, which is the
button's at first, its place and how present it is. Draw the path of `GlassBody.of(frame, size)`, from
`foundation.dart`, or cut a widget to it with `GlassClip.live`, from `surfaces.dart`. A menu out of a glass
button fades that button's glass out by itself as your background comes in. `GlassMenuBackground` is the
stock glass, to draw something over.

Fields of `GlassMenuBackgroundDetails`:

- `style`: `GlassMenuStyle`. The look the menu draws with: its own style over the theme's and the defaults.

For sheets, alerts and popovers in the same material, write
[a renderer of your own](glass/custom-renderer) and set it around the app: it draws them all.

### Give it your corners

`GlassMenuMetrics.cornerRadius` is the radius of an open menu and of its submenus' cards: 32 points, or 0 for a brand without a
round corner. The glass leaves the button in the button's shape and turns into these corners on the way. The
plate under the finger has round ends of its own. This menu is square, and so is its plate:

```dart
class Plate extends StatelessWidget {
  const Plate(this.details, {super.key});

  final GlassMenuHighlightDetails details;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: PlatePainter(details.rrect, details.style.highlightColor!),
    child: const SizedBox.expand(),
  );
}

class PlatePainter extends CustomPainter {
  PlatePainter(this.place, this.color) : super(repaint: place.inFrame);

  final ValueListenable<RRect?> place;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (place.value case final row?) {
      canvas.drawRect(row.outerRect, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(PlatePainter old) =>
      old.place != place || old.color != color;
}

Widget buildPlate(BuildContext _, GlassMenuHighlightDetails details) =>
    Plate(details);

const square = GlassMenuStyle(
  metrics: GlassMenuMetrics(cornerRadius: 0),
  highlightColor: brand,
  highlightBuilder: buildPlate,
);
```

A highlight fills the whole card, under the rows. Draw at `rrect` and nothing where it is null, or your color
covers the menu.

### Draw the rows yourself

`rowBuilder` draws each row and cell, `headerBuilder` each section title, `submenuHeaderBuilder` the
title over a submenu's rows and `highlightBuilder` the plate that slides under the finger. The menu keeps
the layout, touch, keys and semantics, so a builder only paints. It runs when the rows are built, not as the
menu moves: listen to `highlighted`, `frame` or `rrect` for what changes while the menu is open. The loading
row is always the stock one.

Draw on top of the stock parts or in their place:

- `GlassMenuRow` is the whole row, with its icon, title, subtitle and mark.
- `GlassMenuCheckmark` is the mark alone.
- `GlassMenuSectionHeader` is a section's title.
- `GlassMenuSubmenuHeader` is the title over a submenu's rows, with the chevron that goes back.
- `GlassMenuHighlight` is the plate.

`GlassMenuItem` can be extended, and the row builder gets your entry back in `details.entry`. That is
how this menu carries the keys of each item and draws them in small type over the stock row. For keys in the
platform's way, an item's [`shortcut`](#give-an-item-keys) is enough.

*Recording: A layer's menu with Rename, Duplicate, Hide and Remove. Each row ends in its keys in small type, such as Cmd R. The arrow keys move the highlight down.*

```dart
final class const KeyedItem({
  required super.title,
  required super.icon,
  required super.onPressed,
  required final SingleActivator keys,
  super.destructive,
}) extends GlassMenuItem {
  String get hint => [
    if (keys.meta) 'Cmd ',
    keys.trigger.keyLabel,
  ].join();
}

final _keyHints = GlassMenuStyle(
  rowBuilder: (context, details) => Stack(
    fit: StackFit.expand,
    children: [
      GlassMenuRow(details: details),
      if (details.entry case KeyedItem(:final hint))
        PositionedDirectional(
          end: 24,
          top: 0,
          bottom: 0,
          child: Center(
            child: Text(
              hint,
              style: details.style.textStyle?.copyWith(
                fontSize: 13,
                color: details.style.secondaryColor,
              ),
            ),
          ),
        ),
    ],
  ),
);
```

The whole demo: [`menu/shortcuts.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/menu/shortcuts.dart).

Fields of `GlassMenuRowDetails`:

- `style`: `GlassMenuStyle`. The look the menu draws with: its own style over the theme's and the defaults, every field set.

`element` is a `MenuPlaced`: where the entry stands and whether it is a row, a cell or a palette
swatch. `GlassMenuHeaderDetails` has the same for a header, and `GlassMenuHighlightDetails` has the
plate's `rrect`.

A submenu's card grows out of its row, and its header takes that row's place. So the first frame of
`GlassMenuSubmenuHeaderDetails.frame` looks like the row and the last like a title: where the title
starts, how bold it is, how far the chevron has turned. Let what you draw come in by one of these, as the
band of the paper menu does by `chevronTurn`.

Fields of `GlassMenuSubmenuHeaderFrame`:

- `titleStart`: `double`. Where the title starts now, from the header's leading edge: on its way from the row's column to the header's own.
- `imageCenter`: `double?`. Where the center of the glyph is now, from the header's leading edge, or null for a submenu without one.
- `boldness`: `double`. How much of the header's title shows in place of the row's, from 0 to 1: the title turns bold.
- `chevronTurn`: `double`. How far the chevron has turned from pointing into the submenu to pointing back out of it, from 0 to 1.
- `separatorOpacity`: `double`. How present the separator under the header is, from 0 to 1.

The [leaf menu](gallery/leaf-menu) in the gallery is drawn this way from top to bottom.

### A menu of your own

*Recording: A white pill in a thick black outline reads Ada waters beside a drawn face. A finger holds it, and it grows into a card with six faces in two rows. The finger slides to Eva with a yellow spot under it and lifts, and the pill reads Eva waters. A tap opens the card again and Ada takes the turn back.*

```dart
final class PersonItem(final Person person, {super.state, super.onPressed})
    extends GlassMenuItem {
  this : super(title: person.name);
}

class const WateringTurn({super.key}) extends StatefulWidget {
  @override
  State<WateringTurn> createState() => _WateringTurnState();
}

class _WateringTurnState() extends State<WateringTurn> {
  var _turn = people.first;

  @override
  Widget build(BuildContext context) => RawGlassMenuAnchor(
    menuChildren: [
      for (final person in people)
        PersonItem(
          person,
          state: person == _turn
              ? GlassMenuItemState.on
              : GlassMenuItemState.off,
          onPressed: () => setState(() => _turn = person),
        ),
    ],
    layout: const FacesLayout(),
    rowBuilder: (context, details) => switch (details.entry) {
      PersonItem(:final person) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 4,
        children: [Face(person, size: 52), Text(person.name)],
      ),
      _ => const SizedBox.shrink(),
    },
    highlightBuilder: (context, details) =>
        CustomPaint(painter: Sun(details.rrect)),
    backgroundBuilder: (context, details) =>
        CustomPaint(painter: Sticker(details.frame)),
    textStyle: const TextStyle(
      color: ink,
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
    builder: (context, controller, child) => RawGlassButton(
      onPressed: controller.open,
      semanticLabel: 'Watering today: ${_turn.name}',
      builder: (context, details) => CustomPaint(
        painter: Sticker(details.body),
        child: details.label,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 18, 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [Face(_turn, size: 36), Text('${_turn.name} waters')],
        ),
      ),
    ),
  );
}

/// Three faces in a row, each in a cell of its own.
class const FacesLayout() extends GlassMenuLayoutDelegate {
  static const _perRow = 3;
  static const _cell = Size(88, 96);
  static const _inset = 10.0;

  @override
  GlassMenuMetrics get metrics =>
      GlassMenuMetrics(width: _cell.width * _perRow + 2 * _inset);

  @override
  MenuLayout layOut(GlassMenuCard card) {
    final faces = card.specs.whereType<MenuRowSpec>().toList();
    final columns = card.textDirection == TextDirection.rtl
        ? const [2, 1, 0]
        : const [0, 1, 2];
    Rect at(int i) =>
        Offset(
          _inset + _cell.width * columns[i % _perRow],
          _inset + _cell.height * (i ~/ _perRow),
        ) &
        _cell;
    return MenuLayout(
      width: metrics.width,
      height: _cell.height * (faces.length / _perRow).ceil() + 2 * _inset,
      elements: [
        for (final (i, face) in faces.indexed)
          MenuPlaced(
            kind: MenuPlacedKind.medium,
            rect: at(i),
            entry: face.entry,
            target: i,
          ),
      ],
      targets: [
        for (final (i, face) in faces.indexed)
          MenuTarget(rect: at(i), entry: face.entry, element: i),
      ],
    );
  }

  @override
  RRect highlightOf(MenuTarget target, MenuPlaced? element) =>
      RRect.fromRectAndRadius(
        target.rect.deflate(4),
        const Radius.circular(20),
      );

  @override
  bool shouldRelayout(FacesLayout oldLayout) => false;
}
```

The whole demo: [`menu/faces.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/menu/faces.dart).

[`Person`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/menu/_faces.dart#L12), [`Face`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/menu/_faces.dart#L56), [`Sun`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/menu/_faces.dart#L133) and [`Sticker`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/menu/_faces.dart#L104) are in a file beside this one.

`RawGlassMenuAnchor` is the menu without its look. It does all that the page above tells: a tap and a hold
that open it, the finger that goes on to an entry, the way out of the control and back, submenus, keys and
semantics. `GlassMenuAnchor` is this core with iOS's glass and rows on it. Import it from
`package:apple_liquid_glass/raw.dart`.

It takes the entries of a stock menu and has no style and no theme. You tell it three things:

| What it asks for | What it is |
| --- | --- |
| `rowBuilder` | An entry, in the box the layout gives it. `details.entry` is yours: extend `GlassMenuItem` with what the row draws, as `PersonItem` does |
| `backgroundBuilder` | What the menu and each submenu's card lie on, by `frame`, as in [Put it on paper](#put-it-on-paper) |
| `layout` | Where the entries stand. `GlassMenuRowsLayout`, the default, is iOS's rows; for rows of another width and height give it other `metrics` |

The other builders are optional. A section's title, a submenu's header, the line between groups, the loading
row, the plate under the finger and the scroll indicator are not drawn until you draw them, and their place
stays.

A layout of your own extends `GlassMenuLayoutDelegate`. `layOut` gets a card's entries and answers with a
`MenuPlaced` for each one that is drawn and a `MenuTarget` for each place that takes a touch. The menu takes it
from there: it grows to that size and scrolls where the window is lower, the arrows go to the nearest entry
in their direction, and a screen reader reads each entry where it stands. Lay out for
`card.textDirection` yourself. `highlightOf` says where the plate stands on an entry, and `resolve` gives you the
context as the menu opens, for a layout that follows the text size.

Fields of `GlassMenuCard`:

- `specs`: `List<MenuSpec>`. What the card lists, top to bottom: the entries that show, those of a deferred group in its place once they have loaded.
- `heightOf`: `double? Function(Object key)`. The height a free-form row took when it was laid out last, by its `MenuWidgetSpec.key` or its place among them, or null before the first time.
- `textDirection`: `TextDirection`. The direction to lay out in: the columns of a `MenuPlaced` run from its leading edge, and every frame is the one on the screen.
- `isReversed`: `bool`. Whether the card's first entry stands nearest to what the menu grows out of, in a menu that opens upward: at the bottom.
- `header`: `MenuRowSpec?`. The submenu whose card it is, for the header over its rows, or null for the menu itself.
- `headerLines`: `int?`. The most lines the title of `header` wrapped to in its row, or null.
- `tallest`: `double?`. The height a submenu's card may show at, which scrolls its rows under the header where they take more, or null for the menu itself, which may take `GlassMenuMetrics.maxHeight`.

The control is drawn live in the menu's shape until the background has come. Around a `GlassButton`, whose
glass the menu doesn't draw twice, give a `sourceGlassBuilder` with a `GlassSurface.live` of the frame it gets.

### Another size

*Recording: A compact Edit menu, 190 points wide, with four short rows: Cut, Copy, Paste and Select all.*

```dart
Widget build(BuildContext context) => GlassMenuAnchor(
  style: const GlassMenuStyle(
    textStyle: TextStyle(fontSize: 15),
    metrics: GlassMenuMetrics(
      width: 190,
      rowHeight: 32,
      imageCenter: 32,
      titleStart: 52,
      titleEnd: 172,
      chevronCenter: 168,
    ),
  ),
```

The whole demo: [`menu/metrics.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/menu/metrics.dart).

`GlassMenuMetrics` holds every measure of the menu. The defaults are iOS's: 250 points wide with rows
of 42. Titles and icons stand at fixed places across the row, so a narrower menu has to move
`titleEnd` and `chevronCenter` too. A title beside a chevron ends 4 points before it.

Fields of `GlassMenuMetrics`:

- `plainTitleStart`: `double`. The start of a row's title in a menu without glyphs.
- `topInset`: `double`. The space above the first row.
- `bottomInset`: `double`. The space below the last row.
- `rowHeight`: `double`. The height of a row.
- `subtitleRowHeight`: `double`. The height of a row with a subtitle (title 17 pt, subtitle 13 pt 23 pt below the title's top).
- `extraLineHeight`: `double`. The height a row gains per extra title line: 42, 62 and 82 for one to three lines.
- `extraSubtitleLineHeight`: `double`. The height a row gains per extra subtitle line: with a subtitle 60, 98 and 136 for one to three lines of each.
- `subtitleGap`: `double`. The space between a row's title and its subtitle.
- `imageCenter`: `double`. The center of a row's glyph.
- `titleStart`: `double`. The start of a row's title.
- `selectionCheckCenter`: `double`. The center of the checkmark in a menu with a selection column.
- `checkSize`: `Size`. The size of that checkmark.
- `selectionImageCenter`: `double`. The center of a row's glyph in a menu with a selection column.
- `selectionTitleStart`: `double`. The start of a row's title in a menu with a selection column.
- `selectionOnlyTitleStart`: `double`. The start of a row's title in a menu with a selection column and no glyphs, checked or not.
- `width`: `double`. The width of the menu.
- `titleLines`: `int`. The most lines a row's title, and separately its subtitle, wraps to where its section sets none: three, and as many as it takes at the accessibility text sizes.
- `titleEnd`: `double`. The end of a row's title. One beside a chevron, a submenu's or a card header's, ends 4 points before it (measured on the iOS 27.3 simulator).
- `chevronCenter`: `double`. The center of a submenu row's chevron and of a card header's.
- `chevronSize`: `Size`. The size of that chevron.
- `headerHeight`: `double`. The height of a section header.
- `headerLabelTop`: `double`. The top of a section header's 13 pt label.
- `headerStart`: `double`. The start of a section header's label.
- `selectionHeaderStart`: `double`. The start of a section header's label in a menu with a selection column.
- `rowsAfterHeader`: `double`. The distance from a section header's top to its first row: the rows overlap the header's lower part.
- `cellsAfterHeader`: `double`. The distance from a section header's top to a row of cells.
- `sectionInset`: `double`. The space a group keeps above and below its rows, but where cells start or end it, and above a section header, which stands at the group's top: two groups of rows stand 21 apart, cells after rows 11, two groups of cells 1.
- `separatorHeight`: `double`. The hairline between two groups, below the upper one's `sectionInset`; a palette is followed by no gap and no line.
- `separatorInset`: `double`. The inset of the group hairline from both sides of the menu.
- `paletteCellWidth`: `double`. The width of each of five palette cells; the row keeps five cells' width, so fewer cells widen and more narrow.
- `paletteMaxCellWidth`: `double`. The widest palette cell (three cells, SwiftUI's palette picker).
- `cornerRadius`: `double`. The radius of the corners of an open menu and of its submenus' cards, 0 for square ones; a menu lower than twice the radius ends round.
- `paletteImageSize`: `double`. The size of a palette cell's glyph.
- `palettePlatter`: `double`. The side of the platter under the selected palette cell, read from a screenshot.
- `palettePlatterRadius`: `double`. The corner radius of the palette platter; not measured.
- `cellInset`: `double`. The inset of small and medium cells from the menu's sides.
- `smallCellHeight`: `double`. The height of a small cell.
- `smallPerRow`: `int`. Small cells per line.
- `mediumCellHeight`: `double`. The height of a medium cell.
- `mediumPerRow`: `int`. Medium cells per line.
- `mediumLabelTop`: `double`. The top of a medium cell's 12 pt label.
- `cardHeaderHeight`: `double`. The height of a submenu card's header whose title takes one line.
- `widgetInset`: `double`. The inset of a free-form row from the menu's sides; this package's own (no native element).
- `maxHeight`: `double`. The tallest a menu gets; taller content scrolls inside it.
- `paletteCellHeight`: `double`. The height of a palette cell.

### Another motion

`GlassMenuMotionStyle` replaces the springs of the morph, the submenu cards and the highlight, and the
time a finger holds before the menu opens. Under Reduce Motion the menu fades on springs of its own,
and `open` and `close` have no effect.

Fields of `GlassMenuMotionStyle`:

- `open`: `Spring?`. The spring the menu opens on, out of its source, unless Reduce Motion is on.
- `close`: `Spring?`. The spring the menu closes on, back into its source, unless Reduce Motion is on.
- `holdDelay`: `Duration?`. How long a finger rests on a menu's button before the menu opens under it without a release; 220 milliseconds by default.
- `submenu`: `Spring?`. The spring a submenu card grows out of its row on and goes back into it on, at every depth.
- `highlight`: `Spring?`. The spring the highlight slides on from one row to the next.

## Accessibility

- **Screen reader.** The control reads as a button that expands. Rows read as menu items, and those with
  a mark as checked or mixed. Focus moves into the menu as it opens and back to the control as it closes.
  While the menu is open, nothing of the page is read.
- **Keys.** Arrows, Home and End move between rows, Space and Enter choose. The arrow toward the
  trailing edge opens a submenu, the other one or Escape goes back, and Escape closes the menu. Typing
  the first letters of a title jumps to it, a space inside the title included. In a menu that a finger or
  the mouse opened, the down arrow enters at the first row and the up arrow at the last.
- **Mouse.** Hovering highlights a row. A submenu opens on a click, and on macOS, Windows and Linux also
  once the mouse has been on its row for a quarter of a second. A click beside the menu closes it, with
  either button; a right click on its rows does nothing.
- **Large text.** Rows, checkmarks and chevrons grow and titles wrap. At the accessibility sizes the menu
  widens to the window, less 16 points a side, and its rows leave out their icons to give the titles the
  room.
- **Right to left.** Icons, marks and submenu arrows change sides, and so do the arrow keys.
- **Reduce Motion.** The menu fades in where it stands, the button fades out, and the open menu doesn't
  stretch under a finger. A submenu's card still grows out of its row.

**Name an icon button** A button that shows only an icon has no words to read out. Set `semanticLabel` on the button and the
  menu takes the same name. The anchor's own `semanticLabel` names the menu alone.

## Test it

`apple_liquid_glass_test` opens a menu, walks into its submenus and chooses:

```dart
testWidgets('trips sort by distance', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: TripsPage()));
  await tester.pickGlassMenuItem(
    find.text('Trips'),
    'Distance',
    submenus: ['Sort by'],
  );
  expect(find.text('Nearest first'), findsOneWidget);
});
```

`holdAndSlideGlassMenu` does the same with one finger that never lifts on the way.
`dismissGlassPresentation` closes an open menu.

## Reference

Parameters of `GlassMenuAnchor`:

- `menuChildren`: `List<GlassMenuEntry>`, required. The menu's entries; with none the control opens nothing.
- `builder`: `GlassMenuAnchorChildBuilder?`. Builds the control the menu grows out of; null shows `child`.
- `child`: `Widget?`. What `builder` is given to place, or the control itself without a builder.
- `controller`: `GlassMenuController?`. Opens and closes the menu from code; null for the anchor's own, which `builder` is given either way.
- `onOpen`: `VoidCallback?`. Called when the menu starts to show.
- `onClose`: `VoidCallback?`. Called when the menu has gone.
- `enabled`: `bool`, by default `true`. Whether a hold and the controller open the menu.
- `semanticLabel`: `String?`. What accessibility calls the menu; null names it after the control's `GlassSourceDescription.semanticLabel`, or the menu's default name.
- `menuOrder`: `GlassMenuOrder`, by default `GlassMenuOrder.automatic`. How the rows order in a menu that opens upward.
- `style`: `GlassMenuStyle?`. The look of the menu's rows, over the theme's.
- `sourceOf`: `MenuSource? Function(RenderBox overlay)?`. What the menu grows out of, in the coordinates of the overlay it is given, when that is not the control; null, or a call that returns null, grows it out of the control. It is read where the menu lays out, before it shows (`heldSource` carries it along after that).
- `sourceLook`: `Widget?`. A picture of what `sourceOf` grows the menu out of, which the menu's glass carries as it grows out of it, such as the glyphs of a bar's capsule; null draws the control live.
- `heldSource`: `MotionSource?`. What the open menu holds in place of the control, which then stays in view: whatever shows it hides it, as a bar hides the capsule of the item whose zone's source this is; null holds the control.
- `sourceGlassBuilder`: `RawGlassMenuSourceGlassBuilder?`. Builds the glass of a glass control while the menu grows out of it and closes into it; null draws the menu's own glass, which the control's turns into.
- `scalesOnTouch`: `bool`, by default `true`. Whether the control scales under a finger; false when something around it already does, as a bar's capsule does.
- `selection`: `GlassMenuSelection<Object?>?`. The value the menu's rows stand for and what a choice reports, as a pop-up button gives its menu; null for a menu of actions.

`sourceOf`, `sourceLook` and `heldSource` are for a control that is part of a larger piece of glass,
as a bar's button is part of its capsule. `sourceOf` gives a `MenuSource`, the shape the menu grows
out of. The bars set them for you.

### GlassMenuItem

Parameters of `GlassMenuItem`:

- `title`: `String`, required. The row's title.
- `subtitle`: `String?`. A second line under the title in the secondary color; the row is 60 pt tall with one.
- `icon`: `Widget?`. The leading glyph, usually an [`Icon`](https://api.flutter.dev/flutter/widgets/Icon-class.html), if any; drawn at the menu's icon size in the row's text color unless it sets its own.
- `selectedIcon`: `Widget?`. The glyph shown instead of `icon` while `state` is not `GlassMenuItemState.off`.
- `iconColor`: `Color?`. The color of the glyph, for glyphs that carry their own color (a palette of colors); the row's text color when null.
- `enabled`: `bool`, by default `true`. Whether the row can be chosen; a disabled row is drawn in the tertiary color and ignores touches.
- `destructive`: `bool`, by default `false`. Whether the row is drawn in the destructive color.
- `hidden`: `bool`, by default `false`. Whether the row is left out of the menu.
- `keepsMenuOpen`: `bool`, by default `false`. Whether the menu stays open after the row is chosen.
- `state`: `GlassMenuItemState`, by default `GlassMenuItemState.off`. The selection mark.
- `onPressed`: `VoidCallback?`. Called when the row is chosen; before the menu starts closing.
- `shortcut`: `KeyShortcut?`. The keys that do the same as the row, or null for none.
- `onHighlightChanged`: `ValueChanged<bool>?`. Called when the row gains or loses the highlight under a finger or the keyboard.
- `statesController`: `WidgetStatesController?`. The row's states as it shows while its card is on top, for the app to follow: pressed while a finger holds it, hovered, focused while focus shows, and disabled while it cannot be chosen.
- `focusNode`: `FocusNode?`. The node the row takes focus with while its card is on top; null for one of the menu's own.

### GlassMenuSection

Parameters of `GlassMenuSection`:

- `children`: `List<GlassMenuEntry>`, required. The entries of the section.
- `title`: `String?`. A header above the rows in the secondary color, or none.
- `singleSelection`: `bool`, by default `false`. Whether the rows form one choice; the menu keeps a selection column for their marks.
- `elementSize`: `GlassMenuElementSize`, by default `GlassMenuElementSize.large`. How the rows are laid out.
- `palette`: `bool`, by default `false`. Whether the rows are one row of glyph cells, the selected one on a platter: `displayAsPalette`.
- `maxTitleLines`: `int?`. The most lines a row title, and separately its subtitle, wraps to; three when null, as iOS 27 menus wrap.

### GlassSubmenu

Parameters of `GlassSubmenu`:

- `title`: `String`, required. The row's title, also the bold title of the card's header.
- `children`: `List<GlassMenuEntry>`, required. The entries of the nested menu.
- `subtitle`: `String?`. A second line under the title.
- `icon`: `Widget?`. The leading glyph, usually an [`Icon`](https://api.flutter.dev/flutter/widgets/Icon-class.html), if any; drawn at the menu's icon size in the row's text color unless it sets its own.
- `destructive`: `bool`, by default `false`. Whether the row is drawn in the destructive color.
- `enabled`: `bool`, by default `true`. Whether the submenu can be opened.
- `hidden`: `bool`, by default `false`. Whether the row is left out of the menu.

### GlassMenuDeferred

Parameters of `GlassMenuDeferred`:

- `load`: `Future<List<GlassMenuEntry>> Function()`, required. Loads the entries.
- `cache`: `bool`, by default `true`. Whether the first answer is kept for later openings (`elementWithProvider`), or `load` runs at every opening (`elementWithUncachedProvider`).
- `id`: `Object?`. The identity the cached answer is kept under; `load` itself when null, so a closure created in every build needs an `id` to be cached across builds.
- `loadingTitle`: `String?`. The title of the loading row; null reads `GlassLocalizations.loadingLabel`.

### GlassMenuWidget

Parameters of `GlassMenuWidget`:

- `builder`: `WidgetBuilder`, required. Builds the row's content.
- `height`: `double?`. The height of the row; measured when null.
- `id`: `Object?`. Tells the row from the menu's other free-form rows as they come and go, so that its measured height and what its content holds go along with it; its place among them when null.

### RawGlassMenuAnchor

Parameters of `RawGlassMenuAnchor`:

- `menuChildren`: `List<GlassMenuEntry>`, required. The menu's entries; with none the control opens nothing.
- `rowBuilder`: `RawGlassMenuRowBuilder`, required. Builds a row or a cell: an item, one of the app's own or a submenu.
- `backgroundBuilder`: `RawGlassMenuBackgroundBuilder`, required. Builds what the menu and the cards of its submenus lie on.
- `headerBuilder`: `RawGlassMenuHeaderBuilder?`. Builds the header of a section with a title; null leaves its place empty.
- `submenuHeaderBuilder`: `RawGlassMenuSubmenuHeaderBuilder?`. Builds the header of a submenu's card, which a tap on goes back; null leaves its place empty.
- `separatorBuilder`: `RawGlassMenuElementBuilder?`. Builds what stands between two groups of rows; null leaves it empty.
- `loadingBuilder`: `RawGlassMenuElementBuilder?`. Builds the row that stands for a `GlassMenuDeferred` that loads, whose text is `MenuPlaced.title`; null leaves it empty.
- `highlightBuilder`: `RawGlassMenuHighlightBuilder?`. Builds what marks the row under a finger, the keys or the pointer, under the rows; null marks none, for rows that do it themselves by `RawGlassMenuRowDetails.highlighted`.
- `scrollbarBuilder`: `RawGlassMenuScrollbarBuilder?`. Builds the scroll indicator of a card with no room for all of its rows, around them; null shows none.
- `layout`: `GlassMenuLayoutDelegate`, by default `const GlassMenuRowsLayout()`. Where the entries stand and how large the menu is.
- `motion`: `GlassMenuMotionStyle?`. The springs and the hold the menu moves on in place of the measured ones.
- `textStyle`: `TextStyle?`. What the texts of the rows and the headers inherit, grown with the text size; null for the body of the theme in its label color.
- `layerBuilder`: `RawGlassMenuLayerBuilder?`. Wraps all that the menu shows on the overlay, for what its parts inherit there; null adds nothing.
- `sourceGlassBuilder`: `RawGlassMenuSourceGlassBuilder?`. Builds the glass of a glass control while the menu grows out of it and closes into it, such as a `GlassSurface.live` of the frames it is given; null draws none, and the glass goes at once.
- `sharesGlass`: `bool`, by default `false`. Whether `backgroundBuilder` draws the glass the control is made of, which then turns into the menu: its frames come in the control's tint and are whole from the first one. A background of any other kind comes as the control goes.
- `builder`: `GlassMenuAnchorChildBuilder?`. Builds the control the menu grows out of; null shows `child`.
- `child`: `Widget?`. What `builder` is given to place, or the control itself without a builder.
- `controller`: `GlassMenuController?`. Opens and closes the menu from code; null for the anchor's own, which `builder` is given either way.
- `onOpen`: `VoidCallback?`. Called when the menu starts to show.
- `onClose`: `VoidCallback?`. Called when the menu has gone.
- `enabled`: `bool`, by default `true`. Whether a hold and the controller open the menu.
- `semanticLabel`: `String?`. What accessibility calls the menu; null names it after the control's `GlassSourceDescription.semanticLabel`, or the menu's default name.
- `menuOrder`: `GlassMenuOrder`, by default `GlassMenuOrder.automatic`. How the rows order in a menu that opens upward.
- `sourceOf`: `MenuSource? Function(RenderBox overlay)?`. What the menu grows out of, in the coordinates of the overlay it is given, when that is not the control, as `GlassMenuAnchor.sourceOf`.
- `sourceLook`: `Widget?`. A picture of what `sourceOf` grows the menu out of, which the menu's shape carries as it grows out of it; null draws the control live.
- `heldSource`: `MotionSource?`. What the open menu holds in place of the control, as `GlassMenuAnchor.heldSource`; null holds the control.
- `scalesOnTouch`: `bool`, by default `true`. Whether the control scales under a finger; false when something around it already does.
- `selection`: `GlassMenuSelection<Object?>?`. The value the menu's rows stand for and what a choice reports, as a pop-up button gives its menu; null for a menu of actions.

- GlassMenuAnchor: Wraps a control, such as a `GlassButton`, whose glass grows into a menu of `menuChildren`, as a `UIButton` with a menu does on iOS 27.
- GlassMenuAnchorChildBuilder: Builds the control a `GlassMenuAnchor` wraps, given the anchor's `controller` and its `child`.
- GlassMenuBackground: A glass menu's background, the default one and a part a `GlassMenuStyle.backgroundBuilder` may keep: liquid glass in the body of `GlassMenuBackgroundDetails.frame`, tinted in the style's `GlassMenuStyle.backgroundColor`.
- GlassMenuBackgroundBuilder: Builds the background of a glass menu or of a submenu's card from `details`; it runs when the menu builds its cards, not as they move.
- GlassMenuBackgroundDetails: What a `GlassMenuBackgroundBuilder` builds the background of a menu or of a submenu's card from.
- GlassMenuCard: One card of a menu for a `GlassMenuLayoutDelegate` to lay out: the menu itself, or the card of a submenu.
- GlassMenuCheckmark: A glass menu row's selection mark, the default one and a part a `GlassMenuStyle.rowBuilder` may keep: a checkmark for `GlassMenuItemState.on`, a dash for `GlassMenuItemState.mixed`, nothing for `GlassMenuItemState.off`.
- GlassMenuController: Opens and closes the menu of a `GlassMenuAnchor` or a `GlassContextMenu`, or of a `RawGlassMenuAnchor` or a `RawGlassContextMenu`, from code.
- GlassMenuDeferred: Entries that load when the menu opens: `UIDeferredMenuElement`.
- GlassMenuDivider: A break between two groups of rows: a SwiftUI `Divider`.
- GlassMenuElementSize: How a section lays out its rows: UIKit's `preferredElementSize`.
- GlassMenuEntry: One element of a menu: a row, an option, a section, a submenu, a divider, a deferred group or a free-form row.
- GlassMenuHeaderBuilder: Builds a section's header of a glass menu from `details`; it runs when the menu builds its rows.
- GlassMenuHeaderDetails: What a `GlassMenuHeaderBuilder` builds a menu section's header from.
- GlassMenuHighlight: A glass menu card's highlight, the default one and a part a `GlassMenuStyle.highlightBuilder` may keep: a pill of the highlight color where `GlassMenuHighlightDetails.rrect` says, painted as it slides.
- GlassMenuHighlightBuilder: Builds the highlight of a glass menu's card from `details`; it runs when the menu builds the card, not as the highlight slides.
- GlassMenuHighlightDetails: What a `GlassMenuHighlightBuilder` builds a card's highlight from.
- GlassMenuItem: A row that runs an action: `UIAction` or a SwiftUI `Button`.
- GlassMenuItemState: The selection mark of a `GlassMenuItem`: UIKit's `UIMenuElementState`.
- GlassMenuLayoutDelegate: Where the elements of a menu stand, and how large the menu is: `RawGlassMenuAnchor.layout`.
- GlassMenuMetrics: The measured layout of the inside of an iOS 27 menu, and its corners.
- GlassMenuMotionStyle: The springs and the hold a glass menu moves on in place of the measured iOS 27 ones; a null field leaves it to the theme's style, then the measured motion.
- GlassMenuRow: A glass menu's row or cell, the default look and a part a `GlassMenuStyle.rowBuilder` may keep: the selection mark, the glyph, the title and the subtitle of a row, and a submenu's chevron; or a palette, small or medium cell's glyph and title.
- GlassMenuRowBuilder: Builds a row or a cell of a glass menu from `details`; it runs when the menu builds its rows, not as the menu moves or its highlight slides.
- GlassMenuRowDetails: What a `GlassMenuRowBuilder` builds a menu's row or cell from.
- GlassMenuRowsLayout: iOS's layout of a menu: full-width rows with the columns of their marks, glyphs and titles, sections with their headers and separators, and the cells of a palette or of a section of small or medium elements.
- GlassMenuSection: A group of entries shown inline: `UIMenu` with `displayInline`, or a SwiftUI `Section`.
- GlassMenuSectionHeader: A glass menu section's header, the default one and a part a `GlassMenuStyle.headerBuilder` may keep: the title in the footnote style and the secondary color, at the title's column.
- GlassMenuSelection: The value a menu's rows stand for, and what a choice of one reports, as a pop-up button gives the menu of its anchor.
- GlassMenuStyle: The look of a glass menu's rows; a null field leaves it to the theme's style, then the default, which follows the brightness.
- GlassMenuSubmenuHeader: The header of a submenu's card, the default one and a part a `GlassMenuStyle.submenuHeaderBuilder` may keep: the row the card grew out of, its title turning bold and its chevron turning down as the card opens, over a separator.
- GlassMenuSubmenuHeaderBuilder: Builds the header of a submenu's card from `details`; it runs when the menu builds the card, not as the card opens.
- GlassMenuSubmenuHeaderDetails: What a `GlassMenuSubmenuHeaderBuilder` builds the header of a submenu's card from.
- GlassMenuSubmenuHeaderFrame: How far the header of a submenu's card is on its way from the row the card grew out of to a header, in one frame.
- GlassMenuWidget: A free-form row built by the app, for content no native element covers (a slider, a stepper, a custom control).
- GlassPopUpItem: A row that stands for a value: an option of a pop-up button's menu, the `UIAction` of a `.singleSelection` menu.
- GlassSubmenu: A row that opens a nested menu as a card stacked over this one: a nested `UIMenu` or SwiftUI `Menu`.
- RawGlassMenuAnchor: The behaviour of a menu that grows out of a control, without a look: how it opens, its motion, its input, keys and semantics, around the rows `rowBuilder` draws and the background `backgroundBuilder` draws, where `layout` puts them.
- RawGlassMenuBackgroundBuilder: Builds what a menu or a submenu's card lies on from `details`; it runs when the menu builds its cards, not as they move.
- RawGlassMenuBackgroundDetails: What a `RawGlassMenuBackgroundBuilder` builds the background of a menu or of a submenu's card from.
- RawGlassMenuElementBuilder: Builds the line between two groups of a menu, or the row that stands for a group still loading, from `details`; it runs when the menu builds its rows.
- RawGlassMenuElementDetails: What a builder of a `RawGlassMenuAnchor` or a `RawGlassContextMenu` builds an element of a menu from.
- RawGlassMenuHeaderBuilder: Builds the header of a section of a menu from `details`; it runs when the menu builds its rows.
- RawGlassMenuHeaderDetails: What a `RawGlassMenuHeaderBuilder` builds a menu section's header from.
- RawGlassMenuHighlightBuilder: Builds the highlight of a menu's card from `details`; it runs when the menu builds the card, not as the highlight slides.
- RawGlassMenuHighlightDetails: What a `RawGlassMenuHighlightBuilder` builds a card's highlight from.
- RawGlassMenuLayerBuilder: Wraps `layer`, all that a menu shows on the overlay, in what its parts inherit there.
- RawGlassMenuRowBuilder: Builds a row or a cell of a menu from `details`; it runs when the menu builds its rows, not as the menu moves or its highlight slides.
- RawGlassMenuRowDetails: What a `RawGlassMenuRowBuilder` builds a menu's row or cell from.
- RawGlassMenuScrollbarBuilder: Builds the scroll indicator of a menu's card around its rows from `details`; it runs when the menu builds the card, not as it scrolls.
- RawGlassMenuScrollbarDetails: What a `RawGlassMenuScrollbarBuilder` builds a card's scroll indicator from.
- RawGlassMenuSourceGlassBuilder: Builds the glass of the control a menu grows out of, in each `frame` until the menu's background has taken its place.
- RawGlassMenuSubmenuHeaderBuilder: Builds the header of a submenu's card from `details`; it runs when the menu builds the card, not as the card opens.
- RawGlassMenuSubmenuHeaderDetails: What a `RawGlassMenuSubmenuHeaderBuilder` builds the header of a submenu's card from.
