import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/direction.dart';
import 'package:apple_liquid_glass/src/foundation/misuse.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/raw/scoped_repaint_boundary.dart';
import 'package:apple_liquid_glass/src/raw/zone_slots.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// A row of a [RawGlassTabSidebar] as a finger, the keys and a screen reader
/// know it: a tab, the header of a group of tabs, or an action.
///
/// What it looks like is a widget of the app's, which
/// [GlassTabSidebarDetails.row] puts in its place by the same [id].
@immutable
final class const GlassTabSidebarEntry<T extends Object>._({
  /// What tells the row apart as the rows come, go and change places.
  required final T id,

  /// What a screen reader reads for the row. A row without one is a button
  /// with no name.
  final String? semanticLabel,

  /// What a screen reader reads after [semanticLabel], such as what a badge
  /// counts.
  final String? semanticValue,

  /// Whether the row is the tab that shows; null on a header and an action.
  final bool? isSelected,

  /// Whether the rows of the group show; null on a tab and an action.
  final bool? expanded,

  /// What a tap does on a tab and an action; null disables the row.
  final VoidCallback? onPressed,

  /// Called with whether a group should show its rows, as a tap or a key on
  /// its header asks for it; null disables the header.
  final ValueChanged<bool>? onExpandedChanged,
}) {
  /// The row of a tab: one choice of the tabs, which an arrow key that comes to
  /// it chooses too.
  const GlassTabSidebarEntry.tab({
    required T id,
    required String? semanticLabel,
    required VoidCallback? onPressed,
    bool isSelected = false,
    String? semanticValue,
  }) : this._(
         id: id,
         semanticLabel: semanticLabel,
         semanticValue: semanticValue,
         isSelected: isSelected,
         onPressed: onPressed,
       );

  /// The header of the tabs that follow it, which shows and hides them.
  ///
  /// The app leaves the entries of hidden tabs out. An arrow key across the
  /// rows opens and closes it, and the focus of a tab it hides comes to it.
  const GlassTabSidebarEntry.header({
    required T id,
    required String? semanticLabel,
    required bool expanded,
    required ValueChanged<bool>? onExpandedChanged,
    String? semanticValue,
  }) : this._(
         id: id,
         semanticLabel: semanticLabel,
         semanticValue: semanticValue,
         expanded: expanded,
         onExpandedChanged: onExpandedChanged,
       );

  /// A row that does something and is no tab: an arrow key comes to it and
  /// leaves it alone.
  const GlassTabSidebarEntry.action({
    required T id,
    required String? semanticLabel,
    required VoidCallback? onPressed,
    String? semanticValue,
  }) : this._(
         id: id,
         semanticLabel: semanticLabel,
         semanticValue: semanticValue,
         onPressed: onPressed,
       );

  bool get _enabled => onPressed != null || onExpandedChanged != null;
}

/// Builds a [RawGlassTabSidebar] from its [details].
typedef GlassTabSidebarBuilder<T extends Object> = Widget Function(
  BuildContext context,
  GlassTabSidebarDetails<T> details,
);

/// What a [RawGlassTabSidebar] gives its builder: how far it stands open, and
/// what makes rows of an app's widgets.
///
/// See also:
///
///  * [RawGlassTabSidebar.builder], which gets them.
final class const GlassTabSidebarDetails<T extends Object>._({
  required final _RawGlassTabSidebarState<T> _sidebar,

  /// The box the sidebar is laid out in.
  required final BoxConstraints constraints,

  /// How far the sidebar stands open: 0 on the rail, 1 from
  /// [RawGlassTabSidebar.minWidth] up, and between them while its width goes
  /// from one to the other.
  ///
  /// A row folds into its form on the rail by it, its title faded and its glyph
  /// in the middle, as `GlassTabSidebarRow` does.
  required final double open,
}) {
  /// Makes [child], in which the rows are laid out, take their input: a touch,
  /// a pointer, the keys and a screen reader find the rows in it.
  ///
  /// [child] lays them out as it likes, in a scroll view or without one, with
  /// anything between them. What lies over the rows, such as a button that
  /// stays at the top, goes over what this returns, in a [Stack]. Call it once
  /// for a sidebar.
  Widget rows({required Widget child}) =>
      _SidebarRows<T>(sidebar: _sidebar, child: child);

  /// Puts [child] in the place of the entry with [id], anywhere in the child of
  /// [rows].
  ///
  /// The row is as large as [child], and its zone goes with it: where it
  /// scrolls, and where it will stand while a [MotionLayout] around it slides
  /// it there. A context menu around [child] is the row's: the context menu key
  /// opens it, and a screen reader finds its items on the row.
  ///
  /// A screen reader reads [GlassTabSidebarEntry.semanticLabel] and nothing of
  /// [child]. Where [child] has a control of its own, set
  /// [excludeChildSemantics] to false, and leave its texts out with an
  /// [ExcludeSemantics] yourself.
  Widget row(
    T id, {
    required Widget child,
    bool excludeChildSemantics = true,
  }) => _sidebar._slots.slot(
    id,
    child: ExcludeSemantics(excluding: excludeChildSemantics, child: child),
  );

  /// What input does to the row with [id], as it changes: pressed, hovered and
  /// focused, and disabled where its entry has no callback.
  ///
  /// The sidebar does not build again as they change, so what follows them
  /// listens to them, as `GlassHighlightPaint` does. Which tab shows is not
  /// among them: the app that says so ([GlassTabSidebarEntry.isSelected])
  /// builds its rows by it.
  ValueListenable<Set<WidgetState>> states(T id) => _sidebar._zones.states(id);
}

