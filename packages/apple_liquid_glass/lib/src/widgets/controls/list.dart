import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart'
    show MotionSelect, MotionSelection, RenderListening;
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/foundation/clock_seconds.dart';
import 'package:apple_liquid_glass/src/foundation/colors.dart'
    show GlassDynamicColorInternal;
import 'package:apple_liquid_glass/src/foundation/direction.dart';
import 'package:apple_liquid_glass/src/foundation/heard_in_frame.dart';
import 'package:apple_liquid_glass/src/foundation/kept_child.dart';
import 'package:apple_liquid_glass/src/foundation/list_row_animation.dart'
    show GlassListRowAnimationInternal;
import 'package:apple_liquid_glass/src/foundation/media.dart';
import 'package:apple_liquid_glass/src/foundation/mirror.dart';
import 'package:apple_liquid_glass/src/foundation/misuse.dart';
import 'package:apple_liquid_glass/src/foundation/row_actions.dart';
import 'package:apple_liquid_glass/src/foundation/theme.dart';
import 'package:apple_liquid_glass/src/foundation/traits.dart'
    show GlassTraitsInternal;
import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:apple_liquid_glass/src/foundation/type_selection.dart';
import 'package:apple_liquid_glass/src/foundation/typography.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/list_order/list_order.dart';
import 'package:apple_liquid_glass/src/raw/list.dart'
    show ListRowEnds, listRowEndsOf, listRowLiftOf, listRowPlaceOf;
import 'package:apple_liquid_glass/src/raw/reveal_insets.dart';
import 'package:apple_liquid_glass/src/raw/swipe_actions.dart'
    show SwipeLine, SwipePlace, openSwipedRow;
import 'package:apple_liquid_glass/src/surfaces/highlight.dart';
import 'package:apple_liquid_glass/src/surfaces/lift_shadow.dart';
import 'package:apple_liquid_glass/src/surfaces/material_context.dart'
    show GlassMaterialContextInternal;
import 'package:apple_liquid_glass/src/surfaces/press_dim.dart';
import 'package:apple_liquid_glass/src/surfaces/solid_backdrop.dart';
import 'package:apple_liquid_glass/src/widgets/controls/list_section_index.dart';
import 'package:apple_liquid_glass/src/widgets/controls/list_style.dart';
import 'package:apple_liquid_glass/src/widgets/controls/state_colors.dart';
import 'package:apple_liquid_glass/src/widgets/controls/swipe_actions.dart';
import 'package:apple_liquid_glass/src/widgets/controls/switch.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/page_background.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/pinned_headers.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/held_ground.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_anchor.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_content.dart'
    show MenuItemIntent, menuShortcuts;
import 'package:apple_liquid_glass/src/widgets/presentations/menu_entries.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_style.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/foundation.dart' show GlassListRowAnimation;
export 'package:apple_liquid_glass/raw.dart' show GlassListDrag;

part 'package:apple_liquid_glass/src/widgets/controls/list_accessory.dart';
part 'package:apple_liquid_glass/src/widgets/controls/list_field_row.dart';
part 'package:apple_liquid_glass/src/widgets/controls/list_marks.dart';
part 'package:apple_liquid_glass/src/widgets/controls/list_render.dart';
part 'package:apple_liquid_glass/src/widgets/controls/list_row.dart';
part 'package:apple_liquid_glass/src/widgets/controls/list_selection.dart';
part 'package:apple_liquid_glass/src/widgets/controls/list_switch_row.dart';

/// The page behind an inset grouped list.
///
/// UIKit: `systemGroupedBackground`. SwiftUI: a `List` with
/// `.insetGrouped`. Flutter: `CupertinoColors.systemGroupedBackground`.
///
/// On glass ([GlassMaterialContext]) it is clear, so in a floating sheet the
/// sheet's glass shows between the sections, and it fades in with the sheet's
/// opaque background as the sheet docks, as UIKit's grouped table in a sheet
/// does.
///
/// Measured on an iPhone 16 Pro with iOS 27 (sheets passport, "Spec -
/// background").
///
/// See also:
///
///  * [GlassListSection] and [GlassSliverListSection], the sections it stands
///    behind.
///  * [GlassColors.systemGroupedBackground], its color.
class const GlassListBackground({
  /// The color of the page; the default gives way to the theme's
  /// [GlassColorScheme.background].
  final Color color = GlassColors.systemGroupedBackground,

  /// The list.
  final Widget? child,
  super.key,
}) extends StatelessWidget {
  /// Creates the background.
  this;

  @override
  Widget build(BuildContext context) => GlassVibrantFill(
    color: GlassDynamicColor.resolve(
      glassPageColorOf(context, color),
      context,
    ),
    child: child,
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      ColorProperty(
        'color',
        color,
        defaultValue: GlassColors.systemGroupedBackground,
      ),
    );
  }
}

// The page a list stands on: the page's own in a column that colors its pages,
// such as a split view's sidebar, else the app's, or the [native] one of its
// layout.
Color _pageColor(BuildContext context, Color native) =>
    switch (GlassPageBackground.maybeOf(context)) {
      final column? => GlassChrome.maybeOf(context)?.edges.background ?? column,
      null => GlassTheme.colorSchemeOf(context)?.background ?? native,
    };

/// Puts the list rows below it into editing, as UIKit's `isEditing` on a
/// table and SwiftUI's `editMode` do.
///
/// UIKit: `UITableView.isEditing`, `allowsMultipleSelectionDuringEditing`.
/// SwiftUI: `EditMode`, `List(selection:)`. Flutter: none.
///
/// While [editing], a [GlassListRow] shows a control at its leading side,
/// 19.17 points from the card's edge, and its text moves to 60 points from
/// it in every [GlassListLayout]: a red minus for a row listing
/// [GlassListAccessory.delete], whose tap reveals a trailing Delete action as
/// a swipe does, a green plus for one listing [GlassListAccessory.insert],
/// and, with a [selection], a ring for each row with an id (its section's,
/// or its own `GlassListRow.id`), filled with a check while [selection]
/// holds the id, whose tap on the row selects or deselects it. Rows hide
/// their accessories and trailing controls, and take no tap of their own.
/// A row with none of these keeps its layout, as a UIKit row that does not
/// indent while editing. One scope above a list's sections holds one
/// selection across them.
///
/// The change into and out of editing runs on UIKit's table spring,
/// critically damped at 0.3: the text moves, the edit control slides in
/// from the start and fades in, and the reorder control fades in; the
/// accessories hide and show at once.
///
/// Fidelity. Measured on the iOS 27.2 simulator: the places and colors (list
/// API passport, "Editing mode"). Measured: the spring (list API passport,
/// "Table animations"). The minus of a row showing its Delete action does not
/// turn. Rows reorder by hand in a section with `onReorderItem`, whose rows
/// then show UIKit's reorder control. NEAR: UIKit also fades its accessories
/// out and in.
///
/// See also:
///
///  * [GlassListRow], whose controls it shows.
///  * [GlassListSection] and [GlassSliverListSection], whose rows reorder under
///    it.
///  * [GlassListContextMenu], which acts on its selection.
class const GlassListEditing<T extends Object?>({
  /// Whether the rows are in editing.
  required final bool editing,

  /// The rows, usually in one or more list sections.
  required final Widget child,

  /// The ids of the selected rows; editing selects while it has one, and a
  /// tap on a row in editing toggles the row's id in it. Null for editing
  /// that does not select.
  ///
  /// The controller is the app's: the editing never disposes it.
  final GlassListSelectionController<T>? selection,
  super.key,
}) extends StatelessWidget {
  /// Puts the rows below into editing while [editing].
  this;

  /// The editing around [context], or null.
  static GlassListEditingDetails? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_EditingScope>()?.details;

  @override
  Widget build(BuildContext context) => _EditingScope(
    details: GlassListEditingDetails._(editing, selection),
    notifier: selection,
    child: child,
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(FlagProperty('editing', value: editing, ifTrue: 'editing'))
      ..add(
        DiagnosticsProperty<GlassListSelectionController<T>>(
          'selection',
          selection,
          defaultValue: null,
        ),
      );
  }
}

