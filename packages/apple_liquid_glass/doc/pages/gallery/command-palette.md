---
title: Command palette
words: spotlight, command menu, quick open, shortcuts
---

# Command palette

Everything the app can do, one shortcut and a few letters away. A glass panel over the window that is run from the keyboard.

*Recording: A panel of glass comes up over a page with a search field and seven commands. A blue mark slides down the rows by the arrow keys. Typing note leaves five of them, the mark steps to the second, and Escape closes the panel.*

`showCommandPalette` takes a list of `Command`s, a title, an icon and what to do. `Workspace` shows the
shortcut that opens it, Command K or Control K.

## How it is built

### A presentation of its own

A sheet comes from below and an alert asks a question, so this is a `Presentation`. It brings the
barrier, Escape, Back and the focus, and one number that goes from 0 to 1:

`website/demos/lib/demos/blocks/command_palette.dart`

The picked command is the result, and it runs after the panel has begun to leave. A command that pushes a
page or shows a sheet then finds the window free.

### Keys go to the list, letters to the field

The field keeps the focus. `CallbackShortcuts` around it takes the two arrows before the field does, and
Return arrives as the field's `onEditingComplete`:

`website/demos/lib/demos/blocks/command_palette.dart`

After the last row the mark goes on at the first. `_go` also scrolls the marked row into view.

### One mark slides

`website/demos/lib/demos/blocks/command_palette.dart`

The mark is one box behind the rows. A `MotionPose` moves it by shares of its own height, so it stands on
the right row at every text size. After a search it jumps to the first row, because the rows have moved
under it. A mouse that moves over a row marks it, and one that lies still does not when the rows change.

## Accessibility

The marked row is a live region, so a screen reader reads each row the arrows reach while the focus stays
in the field. Rows are buttons, for touch and for a screen reader's own cursor. Under Reduce Motion the
panel fades without growing.

## Take it further

- Show the last three commands first while nothing is typed.
- Let a command open a second list, such as the folders of "Move note to folder", by calling
  `showCommandPalette` again from its `run`.

The parts of this page: [presentations of your own](motion/presentations),
[keys, commands and zones](motion/keyboard), [GlassSurface](glass/surface) and
[text field](widgets/text-field).
