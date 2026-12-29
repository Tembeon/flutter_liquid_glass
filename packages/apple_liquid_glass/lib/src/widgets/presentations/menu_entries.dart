import 'package:apple_liquid_glass/motion/widgets.dart' show KeyShortcut;
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

export 'package:apple_liquid_glass/motion/widgets.dart' show KeyShortcut;

/// One element of a menu: a row, an option, a section, a submenu, a
/// divider, a deferred group or a free-form row.
///
/// The entries mirror UIKit's menu elements (`UIAction`, `UIMenu`,
/// `UIDeferredMenuElement`) and SwiftUI's `Menu` content (`Button`,
/// `Section`, `Divider`, nested `Menu`); [GlassMenuWidget] is this package's
/// own extension with no native twin.
///
/// See also:
///
///  * `GlassMenuAnchor` and `GlassContextMenu`, which show entries.
sealed class const GlassMenuEntry() {
  /// Creates an entry.
  this;
}

/// The selection mark of a [GlassMenuItem]: UIKit's `UIMenuElementState`.
enum GlassMenuItemState() {
  /// No mark.
  off,

  /// A checkmark in the selection column.
  on,

  /// A dash in the selection column.
  mixed,
}

/// How a section lays out its rows: UIKit's `preferredElementSize`.
enum GlassMenuElementSize() {
  /// Icon-only cells, four across (58.5 x 51.67 pt).
  small,

  /// Icon over a 12 pt label, three across (78 x 77 pt).
  medium,

  /// Full-width rows.
  large,
}

/// The order of a menu's entries relative to its button or preview:
/// `preferredMenuElementOrder`.
enum GlassMenuOrder() {
  /// The first entry sits next to the button: a button's menu that opens
  /// upward reverses its entries, as UIKit's button menus do. A context
  /// menu keeps its order above its preview, as UIKit's does (iOS 27.2).
  automatic,

  /// The first entry sits next to the button or the preview: a menu that
  /// opens upward reverses its entries.
  priority,

  /// The entries keep their order whichever way the menu opens.
  fixed,
}

/// The edge of a context menu's preview its accessory stands on
/// (`GlassContextMenu.accessoryBuilder`).
enum GlassMenuAccessoryAlignment() {
  /// The preview's leading edge: its left one where text reads left to right.
  start,

  /// The middle of the preview.
  center,

  /// The preview's trailing edge: its right one where text reads left to right.
  end,
}

/// A row that runs an action: `UIAction` or a SwiftUI `Button`.
///
/// An app extends it to carry something of its own on the row, such as the
/// shortcut a `GlassMenuStyle.rowBuilder` draws beside the title.
///
/// See also:
///
///  * [GlassSubmenu], a row that opens more rows.
///  * [GlassMenuWidget], a row an app builds.
///  * [GlassMenuSection], a group of rows.
base class const GlassMenuItem({
  /// The row's title.
  required final String title,

  /// A second line under the title in the secondary color; the row is
  /// 60 pt tall with one.
  ///
  /// Measured on an iPhone 16 Pro: the height of the row (menu API passport,
  /// "Measured").
  final String? subtitle,

  /// The leading glyph, usually an [Icon], if any; drawn at the menu's
  /// icon size in the row's text color unless it sets its own.
  ///
  /// Where no row of a group has one, the group has no column for it. A small
  /// cell without one shows its title (17 points, one line), and a medium cell
  /// centers its title.
  final Widget? icon,

  /// The glyph shown instead of [icon] while [state] is not
  /// [GlassMenuItemState.off].
  final Widget? selectedIcon,

  /// The color of the glyph, for glyphs that carry their own color (a
  /// palette of colors); the row's text color when null.
  final Color? iconColor,

  /// Whether the row can be chosen; a disabled row is drawn in the
  /// tertiary color and ignores touches.
  final bool enabled = true,

  /// Whether the row is drawn in the destructive color.
  final bool destructive = false,

  /// Whether the row is left out of the menu.
  final bool hidden = false,

  /// Whether the menu stays open after the row is chosen.
  ///
  /// UIKit runs the action and keeps the menu; the menu redraws only from
  /// the app's state, so a row that toggles a mark changes it by
  /// rebuilding the button with new entries.
  final bool keepsMenuOpen = false,

  /// The selection mark.
  final GlassMenuItemState state = GlassMenuItemState.off,

  /// Called when the row is chosen; before the menu starts closing.
  final VoidCallback? onPressed,

  /// The keys that do the same as the row, or null for none.
  ///
  /// The row shows them at its trailing end in the secondary color on macOS,
  /// Windows and Linux; on iOS and Android, whose menus show none, a screen
  /// reader reads them alone. A row laid out as a cell shows none.
  ///
  /// They answer while the menu is open; those of a `GlassMenuAnchor`'s menu
  /// also while it is closed, as long as the focus is in the page around it (as
  /// `ScopeCommands` answer), and those of a `GlassListContextMenu` around a
  /// `GlassListSelection` while the list has the focus, for the selected rows.
  /// Don't bind them once more yourself. A row that is not [enabled], is
  /// [hidden] or has no [onPressed] answers nothing.
  ///
  /// Not measured on iOS: the place and the color.
  final KeyShortcut? shortcut,

  /// Called when the row gains or loses the highlight under a finger or
  /// the keyboard.
  final ValueChanged<bool>? onHighlightChanged,

  /// The row's states as it shows while its card is on top, for the app to
  /// follow: pressed while a finger holds it, hovered, focused while focus
  /// shows, and disabled while it cannot be chosen.
  ///
  /// The menu writes it only when they change, and never disposes it.
  final WidgetStatesController? statesController,

  /// The node the row takes focus with while its card is on top; null for
  /// one of the menu's own.
  ///
  /// The menu never disposes it.
  final FocusNode? focusNode,
}) extends GlassMenuEntry {
  /// Creates a menu row.
  this;
}