/// A sidebar of tabs with the behavior of iOS's and no look of its own: rows
/// that are one choice, groups that open and close, and a width that folds it
/// into a rail. The [builder] draws it and lays it out.
///
/// UIKit: the sidebar of `UITabBarController`. SwiftUI: `TabView` with
/// `.sidebarAdaptable`. Flutter: `NavigationRail`, `NavigationDrawer`.
///
/// The sidebar takes the input of the rows its [entries] name and hands it to
/// them wherever the builder puts them:
///
///  * a tap chooses a tab, runs an action, or opens and closes a group. A
///    control of this package in a row takes its own touches;
///  * the rows are one Tab stop, entered at the tab that shows. The up and down
///    arrows go to the row above and below, Home and End to the first and the
///    last, past the disabled ones, and a tab they come to is chosen. On a
///    header the arrow toward the end opens the group, and the other one closes
///    it. The row with the focus scrolls into view in the scroll view around
///    it;
///  * a screen reader reads each row as a button of one choice, a header as one
///    that expands;
///  * a scroll of the rows stays in the sidebar: it minimizes no bar of the
///    page.
///
/// It fills the box it is given, and tells the builder how far its width stands
/// from the rail's to the sidebar's ([GlassTabSidebarDetails.open]). What
/// springs that width is the shell around it, such as a [MotionTransition] or
/// the `chromeBuilder` of a `GlassTabScaffold`.
///
/// ```dart
/// RawGlassTabSidebar<String>(
///   railWidth: 72,
///   minWidth: 240,
///   entries: [
///     for (final album in albums)
///       GlassTabSidebarEntry.tab(
///         id: album.id,
///         semanticLabel: album.name,
///         isSelected: album.id == shown,
///         onPressed: () => setState(() => shown = album.id),
///       ),
///     GlassTabSidebarEntry.action(
///       id: 'new',
///       semanticLabel: 'New album',
///       onPressed: add,
///     ),
///   ],
///   builder: (context, details) => details.rows(
///     child: ListView(
///       padding: const EdgeInsets.all(12),
///       children: [
///         for (final album in albums)
///           details.row(
///             album.id,
///             child: AlbumRow(
///               album,
///               selected: album.id == shown,
///               open: details.open,
///               states: details.states(album.id),
///             ),
///           ),
///         details.row('new', child: const NewAlbumRow()),
///       ],
///     ),
///   ),
/// )
/// ```
///
/// A row that is not laid out, as one a `ListView` has not built, is not found
/// by the keys: give a long list that scrolls room to build its rows
/// (`scrollCacheExtent`).
///
/// See also:
///
///  * `GlassTabSidebar`, the iOS sidebar built on it, with its glass and its
///    button.
///  * `GlassTabSidebarRow`, which draws a tab as that one does, in an app's
///    sidebar too.
///  * `RawGlassTabBar`, the same for a bar.
class const RawGlassTabSidebar<T extends Object>({
  /// The rows a hand, a key or a screen reader reaches, in the order the arrow
  /// keys go through them.
  required final List<GlassTabSidebarEntry<T>> entries,

  /// Builds the sidebar: its look, and the rows in it.
  required final GlassTabSidebarBuilder<T> builder,

  /// The width at which, and below which, the sidebar is a rail.
  required final double railWidth,

  /// The width from which the sidebar stands open.
  required final double minWidth,

  /// A focus node that hands the focus to the row Tab enters at, or null for
  /// none.
  final FocusNode? focusNode,
  super.key,
}) extends StatefulWidget {
  /// Creates a sidebar of [entries].
  this;

  @override
  State<RawGlassTabSidebar<T>> createState() => _RawGlassTabSidebarState<T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        IterableProperty<Object>('entries', [for (final e in entries) e.id]),
      )
      ..add(DoubleProperty('railWidth', railWidth))
      ..add(DoubleProperty('minWidth', minWidth))
      ..add(
        DiagnosticsProperty<FocusNode>(
          'focusNode',
          focusNode,
          defaultValue: null,
        ),
      );
  }
}

