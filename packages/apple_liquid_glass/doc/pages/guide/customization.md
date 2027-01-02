---
title: Four levels of customization
words: styleFrom
---

# Four levels of customization

Use a component as iOS draws it, restyle it, draw one part of it yourself, or take only its behavior. What each level is for, and what every component offers at it.

You can take a component of this package at one of four levels:

1. **Stock.** The widget as iOS draws it.
2. **Style.** The same widget with colors, fonts and sizes of your own.
3. **Parts.** The same widget, with a builder that draws a piece of it your way.
4. **Raw.** The behavior alone. You draw all of it.

Here is a photo editor whose control picks one of three looks, built at each level. The control is a
segmented control every time: a tap, a drag, the lift of the lens, the arrow keys and what a screen
reader says stay the same, because one core does them.

As iOS draws it:

```dart
Widget build(BuildContext context) => GlassSegmentedControl<PhotoLook>(
  value: look,
  onChanged: onChanged,
  segments: [
    for (final look in PhotoLook.values)
      GlassSegment(value: look, label: Text(look.title)),
  ],
);
```

Style:

```dart
Widget build(BuildContext context) => GlassSegmentedControl<PhotoLook>(
  value: look,
  onChanged: onChanged,
  segments: [
    for (final look in PhotoLook.values)
      GlassSegment(value: look, label: Text(look.title)),
  ],
  style: GlassSegmentedControlStyle(
    backgroundColor: const WidgetStatePropertyAll(Color(0xFF24364A)),
    thumbColor: const WidgetStatePropertyAll(Color(0xFF3F5C7A)),
    foregroundColor: const WidgetStateMapper({
      WidgetState.selected: Color(0xFFFFC46B),
      WidgetState.any: Color(0xCCFFFFFF),
    }),
    metrics: GlassSegmentedControlMetrics.ios.copyWith(height: 44, inset: 4),
  ),
);
```

Your parts:

```dart
Widget build(BuildContext context) => GlassSegmentedControl<PhotoLook>(
  value: look,
  onChanged: onChanged,
  segments: [
    for (final look in PhotoLook.values)
      GlassSegment(value: look, label: Text(look.title)),
  ],
  style: GlassSegmentedControl.styleFrom(
    foregroundColor: const Color(0xFFFFFFFF),
    textStyle: const TextStyle(
      fontWeight: FontWeight.w600,
      shadows: [Shadow(color: Color(0xB3000000), blurRadius: 8)],
    ),
    metrics: GlassSegmentedControlMetrics.ios.copyWith(height: 48, inset: 4),
    builder: (context, details) => Stack(
      children: [
        const Positioned.fill(child: PhotoTrack()),
        details.items(
          lens: GlassSelectorLens(
            details: details,
            color: const Color(0x66FFFFFF),
          ),
        ),
      ],
    ),
  ),
);
```

Raw:

```dart
Widget build(BuildContext context) => RawGlassSelector(
  itemCount: PhotoLook.values.length,
  selectedIndex: look.index,
  onChanged: (index) => onChanged(PhotoLook.values[index]),
  semanticLabel: 'Look',
  itemLabels: [for (final look in PhotoLook.values) look.title],
  layout: const SegmentedSelectorLayout(
    metrics: GlassSegmentedControlMetrics(height: 72, inset: 0, padding: 0),
  ),
  itemBuilder: (context, item) => Padding(
    padding: const EdgeInsets.all(4),
    child: ClipRSuperellipse(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          FilteredPhoto(PhotoLook.values[item.index]),
          if (item.states.contains(WidgetState.selected))
            LookName(PhotoLook.values[item.index]),
        ],
      ),
    ),
  ),
  builder: (context, details) => details.items(
    lens: GlassSelectorLens(
      details: details,
      color: const Color(0xFFFFB347),
    ),
  ),
);
```

The raw one under a finger. Its lens is still the stock lens, in amber:

*Recording: Three small photos in a row, each in another look. A finger taps the second, drags its frame, clear glass while it is held, to the third and taps the first. The large photo above changes with it.*