/// A group of entries shown inline: `UIMenu` with `displayInline`, or a
/// SwiftUI `Section`.
///
/// A group of rows is set apart from the next by a 21 pt gap with a
/// hairline; small and medium cells by a hairline alone; a palette by
/// nothing.
///
/// Measured on the iOS 27.2 simulator: the gap between groups (menu API
/// passport, "Recheck").
///
/// See also:
///
///  * [GlassSubmenu], a group behind a row of its own.
///  * [GlassMenuDivider], a break between rows.
final class const GlassMenuSection({
  /// The entries of the section.
  required final List<GlassMenuEntry> children,

  /// A header above the rows in the secondary color, or none.
  final String? title,

  /// Whether the rows form one choice; the menu keeps a selection column
  /// for their marks.
  final bool singleSelection = false,

  /// How the rows are laid out.
  final GlassMenuElementSize elementSize = GlassMenuElementSize.large,

  /// Whether the rows are one row of glyph cells, the selected one on a
  /// platter: `displayAsPalette`.
  final bool palette = false,

  /// The most lines a row title, and separately its subtitle, wraps to;
  /// three when null, as iOS 27 menus wrap.
  ///
  /// Measured on the iOS 27.2 simulator (menu API passport, "Element size,
  /// title lines, image visibility, order, highlight handler").
  final int? maxTitleLines,
}) extends GlassMenuEntry {
  /// Creates a section.
  this;
}

/// A row that opens a nested menu as a card stacked over this one: a
/// nested `UIMenu` or SwiftUI `Menu`.
///
/// The card lays its entries out as full-width rows. A submenu that is one
/// choice, or a grid of cells, holds a [GlassMenuSection] with those options,
/// one section for each group a [GlassMenuDivider] would have split.
///
/// The rows of a card taller than the menu may stand scroll under its header
/// (NEAR: that the header stays in place is not measured on iOS).
///
/// See also:
///
///  * [GlassMenuSection], a group shown inline.
///  * [GlassMenuItem], a row that runs an action.
final class const GlassSubmenu({
  /// The row's title, also the bold title of the card's header.
  required final String title,

  /// The entries of the nested menu.
  required final List<GlassMenuEntry> children,

  /// A second line under the title.
  final String? subtitle,

  /// The leading glyph, usually an [Icon], if any; drawn at the menu's
  /// icon size in the row's text color unless it sets its own.
  final Widget? icon,

  /// Whether the row is drawn in the destructive color.
  final bool destructive = false,

  /// Whether the submenu can be opened.
  final bool enabled = true,

  /// Whether the row is left out of the menu.
  final bool hidden = false,
}) extends GlassMenuEntry {
  /// Creates a submenu.
  this;
}

/// A break between two groups of rows: a SwiftUI `Divider`.
///
/// See also:
///
///  * [GlassMenuSection], a group that divides itself from the next.
final class const GlassMenuDivider() extends GlassMenuEntry {
  /// Creates a divider.
  this;
}

/// Entries that load when the menu opens: `UIDeferredMenuElement`.
///
/// A `GlassMenuAnchor` that a finger opens runs [load] at the touch, before
/// the menu shows, so it runs too for a touch that opens nothing.
///
/// Until [load] answers the menu shows a 42 pt loading row with a
/// spinner; the answer replaces it and the menu grows on the measured
/// resize spring. In a section of cells it stands under them, as a row past
/// the cells does (NEAR: not measured on iOS).
///
/// Fitted to iPhone 16 Pro frames: the resize spring and the 42 point row (menu
/// API passport, "Measured").
///
/// See also:
///
///  * [GlassMenuItem], what it loads into.
///  * `GlassMenuAnchor`, whose menu shows what it loads.
final class const GlassMenuDeferred(
  /// Loads the entries.
  final Future<List<GlassMenuEntry>> Function() load, {

  /// Whether the first answer is kept for later openings
  /// (`elementWithProvider`), or [load] runs at every opening
  /// (`elementWithUncachedProvider`).
  final bool cache = true,

  /// The identity the cached answer is kept under; [load] itself when
  /// null, so a closure created in every build needs an [id] to be
  /// cached across builds.
  final Object? id,

  /// The title of the loading row; null reads
  /// `GlassLocalizations.loadingLabel`.
  final String? loadingTitle,
}) extends GlassMenuEntry {
  /// Creates a deferred group.
  this;

  /// The key the answer is cached under.
  Object get cacheKey => id ?? load;
}