/// What a [GlassListEditing] tells the rows below it: whether they are in
/// editing, and which of them are selected, by id.
///
/// A row an app builds on `RawGlassListRow` reads it from
/// [GlassListEditing.maybeOf] as a [GlassListRow] does.
@immutable
final class const GlassListEditingDetails._(
  /// Whether the rows are in editing.
  final bool editing,
  final GlassListSelectionController<Object?>? _selection,
) {
  /// Whether editing selects rows: the editing has a selection.
  bool get selects => _selection != null;

  /// The ids of the selected rows; empty for editing that does not select.
  Set<Object?> get selection => _selection?.value ?? const {};

  /// Whether the row of [id] is selected.
  bool isSelected(Object? id) => _selection?.value.contains(id) ?? false;

  /// Whether [id] is of the type the selection holds; true for editing that
  /// does not select.
  bool accepts(Object? id) => _selection?._accepts(id) ?? true;

  /// Selects the row of [id], or deselects it when it is selected; nothing
  /// for editing that does not select.
  ///
  /// [id] must be of the type the selection holds ([accepts]).
  void toggle(Object? id) {
    assert(
      accepts(id),
      'The id $id is a ${id.runtimeType}, not the ${_selection?._idType} '
      'the selection holds.',
    );
    _selection?.toggle(id);
  }
}

class const _EditingScope({
  required final GlassListEditingDetails details,
  required super.notifier,
  required super.child,
}) extends InheritedNotifier<Listenable> {
  // The notifier tells the rows of a change of the selection; a change of
  // editing, or of the controller, tells them too.
  @override
  bool updateShouldNotify(_EditingScope oldWidget) =>
      details.editing != oldWidget.details.editing ||
      notifier != oldWidget.notifier;
}

/// The selected rows of a list, by id, as SwiftUI's `List(selection:)` binding
/// holds them: those checked in a [GlassListEditing], or the ones a
/// [GlassListSelection] highlights.
///
/// UIKit: `UITableView.indexPathsForSelectedRows`. SwiftUI:
/// `List(selection:)`. Flutter: none.
///
/// Its [value] is a new set on each change, so its listeners hear each
/// one.
///
/// ```dart
/// final selection = GlassListSelectionController<String>();
///
/// @override
/// Widget build(BuildContext context) => GlassListEditing(
///   editing: true,
///   selection: selection,
///   child: GlassListSection(
///     ids: const ['Fern', 'Fig'],
///     children: const [
///       GlassListRow(title: Text('Fern')),
///       GlassListRow(title: Text('Fig')),
///     ],
///   ),
/// );
/// ```
///
/// See also:
///
///  * [GlassListEditing] and [GlassListSelection], whose rows it selects.
///  * [GlassListContextMenu], which acts on it.
base class GlassListSelectionController<T extends Object?>([Set<T>? selection])
    extends ValueNotifier<Set<T>> {
  /// Creates a controller holding [selection], or nothing selected.
  this : super(Set.unmodifiable(selection ?? <T>{}));

  /// The ids of the selected rows, a set that cannot be changed: the methods
  /// below change the selection, or a new set given here.
  @override
  Set<T> get value => super.value;

  @override
  set value(Set<T> newValue) {
    if (!identical(newValue, value)) super.value = Set.unmodifiable(newValue);
  }

  /// Selects [id], or deselects it when it is selected.
  void toggle(T id) =>
      value = value.contains(id) ? ({...value}..remove(id)) : {...value, id};

  /// Selects [id].
  void select(T id) {
    if (!value.contains(id)) value = {...value, id};
  }

  /// Deselects [id].
  void deselect(T id) {
    if (value.contains(id)) value = {...value}..remove(id);
  }

  /// Deselects every row.
  void clear() {
    if (value.isNotEmpty) value = <T>{};
  }

  // The list the methods below move the selection of: the newest one given
  // this controller.
  _GlassListSelectionState<Object>? _list;

  /// Moves the selection of a [GlassListSelection] to the row after the one its
  /// keys are at and scrolls to it, as its down arrow does: for a key of the
  /// app's, a Next button, or an action that takes the selected row away.
  ///
  /// It goes to the first row where none is selected, to the one in the place
  /// of a selected row that has left the list, and stays on the last one. With
  /// [extend] it stretches the selection, as Shift does. The focus stays where
  /// it is.
  ///
  /// It does nothing while no [GlassListSelection] has the controller; of
  /// several, it moves in the newest.
  void selectNext({bool extend = false}) =>
      _list?._step(_ListKey.next, extend: extend);

  /// Moves the selection of a [GlassListSelection] to the row before the one
  /// its keys are at and scrolls to it, as [selectNext] does to the one after;
  /// to the last row where none is selected.
  void selectPrevious({bool extend = false}) =>
      _list?._step(_ListKey.previous, extend: extend);

  bool _accepts(Object? id) => id is T;

  Type get _idType => T;
}

/// Context menus over the list rows below it by their ids, as SwiftUI's
/// context menus over a list's selection.
///
/// UIKit: `UICollectionViewDelegate`
/// `contextMenuConfigurationForItemsAt:point:`. SwiftUI:
/// `contextMenu(forSelectionType:menu:primaryAction:)`. Flutter: none.
///
/// A [GlassListRow] with an id below it (its section's, or its own
/// `GlassListRow.id`), held, opens a [GlassContextMenu] of the entries
/// [menuBuilder] gives for the ids it acts on: the whole selection of a
/// [GlassListEditing] that selects, or of a [GlassListSelection], when the held
/// row is in it, the row's own id otherwise. No entries, no menu.
/// [onPrimaryAction] runs with the row's id on a tap of a row without an
/// `onPressed` of its own, out of editing, as SwiftUI's primary action on iOS;
/// a [GlassListSelection] selects on a tap
/// and has a primary action of its own. Each id must be a [T].
///
/// The held row lifts with its piece of the section's card, or of the page's
/// color in a plain list, and leaves the line under it behind. It keeps the
/// 26 point corners of the card if it is the first or the last there, on all
/// four sides, and has corners of 13 points otherwise, over a shadow.
///
/// Fidelity. Which values a menu acts on follows SwiftUI's documentation;
/// the hold, the menu and its preview of the held row are
/// [GlassContextMenu]'s. Measured on the iOS 27.3 simulator, in an inset
/// grouped and a plain table: the lifted row's size, its corners, its shadow
/// and its color, lighter in dark and on the color of the page where one can
/// see through it. NEAR: UIKit clears the row's place in the table meanwhile,
/// down to the page, where the card stays here; a grouped table is not
/// measured. Not captured: how UIKit previews several selected rows held
/// together.
///
/// See also:
///
///  * `GlassContextMenu`, the menu it opens.
///  * [GlassListEditing] and [GlassListSelection], whose selection it acts on.
class const GlassListContextMenu<T extends Object?>({
  /// The entries of the menu over the ids of the rows a held row acts on.
  required final List<GlassMenuEntry> Function(BuildContext context, Set<T> ids)
  menuBuilder,

  /// The rows, usually in one or more list sections.
  required final Widget child,

  /// Called with a tapped row's id, out of editing, for a row without an
  /// `onPressed` of its own; null for rows a tap leaves alone.
  final ValueChanged<Set<T>>? onPrimaryAction,

  /// The look of the rows' menus, over the theme's.
  final GlassMenuStyle? style,
  super.key,
}) extends StatelessWidget {
  /// Gives the rows below context menus of [menuBuilder]'s entries.
  this;

  @override
  Widget build(BuildContext context) => _MenuScope(menu: this, child: child);

  List<GlassMenuEntry> _entries(BuildContext context, Set<Object?> ids) =>
      menuBuilder(context, {for (final id in ids) id as T});

  bool get _acts => onPrimaryAction != null;

  void _act(Set<Object?> ids) =>
      tellApp(() => onPrimaryAction?.call({for (final id in ids) id as T}));

  bool _accepts(Object? id) => id is T;

  Type get _idType => T;

  // Read as Object, the calls compare without the type they take.
  Object get _builderKey => menuBuilder;

  Object? get _actionKey => onPrimaryAction;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        ObjectFlagProperty<
          List<GlassMenuEntry> Function(BuildContext context, Set<T> ids)
        >.has('menuBuilder', menuBuilder),
      )
      ..add(
        ObjectFlagProperty<ValueChanged<Set<T>>>.has(
          'onPrimaryAction',
          onPrimaryAction,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassMenuStyle>('style', style, defaultValue: null),
      );
  }
}

