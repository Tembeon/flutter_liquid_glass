---
title: Your first app
words: get started, getting started, tutorial, hello world, primary constructor, class const
---

# Your first app

Build a small app for a greenhouse in six steps, from one page to tabs, switches, a sheet and a theme of its own.

*Recording: A greenhouse app in greens and paper white. The drip line is switched on, the tab bar's lens is dragged to Beds, a sheet grows out of the plus button, and a new bed called Saffron joins the list*

Where you will be after the sixth step.

You need a Flutter project with the package in it and Flutter GPU turned on, as in
[Install](guide/install). Everything below goes into `lib/main.dart`, and after every step you have
an app that runs. From the second step on you see the classes that are new or changed; the whole file
is under "The whole demo" below them.

If the project is fresh from `flutter create`, delete `test/widget_test.dart`: it tests the counter
app you are about to replace. Run on a real phone or on your desktop, since the iOS Simulator draws
only [fake glass](guide/renderers).

## 1. One page with a large title

Replace `lib/main.dart` with this, under two imports:

```dart
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
```

*Recording: A page titled Devices with one blue glass button, which lifts and stretches after a finger that pulls it*

`GlassApp` takes the place of a `MaterialApp`. It does three things for the pages in it:

- It loads the shaders before it shows a frame, so the first one already has real glass.
- It puts a `GlassScope` above the navigator. Pages, sheets and menus are all pushed below it, and
  take their theme, renderer and accessibility settings from it.
- Its pages are `GlassPageRoute`s, which slide in as pages do on iOS and can be swiped away.

[The scope's page](guide/scope#what-glassapp-puts-together) has the same written out, for an app
that wants to do it itself.

`GlassPageScaffold` is the page: a background, a bar at the top and your content under it. A
`largeTitle` is the big one that stands below the bar until the page scrolls.

Pull the button around before you go on. The stretch is the button's own, and you wrote no code for
it.

### A word on the syntax

`class const GreenhouseApp({super.key})` is a primary constructor: the constructor's parameters stand
after the class name, and `final` or `var` in front of one makes it a field. Dart has them since
3.13. These two classes are the same:

```dart
class const BedName(final String name, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Text(name);
}

class OldBedName extends StatelessWidget {
  const OldBedName(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) => Text(name);
}
```

Write whichever you like: the package takes both.

Where a parameter names the type, a dot stands for it, as in Swift. Many of the package's choices are
values of a class of their own, and they shrink the most:

```dart
showGlassSheet<void>(
  context: context,
  detents: const [.medium, .large],
  builder: (context) => GlassListRow(
    title: const Text('Basil'),
    accessories: const [.disclosureIndicator()],
  ),
);
```

These are `GlassSheetDetent.medium` and `GlassListAccessory.disclosureIndicator`. Type the dot and your
editor lists what fits there. The samples on this site write the names out, so that each one links to its
page.

## 2. A list with switches

Add `CupertinoIcons` to the imports, a class for a device, and a list in place of the button.

```dart
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
```

*Recording: A list of devices in two groups, Water and Climate. A finger drags the first switch and its thumb lifts into a lens, then the heater is tapped on and off*

`GlassListSection` is a card of rows with a header above it and a footer below, and `GlassListRow`
puts each part in its place. `GlassSwitchRow` is one with a switch at its end. Any other control goes into
a row's `accessories`, where the row centers it and keeps its text clear of it.

The page's bars follow the list by themselves: the large title folds into the bar as it scrolls, and
the rows that pass under the bar blur.

`GlassColors.systemBlue` is a light and a dark color in one. The glass widgets pick the right one
themselves, but `Icon` and `Text` are Flutter's and cannot, so they get theirs from
`GlassDynamicColor.resolve`. Without it a debug build stops at an assertion.

The switch keeps no state. It shows `value`, asks for a new one through `onChanged`, and slides
back when you do not give it, as Flutter's own does.

## 3. Tabs

`home` becomes a `GlassTabScaffold`, and the second tab shows the beds of the greenhouse. The devices
page stays as it is.

*Recording: The tab bar's lens is dragged from Devices to Beds. The list of beds scrolls under the glass bar and its large title folds into the top*

Every tab has a navigator, a state and a scroll position of its own, and keeps them while you are on
another one. The `id` is what the scaffold knows a tab by, so do not change it between builds.

Hold an iPad sideways, or widen a desktop window past 1024 points, and the bar turns into a sidebar.
You do not check a width for that: [Tabs and sidebar](widgets/tab-scaffold) has the rules and how
to change them.

## 4. A page for each bed

A row that opens something gets an `onPressed` and a disclosure indicator, the small chevron at its
end.

*Recording: A tap on Lavender slides its page in. Water now is pressed, a toast says Lavender watered, and a swipe from the edge brings the list back*

`GlassTabStack.of(context).push` opens the page inside the tab, so the tab bar stays where it is. On
an iPad the same call can put the page [beside the list](widgets/tab-scaffold). The page comes as a
`GlassPage`, a description of it that the tab turns into a route. Its back button is there by itself:
a chevron, which a screen reader calls by the title of the page below.

A toast is a short message that goes away by itself. `GlassApp` shows it above the navigator, so it
outlives the page that asked for it.

## 5. A sheet that adds a bed

`BedsPage` becomes a stateful widget with a list of its own, and its bar gets a plus.

*Recording: A sheet grows out of the plus button. Saffron is typed into its field, the check mark is tapped, the sheet shrinks back into the button and Saffron slides into the list*

A sheet is a page that covers part of the one below, and here its content is `NewBedSheet`. Three
things are new:

- `_add` is a `MotionSource`, a name for a place on the screen. The bar button marks it with
  `zoomSource` and the sheet is told to come from it, so its glass grows out of the button and goes
  back into it. Leave both out and the sheet slides up from the bottom.
- `showGlassSheet` gives back what `Navigator.pop` was called with, or null when the user drags the
  sheet down. `detents` are the heights it rests at: `medium` is about half the screen.
- `ids` tells the section which row is which. With them a new row slides open; without them the list
  changes at once.

The sheet's own bar is the same `GlassNavigationBar`, and the prominent button is the check mark
people know from iOS 27 for "done".

## 6. A theme of its own

So far the app looks like Settings. A few colors and one `GlassThemeData` make it yours.

*Recording: The same app in greens and paper white, with a moss green title, switches and tab*

- `primaryColor` is the accent: buttons, the selected tab, the cursor in a text field.
- `colorScheme` replaces colors of the system wherever the widgets use them. `label` is the color of
  text, `background` what every page stands on. Your pages keep their
  `GlassColors.systemGroupedBackground`: it gives way to a `background` of yours.
- `styles` holds one entry for each kind of widget you want to change, made by that widget's
  `styleFrom`, and says only what differs from iOS. The switch needs one, since on iOS it is green
  whatever the accent is.

`moss` is a light and a dark color again, this time of your own, so dark mode is done too: the
recording follows the theme of this site.

## Where to go from here

- Look up a widget in [Widgets](widgets/button). Each page has its variants, how to restyle it and
  how to test it.
- Change more than colors: [Four levels of customization](guide/customization).
- See larger screens with their code: [Greenhouse](gallery/greenhouse) and
  [Trips](gallery/trips).
- Write the first test: [Testing an app](testing/overview).