/// A free-form row built by the app, for content no native element
/// covers (a slider, a stepper, a custom control).
///
/// UIKit and SwiftUI have no such element in iOS 27 (a SwiftUI `Slider`
/// in a `Menu` turns into two buttons), so this is this package's extension:
/// its look is the app's, its motion is the menu's. The row spans the
/// menu width minus 16 points on each side and is as
/// tall as [builder]'s widget, measured after its first layout unless
/// [height] is given. Touches go to the widget; the menu neither
/// highlights nor closes on them.
///
/// See also:
///
///  * [GlassMenuItem], a row the menu draws.
///  * [GlassMenuSection], a group of rows.
final class const GlassMenuWidget({
  /// Builds the row's content.
  required final WidgetBuilder builder,

  /// The height of the row; measured when null.
  final double? height,

  /// Tells the row from the menu's other free-form rows as they come and go,
  /// so that its measured height and what its content holds go along with it;
  /// its place among them when null.
  final Object? id,
}) extends GlassMenuEntry {
  /// Creates a free-form row.
  this;
}

/// A row that stands for a value: an option of a pop-up button's menu, the
/// `UIAction` of a `.singleSelection` menu.
///
/// The row draws as a [GlassMenuItem], checked where [value] equals the value
/// of the [GlassMenuSelection] its menu is given, and choosing it reports
/// [value] through that selection's `onChanged`. Options can sit anywhere in
/// the menu: in sections, in submenus, in what a [GlassMenuDeferred] loads.
///
/// A menu with no selection, such as a menu of actions, asserts in a debug
/// build and draws the row disabled.
///
/// See also:
///
///  * `GlassPopUpButton`, whose menu holds options of its value.
///  * [GlassMenuSelection], the value the row is checked against.
///  * [GlassMenuItem], a row that runs an action.
final class const GlassPopUpItem<T>({
  /// What the row stands for.
  required final T value,

  /// The row's title; on a pop-up button, also the button's label while
  /// [value] is chosen.
  required final String title,

  /// A second line under the title in the secondary color.
  final String? subtitle,

  /// The leading glyph, usually an [Icon], if any; drawn at the menu's
  /// icon size in the row's text color unless it sets its own.
  final Widget? icon,

  /// Whether the row can be chosen.
  final bool enabled = true,
}) extends GlassMenuEntry {
  /// Creates a row standing for [value], titled [title].
  this;
}

/// The value a menu's rows stand for, and what a choice of one reports, as a
/// pop-up button gives the menu of its anchor.
///
/// UIKit: a menu of `.singleSelection` options, whose chosen action is `on`.
///
/// An anchor takes a selection of any type, so name the type of the values for
/// [onChanged] to have it: `GlassMenuSelection<SortOrder>(...)`.
///
/// See also:
///
///  * `GlassMenuAnchor.selection`, where a menu takes it.
///  * [GlassPopUpItem], a row that stands for a value.
@immutable
final class const GlassMenuSelection<T>({
  /// The chosen value, or null for none.
  final T? value,

  /// Called with the value of the row chosen; null leaves the rows
  /// marked and reports nothing.
  final ValueChanged<T>? onChanged,
}) {
  /// A selection of [value].
  this;

  // Here, where the values have a type, for GlassMenuSelectionInternal.
  ValueChanged<Object?>? get _report => switch (onChanged) {
    null => null,
    final onChanged => (value) {
      assert(
        value is T,
        "A GlassPopUpItem holds $value, a ${value.runtimeType}, and its menu's "
        'selection is of a $T.',
      );
      onChanged(value as T);
    },
  };

  @override
  bool operator ==(Object other) =>
      other.runtimeType == runtimeType &&
      other is GlassMenuSelection<T> &&
      other.value == value &&
      other.onChanged == onChanged;

  @override
  int get hashCode => Object.hash(value, onChanged);

  @override
  String toString() {
    final changes = onChanged == null ? '' : ', onChanged';
    return 'GlassMenuSelection(value: $value$changes)';
  }
}

/// How a menu, which knows no type of value, reports a choice.
@internal
extension GlassMenuSelectionInternal on GlassMenuSelection<Object?> {
  /// Reports the value of the row chosen, or null for a selection that reports
  /// nothing.
  ValueChanged<Object?>? get report => _report;
}
