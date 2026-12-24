---
title: Triage
---

# Triage

A mail window for a mouse and a keyboard. Letters are selected as in any desktop list, and go into folders by a key, a menu or a drag.

*Recording: A window with four folders beside a list of letters. A click and a Shift-click select three letters, a right click opens a menu that says Archive 3, the three are dragged onto the Garden folder, whose count goes to 3, and Undo in a toast brings them back. The arrow keys then walk down the list.*

`Letter` is the part to replace, and `_folders`. The window keeps one map, the folder of each letter.

## How it is built

### One selection, three ways to use it

`website/demos/lib/demos/blocks/triage.dart`

- `GlassListSelection` has the clicks, the arrows, Shift, the letters that jump to a sender, and the scrolling.
- `GlassListContextMenu` around it gets all the selected letters. Its `shortcut` is shown in the row on a
  desktop and answers without the menu.
- `MotionDragSource` around a row carries the others along when the row is one of the selected. Space picks
  them up from the keyboard, Tab goes from folder to folder and Return drops.

### Keys that are written once

`website/demos/lib/demos/blocks/triage.dart`

The buttons take the same `KeyShortcut`s as the menu. A mouse that rests on one shows its name and its keys.
With nothing selected they are disabled, and their keys with them.

### One change, with a way back

`website/demos/lib/demos/blocks/triage.dart`

Every way ends here: the key, the button, the menu, the drop. The toast keeps the folders as they were, so
Undo puts back all that went together.

### Folders that take letters

`website/demos/lib/demos/blocks/triage.dart`

## Accessibility

The list is one Tab stop, and a screen reader reads each letter the arrows reach. It also offers "Move to
Garden" and the others on every letter, from the `label` of the folders, and the items of the menu.

## Take it further

- Show the letter in a third column: another `GlassSplitView` in the `secondary`.
- Open a letter on Return with `GlassListSelection.onPrimaryAction`.
- Select the next letter after an archive, so that one key empties the inbox.

The parts of this page: [select with a mouse and keys](widgets/list-editing#select-with-a-mouse-and-keys),
[drag and drop](motion/drag-and-drop), [keys](motion/keyboard), [menu](widgets/menu) and
[toast](widgets/toast).