```dart
Widget build(BuildContext context) => RawGlassSelector(
  itemCount: PhotoLook.values.length,
  selectedIndex: look.index,
  onChanged: (index) => onChanged(PhotoLook.values[index]),
  semanticLabel: 'Look',
  itemLabels: [for (final look in PhotoLook.values) look.title],
  layout: const SegmentedSelectorLayout(
    metrics: GlassSegmentedControlMetrics(height: 72, inset: 0, padding: 0),
  ),
  itemBuilder: (context, item) => Padding(
    padding: const EdgeInsets.all(4),
    child: ClipRSuperellipse(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          FilteredPhoto(PhotoLook.values[item.index]),
          if (item.states.contains(WidgetState.selected))
            LookName(PhotoLook.values[item.index]),
        ],
      ),
    ),
  ),
  builder: (context, details) => details.items(
    lens: GlassSelectorLens(
      details: details,
      color: const Color(0xFFFFB347),
    ),
  ),
);
```

The whole demo: [`customization/raw.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/customization/raw.dart).

[`PhotoLook`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/customization/_editor.dart#L4) and [`FilteredPhoto`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/customization/_editor.dart#L28) are in a file beside this one.

## Pick the level

Start at the top and go down only when the level you're on has no way to say what you want.

| You want to change | Level | Where you write it |
| --- | --- | --- |
| Nothing | Stock | The widget alone |
| A color, a font, a size, a corner, a spring | Style | The widget's `style`, or the theme's `styles` |
| What one piece looks like: the track, a row, a day, the background | Parts | A builder in the same style |
| What the items are, how many pieces there are, what the control means | Raw | A widget of your own on a raw core, such as `RawGlassSwitch` |

Each step down gives you more to draw and more to look after. With a style the component still dims
when it's disabled, shows a ring when the keyboard focuses it and answers a hovering mouse. A
builder takes these over for the piece it draws. A raw core leaves you the items, their labels and
the text sizes as well.

### Style

A `style` has only optional fields. A field you leave null comes from the
theme, then from iOS, so a style says only what differs.

Most colors are a `WidgetStateProperty`, as in Flutter's `ButtonStyle`, because they can differ
while the component is pressed, selected or disabled. A component whose style has such colors has a
`styleFrom` too, which takes plain values for the whole style, its builder included, and wraps them.
One with a `disabledForegroundColor`, as a button's, leaves the disabled state alone until you give
it. The others don't tell it apart:
`GlassSegmentedControl.styleFrom(foregroundColor: brand)` also colors a disabled segment, which iOS
draws gray. Name the states to keep the gray. Null leaves a state to the theme and iOS:

```dart
GlassSegmentedControlStyle(
  foregroundColor: WidgetStateMapper<Color?>({
    WidgetState.disabled: null,
    WidgetState.any: brand,
  }),
)
```

Sizes are in the style too, as one `metrics` value that starts from iOS:
`GlassSegmentedControlMetrics.ios.copyWith(height: 44)`. The control lays itself out by it. Only iOS's own
sizes are measured; at any other the control moves by the same laws, on the same springs.

### Parts

Most styles also hold a `builder`. It replaces the drawing inside the component and gets a details
object with everything the drawing depends on: where the lens is, what is selected, which states
the control is in. The stock look is made of public widgets that take
the same details, so you keep the ones you like and replace the rest:

```dart
GlassSegmentedControl.styleFrom(
  builder: (context, details) => Stack(
    children: [
      const Positioned.fill(child: PhotoTrack()),
      details.items(lens: GlassSelectorLens(details: details)),
    ],
  ),
)
```

`PhotoTrack`, a widget of the app, stands where `GlassSelectorBody` was. `GlassSelectorLens` is the
stock lens. `details.items` places the segments and gives the control its size, so a look of your
own has to contain it.

A builder takes over from the color fields beside it: here `backgroundColor` and `thumbColor` do
nothing any more, since the builder draws both. `metrics` still counts, because the component lays
itself out by it. The disabled look is the builder's as well: the stock control fades to half
when it's disabled, and yours stays as it is until you read `WidgetState.disabled` from
`details.states`.

### Raw

A raw core has the behavior and no look. `RawGlassSelector` knows how to pick one of several items:
the drag, the lens's springs, focus, the arrow keys and the semantics. It asks you for the items and
for everything that is drawn.

Reach for it when the component's own arguments are in the way. A `GlassSegmentedControl` centers a
label in each segment and tells it about the selection only through its text style and color. The
strip wants photos that fill their segments and a name on the chosen one, so its items are its own.
Wrap the raw core in a widget of your app, as the photo editor does with its `LookPicker`, and use
that everywhere else.

What a raw core asks you to add yourself:

- **States.** Draw `WidgetState.disabled` in some way. For focus and hover, hand
  `details.statesListenable` to the `GlassSurface` that should show them. `RawGlassSelector` has no
  such field: it gives each item its own states in `itemBuilder`.
- **Words.** Pass `semanticLabel`, and labels for the items. A photo reads as nothing.
- **Text.** Draw it at the reader's size with a `GlassTextRole`; see
  [Typography](guide/typography).

The motion adapts by itself. Under Reduce Motion a raw core moves as the stock control does.

## Where to put it

The same style works in three places, and the nearest one wins field by field:

```dart
GlassScope(
  theme: GlassThemeData(styles: [looksStyle]),
  child: GlassTheme(
    data: GlassThemeData(
      styles: [GlassSegmentedControl.styleFrom(thumbColor: brand)],
    ),
    child: GlassSegmentedControl<PhotoLook>(
      value: look,
      onChanged: onChanged,
      segments: [
        for (final look in PhotoLook.values)
          GlassSegment(value: look, label: Text(look.title)),
      ],
      style: GlassSegmentedControl.styleFrom(
        metrics: GlassSegmentedControlMetrics.ios.copyWith(height: 44),
      ),
    ),
  ),
)
```

Put what the whole app shares in the scope's theme, what one section changes in a `GlassTheme`
around it, and what one control needs in its own `style`. A builder is part of the style, so an app
can redraw every segmented control from its theme without touching a page.

**Keep builders in one place** Two closures are never equal, even with the same code. A theme built inside `build` with a builder
  in it counts as a new theme every time, and everything that reads that style rebuilds. Keep the
  theme in a `final` or a `State` field.

## Which part you can change where

A part you want to change is at one of these places. Look at the widget's own arguments first, since what
stands at the call wins over its style, and the style over the theme's:

| The part | At the call | In the style, and so in the theme |
| --- | --- | --- |
| The label and its text | The widget you pass, or its words | A `...TextStyle` field; `GlassTextTheme` for every text of a role |
| An icon | The widget you pass, such as `leading`, `icon` or `prefix` | `iconColor` and `iconSize` where the component sizes it |
| The color of a state | - | A `WidgetStateProperty`, or `styleFrom` with a `disabled...` value |
| The background | - | `backgroundColor` tints glass and fills what isn't glass; a `builder` or a `backgroundBuilder` draws another |
| A divider or a separator | `showsSeparators` of a list | `separatorColor`, `dividerColor`; `GlassColumnDividerStyle.builder` between columns |
| The selection | - | `thumbColor`, `highlightColor`, `bandColor`, and the builder beside each |
| A handle | `showDragHandle` of a sheet | `dragHandleColor`, `dragHandleBuilder`, `grabberColor`, `GlassScrollIndicatorStyle` |
| The dim behind a presentation | - | `dimmingColor`; [`GlassColorScheme.dimming`](guide/colors#dim-the-page-in-your-color) for all of them |
| The motion | `GlassPageRoute.style`, `rowAnimation` of a list, `transition` of a full-screen page | `motion` of [pages, alerts, popovers, toasts](widgets/page-route#come-in-your-own-way), [sheets](widgets/sheet#make-it-yours), [menus](widgets/menu) and [swiped rows](widgets/swipe-actions#change-how-they-come-in) |
| The focus ring and the hover wash | - | `focusColor`, `hoverColor` |
| The haptic | - | A [`MotionHapticScope`](motion/haptics) around the part of the app |
| What a screen reader says | `semanticLabel`, and the words you pass | [`GlassLocalizations`](guide/localization) for the package's own words |

What has no parameter is a law of iOS's: the glass itself, how a lens bends, the springs of a control
under a finger, the shadow of a lifted thumb, and the corners of a list's card, a popover and a text
field. Another shape there is a builder, or a [raw core](#raw).

## What moves doesn't rebuild

A lens in flight changes 60 or 120 times a second. Builders don't run for that. The details carry a
`MotionSelection`, a listenable value, for each thing that moves, and you hand it to something that
listens:

- a part of the library or `GlassSurface.live`, which takes the frames as they are;
- a `CustomPainter`, as its `repaint`;
- a `ValueListenableBuilder`, for anything else.

Reading `.value` in the builder compiles and draws once, at the value of that moment. If a look of
yours stands still while the finger moves, look for that first.

## Every component at every level

Under each component is its style: pass it as the widget's `style`, or put it into
`GlassThemeData.styles`. The second column has the builder and the stock parts it can keep. A
builder is a field of the style, except those marked with a star, which are arguments of the widget
or of the `show` function. A dash means the level isn't there.

### Controls

| Component and style | Builder and parts | Raw |
| --- | --- | --- |
| `GlassButton`, `GlassButtonStyle` | `builder`: `GlassButtonFill`, `GlassButtonLabel` | `RawGlassButton` |
| `GlassSwitch`, `GlassSwitchStyle` | `builder`: `GlassSwitchTrack`, `GlassSwitchLabels`, `GlassSwitchThumb` | `RawGlassSwitch` |
| `GlassSlider`, `GlassSliderStyle` | `builder`: `GlassSliderTrack`, `GlassSliderThumb` | `RawGlassSlider` |
| `GlassStepper`, `GlassStepperStyle` | `builder`: `GlassStepperPlatter`, `GlassStepperSign` | `RawGlassStepper` |
| `GlassSegmentedControl`, `GlassSegmentedControlStyle` | `builder`: `GlassSelectorBody`, `GlassSelectorLens` | `RawGlassSelector` |
| `GlassPageControl`, `GlassPageControlStyle` | `builder`: `GlassPageControlIndicators` | `RawGlassPageControl` |
| `GlassPicker`, `GlassPickerStyle` | `bandBuilder` | `RawGlassWheel`, in a `GlassWheelFrame` |
| `GlassDatePicker`, `GlassCompactDatePicker`, `GlassDatePickerStyle` | `labelBuilder` for the compact one; `dayBuilder`: `GlassDatePickerDayCell`; `titleBuilder`: `GlassDatePickerTitleLabel`; `arrowBuilder`: `GlassDatePickerArrowChevron`; `weekdayBuilder`; `monthYearBuilder` | `RawGlassDatePicker` |
| `GlassTimePicker`, `GlassCountDownPicker`, `GlassMonthYearPicker`, `GlassDatePickerStyle` | `wheels.bandBuilder` | `RawGlassWheel` |
| `GlassProgressView`, `GlassProgressViewStyle` | `builder`: `GlassProgressBar` | - |
| `GlassActivityIndicator`, `GlassActivityIndicatorStyle` | `builder`: `GlassActivityIndicatorSpokes` | - |
| `GlassBadge`, `GlassBadgeStyle` | - | - |

### Text and lists

| Component and style | Builder and parts | Raw |
| --- | --- | --- |
| `GlassTextField`, `GlassTextFieldStyle` | `builder`: `GlassClearButton` | `RawGlassTextField` |
| `GlassTextView`, `GlassTextViewStyle` | - | `RawGlassTextField` |
| `GlassSearchField`, `GlassSearchFieldStyle` | `builder`: `GlassSearchIcon`, `GlassClearButton` | `RawGlassSearchField` |
| `GlassListSection`, `GlassListRow`, `GlassListStyle` | `builder`: `GlassListRowBody` | `RawGlassList`, `RawGlassListRow`, `RawGlassReorderHandle` |
| `GlassSwipeActions`, `GlassSwipeActionsStyle` | `builder`: `GlassSwipeActionButton` | `RawGlassSwipeActions` |
| `GlassSectionIndex`, `GlassSectionIndexStyle` | `titleBuilder`; `backgroundBuilder` | `RawGlassSectionIndex` |
| `GlassScrollIndicator`, `GlassScrollIndicatorStyle` | - | - |
| `GlassSliverRefreshControl`, `GlassRefreshControlStyle` | `builder` | `RawGlassSliverRefreshControl` |

### Bars

| Component and style | Builder and parts | Raw |
| --- | --- | --- |
| `GlassTabBar`, `GlassTabBarStyle` | `builder`: `GlassSelectorBody`, `GlassSelectorLens`; `itemBuilder`: `GlassTabBarItem`; `accessoryBuilder`\*: `GlassTabBarAccessory` | `RawGlassTabBar` |
| `GlassTabSidebar`, `GlassTabSidebarStyle` | `rowBuilder`\*: `GlassTabSidebarRow` | `RawGlassTabSidebar` |
| `GlassNavigationBar`, `GlassNavigationBarStyle` | `itemStyle.builder`, the back button's too; `capsuleBuilder`: `GlassBarCapsule`; `backgroundBuilder`: `GlassBarBackground`; `GlassBarCustomItem` for one item | - |
| `GlassToolbar`, `GlassToolbarStyle` | `itemStyle.builder`; `capsuleBuilder`: `GlassBarCapsule`; `backgroundBuilder`: `GlassBarBackground`; `GlassBarCustomItem` for one item | - |
| `GlassSplitView`, `GlassSplitViewStyle` | `sidebarButtonBuilder`\* | - |
| `GlassColumnDivider`, `GlassColumnDividerStyle` | `builder` | - |

The navigation bar and the toolbar hold the look of their items in one field of their style,
`itemStyle`, a `GlassBarItemStyle`. Its `transition` is how an item comes and goes.

### Presentations

| Component and style | Builder and parts | Raw |
| --- | --- | --- |
| `showGlassSheet`, `GlassSheetStyle` | `backgroundBuilder`: `GlassSheetBackground`; `dragHandleBuilder`: `GlassSheetDragHandle` | `RawGlassSheet` |
| `showGlassPopover`, `GlassPopoverStyle` | `backgroundBuilder`: `GlassPopoverBackground` | `RawGlassPopover` |
| `showGlassAlert`, `showGlassActionSheet`, `GlassAlertStyle` | `backgroundBuilder`: `GlassAlertBackground`; `actionBuilder`: `GlassAlertActionButton`; `builder`: `GlassAlert`, or its `GlassAlertFields` and `GlassAlertActions` | `RawGlassAlert`, `RawGlassAlertActions` |
| `GlassMenuAnchor`, `GlassMenuStyle` | `rowBuilder`: `GlassMenuRow`; `headerBuilder`: `GlassMenuSectionHeader`; `submenuHeaderBuilder`: `GlassMenuSubmenuHeader`; `highlightBuilder`: `GlassMenuHighlight`; `backgroundBuilder`: `GlassMenuBackground` | `RawGlassMenuAnchor` |
| `GlassContextMenu`, `GlassMenuStyle` | The same | `RawGlassContextMenu` |
| `GlassPopUpButton`, `GlassPopUpButtonStyle` | `builder`: `GlassPopUpButtonChevrons`; those of its `menuStyle`, a `GlassMenuStyle` | `RawGlassMenuAnchor` |
| `GlassTooltip`, `GlassTooltipStyle` | `builder`: `GlassTooltipPanel` | `RawGlassTooltip` |
| `GlassToast`, `GlassToastStyle` | `builder`: `GlassToastBackground`, `GlassToastContent`; `toast`\* of `showGlassToast` for one toast | `RawGlassToaster` |

The navigation bar and the toolbar have no raw core. Each is one bar that all the pages of a navigator
share, not a control that could stand alone. With an `itemStyle.builder`, a `capsuleBuilder` and a
`backgroundBuilder`, all you see of them [is yours](widgets/navigation-bar#draw-the-capsules-and-the-background)
and they still turn from page to page. `GlassSafeAreaBar` holds a bar of your own at
an edge of the page, with the scroll edge effect under it. For glass that isn't one of these
components at all, start from a [GlassSurface](glass/surface).
