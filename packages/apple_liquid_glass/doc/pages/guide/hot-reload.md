---
title: Working with hot reload
words: hot restart, reload, live edit, development, red screen, edit not showing
---

# Working with hot reload

What an edit shows as you press save, what is up on the screen and has to be opened again, and what needs a hot restart.

Change a color, a size, a spring, a string or the structure of a page, press save, and the next frame shows
it. Widgets of the package take every value they are given while they are on the screen, at rest and in the
middle of a motion. A menu that is open changes its rows, a calendar its days, a swiped row its buttons. A
drag, a focused field and an open page stay where they are.

A theme edited in the code of `GlassApp` or `GlassScope` goes to its new colors on the theme's spring, as it
does when the app changes it.

## What you have open

A sheet, an alert, a popover and a page are shown by a call. The call ran before you edited it, and a reload
does not run it again. So its arguments stay as they were, and what they build is new where its code has a
name.

```dart
Future<void> filter(BuildContext context) => showGlassSheet<void>(
  context: context,
  detents: const [GlassSheetDetent.medium],
  builder: (context) => const Filters(),
);
```

With this sheet open, an edit in the `build` method of `Filters` shows at once. An edit to the list of
`detents` waits until you open the sheet again. The code in the closure after `builder` waits too, because
Dart keeps the old code of a closure that was made before the reload. Give what a call shows a widget of its
own, and you can work on it while it is open.

| While it is up, you edit | It shows |
| --- | --- |
| A widget the builder returns, or a function you gave by its name (`builder: filters`) | At once |
| Code written in the closure itself | When you open it again |
| `GlassTheme`, `GlassThemeData.styles` and the traits around the place it was shown from | At once |
| An argument of the call: `style`, `detents`, `title`, `actions`, `transition` | When you open it again |
| The motion in a style, as `GlassSheetStyle.motion` or `GlassPageStyle.motion`, in the theme too | When you open it again |
| The entries and the style of a `GlassMenuAnchor`, a `GlassContextMenu` or a `GlassPopUpButton` | At once |

The same holds for a page you push with `GlassPageRoute`. A [router](guide/router) builds its pages in a
`build` method, so the child of a `GlassPage` changes at once. The route keeps the title, the source, the
style and the focus flags of the page that made it, until you go back and open it again.

## What needs a hot restart

A reload keeps your state. Whatever ran once stays as it ran, in the package as in the rest of your app:

- `initState`, and a value it copied from the widget.
- What only begins a widget's life: `GlassTextField.initialValue`, the `initialTab` of a
  `GlassTabController`, the `initialDetent` of a sheet.
- A top-level or static variable that is `final` and has been read. A `const` takes its new value.
- `main`, and with it a renderer or a controller you make there.
- `GlassScope.keyboardReader`, which is read once.

Press `R` for those. If the page you work on is far from the first one, put it in `GlassApp.home` while you
work on it.

## A mistake on the way

A builder of yours that throws draws Flutter's red box in its place, inside the glass that holds it, and the
console says which widget it was. Fix it and save: the next reload brings the screen back, and nothing around it
has to be opened again. In a bar the box can be too narrow to read, and a toolbar moves an item that takes all
the room into its overflow menu, so look at the console there.

A widget that is missing something above it says so in the message. [Your first app](guide/first-app) has the
usual setup, and `dart run apple_liquid_glass:doctor` checks yours.

## Look at a motion slowly

Turn on "Slow Animations" in the Flutter inspector. Springs, sheets and menus move five times slower from the
next frame on, and a finger still holds what it holds.

To see a page under another setting, wrap it in a `GlassTraitsOverride` and save, as
[Accessibility](guide/accessibility) shows.