class const _MenuScope({
  required final GlassListContextMenu<Object?> menu,
  required super.child,
}) extends InheritedWidget {
  static _MenuScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_MenuScope>();

  static bool standsOver(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_MenuScope>() != null;

  @override
  bool updateShouldNotify(_MenuScope oldWidget) =>
      menu._builderKey != oldWidget.menu._builderKey ||
      menu._actionKey != oldWidget.menu._actionKey ||
      menu.style != oldWidget.menu.style;
}

// How far in from the list's edges a card stands, and how far in from its own
// its rows keep what they hold. UIKit's inset grouped table keeps its cards
// inside the safe area, on an iPhone in landscape or beside a tab sidebar; its
// other tables run their rows to the edges, under a section index too, and keep
// the content of each inside.
({EdgeInsets card, EdgeInsets sides}) _sectionInsets(
  BuildContext context,
  GlassListLayout layout,
  GlassListStyle look,
) {
  final safe = MediaQuery.paddingOf(context);
  final inset = layout.isInset;
  final margin = inset ? look.sectionMargin ?? GlassListSection.margin : 0.0;
  final room = SectionIndexRoom.of(context, layout: layout, margin: margin);
  final index = EdgeInsetsDirectional.only(
    end: room.lacking,
  ).resolve(Directionality.of(context));
  final sides = EdgeInsets.only(
    left: margin + safe.left,
    right: margin + safe.right,
  );
  if (inset) return (card: sides + index, sides: EdgeInsets.zero);
  return room.spent
      ? (card: index, sides: sides)
      : (card: EdgeInsets.zero, sides: sides + index);
}

/// How a list section lays out its rows, as UIKit's table styles do.
///
/// UIKit: `UITableView.Style`. SwiftUI: `listStyle`. Flutter:
/// `CupertinoListSection` and `CupertinoListSection.insetGrouped`.
///
/// Fidelity. Measured: the inset grouped corners of 26 points (lists passport,
/// "Table constants"). Measured on the iOS 27.2 simulator: the grouped and
/// plain layouts (lists passport, "Recheck: grouped and plain tables"), and the
/// sidebar's sizes, text and colors (lists passport, "Recheck"); on the iOS
/// 27.3 simulator: a sidebar row under a finger. NEAR: a sidebar row at the
/// larger text sizes, in editing, with an accessory and lifted, and a selected
/// one under a finger.
enum GlassListLayout() {
  /// Rows on a card [GlassListSection.margin] in from the list's sides,
  /// with 26 point corners, their text 20 points into it (UIKit
  /// `.insetGrouped`).
  insetGrouped,

  /// Rows on a card as wide as the list, square, with a separator across
  /// its whole width at its top and bottom and the text 16 points in from
  /// the safe area's side;
  /// headers, footers and the space between sections are the inset
  /// grouped ones (UIKit `.grouped`).
  grouped,

  /// Rows as wide as the list on the page's own color, systemBackground,
  /// the text 16 points in from the safe area's side: a header stands 22
  /// points below the rows above it and 28 tall, a footer 28 tall, and a
  /// section without either runs straight on from the one above; the last row
  /// keeps its separator unless a footer follows (UIKit `.plain`).
  plain,

  /// Rows on the page itself, with no card and no separators, as in the
  /// sidebar beside an app's content: 44 points tall and
  /// [GlassListSection.margin] in from the list's sides, with the text 16
  /// points into the row, or 54 after a symbol. A selected row stands on a gray
  /// capsule, [GlassColors.quaternarySystemFill], and keeps the colors of its
  /// text; one under a finger has no fill, and its content dims to 0.4 of its
  /// opacity. A header is as tall as a row and medium, and 10 points follow a
  /// section (UIKit `.sidebar`, SwiftUI `.listStyle(.sidebar)`).
  ///
  /// The page under it is [GlassColors.secondarySystemBackground], or the color
  /// a column gives its pages, as the sidebar of a `GlassSplitView` does.
  sidebar,
}

// The metrics a layout changes (list passport, table dumps of the three
// styles on the iOS 27.2 simulator, 402 wide).
extension on GlassListLayout {
  bool get _plain => this == GlassListLayout.plain;

  bool get isSidebar => this == GlassListLayout.sidebar;

  // Whether the rows stand in from the list's sides.
  bool get isInset => this == GlassListLayout.insetGrouped || isSidebar;

  bool get showsSeparators => !isSidebar;

  // The corners of a section's card, and those of each of a sidebar's rows,
  // which a row less than twice as tall wears as a capsule.
  Radius get cardCorner => this == GlassListLayout.insetGrouped
      ? const Radius.circular(_Metrics.cornerRadius)
      : Radius.zero;

  // The corners of the row at [at] of [count].
  BorderRadius rowCorners(int at, int count) => isSidebar
      ? const BorderRadius.all(Radius.circular(_Metrics.cornerRadius))
      : BorderRadius.vertical(
          top: at == 0 ? cardCorner : Radius.zero,
          bottom: at == count - 1 ? cardCorner : Radius.zero,
        );

  double get contentInset => this == GlassListLayout.insetGrouped
      ? GlassListSection._contentInset
      : 16;

  double get rowPadding => isSidebar ? 11 : _Metrics.rowPadding;

  double get minRowHeight => isSidebar ? 44 : _Metrics.minRowHeight;

  double get headerRowHeight => isSidebar ? 44 : _Metrics.headerRowHeight;

  double get headerRowPadding => isSidebar ? 11 : _Metrics.headerRowPadding;

  double get leadingGap => isSidebar ? 10 : _Metrics.leadingGap;

  double leadingWidthAt(double body) =>
      _Metrics.leadingWidthAt(body) + (isSidebar ? 4 : 0);

  double get subtitleGap => isSidebar ? 4 : 0;

  GlassTextRole get subtitleRole =>
      isSidebar ? GlassTextRole.footnote : _Metrics.subtitle;

  TextStyle? get headerTextStyle =>
      isSidebar ? const TextStyle(fontWeight: FontWeight.w500) : null;

  double get headerGap => _plain ? 22 : 0;

  // The least height of a section's header, which centers its text.
  double get minHeaderHeight => isSidebar ? headerRowHeight : 0;

  double get headerTop => switch (this) {
    GlassListLayout.plain => headerGap + 4,
    GlassListLayout.sidebar => headerRowPadding,
    _ => _Metrics.headerTop,
  };

  double get headerBottom => switch (this) {
    GlassListLayout.plain => 28 - 4 - 20.33,
    GlassListLayout.sidebar => headerRowPadding,
    _ => _Metrics.headerBottom,
  };

  double get noHeaderTop => _plain || isSidebar ? 0 : _Metrics.noHeaderTop;

  double get footerTop => switch (this) {
    GlassListLayout.plain => 6,
    GlassListLayout.sidebar => 8,
    _ => _Metrics.footerTop,
  };

  double get footerBottom => switch (this) {
    GlassListLayout.plain => 28 - 6 - 15.67,
    GlassListLayout.sidebar => 6 + noFooterBottom,
    _ => _Metrics.footerBottom,
  };

  double get noFooterBottom => switch (this) {
    GlassListLayout.plain => 0,
    GlassListLayout.sidebar => 10,
    _ => _Metrics.noFooterBottom,
  };
}

// A grouped card's separators across its whole width at its top and
// bottom.
@immutable
class const _EdgeLines(
  final Color color, {
  required final bool top,
  required final bool bottom,
}) {
  void paint(Canvas canvas, Rect card) {
    final line = Paint();
    line.color = color;
    const thickness = _Metrics.separatorThickness;
    if (top) canvas.drawRect(card.topLeft & Size(card.width, thickness), line);
    if (bottom) {
      canvas.drawRect(
        Rect.fromLTWH(
          card.left,
          card.bottom - thickness,
          card.width,
          thickness,
        ),
        line,
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      other is _EdgeLines &&
      other.color == color &&
      other.top == top &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(color, top, bottom);
}

// How much of a card of the color [fill] is glass, or null for one that never
// is.
ValueListenable<double>? _cardGlass(BuildContext context, Color fill) =>
    fill ==
        GlassDynamicColor.resolve(
          GlassColors.secondarySystemGroupedBackground,
          context,
        )
    ? GlassMaterialContextInternal.maybeGlassOf(context)
    : null;

// The fill of a card in [look], or of a [lifted] piece of it, and whether
// the card is glass for its rows. A card of its own colour, or one held up,
// is no glass for its rows.
(Widget, bool) _cardFill(
  BuildContext context,
  GlassListStyle look, {
  bool lifted = false,
}) {
  final own = StateColors(context, const {})(look.backgroundColor);
  // A row with no fill of its own takes the page's along.
  final fill = lifted && own.a == 0
      ? GlassDynamicColor.resolve(
          _pageUnder(context, GlassListLayout.sidebar),
          context,
        )
      : own;
  if (!lifted && _cardGlass(context, fill) != null) {
    return (
      GlassVibrantFill(color: fill, vibrancy: _Metrics.cardVibrancy),
      true,
    );
  }
  final plain = lifted
      ? fill.withValues(alpha: fill.a * _Metrics.liftedFill)
      : fill;
  return (ColoredBox(color: plain), false);
}

// Whether what lies under a row shows through its piece of a card in [look],
// which may change as a sheet docks, or null where it never does.
bool Function()? _seeThrough(BuildContext context, GlassListStyle look) {
  final fill = StateColors(context, const {})(look.backgroundColor);
  if (fill.a < 1) return () => true;
  final glass = _cardGlass(context, fill);
  return glass == null ? null : () => glass.value > 0;
}

// The card of a section, or a piece of it: its fill where it [fills] its
// piece, and its corners where the layout rounds them. A section of rows that
// never come or go fills its card once under all of them ([_SliverCardFill]);
// a row that can come, go or be held up fills its own piece, which goes with
// it.
Widget _card(
  BuildContext context, {
  required GlassListLayout layout,
  required GlassListStyle look,
  required BorderRadius radius,
  required ValueListenable<ListRowEnds>? ends,
  required bool fills,
  required Widget child,
  bool lifted = false,
}) {
  final (fill, vibrant) = _cardFill(context, look, lifted: lifted);
  // A row on no card stands on the glass itself.
  final bare =
      layout.isSidebar &&
      !lifted &&
      StateColors(context, const {})(look.backgroundColor).a == 0;
  final glass = GlassMaterialContextInternal.maybeGlassOf(context);
  var card = glass == null
      ? child
      : GlassMaterialScope(
          glass: vibrant || bare ? glass : GlassMaterialContext.opaque.glass,
          child: child,
        );
  // A lift changes only what lies under the row, which keeps its place in
  // the tree and with it the finger that holds it.
  if (fills) card = _CardRow(fill: fill, row: card);
  // The same widgets around a row in every layout: it keeps its state as the
  // layout changes.
  return ClipRSuperellipse(
    borderRadius: radius,
    clipper: ends == null ? null : _CardPiece(ends),
    clipBehavior: layout.isInset ? Clip.antiAlias : Clip.none,
    child: card,
  );
}

// The outline of a row's piece of a card whose rows come and go: the card's,
// which ends where the rows are drawn to end. A last row that slides out from
// under the one above it brings the card's corners along, and the row above
// gives its own up by as much as shows below it.
//
// Two of the same ends are equal, so a row built again keeps the one it has:
// to stop following the ends and start again costs a fifth of what building
// the row does.
@immutable
class const _CardPiece(final ValueListenable<ListRowEnds> _ends)
    extends CustomClipper<RSuperellipse> {
  @override
  void addListener(VoidCallback listener) => _ends.addRenderListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _ends.removeRenderListener(listener);

  @override
  RSuperellipse getClip(Size size) {
    final (:top, :bottom) = _ends.value;
    const radius = _Metrics.cornerRadius;
    final (first, last) = (
      Radius.circular(radius - top),
      Radius.circular(radius - bottom),
    );
    return RSuperellipse.fromRectAndCorners(
      Offset.zero & size,
      topLeft: first,
      topRight: first,
      bottomLeft: last,
      bottomRight: last,
    );
  }

  @override
  bool shouldReclip(_CardPiece oldClipper) => oldClipper != this;

  @override
  bool operator ==(Object other) =>
      other is _CardPiece && identical(other._ends, _ends);

  @override
  int get hashCode => identityHashCode(_ends);
}

/// One section of an inset grouped list, as iOS 27 settings screens draw
/// it: a header, rows on one rounded card, and a footer.
///
/// UIKit: a `UITableView` section, `.insetGrouped`. SwiftUI: `Section` in a
/// `List`. Flutter: `CupertinoListSection.insetGrouped`.
///
/// Pass the rows as [children], usually [GlassListRow]s, and an optional
/// [header] and [footer], usually [Text]. Sections stack in a scroll view,
/// such as a `ListView` over a [GlassListBackground]; for a long list
/// whose rows build lazily, use [GlassSliverListSection]. [style] changes
/// the look of the section and its rows.
///
/// Its rows lay out as slivers, so it has no intrinsic size and lays them
/// out at the full width it is given, which must be bounded, as a
/// `ListView` bounds it; an `IntrinsicWidth` or `IntrinsicHeight` around it
/// asserts. In a [CustomScrollView], [GlassSliverListSection] is the same
/// section as a sliver.
///
/// ```dart
/// GlassListSection(
///   header: const Text('Network'),
///   footer: const Text('Shown to devices nearby.'),
///   children: [
///     GlassListRow(
///       leading: const Icon(CupertinoIcons.wifi),
///       title: const Text('Wi-Fi'),
///       detail: const Text('Home'),
///       accessories: const [GlassListAccessory.disclosureIndicator()],
///       onPressed: () => debugPrint('open Wi-Fi'),
///     ),
///   ],
/// )
/// ```
///
/// It draws no glass on any renderer: the card is a plain fill that
/// looks the same under the liquid, fake and flat renderers and with no
/// `GlassScope` above.
///
/// [GlassListRow]s on the card draw the separators between them; other
/// children are laid out on the card as they are: in the grouped and plain
/// layouts that is up to the screen's edges, so put a `SafeArea` inside one
/// that stands on a phone held sideways. The space between two sections comes
/// from their own headers and footers (35 points between a card without a
/// footer and one without a header). The card is [margin] in from the safe
/// area's sides with 26 point corners, its rows' text 20 points inside it, and
/// it paints in a layer of its own, so a scroll moving it composites that layer
/// instead of repainting its rows.
///
/// [layout] lays the section out as UIKit's grouped and plain tables do
/// instead: a plain list stands on [GlassColors.systemBackground], which a
/// [GlassListBackground] of that color gives it.
///
/// Fidelity. Measured on iOS 27: the insets, corners and spacing (lists
/// passport, "Spec - geometry"), and on iOS 27.2 the card's [margin], the
/// text's inset and the grouped and plain layouts (lists passport, "Recheck"
/// and "Recheck: grouped and plain tables"). NEAR: a plain header scrolls with
/// its rows, where UIKit's stays pinned at the bar while its section scrolls
/// under it, as a [GlassSliverListSection]'s does; its label stands 0.67 points
/// shorter than UIKit's 21.
///
/// See also:
///
///  * [GlassSliverListSection], which builds its rows lazily.
///  * [GlassListRow], its usual rows.
///  * [GlassListStyle], its look.
///  * `CupertinoListSection`, Flutter's iOS section.
class const GlassListSection({
  /// The rows on the card.
  required final List<Widget> children,

  /// The identity of each row, in the order of [children], which lets the
  /// rows animate as they come, go and move, and reorder (see
  /// [GlassSliverListSection.ids]); null for rows known by their place.
  ///
  /// With ids each row is a layer of its own, about two layers a row (the
  /// layer that moves it and its picture), which glass over the list, such
  /// as a bar's, replays as it reads what lies under it; without them the
  /// card's rows paint as one picture.
  final List<Object>? ids,

  /// How rows animate as they come, go and move, with [ids].
  final GlassListRowAnimation rowAnimation = GlassListRowAnimation.automatic,

  /// The outline level of the row of an id, with [ids]; see
  /// [GlassSliverListSection.outlineLevelOf].
  final int? Function(Object id)? outlineLevelOf,

  /// Called when the user drags a row from `fromIndex` to `toIndex`; the
  /// rows need [ids].
  final void Function(int fromIndex, int toIndex)? onReorderItem,

  /// Lets the rows be picked up and dropped, here and in other sections; the
  /// rows need [ids].
  final GlassListDrag<Object>? drag,

  /// The label above the card, usually a [Text]: 17 points semibold in the
  /// secondary color unless it sets its own style.
  final Widget? header,

  /// The label below the card, usually a [Text]: 13 points in the
  /// secondary color unless it sets its own style.
  final Widget? footer,

  /// Whether the rows draw the separators between them (UIKit
  /// `showsSeparators`, SwiftUI `listRowSeparator`); a row can say
  /// otherwise for itself ([GlassListRow.showsSeparator]). Null for the rule of
  /// the [layout]: they do in all but [GlassListLayout.sidebar].
  final bool? showsSeparators,

  /// How the section lays out its card and rows.
  final GlassListLayout layout = GlassListLayout.insetGrouped,

  /// The look of the section and its rows, over the theme's.
  final GlassListStyle? style,
  super.key,
}) extends StatelessWidget {
  /// Creates a section.
  this
    : assert(
        ids == null || ids.length == children.length,
        'A GlassListSection takes one id for each of its children, and got '
        '${ids.length} ids for ${children.length}. A row that is always there, '
        'such as one that says the list is empty, needs an id too.',
      ),
      assert(
        onReorderItem == null || ids != null,
        'onReorderItem needs ids: a row that moves is known by its id, '
        'not by its place. Give the section ids, one for each row.',
      ),
      assert(
        drag == null || ids != null,
        'drag needs ids: a row that is lifted is known by its id, not by '
        'its place. Give the section ids, one for each row.',
      ),
      assert(
        outlineLevelOf == null || ids != null,
        'outlineLevelOf is asked for the level of an id: give the '
        'section ids, one for each row.',
      );

  /// How far an inset grouped section's card stands in from the list's edges,
  /// past the safe area's sides, in points: what to line up a page's own
  /// content with the cards' edges by.
  static const double margin = 16;

  /// How far a row's text, the separators and the header and footer labels
  /// stand in from the card's leading edge, in points; and a row without an
  /// accessory ends its text as far in from the trailing edge.
  static const double _contentInset = 20;

  /// A [GlassListStyle] from plain values, like `GlassButton.styleFrom`: a
  /// color for every state, or its `disabled...` twin for a disabled row.
  ///
  /// Without its twin [foregroundColor] and [secondaryColor] stay on a disabled
  /// row, as a color an app gives a cell's text does in UIKit, and [iconColor]
  /// and [disclosureColor] leave it its default color.
  ///
  /// Measured on the iOS 27.3 simulator: a title's color. NEAR: the other
  /// colors.
  static GlassListStyle styleFrom({
    Color? backgroundColor,
    Color? overlayColor,
    Color? separatorColor,
    Color? foregroundColor,
    Color? disabledForegroundColor,
    Color? secondaryColor,
    Color? disabledSecondaryColor,
    Color? iconColor,
    Color? disabledIconColor,
    Color? destructiveColor,
    Color? disclosureColor,
    Color? disabledDisclosureColor,
    Color? focusColor,
    Color? hoverColor,
    TextStyle? titleTextStyle,
    TextStyle? subtitleTextStyle,
    TextStyle? detailTextStyle,
    TextStyle? headerTextStyle,
    TextStyle? footerTextStyle,
    double? minRowHeight,
    EdgeInsetsGeometry? contentPadding,
    double? separatorIndent,
    double? separatorEndIndent,
    double? sectionMargin,
    double? sectionSpacing,
    GlassListRowBodyBuilder? builder,
  }) => GlassListStyle(
    backgroundColor: GlassStyle.allOrNull(backgroundColor),
    overlayColor: GlassStyle.allOrNull(overlayColor),
    separatorColor: GlassStyle.allOrNull(separatorColor),
    foregroundColor: GlassStyle.enabledOrDisabled(
      foregroundColor,
      disabledForegroundColor ?? foregroundColor,
    ),
    secondaryColor: GlassStyle.enabledOrDisabled(
      secondaryColor,
      disabledSecondaryColor ?? secondaryColor,
    ),
    iconColor: GlassStyle.enabledOrDisabled(iconColor, disabledIconColor),
    destructiveColor: destructiveColor,
    disclosureColor: GlassStyle.enabledOrDisabled(
      disclosureColor,
      disabledDisclosureColor,
    ),
    focusColor: focusColor,
    hoverColor: hoverColor,
    titleTextStyle: titleTextStyle,
    subtitleTextStyle: subtitleTextStyle,
    detailTextStyle: detailTextStyle,
    headerTextStyle: headerTextStyle,
    footerTextStyle: footerTextStyle,
    minRowHeight: minRowHeight,
    contentPadding: contentPadding,
    separatorIndent: separatorIndent,
    separatorEndIndent: separatorEndIndent,
    sectionMargin: sectionMargin,
    sectionSpacing: sectionSpacing,
    builder: builder,
  );

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: _SliverBox(
      sliver: _section(
        context,
        itemBuilder: (context, i) => children[i],
        itemCount: children.length,
        ids: ids,
        rowAnimation: rowAnimation,
        outlineLevelOf: outlineLevelOf,
        onReorderItem: onReorderItem,
        drag: drag,
        header: header,
        footer: footer,
        showsSeparators: showsSeparators,
        layout: layout,
        style: style,
        box: true,
      ),
    ),
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    _describeSection(
      properties,
      ids: ids,
      rowAnimation: rowAnimation,
      outlineLevelOf: outlineLevelOf,
      onReorderItem: onReorderItem,
      drag: drag,
      showsSeparators: showsSeparators,
      layout: layout,
      style: style,
    );
  }
}

// What both kinds of sections tell the inspector.
void _describeSection(
  DiagnosticPropertiesBuilder properties, {
  required List<Object>? ids,
  required GlassListRowAnimation rowAnimation,
  required int? Function(Object id)? outlineLevelOf,
  required void Function(int fromIndex, int toIndex)? onReorderItem,
  required GlassListDrag<Object>? drag,
  required bool? showsSeparators,
  required GlassListLayout layout,
  required GlassListStyle? style,
}) => properties
  ..add(IterableProperty<Object>('ids', ids, defaultValue: null))
  ..add(
    DiagnosticsProperty<GlassListRowAnimation>(
      'rowAnimation',
      rowAnimation,
      defaultValue: GlassListRowAnimation.automatic,
    ),
  )
  ..add(
    ObjectFlagProperty<int? Function(Object id)>.has(
      'outlineLevelOf',
      outlineLevelOf,
    ),
  )
  ..add(
    ObjectFlagProperty<void Function(int fromIndex, int toIndex)>.has(
      'onReorderItem',
      onReorderItem,
    ),
  )
  ..add(
    DiagnosticsProperty<GlassListDrag<Object>>(
      'drag',
      drag,
      defaultValue: null,
    ),
  )
  ..add(
    DiagnosticsProperty<bool>(
      'showsSeparators',
      showsSeparators,
      defaultValue: null,
    ),
  )
  ..add(
    EnumProperty<GlassListLayout>(
      'layout',
      layout,
      defaultValue: GlassListLayout.insetGrouped,
    ),
  )
  ..add(
    DiagnosticsProperty<GlassListStyle>('style', style, defaultValue: null),
  );

bool _endSeparator(GlassListLayout layout, Widget? footer) =>
    layout == GlassListLayout.plain && footer == null;

/// A [GlassListSection] as a sliver that builds its rows lazily, for a
/// long list in a [CustomScrollView].
///
/// UIKit: a `UITableView` section of many cells. SwiftUI: `Section` in a
/// `List`. Flutter: `SliverList.builder`.
///
/// It looks like [GlassListSection]: [header], the [itemCount] rows that
/// [itemBuilder] builds on one rounded card, [footer]. Rows are built only
/// while they are in view, each in a layer of its own. With [ids], a
/// change of the rows inside a `withSpring` animates as UIKit's table
/// animates `deleteRows`, `insertRows` and `moveRow` ([rowAnimation],
/// [RawGlassList]).
///
/// With [onReorderItem], rows reorder by hand in editing: below a
/// [GlassListEditing] that is editing, each [GlassListRow] shows UIKit's
/// reorder control at its trailing edge, whose touch lifts the row and
/// moves it with the finger. A lifted row stands above the others with a
/// shadow (black at 0.2, a blur of 16, 2 down) and its fill at 0.8, takes
/// the corners of the place it stands in and draws no separator; its
/// shadow falls as it lands, as UIKit's does. [onReorderItem] hears the
/// row's index and the index it takes, as Flutter's `onReorderItem`.
///
/// In the plain [layout] the header pins, as UIKit's plain table pins it: once
/// its place passes the bar's far edge (the scroll view's top outside a
/// `GlassContentScroll`) it stands there, clear, over the rows scrolling under
/// it, and the bar's edge effect grows by its height to cover them; the
/// section's last row pushes it up, and it fades over its height as it goes.
/// The edge effect keeps the height until the next header reaches the bar.
///
/// Whole sections that come or go above the view leave what shows where it is,
/// as `insertSections` and `deleteSections` do: the scroll offset takes the
/// change. Give each section a [key] for it, or the element of the first one
/// goes on with the rows of the one that came.
///
/// Fidelity. Measured on the iOS 27.2 simulator: the lifted row's shadow (list
/// API passport, "Reorder drag") and the pinned header (lists passport,
/// "Recheck: grouped and plain tables"). Measured: the lifted row's fill at 0.8
/// (lists passport, "Table constants"). UIKit blurs what lies under the lifted
/// row's fill, which this fill does not.
///
/// See also:
///
///  * [GlassListSection], the box form.
///  * [RawGlassList], the rows it animates and reorders.
///  * [GlassListEditing], which puts its rows into editing.
///  * [SliverList], Flutter's lazy list.
class const GlassSliverListSection({
  /// Builds the row at an index, usually a [GlassListRow].
  required final IndexedWidgetBuilder itemBuilder,

  /// The number of rows.
  required final int itemCount,

  /// What identifies each row across changes of the rows, or null to
  /// identify them by position, which animates nothing.
  ///
  /// With ids each row is a layer of its own, about two layers a row (the
  /// layer that moves it and its picture), which glass over the list, such
  /// as a bar's, replays as it reads what lies under it.
  final List<Object>? ids,

  /// How a deleted row leaves and an inserted one arrives when [ids] change
  /// inside a `withSpring`, as UIKit's `UITableView.RowAnimation`; every row
  /// moves on UIKit's table spring (critically damped, 0.3) whatever spring the
  /// change came with. With [GlassListRowAnimation.automatic] the rows an
  /// outline row opens or closes move on the 0.25 of its chevron.
  ///
  /// Measured (list API passport, "Table animations").
  final GlassListRowAnimation rowAnimation = GlassListRowAnimation.automatic,

  /// The outline level of the row of an id, as a UIKit section snapshot
  /// holds its hierarchy: 0 for a top row, one more for each level down,
  /// -1 for a row that heads the section without being a level of it (a
  /// [GlassListRow.header]), null for a row that takes no part in the
  /// outline. Needs [ids].
  ///
  /// An outline row's expansion brings the rows below it in from under it,
  /// and its collapse takes them back there, rows not built yet included;
  /// a [GlassListRow] without an `indentationLevel` of its own indents by
  /// its level.
  final int? Function(Object id)? outlineLevelOf,

  /// Called when a row dragged by its reorder control is dropped somewhere
  /// else, with the index it had and the index it takes once moved; null for
  /// rows that do not reorder.
  ///
  /// Needs [ids].
  final void Function(int fromIndex, int toIndex)? onReorderItem,

  /// Lets the rows be picked up, by a hold or with a mouse, and dropped into
  /// this section and into others; null for rows that stay in their section.
  ///
  /// The [ids] are what is carried. The rows part and close on UIKit's table
  /// spring, the card stays one card around the gap, with its corners on
  /// whatever ends it, and what the hand has is the row on a platter of the
  /// card's corners, without its separator. Needs [ids].
  final GlassListDrag<Object>? drag,

  /// The label above the card; see [GlassListSection.header].
  final Widget? header,

  /// The label below the card; see [GlassListSection.footer].
  final Widget? footer,

  /// Whether the rows draw the separators between them, or null for the rule of
  /// the [layout].
  ///
  /// See [GlassListSection.showsSeparators].
  final bool? showsSeparators,

  /// How the section lays out its card and rows.
  ///
  /// See [GlassListSection.layout].
  final GlassListLayout layout = GlassListLayout.insetGrouped,

  /// The look of the section and its rows, over the theme's.
  final GlassListStyle? style,
  super.key,
}) extends StatelessWidget {
  /// Creates a section of [itemCount] rows built by [itemBuilder].
  this
    : assert(
        ids == null || ids.length == itemCount,
        'A GlassSliverListSection takes one id for each of its rows, and got '
        '${ids.length} ids for an itemCount of $itemCount.',
      ),
      assert(
        onReorderItem == null || ids != null,
        'onReorderItem needs ids: a row that moves is known by its id, '
        'not by its place. Give the section ids, one for each row.',
      ),
      assert(
        drag == null || ids != null,
        'drag needs ids: a row that is lifted is known by its id, not by '
        'its place. Give the section ids, one for each row.',
      ),
      assert(
        outlineLevelOf == null || ids != null,
        'outlineLevelOf is asked for the level of an id: give the '
        'section ids, one for each row.',
      );

  @override
  Widget build(BuildContext context) => _section(
    context,
    itemBuilder: itemBuilder,
    itemCount: itemCount,
    ids: ids,
    rowAnimation: rowAnimation,
    outlineLevelOf: outlineLevelOf,
    onReorderItem: onReorderItem,
    drag: drag,
    header: header,
    footer: footer,
    showsSeparators: showsSeparators,
    layout: layout,
    style: style,
    box: false,
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        ObjectFlagProperty<IndexedWidgetBuilder>.has(
          'itemBuilder',
          itemBuilder,
        ),
      )
      ..add(IntProperty('itemCount', itemCount));
    _describeSection(
      properties,
      ids: ids,
      rowAnimation: rowAnimation,
      outlineLevelOf: outlineLevelOf,
      onReorderItem: onReorderItem,
      drag: drag,
      showsSeparators: showsSeparators,
      layout: layout,
      style: style,
    );
  }
}

// The rows among a section's slivers, which hold their place in the tree as a
// header over them starts to pin.
const _rowsKey = ValueKey('rows');

/// A list section as slivers, the one core of both sections. In a viewport
/// a plain section's header pins and each row of a lazy list is its own
/// layer; in a [box] the rows of a list without ids paint with the section,
/// as one picture, and nothing pins.
Widget _section(
  BuildContext context, {
  required IndexedWidgetBuilder itemBuilder,
  required int itemCount,
  required List<Object>? ids,
  required GlassListRowAnimation rowAnimation,
  required int? Function(Object id)? outlineLevelOf,
  required void Function(int fromIndex, int toIndex)? onReorderItem,
  required GlassListDrag<Object>? drag,
  required Widget? header,
  required Widget? footer,
  required bool? showsSeparators,
  required GlassListLayout layout,
  required GlassListStyle? style,
  required bool box,
}) {
  assert(
    ids == null ||
        debugCheckDistinct(
          ids,
          owner: box ? 'GlassListSection' : 'GlassSliverListSection',
          whose: 'rows',
          called: 'id',
          because:
              'A row is known by its id, by which it keeps its state and its '
              'place as rows come, go and move.',
        ),
    'the ids of the rows differ',
  );
  final look = _sectionLook(context, style, layout);
  final corners = BorderRadius.all(layout.cardCorner);
  final insets = _sectionInsets(context, layout, look);
  final ground = _pageUnder(context, layout);
  final page =
      layout.isSidebar ||
          GlassMaterialContextInternal.maybeGlassOf(context) == null
      ? GlassDynamicColor.resolve(ground, context)
      : null;
  // The row at [i]; null for one held over the section, of which it knows no
  // more than the room it takes.
  Widget piece(BuildContext context, int? i) => _SliverRow(
    index: i ?? itemCount,
    count: itemCount,
    layout: layout,
    look: look,
    separators: showsSeparators ?? layout.showsSeparators,
    endSeparator: _endSeparator(layout, footer),
    fills: ids != null,
    sides: insets.sides,
    page: page,
    row: i == null
        ? SizedBox(height: RawGlassList.guestSizeOf(context)?.height)
        : itemBuilder(context, i),
  );

  // Looked for from where the row shows, which a finger that moves rows may
  // have taken some places from where the app has it.
  int? rowIndex(BuildContext context, Object id) =>
      ids == null ? null : indexNear(ids, id, listRowPlaceOf(context) ?? 0);

  final pins = !box && layout == GlassListLayout.plain && header != null;
  final scope = pins ? PinnedHeaderScope.maybeOf(context) : null;
  final slivers = [
    if (pins) ...[
      SliverToBoxAdapter(child: SizedBox(height: layout.headerGap)),
      PinnedSectionHeader(
        scope: scope,
        child: _SectionLabel.header(
          look: look,
          layout: layout,
          sides: insets.sides,
          label: header,
          afterGap: true,
        ),
      ),
    ] else
      SliverToBoxAdapter(
        child: _SectionLabel.header(
          look: look,
          layout: layout,
          sides: insets.sides,
          label: header,
        ),
      ),
    if (ids != null)
      RawGlassList(
        key: _rowsKey,
        ids: ids,
        planner: ListRowPlanner(
          rowAnimation: rowAnimation.readIn(Directionality.of(context)),
          levelOf: outlineLevelOf,
          isSeeThrough: _seeThrough(context, look),
        ),
        onReorderItem: onReorderItem,
        drag: drag,
        dragRadius: layout.isSidebar ? layout.rowCorners(0, 1) : corners,
        cardBuilder: drag == null
            ? null
            : (context, parted, rows) => _SliverCardFill(
                // Two vibrant fills would show through each other.
                fill: switch (_cardFill(context, look)) {
                  (_, true) => const SizedBox.shrink(),
                  (final fill, false) => fill,
                },
                corners: corners,
                parted: parted,
                rows: rows,
              ),
        itemBuilder: (context, id) => piece(context, rowIndex(context, id)),
      )
    else
      _SliverCardFill(
        key: _rowsKey,
        fill: _cardFill(context, look).$1,
        corners: corners,
        rows: SliverJumpList.builder(
          itemCount: itemCount,
          itemBuilder: piece,
          addRepaintBoundaries: !box,
        ),
      ),
    SliverToBoxAdapter(
      child: _SectionLabel.footer(
        look: look,
        layout: layout,
        sides: insets.sides,
        label: footer,
      ),
    ),
  ];
  final section = SliverPadding(
    padding: insets.card,
    // With no header that pins it lays out as a SliverMainAxisGroup.
    sliver: PinnedSectionLayout(
      headers: scope?.headers,
      gap: layout.headerGap,
      staysOutOfView: true,
      slivers: slivers,
    ),
  );
  return RawGlassSwipeGroup(
    child: GlassTheme(
      data: GlassThemeData(
        styles: [
          GlassSwipeActionsStyle(
            revealColor:
                GlassTheme.styleOf<GlassSwipeActionsStyle>(
                  context,
                )?.revealColor ??
                ground,
          ),
        ],
      ),
      child: box
          ? section
          : GlassSectionIndexTarget(
              offset: header != null ? layout.headerGap : 0,
              sliver: section,
            ),
    ),
  );
}

/// A row of a [GlassSliverListSection] on its piece of the card: the
/// corners and separator of the place it stands in, a dragged row's new
/// place counted, and a lifted row's look.
class const _SliverRow({
  required final int index,
  required final int count,
  required final GlassListLayout layout,
  required final GlassListStyle look,
  required final bool separators,
  required final bool endSeparator,
  required final bool fills,

  // How far in from the card's sides the row keeps what it holds.
  required final EdgeInsets sides,

  // The color of the page under the card, null where that is glass.
  required final Color? page,
  required final Widget row,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final at = RawGlassList.positionOf(context) ?? index;
    final last = at == count - 1;
    final lift = RawGlassList.liftOf(context);
    final fill = StateColors(context, const {})(look.backgroundColor);
    final corners = layout.rowCorners(at, count);
    final piece = _LiftShadow(
      lift: lift,
      radius: corners,
      edges:
          layout == GlassListLayout.grouped && separators && (at == 0 || last)
          ? _EdgeLines(
              StateColors(context, const {})(look.separatorColor),
              top: at == 0,
              bottom: last,
            )
          : null,
      child: _card(
        context,
        layout: layout,
        look: look,
        radius: corners,
        ends: layout == GlassListLayout.insetGrouped
            ? listRowEndsOf(context, within: _Metrics.cornerRadius)
            : null,
        fills: fills,
        lifted: lift != null,
        child: HeldGround(
          color: fill,
          liftedColor: _liftedGround(context, look, page),
          glass: _cardGlass(context, fill),
          corners: corners,
          liftedCorners: corners == BorderRadius.zero
              ? const BorderRadius.all(
                  Radius.circular(_Metrics.heldCornerRadius),
                )
              : const BorderRadius.all(Radius.circular(_Metrics.cornerRadius)),
          child: _RowPlace(
            last: last,
            separators: separators && lift == null,
            layout: layout,
            sides: sides,
            endSeparator: endSeparator,
            look: look,
            around: listRowLiftOf(context) == null
                ? MotionDragSource.liftOf(context)
                : null,
            child: SwipePlace(index: at, sides: sides, child: row),
          ),
        ),
      ),
    );
    return fills ? MotionItemSize(axis: Axis.vertical, child: piece) : piece;
  }
}

// The page a list in [layout] stands on.
Color _pageUnder(BuildContext context, GlassListLayout layout) => _pageColor(
  context,
  switch (layout) {
    GlassListLayout.plain => GlassColors.systemBackground,
    GlassListLayout.sidebar => GlassColors.secondarySystemBackground,
    _ => GlassColors.systemGroupedBackground,
  },
);

// The ground of a row its context menu lifts: UIKit gives the cell the elevated
// level, lighter in dark, and one that shows what lies under it takes the
// [page] along.
Color _liftedGround(BuildContext context, GlassListStyle look, Color? page) {
  final traits = GlassTraitsInternal.appearanceAt(context);
  final fill = GlassDynamicColor.resolveWith(
    look.backgroundColor!.resolve(const {})!,
    GlassTraits(
      brightness: traits.brightness,
      highContrast: traits.highContrast,
      interfaceLevel: GlassInterfaceLevel.elevated,
    ),
  );
  return page == null || fill.a == 1 ? fill : Color.alphaBlend(fill, page);
}

GlassListStyle _sectionLook(
  BuildContext context,
  GlassListStyle? style, [
  GlassListLayout layout = GlassListLayout.insetGrouped,
]) {
  final colors = GlassTheme.colorsOf(context);
  final GlassResolvedColorScheme(:label, tertiaryLabel: tertiary) = colors;
  return GlassTheme.resolveStyle(
    context,
    style,
    GlassListStyle(
      backgroundColor: WidgetStatePropertyAll(
        switch (layout) {
          GlassListLayout.plain => _pageColor(
            context,
            GlassColors.systemBackground,
          ),
          GlassListLayout.sidebar => const Color(0x00000000),
          // On glass a list keeps the cells that show it.
          _ =>
            (GlassMaterialContextInternal.maybeGlassOf(context) == null
                    ? GlassPageBackground.maybeCellColorOf(context)
                    : null) ??
                GlassColors.secondarySystemGroupedBackground,
        },
      ),
      overlayColor: layout.isSidebar
          ? const WidgetStateMapper<Color?>({
              WidgetState.selected: GlassColors.quaternarySystemFill,
            })
          : const WidgetStatePropertyAll(GlassColors.systemGray4),
      separatorColor: const WidgetStatePropertyAll(
        GlassColors.separator,
      ),
      foregroundColor: WidgetStateMapper<Color?>({
        WidgetState.disabled: tertiary,
        WidgetState.any: label,
      }),
      secondaryColor: WidgetStateMapper<Color?>({
        WidgetState.disabled: colors.quaternaryLabel,
        WidgetState.any: colors.secondaryLabel,
      }),
      iconColor: WidgetStateMapper<Color?>({
        WidgetState.disabled: tertiary,
        // Resolved where an icon is drawn, so that the tint of a window that
        // dims builds the icons and not every row.
        WidgetState.any: GlassDynamicColorInternal.tintOfPlace(
          GlassTheme.primaryColorOf(context) ?? GlassColors.systemBlue,
        ),
      }),
      destructiveColor: GlassTheme.colorsOf(context).destructive,
      disclosureColor: WidgetStatePropertyAll(tertiary),
    ),
  );
}

/// The metrics of an inset grouped list on a 402 point screen (list
/// passport, simulator view tree and screenshots).
abstract final class _Metrics() {
  /// The corner radius of a section's card, fitted to its outline (0.3
  /// pt); its corners are continuous.
  static const double cornerRadius = 26;

  /// The corners of a row its context menu lifts, all four: the card's on the
  /// first and the last row of a card with corners, half of them on any other,
  /// however tall it is (measured on the iOS 27.3 simulator, inset grouped and
  /// plain tables). NEAR: a grouped table's are taken for a plain one's.
  static const double heldCornerRadius = 13;

  /// The alpha of the tint a row focused from the keyboard fills with,
  /// under the system's focus ring (list API passport, background
  /// configuration states).
  static const double focusFill = 0.12;

  /// The trailing inset of a row's control and of the disclosure chevron.
  static const double accessoryInset = 20;

  /// The trailing inset of a checkmark: 2.5 inside the [accessoryInset] up
  /// to the largest text size, on it at accessibility sizes.
  static const double checkmarkInset = 22.5;

  /// The trailing inset of an info button without a chevron after it.
  static const double infoInset = 19.17;

  /// The gap between a row's title and its detail, and between the text
  /// and the accessory.
  static const double gap = 8;

  /// The space between a row's text and the detail under it: 4 at the
  /// third accessibility text size, where a value row is 131 tall and its
  /// detail starts 67.5 down, under a title line 48 tall and 15.5 down.
  static const double stackedDetailGap = 4;

  /// The height of a single-line row at the default text size.
  static const double minRowHeight = 53;

  /// The least height of a row at [scale]: [atLarge] at the default
  /// text size, growing with the body line height, point for point, up to
  /// the XXXL size (lists passport: the body line height, capped at XXXL, plus
  /// 30; the measured 53 at the default size sets where it starts).
  static double minRowHeightFor(GlassTextScale scale, double atLarge) {
    const body = GlassTextRole.body;
    final line = math.min(
      body.lineHeightFor(scale.scaler),
      body.lineHeights[6],
    );
    return atLarge + line - body.lineHeights[3];
  }

  /// The space above and below a row's text.
  static const double rowPadding = 15.5;

  /// The least height of a section's header row (UIKit's
  /// `headerMode .firstItemInSection`, iOS 27.2 simulator).
  static const double headerRowHeight = 40.33;

  /// The space above and below a header row's title.
  static const double headerRowPadding = 10;

  /// The width of the leading slot, which centers a symbol 28 points from
  /// the card's edge.
  static const double leadingWidth = 24;

  /// The gap after the leading slot.
  static const double leadingGap = 16;

  /// The point size of a row's leading symbol at the default text size.
  static const double leadingIconSize = 22;

  /// The width of the leading slot where body text is [body] points: the
  /// text after it starts at 60, 62.33, 64.33 and 67.67 points from the
  /// card's edge from Large to the largest size before the accessibility
  /// ones (iOS 27.2 simulator).
  ///
  /// NEAR: the accessibility sizes keep the slot of the largest size before
  /// them, with every line of the text after it. In UIKit the text starts at
  /// the row's own inset there and the symbol stands on its first line, 16
  /// points before the words of that line; where its second line starts is
  /// not measured.
  static double leadingWidthAt(double body) =>
      _leadingWidths[_stepAt(body, _largestStandardStep)];

  static const List<double> _leadingWidths = [
    leadingWidth,
    26.33,
    28.33,
    31.67,
  ];

  /// The leading symbol's point size where body text is [body] points: it
  /// grows with the text, as a system symbol does, up to the largest size
  /// before the accessibility ones.
  static double leadingIconSizeAt(double body) =>
      leadingIconSize *
      (body.clamp(_fromLarge.first, _fromLarge[_largestStandardStep]) /
          _fromLarge.first);

  // Body text's sizes from the default setting, Large, up.
  static final List<double> _fromLarge = GlassTextRole.body.sizes.sublist(
    GlassTextRole.body.sizes.indexOf(GlassTextRole.body.size),
  );

  // The settings from Large to the largest before the accessibility ones.
  static const int _largestStandardStep = 3;

  // How many settings past Large body text of [body] points is, at most
  // [last]: the largest whose size it reaches within half a point.
  static int _stepAt(double body, int last) {
    var step = 0;
    while (step < last && body + 0.5 >= _fromLarge[step + 1]) {
      step++;
    }
    return step;
  }

  /// The thickness of a separator.
  static const double separatorThickness = 1;

  /// Where a row's text starts in editing, past its edit control, in every
  /// layout (list API passport, the three table styles).
  static const double editingInset = 60;

  /// The opacity of a lifted row's fill: UIKit's lifted fill reads
  /// (252,252,253) over systemGroupedBackground and white over a white row
  /// (list API passport, reorder drag).
  static const double liftedFill = 0.8;

  /// A stock card on glass: the glass under it 0.06 of full white darker
  /// in light and lighter in dark, opaque (iOS 27.2 draws the cell's white
  /// through a vibrant colour matrix over a sheet's glass).
  static const cardVibrancy = GlassVibrancy(light: -15.3, dark: 15.3);

  /// A row's press on a stock card on glass: iOS 27.2 draws the selected
  /// cell as the glass under it 0.12 darker in light and 0.11 lighter in
  /// dark, the card 0.06 either way, so over the card the press shifts it
  /// the rest of the way.
  static const pressVibrancy = GlassVibrancy(light: -15.3, dark: 12.75);

  /// UIKit's reorder control: 27 wide, the row's height, its end 20 from the
  /// card's edge in every layout, with a value ending 8 before it; its glyph
  /// three lines 1.33 thick, 4.67 apart.
  static const double gripWidth = 27;
  static const double gripEndInset = 20;
  static const double gripGap = 8;

  /// Where a row's edit control starts from the card's leading edge.
  static const double editMarkStart = 19.17;

  /// The box of a row's edit control, and the circle drawn in it.
  static const double editMarkBox = 25.67;
  static const double editMarkCircle = 22;

  /// The least start of a separator from the card's leading edge: a grouped
  /// or plain row's text starts 16 in and its separator 20.
  static const double separatorStart = 20;

  /// The space above a section header's label.
  static const double headerTop = 11.67;

  /// The space between a section header's label and its card.
  static const double headerBottom = 6;

  /// The space above a card without a header.
  static const double noHeaderTop = 17.67;

  /// The space between a card and its footer's label.
  static const double footerTop = 7.67;

  /// The space below a section footer's label.
  static const double footerBottom = 6.67;

  /// The space below a card without a footer.
  static const double noFooterBottom = 17.33;

  /// The size of the disclosure chevron's glyph box at the default text
  /// size.
  static const Size chevronSize = Size(10.33, 14);

  /// The box of a checkmark at the default text size.
  static const Size checkmarkSize = Size(19, 17.33);

  /// The chevron's and the checkmark's boxes at each text size from Large
  /// to the fifth accessibility size; below Large they keep Large's. The
  /// checkmark draws a scale smaller from the third accessibility size on
  /// (iOS 27.2 simulator).
  static const List<(Size, Size)> _marks = [
    (chevronSize, checkmarkSize),
    (Size(12, 16), Size(21.67, 19.67)),
    (Size(12.67, 17.67), Size(24, 21.33)),
    (Size(14, 19.67), Size(26.33, 24)),
    (Size(17.33, 23.67), Size(31.33, 28.67)),
    (Size(20.33, 28), Size(37.33, 34.33)),
    (Size(24.33, 33.67), Size(36, 32.67)),
    (Size(28.33, 39.67), Size(42.33, 38.67)),
    (Size(32, 44.67), Size(48, 43.33)),
  ];

  /// The chevron's and the checkmark's boxes where body text is [body]
  /// points: those of the largest text size at or under it.
  static ({Size chevron, Size checkmark}) marksAt(double body) {
    final marks = _marks[_stepAt(body, _marks.length - 1)];
    return (chevron: marks.$1, checkmark: marks.$2);
  }

  /// The diameter of an info button's circle.
  static const double infoSize = 25.67;

  /// How far each outline level moves a row's content in (UIKit's
  /// `indentationWidth`).
  static const double indentationWidth = 10;

  /// The content inset of an indented row, before its levels: UIKit drops
  /// the 20 point margin to 16 once a row is indented, so text stands at
  /// 36, 42 and 52 on a card at 16 for levels 0, 1 and 2.
  static const double indentedInset = 16;

  /// The side of an outline row's disclosure button.
  static const double outlineSize = 44;

  /// How far an outline row's disclosure button ends from the row's end.
  static const double outlineEndInset = 5;

  /// The text role of a row's title and detail.
  static const body = GlassTextRole.body;

  /// The text role of the line under a row's title.
  static const subtitle = GlassTextRole.subheadline;

  /// The text role of a section's header and of a header row's title.
  static const header = GlassTextRole.headline;

  /// The text role of a section's footer.
  static const footer = GlassTextRole.footnote;
}