class _RawGlassTabSidebarState<T extends Object>()
    extends State<RawGlassTabSidebar<T>> {
  final _zones = InputZonesController<T>();
  final _slots = ZoneSlots<T>();
  final _presses = <T, List<Interaction>>{};

  @override
  void didUpdateWidget(RawGlassTabSidebar<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ids = {for (final entry in widget.entries) entry.id};
    _presses.removeWhere((id, _) => !ids.contains(id));
    _slots.keep(ids);
    if (_zones.focusedZone case final focused? when !ids.contains(focused)) {
      if (_headerOf(focused, oldWidget.entries) case final header?) {
        _zones.requestFocus(header);
      }
    }
  }

  // The header that [id] stood under in [before], where it has closed since.
  T? _headerOf(T id, List<GlassTabSidebarEntry<T>> before) {
    T? header;
    for (final entry in before) {
      if (entry.id == id) break;
      if (entry.expanded != null) header = entry.id;
    }
    return header != null && _entryOf(header)?.expanded == false
        ? header
        : null;
  }

  GlassTabSidebarEntry<T>? _entryOf(T id) {
    for (final entry in widget.entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  @override
  void dispose() {
    _zones.dispose();
    _slots.dispose();
    super.dispose();
  }

  void _press(T id) {
    final entry = _entryOf(id);
    if (entry?.expanded case final expanded?) {
      tellApp(() => entry!.onExpandedChanged?.call(!expanded));
    } else {
      tellApp(() => entry?.onPressed?.call());
    }
  }

  // The arrows across the rows open and close the group of a header.
  bool _across(T id, TraversalDirection direction) {
    final expanded = _entryOf(id)?.expanded;
    final opens = switch (direction) {
      TraversalDirection.left => context.isRightToLeft,
      TraversalDirection.right => !context.isRightToLeft,
      _ => null,
    };
    if (expanded == null || opens == null) return false;
    if (expanded != opens) _press(id);
    return true;
  }

  InputZone<T> _zone(GlassTabSidebarEntry<T> entry) {
    final GlassTabSidebarEntry(:id, :isSelected, :expanded) = entry;
    final offers = _slots.offersOf(id);
    final onLongPress = offers?.onLongPress;
    final actions = offers?.actions ?? const {};
    return InputZone(
      id: id,
      interactions: [
        ..._presses[id] ??= [
          PressInteraction(
            role: InteractionRole.content,
            onTap: (_) => _press(id),
          ),
        ],
        if (onLongPress != null) offers!.menuKey,
      ],
      enabled: entry._enabled,
      activatesOnMove: isSelected != null,
      semantics: SemanticsProperties(
        label: entry.semanticLabel,
        value: entry.semanticValue,
        header: expanded == null ? null : true,
        button: true,
        selected: isSelected,
        inMutuallyExclusiveGroup: isSelected == null ? null : true,
        expanded: expanded,
        customSemanticsActions: actions.isEmpty ? null : actions,
        onLongPress: onLongPress,
        // Read where its row stands, among what stands between the rows.
        traversalChildIdentifier: _slots.identifierOf(id),
      ),
    );
  }

  double _openAt(double width) {
    final RawGlassTabSidebar(railWidth: rail, :minWidth) = widget;
    return minWidth <= rail
        ? (width > rail ? 1 : 0)
        : clampDouble((width - rail) / (minWidth - rail), 0, 1);
  }

  @override
  Widget build(BuildContext context) {
    assert(
      debugCheckDistinct(
        [for (final entry in widget.entries) entry.id],
        owner: 'RawGlassTabSidebar',
        whose: 'entries',
        called: 'id',
        because: 'A row is known by the id of its entry as it moves.',
      ),
      'the ids of the entries differ',
    );
    return ScopedRepaintBoundary(
      builder: (context, constraints) => widget.builder(
        context,
        GlassTabSidebarDetails._(
          sidebar: this,
          constraints: constraints,
          open: _openAt(constraints.maxWidth),
        ),
      ),
    );
  }
}

// What the rows of [sidebar] stand in, which has their zones.
class const _SidebarRows<T extends Object>({
  required final _RawGlassTabSidebarState<T> sidebar,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final entries = sidebar.widget.entries;
    return ListenableBuilder(
      listenable: sidebar._slots.offers,
      builder: (context, child) => InputZones<T>(
        zones: [for (final entry in entries) sidebar._zone(entry)],
        frameOf: sidebar._slots.frameOf,
        frames: sidebar._slots.moves,
        onReveal: sidebar._slots.reveal,
        controller: sidebar._zones,
        arrows: InputZoneArrows.vertical,
        stops: InputZoneStops.one,
        current: entries
            .where((entry) => entry.isSelected ?? false)
            .firstOrNull
            ?.id,
        focusNode: sidebar.widget.focusNode,
        activatesOnMove: true,
        onEdge: sidebar._across,
        excludeChildSemantics: false,
        child: child!,
      ),
      // The sidebar's scroll is not the content's: the bars' edges follow the
      // content alone.
      child: sidebar._slots.host(holdsScrolls: true, child: child),
    );
  }
}
