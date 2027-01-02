part of 'package:apple_liquid_glass/src/widgets/navigation/tab_scaffold.dart';

/// The tab sidebar of a [GlassTabScaffold] as a block of its own, for an
/// app that lays out its own shell: its button at the top, then a row per
/// destination, the selected one a tint pill with its content in the color
/// that reads on it ([GlassThemeData.primaryContrastingColor]).
///
/// UIKit: the sidebar of `UITabBarController` with the `sidebarAdaptable`
/// mode. SwiftUI: `TabView` with `.sidebarAdaptable`. Flutter: an extended
/// `NavigationRail`.
///
/// ```dart
/// GlassTabSidebar(
///   destinations: const [
///     GlassTabDestination(
///       icon: Icon(CupertinoIcons.house),
///       label: Text('Home'),
///     ),
///     GlassTabDestination(
///       icon: Icon(CupertinoIcons.person),
///       label: Text('Profile'),
///       atSidebarEnd: true,
///     ),
///   ],
///   selectedIndex: tab,
///   onDestinationSelected: (index) => setState(() => tab = index),
/// )
/// ```
///
/// The sidebar lays its rows out for the width it is given and fills the
/// height. As wide as [railWidth] or narrower it is a rail: the button and
/// each row's pill are circles around their glyphs, and the titles are
/// gone. From [minWidth] it is the sidebar, and between the two the
/// titles open, so a shell that springs the width between them folds the
/// sidebar into its rail as [GlassTabScaffold] does; the scaffold's
/// [GlassColumnDivider] is the edge a hand drags. The rows start below the
/// safe area, a rail's below the window buttons on its side too
/// ([GlassWindowControls]), and scroll where the sidebar is too short for
/// them.
///
/// [header] stands above the rows and [footer] at the bottom, under the
/// destinations with [GlassTabDestination.atSidebarEnd]; both are as wide
/// as the rows, and fade and fold away toward the rail. [topBackground]
/// fills the band above the rows, where the sidebar's button stands. The
/// [action] is a row after the tabs, or before them with
/// [GlassTabBarAction.atSidebarStart], its
/// [GlassTabBarAction.semanticLabel] for a title, on a pill of its tint where
/// it is [GlassTabBarAction.prominent]. With [quietSelection],
/// the selected row is a gray pill with its content in its own colors, as
/// UIKit draws it while the tab shows its list beside its pages.
///
/// The rows are [GlassTabSidebarRow]s unless [rowBuilder] draws them an
/// app's own way: the sidebar keeps laying them out, folding them into the
/// rail and taking their input, and the builder draws what stands in each.
///
/// Tabs of a [GlassTabGroup] ([GlassTabDestination.group]) stand under a header
/// of their own, below the tabs without a group and the [action]. A tap on the
/// header hides its rows or shows them again: it asks for it by
/// [onCollapsedGroupsChanged], and the rows slide under the header or out from
/// under it as [collapsedGroups] changes. A tab whose row is hidden stays
/// selected.
///
/// A row of a tab with [GlassTabDestination.menuChildren], or a header of a
/// group with [GlassTabGroup.menuChildren], opens them as a context menu: a
/// hold lifts the row out of the sidebar over the dimmed app.
///
/// The sidebar stands on its [panel], which fills its box: glass by
/// default, an opaque fill with a hairline on its trailing side
/// ([GlassTabSidebarPanel.flush]), or glass with rounded corners that a
/// shell stands away from the window's edges
/// ([GlassTabSidebarPanel.floating]). Without one the rows stand on what
/// the shell draws under them.
///
/// The tabs' rows are one Tab stop, entered at the selected row; the up and
/// down arrows move the focus to the row above or below and select its tab,
/// skipping disabled ones, Home and End to the first and the last, and the
/// focused row scrolls into view. On a group's header they select nothing:
/// Space and Enter hide or show its rows, as the arrows across do, the one
/// toward the end showing them. Shift+F10 and the context menu key open the
/// menu of the focused row. Accessibility reads each row as a button of one
/// choice, a header as one that expands, and the items of a menu as actions of
/// its row. The [action] and the button at the top are stops of their own.
/// UIKit's sidebar under a keyboard is not measured, nor is its selected row on
/// a light tint, which takes the prominent glass button's rule for white or
/// black content.
///
/// Fidelity. Measured on the iOS 27.2 simulator: where a group stands (tab
/// sidebar passport), and how the rows of a list's outline come and go (lists
/// passport, "Accessory glyphs, outline rows and expand animation"), on whose
/// spring a group's rows do; that a row lifts as a pill with its menu under it
/// (tab sidebar passport). NEAR: that UIKit's sidebar moves a group's rows so,
/// and the ground of a lifted row, a list's.
///
/// See also:
///
///  * [GlassTabScaffold], which holds one beside its tabs.
///  * [GlassTabBar], the same destinations in a bar, which leaves out those
///    with [GlassTabDestination.sidebarOnly].
///  * [GlassTabSidebarStyle], its look.
///  * [GlassColumnDivider], the edge a hand drags.
///  * [GlassContextMenu], the menu a row opens.
class const GlassTabSidebar({
  /// The tabs, each a row.
  required final List<GlassTabDestination> destinations,

  /// The position of the selected tab in [destinations], or null for none.
  required final int? selectedIndex,

  /// Called with the position of the tab a row selects, the selected one
  /// too; null disables the rows.
  required final ValueChanged<int>? onDestinationSelected,

  /// Whether the selected row is a gray pill with its content in its own
  /// colors rather than a tint pill with content that reads on the tint.
  final bool quietSelection = false,

  /// The look of the rows, over the theme's [GlassTabSidebarStyle] and the
  /// defaults; the sidebar lays its rows out by its row height and padding.
  final GlassTabSidebarStyle? style,

  /// Builds each row, the action's too, in place of a [GlassTabSidebarRow];
  /// null for that row.
  ///
  /// A row is as tall as the builder makes it and as wide as the sidebar
  /// within its insets, a circle's width on the rail. The sidebar makes it
  /// one button: a tap or the keys select its tab, and accessibility reads
  /// it as the tab. The builder draws the selection, the press, hover and
  /// focus of [GlassTabSidebarRowDetails.statesListenable], and the fold of
  /// [GlassTabSidebarRowDetails.open]; what it draws is read too unless it
  /// is excluded from semantics, as [GlassTabSidebarRow] excludes the title
  /// the tab is read by. A control of this package inside a row takes its
  /// own touches and leaves the tab unselected, as a button in a UIKit cell
  /// does; a Flutter gesture detector sees a touch as the row does.
  final GlassTabSidebarRowBuilder? rowBuilder,

  /// The ids of the groups that hide their rows ([GlassTabGroup.id]).
  ///
  /// A group that is not [GlassTabGroup.collapsible] shows them all the same.
  /// The rows of a group that comes to be here, or no longer is, move on a
  /// spring, or stand at once inside `withoutAnimation`.
  final Set<String> collapsedGroups = const {},

  /// Called with the groups that hide their rows as a header asks for its own
  /// to hide or to show; null disables the headers.
  final ValueChanged<Set<String>>? onCollapsedGroupsChanged,

  /// What stands above the rows, such as the app's name, or null.
  final Widget? header,

  /// What stands at the bottom, such as the account, or null.
  final Widget? footer,

  /// What fills the band at the top, above the rows, under the window buttons
  /// and the sidebar's button, such as an app's area that drags its window, or
  /// null.
  ///
  /// The band takes every hit its button and this leave, as a bar does: a row
  /// scrolled under it is not pressed there, nor is what lies under the
  /// sidebar.
  final Widget? topBackground,

  /// The action of a row of its own, or null.
  final GlassTabBarAction? action,

  /// Called when the sidebar's button at the top is pressed, which hides
  /// the sidebar or folds it into the rail; null leaves the button out.
  final VoidCallback? onToggle,

  /// The icon of the sidebar's button, or null for the system's sidebar symbol.
  ///
  /// It gets the button's color and size from the [IconTheme] around it.
  final Widget? toggleIcon,

  /// What accessibility reads for the sidebar's button; null reads Show
  /// Sidebar on the rail and Hide Sidebar elsewhere.
  final String? toggleSemanticLabel,

  /// The focus node of the sidebar's button, or null for its own.
  final FocusNode? toggleFocusNode,

  /// The width at which, and below which, the sidebar is a rail.
  final double railWidth = GlassTabLayout.defaultRailWidth,

  /// The width from which the sidebar shows its titles, or null for the
  /// narrowest of [GlassTabLayout.defaultSidebarWidth].
  final double? minWidth,

  /// What the sidebar stands on, filling its box, or null for nothing: a
  /// floating panel's corners are concentric with the window's
  /// ([GlassEnvironment.windowCornerRadius]) at
  /// [GlassTabLayout.defaultSidebarMargin] from its edges, where they are
  /// known.
  ///
  /// [GlassTabSidebarStyle.backgroundColor] fills a flush panel, the system
  /// background by default, and tints a glass one.
  final GlassTabSidebarPanel? panel = GlassTabSidebarPanel.glass,

  /// Whether the sidebar stands beside the content, as a `GlassTabScaffold`'s
  /// does in a wide window, rather than over it: its button at the top then
  /// stands 10 points from its trailing side instead of 16.
  final bool besideContent = false,
  super.key,
}) extends StatefulWidget {
  /// Creates a sidebar of [destinations].
  this;

  /// A style from plain values; a null value leaves the field to the theme,
  /// then the default.
  static GlassTabSidebarStyle styleFrom({
    Color? backgroundColor,
    Color? separatorColor,
    Color? indicatorColor,
    Color? quietIndicatorColor,
    Color? foregroundColor,
    Color? selectedForegroundColor,
    Color? iconColor,
    Color? selectedIconColor,
    Color? overlayColor,
    TextStyle? textStyle,
    TextStyle? selectedTextStyle,
    double? iconSize,
    TextStyle? groupTextStyle,
    double? rowHeight,
    double? groupSpacing,
    EdgeInsetsGeometry? padding,
  }) {
    WidgetStateProperty<T?>? selectable<T>(T? any, T? selected) =>
        any == null && selected == null
        ? null
        : WidgetStateMapper<T?>({
            WidgetState.selected: selected,
            WidgetState.any: any,
          });
    return GlassTabSidebarStyle(
      backgroundColor: backgroundColor,
      separatorColor: separatorColor,
      indicatorColor: indicatorColor,
      quietIndicatorColor: quietIndicatorColor,
      foregroundColor: selectable(foregroundColor, selectedForegroundColor),
      iconColor: selectable(iconColor, selectedIconColor),
      overlayColor: overlayColor == null
          ? null
          : WidgetStateMapper<Color?>({WidgetState.pressed: overlayColor}),
      textStyle: selectable(textStyle, selectedTextStyle),
      iconSize: iconSize,
      groupTextStyle: groupTextStyle,
      rowHeight: rowHeight,
      groupSpacing: groupSpacing,
      padding: padding,
    );
  }

  // How far the rail's items drop below the window buttons on its side: the
  // rail is too narrow for its first item beside them, so it starts below
  // their row.
  static double _railDrop(BuildContext context) {
    final buttons = GlassEnvironment.of(context).windowControls;
    final reach = context.isRightToLeft ? buttons.right : buttons.left;
    if (reach == null) return 0;
    return math.max(
      0,
      buttons.lineIn(context) +
          GlassWindowControls.rowCenter -
          BarRoom.rowTopOf(context),
    );
  }

  static _ToggleSpot _toggleSpot(
    BuildContext context,
    _SideWidths widths, {
    required bool beside,
  }) => _ToggleSpot(
    widths: widths,
    top: BarRoom.rowTopOf(context),
    railDrop: _railDrop(context),
    beside: beside,
  );

  @override
  State<GlassTabSidebar> createState() => _GlassTabSidebarState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IterableProperty<GlassTabDestination>('destinations', destinations))
      ..add(IntProperty('selectedIndex', selectedIndex, defaultValue: null))
      ..add(
        ObjectFlagProperty<ValueChanged<int>>.has(
          'onDestinationSelected',
          onDestinationSelected,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'quietSelection',
          quietSelection,
          defaultValue: false,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassTabSidebarStyle>(
          'style',
          style,
          defaultValue: null,
        ),
      )
      ..add(
        ObjectFlagProperty<GlassTabSidebarRowBuilder>.has(
          'rowBuilder',
          rowBuilder,
        ),
      )
      ..add(
        IterableProperty<String>(
          'collapsedGroups',
          collapsedGroups,
          defaultValue: const <String>{},
        ),
      )
      ..add(
        ObjectFlagProperty<ValueChanged<Set<String>>>.has(
          'onCollapsedGroupsChanged',
          onCollapsedGroupsChanged,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassTabBarAction>(
          'action',
          action,
          defaultValue: null,
        ),
      )
      ..add(ObjectFlagProperty<VoidCallback>.has('onToggle', onToggle))
      ..add(
        StringProperty(
          'toggleSemanticLabel',
          toggleSemanticLabel,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<FocusNode>(
          'toggleFocusNode',
          toggleFocusNode,
          defaultValue: null,
        ),
      )
      ..add(
        DoubleProperty(
          'railWidth',
          railWidth,
          defaultValue: GlassTabLayout.defaultRailWidth,
        ),
      )
      ..add(DoubleProperty('minWidth', minWidth, defaultValue: null))
      ..add(
        EnumProperty<GlassTabSidebarPanel>(
          'panel',
          panel,
          defaultValue: GlassTabSidebarPanel.glass,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'besideContent',
          besideContent,
          defaultValue: false,
        ),
      );
  }
}

// What tells a row of the sidebar apart: its tab's id, or its position where it
// has none, or the id of the group it [heads].
typedef _RowId = ({bool heads, Object id});

// A row of the sidebar that a hand or a key reaches.
sealed class const _SideRow() {
  this;

  _RowId get id;

  List<GlassMenuEntry> get menuChildren;

  /// Whether a tap and the keys do something on it.
  bool get acts => true;
}

class const _TabRow(
  final int index,
  final GlassTabDestination destination,
) extends _SideRow {
  @override
  _RowId get id => (heads: false, id: destination.id ?? index);

  @override
  List<GlassMenuEntry> get menuChildren => destination.menuChildren;
}

class const _HeaderRow(
  final GlassTabGroup group, {
  required final bool collapsed,

  /// Whether rows stand above it.
  required final bool under,
}) extends _SideRow {
  @override
  _RowId get id => (heads: true, id: group.id);

  @override
  List<GlassMenuEntry> get menuChildren => group.menuChildren;

  @override
  bool get acts => group.collapsible;
}

// The rows of one end of the sidebar: those without a group, then each group's
// header with its own, in the order of the groups' first tabs.
class const _SideRows(final List<_TabRow> alone, final List<_SideRow> grouped) {
  static (_SideRows leads, _SideRows ends) of(
    List<GlassTabDestination> destinations,
    Set<String> collapsed, {
    required bool Function({required bool atEnd}) under,
  }) {
    final groups = <String, List<_TabRow>>{};
    final alone = <_TabRow>[];
    for (final (index, destination) in destinations.indexed) {
      final row = _TabRow(index, destination);
      final group = destination.group;
      (group == null ? alone : groups[group.id] ??= []).add(row);
    }
    _SideRows side({required bool atEnd}) {
      final first = [
        for (final row in alone)
          if (row.destination.atSidebarEnd == atEnd) row,
      ];
      final grouped = <_SideRow>[];
      for (final rows in groups.values) {
        final GlassTabDestination(:atSidebarEnd, :group!) =
            rows.first.destination;
        if (atSidebarEnd != atEnd) continue;
        final hides = group.collapsible && collapsed.contains(group.id);
        grouped
          ..add(
            _HeaderRow(
              group,
              collapsed: hides,
              under:
                  first.isNotEmpty || grouped.isNotEmpty || under(atEnd: atEnd),
            ),
          )
          ..addAll(hides ? const [] : rows);
      }
      return _SideRows(first, grouped);
    }

    return (side(atEnd: false), side(atEnd: true));
  }

  List<_SideRow> get all => [...alone, ...grouped];
}

class _GlassTabSidebarState() extends State<GlassTabSidebar> {
  final _order = OrderedTraversalPolicy();
  // What stands on the panel, whatever the panel is.
  final _content = GlobalKey();
  // The rows that have had a menu, which keep it, and with it the state of what
  // it is around.
  final _menus = <_RowId>{};
  final _slots = <Object, GlobalKey>{};
  // The rows that come and go under the headers. They stand on the glass of the
  // sidebar, with no ground of their own.
  late final _groups = LayoutMotion(
    planner: ListRowPlanner(levelOf: _levelOf, isSeeThrough: () => true),
    clock: MotionClockScope.of(context),
  );
  // The action row's states where the action brings no controller.
  WidgetStatesController? _ownActionStates;

  @override
  void didUpdateWidget(GlassTabSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _menus.retainAll({
      for (final (index, tab) in widget.destinations.indexed) ...{
        _TabRow(index, tab).id,
        if (tab.group case final group?) (heads: true, id: group.id),
      },
    });
    if (setEquals(oldWidget.collapsedGroups, widget.collapsedGroups)) return;
    if (MotionTransaction.layoutAnimation == null) {
      withSpring(ListRowPlannerInternal.listSpring, () {});
    }
  }

  // A group's header is above its rows in the outline the planner reads, and
  // the other rows are no part of it.
  int? _levelOf(Object key) {
    if (key is! ValueKey<_RowId>) return null;
    final (:heads, :id) = key.value;
    if (heads) return -1;
    for (final (index, tab) in widget.destinations.indexed) {
      if ((tab.id ?? index) == id) return tab.group == null ? null : 0;
    }
    return null;
  }

  @override
  void dispose() {
    _ownActionStates?.dispose();
    super.dispose();
  }

  Widget _withMenu(_SideRow row, Widget child) {
    if (row.menuChildren.isNotEmpty) _menus.add(row.id);
    return _menus.contains(row.id)
        ? _SideRowMenu(entries: row.menuChildren, row: child)
        : child;
  }

  GlassTabSidebarEntry<_RowId> _entry(_SideRow row) {
    switch (row) {
      case _TabRow(:final id, :final index, :final destination):
        final onSelected = widget.onDestinationSelected;
        return GlassTabSidebarEntry.tab(
          id: id,
          semanticLabel: destination.reading,
          semanticValue: destination.valueAt(context),
          isSelected: index == widget.selectedIndex,
          onPressed: onSelected == null || !destination.enabled
              ? null
              : () => onSelected(index),
        );
      case _HeaderRow(:final id, :final group, :final collapsed):
        final onChanged = widget.onCollapsedGroupsChanged;
        return GlassTabSidebarEntry.header(
          id: id,
          semanticLabel: group.reading,
          expanded: !collapsed,
          onExpandedChanged: onChanged == null
              ? null
              : (expanded) => onChanged(
                  expanded
                      ? widget.collapsedGroups.difference({group.id})
                      : {...widget.collapsedGroups, group.id},
                ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = _sidebarLook(context, widget.style);
    final destinations = widget.destinations;
    assert(
      debugCheckDistinct(
        [for (final tab in destinations) ?tab.id],
        owner: 'GlassTabSidebar',
        whose: 'destinations',
        called: 'id',
        because: 'A row is known by the id of its tab as it moves.',
      ),
      'the ids of the destinations differ',
    );
    final (leads, ends) = _SideRows.of(
      destinations,
      widget.collapsedGroups,
      under: ({required atEnd}) =>
          !atEnd && (widget.action != null || widget.header != null),
    );
    final rows = RawGlassTabSidebar<_RowId>(
      key: _content,
      railWidth: widget.railWidth,
      minWidth: widget.minWidth ?? GlassTabLayout.defaultSidebarWidth.min,
      entries: [
        for (final row in leads.all.followedBy(ends.all))
          if (row.acts) _entry(row),
      ],
      builder: (context, details) =>
          _build(context, details, look, leads, ends),
    );
    final panel = widget.panel;
    if (panel == null) return rows;
    final fill = look.backgroundColor;
    if (panel == GlassTabSidebarPanel.flush) {
      return CustomPaint(
        painter: _FlushPanel.of(
          context,
          look,
          fill: GlassTheme.colorsOf(context).background,
        ),
        child: rows,
      );
    }
    return GlassSurface(
      role: GlassRole.bar,
      shape: LiquidRoundedSuperellipse(
        radius: panel == GlassTabSidebarPanel.floating
            ? _floatingRadius(context, GlassTabLayout.defaultSidebarMargin)
            : 0,
      ),
      glass: Glass.regular(
        tint: fill == null ? null : GlassDynamicColor.resolve(fill, context),
      ),
      child: rows,
    );
  }

  Widget _build(
    BuildContext context,
    GlassTabSidebarDetails<_RowId> details,
    GlassTabSidebarStyle look,
    _SideRows leads,
    _SideRows ends,
  ) {
    final padding = MediaQuery.paddingOf(context);
    final tint = GlassTheme.tintOf(context);
    final room = look.roomIn(Directionality.of(context));
    final widths = _SideWidths(
      rail: widget.railWidth,
      minimum: widget.minWidth ?? GlassTabLayout.defaultSidebarWidth.min,
    );
    final GlassTabSidebarDetails(:constraints, :open) = details;
    final width = constraints.maxWidth;
    final railInset = widths.railInset(look.height);
    final toggle = GlassTabSidebar._toggleSpot(
      context,
      widths,
      beside: widget.besideContent,
    );
    final top = toggle.topAt(open);
    final start = _lerp(railInset, room.start, open);
    final end = _lerp(railInset, room.end, open);
    final openWidth = widths.narrowestRow(room);
    final rowBuilder = widget.rowBuilder ?? _defaultRow;
    Widget keyed(_SideRow row, Widget shown) => details.row(
      row.id,
      excludeChildSemantics: false,
      child: _withMenu(row, shown),
    );
    Widget tab(_TabRow row) => keyed(
      row,
      rowBuilder(
        context,
        GlassTabSidebarRowDetails(
          destination: row.destination,
          index: row.index,
          isSelected: row.index == widget.selectedIndex,
          quietSelection: widget.quietSelection,
          statesListenable: details.states(row.id),
          open: open,
          openWidth: openWidth,
          style: look,
        ),
      ),
    );
    Widget heading(_HeaderRow row, num order) {
      final _HeaderRow(:id, :group, :collapsed, :under) = row;
      final header = rowBuilder(
        context,
        GlassTabSidebarRowDetails(
          destination: GlassTabDestination(
            icon: const SizedBox.shrink(),
            label: group.label,
            semanticLabel: group.semanticLabel,
          ),
          index: null,
          group: group,
          isCollapsed: collapsed,
          isSelected: false,
          quietSelection: widget.quietSelection,
          statesListenable: details.states(id),
          open: open,
          openWidth: openWidth,
          style: look,
        ),
      );
      return Padding(
        padding: EdgeInsets.only(top: under ? look.spacing : 0),
        child: row.acts
            ? keyed(row, header)
            : _tabbed(
                order,
                _withMenu(
                  row,
                  Semantics(
                    // One node with its menu.
                    container: row.menuChildren.isEmpty,
                    header: true,
                    label: group.reading,
                    child: header,
                  ),
                ),
              ),
      );
    }

    Widget built(_SideRow row, int index) => KeyedSubtree(
      key: ValueKey(row.id),
      child: switch (row) {
        _TabRow() => tab(row),
        _HeaderRow() => heading(row, index),
      },
    );

    // Its key keeps its state as the first group comes and the last one goes.
    Widget stop(Object name, num order, Widget child) => KeyedSubtree(
      key: _slots.putIfAbsent(name, GlobalKey.new),
      child: _tabbed(order, child),
    );

    Widget slot(Widget child) => _SideSlot(
      open: open,
      width: math.max(width - start - end, openWidth),
      child: child,
    );
    final action = widget.action;
    final actionStates = action == null
        ? null
        : action.statesController ??
              (_ownActionStates ??= WidgetStatesController());
    final first = action?.atSidebarStart ?? false;
    final actionRow = action == null
        ? null
        : stop(
            #action,
            first ? -1 : leads.alone.length - 0.5,
            action.asSource(
              RawGlassButton(
                onPressed: action.onPressed,
                semanticLabel: action.semanticLabel,
                statesController: actionStates,
                focusNode: action.focusNode,
                builder: (context, details) => details.label,
                child: rowBuilder(
                  context,
                  GlassTabSidebarRowDetails(
                    destination: GlassTabDestination(
                      icon: action.icon,
                      label: Text(action.semanticLabel),
                      enabled: action.onPressed != null,
                    ),
                    index: null,
                    action: action,
                    isSelected: false,
                    quietSelection: widget.quietSelection,
                    statesListenable: actionStates!,
                    open: open,
                    openWidth: openWidth,
                    style: look,
                  ),
                ),
              ),
            ),
          );
    final header = widget.header;
    final footer = widget.footer;
    final rowsTop = top + room.top;
    final rowsBottom = padding.bottom + room.bottom;
    final onToggle = widget.onToggle;
    final strings = GlassLocalizations.of(context);
    final leading = [
      if (header != null) stop(#header, -2, slot(header)),
      if (first) ?actionRow,
      for (final (i, row) in leads.alone.indexed) built(row, i),
      if (!first) ?actionRow,
      for (final (i, row) in leads.grouped.indexed)
        built(row, leads.alone.length + i),
    ];
    final ending = [
      for (final (i, row) in ends.all.indexed) built(row, leads.all.length + i),
      if (footer != null)
        stop(#footer, leads.all.length + ends.all.length, slot(footer)),
    ];
    // The end group stands at the bottom of a sidebar tall enough for both
    // groups.
    Widget stood(List<Widget> parts) => Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final part in [
          parts.sublist(0, leading.length),
          parts.sublist(leading.length),
        ])
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: part,
          ),
      ],
    );
    final parts = [...leading, ...ending];
    final list = details.rows(
      child: CustomScrollView(
        primary: false,
        // The rows are one box, built whole whatever the extent; past it
        // a row has no node, and a screen reader would not find its tab.
        scrollCacheExtent: const ScrollCacheExtent.pixels(100000),
        slivers: [
          SliverPadding(
            padding: EdgeInsetsDirectional.fromSTEB(
              start,
              rowsTop,
              end,
              rowsBottom,
            ),
            // The column is at least as tall as the room between the
            // paddings, and asks its rows for no intrinsic height.
            sliver: SliverToBoxAdapter(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight.isFinite
                      ? math.max(
                          0,
                          constraints.maxHeight - rowsTop - rowsBottom,
                        )
                      : 0,
                ),
                child: leads.grouped.isEmpty && ends.grouped.isEmpty
                    ? stood(parts)
                    // Scrolled to its end, it goes along with the end as
                    // rows come and go.
                    : MotionSize(
                        animation: ListRowPlannerInternal.listSpring,
                        clipBehavior: Clip.none,
                        child: MotionLayout(
                          motion: _groups,
                          layoutBuilder: (_, parts) => stood(parts),
                          children: parts,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
    // One node, and one group for Tab, in which the toggle comes before the
    // rows it stands above, on either side.
    final sides = Stack(
      children: [
        Semantics(
          container: true,
          explicitChildNodes: true,
          sortKey: const OrdinalSortKey(1),
          child: _tabbed(1, list),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: rowsTop,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const AbsorbPointer(child: SizedBox.expand()),
              ?widget.topBackground,
            ],
          ),
        ),
        if (onToggle != null)
          PositionedDirectional(
            top: top,
            end: toggle.endAt(open),
            child: Semantics(
              container: true,
              sortKey: const OrdinalSortKey(0),
              child: _tabbed(
                0,
                _circle(
                  onPressed: onToggle,
                  semanticLabel:
                      widget.toggleSemanticLabel ??
                      (open == 0
                          ? strings.showSidebarLabel
                          : strings.hideSidebarLabel),
                  focusNode: widget.toggleFocusNode,
                  color: tint,
                  child: widget.toggleIcon ?? const GlassSidebarGlyph(),
                ),
              ),
            ),
          ),
      ],
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: FocusTraversalGroup(
        policy: _order,
        child: sides,
      ),
    );
  }

  // [child] as one stop, or one group of them, at [order] of its group for
  // Tab. In the list the tabs' own orders are their places in it.
  static Widget _tabbed(num order, Widget child) => FocusTraversalOrder(
    order: NumericFocusOrder(order.toDouble()),
    child: FocusTraversalGroup(child: child),
  );
}

// A header or footer of the sidebar: laid out no narrower than [width] and
// cut to the side, it fades and folds away with the titles toward the
// rail, where it is gone.
class const _SideSlot({
  required final double open,
  required final double width,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ExcludeFocus(
    excluding: open == 0,
    child: Opacity(
      opacity: open,
      child: ClipRect(
        child: Align(
          alignment: AlignmentDirectional.topStart,
          heightFactor: open,
          child: OverflowBox(
            alignment: AlignmentDirectional.topStart,
            fit: OverflowBoxFit.deferToChild,
            minWidth: width,
            maxWidth: width,
            child: child,
          ),
        ),
      ),
    ),
  );
}

Widget _defaultRow(
  BuildContext context,
  GlassTabSidebarRowDetails details,
) => GlassTabSidebarRow(details: details);
