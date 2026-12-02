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
/// gone. From [minimumWidth] it is the sidebar, and between the two the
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
/// [GlassTabBarAction.semanticLabel] for a title. With [quietSelection],
/// the selected row is a gray pill with its content in its own colors, as
/// UIKit draws it while the tab shows its list beside its pages.
///
/// The rows are [GlassTabSidebarRow]s unless [rowBuilder] draws them an
/// app's own way: the sidebar keeps laying them out, folding them into the
/// rail and taking their input, and the builder draws what stands in each.
///
/// The sidebar stands on its [panel], which fills its box: glass by
/// default, an opaque fill with a hairline on its trailing side
/// ([GlassTabSidebarPanel.flush]), or glass with rounded corners that a
/// shell stands away from the window's edges
/// ([GlassTabSidebarPanel.floating]). Without one the rows stand on what
/// the shell draws under them, as the scaffold's stand on the glass that
/// morphs from its button.
///
/// The tabs' rows are one Tab stop, entered at the selected row; the up
/// and down arrows move the focus to the row above or below and select its
/// tab, skipping disabled ones, Home and End to the first and the last,
/// and the focused row scrolls into view. Accessibility reads each row as
/// a button of one choice. The [action] and the button at the top are
/// stops of their own. UIKit's sidebar under a keyboard is not measured,
/// nor is its selected row on a light tint, which takes the prominent glass
/// button's rule for white or black content.
class GlassTabSidebar extends StatefulWidget {
  /// Creates a sidebar of [destinations].
  const GlassTabSidebar({
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.quietSelection = false,
    this.style,
    this.rowBuilder,
    this.header,
    this.footer,
    this.topBackground,
    this.action,
    this.onToggle,
    this.toggleSemanticLabel,
    this.railWidth = GlassTabLayout.defaultRailWidth,
    this.minimumWidth,
    this.panel = GlassTabSidebarPanel.glass,
    super.key,
  });

  /// The tabs, each a row.
  final List<GlassTabDestination> destinations;

  /// The position of the selected tab in [destinations], or null for none.
  final int? selectedIndex;

  /// Called with the position of the tab a row selects, the selected one
  /// too; null disables the rows.
  final ValueChanged<int>? onDestinationSelected;

  /// Whether the selected row is a gray pill with its content in its own
  /// colors rather than a tint pill with content that reads on the tint.
  final bool quietSelection;

  /// The look of the rows, over the theme's [GlassTabSidebarStyle] and the
  /// defaults; the sidebar lays its rows out by its row height and padding.
  final GlassTabSidebarStyle? style;

  /// Builds each row, the action's too, in place of a [GlassTabSidebarRow];
  /// null for that row.
  ///
  /// A row is as tall as the builder makes it and as wide as the sidebar
  /// within its insets, a circle's width on the rail. The sidebar makes it
  /// one button: a tap or the keys select its tab, and accessibility reads
  /// it as the tab. The builder draws the selection, the press, hover and
  /// focus of [GlassTabSidebarRowDetails.states], and the fold of
  /// [GlassTabSidebarRowDetails.open]; what it draws is read too unless it
  /// is excluded from semantics, as [GlassTabSidebarRow] excludes the title
  /// the tab is read by. A control of this package inside a row takes its
  /// own touches and leaves the tab unselected, as a button in a UIKit cell
  /// does; a Flutter gesture detector sees a touch as the row does.
  final GlassTabSidebarRowBuilder? rowBuilder;

  /// What stands above the rows, such as the app's name, or null.
  final Widget? header;

  /// What stands at the bottom, such as the account, or null.
  final Widget? footer;

  /// What fills the band at the top, above the rows, under the window
  /// buttons and the sidebar's button, such as an app's area that drags
  /// its window, or null. The band takes every hit its button and this
  /// leave, as a bar does: a row scrolled under it is not pressed there,
  /// nor is what lies under the sidebar.
  final Widget? topBackground;

  /// The action of a row of its own, or null.
  final GlassTabBarAction? action;

  /// Called when the sidebar's button at the top is pressed, which hides
  /// the sidebar or folds it into the rail; null leaves the button out.
  final VoidCallback? onToggle;

  /// What accessibility reads for the sidebar's button; null reads Show
  /// Sidebar on the rail and Hide Sidebar elsewhere.
  final String? toggleSemanticLabel;

  /// The width at which, and below which, the sidebar is a rail.
  final double railWidth;

  /// The width from which the sidebar shows its titles, or null for the
  /// narrowest of [GlassTabLayout.defaultSidebarWidth].
  final double? minimumWidth;

  /// What the sidebar stands on, filling its box, or null for nothing: a
  /// floating panel's corners are concentric with the window's
  /// ([GlassEnvironment.windowCornerRadius]) at
  /// [GlassTabLayout.defaultSidebarMargin] from its edges, where they are
  /// known. [GlassTabSidebarStyle.backgroundColor] fills a
  /// flush panel, the system background by default, and tints a glass one.
  final GlassTabSidebarPanel? panel;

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
    double? rowHeight,
    EdgeInsetsDirectional? padding,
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
      rowHeight: rowHeight,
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
    final top = MediaQuery.paddingOf(context).top;
    return math.max(
      0,
      buttons.lineBelow(top) + GlassWindowControls.rowCenter - top,
    );
  }

  @override
  State<GlassTabSidebar> createState() => _GlassTabSidebarState();
}

class _GlassTabSidebarState extends State<GlassTabSidebar> {
  final _zones = InputZonesController<int>();
  final _scroll = ScrollController();
  final _layouts = ValueNotifier<int>(0);
  late final _frames = Listenable.merge([_scroll, _layouts]);
  final _host = GlobalKey(debugLabel: 'sidebar rows');
  final _rows = <int, GlobalKey>{};
  final _presses = <int, List<Interaction>>{};
  final _actionStates = WidgetStatesController();
  int? _revealed;
  double _rowRadius = _Regular.rowHeight / 2;

  @override
  void initState() {
    super.initState();
    _zones.addListener(_reveal);
  }

  // A row taken away keeps no key: its element is gone before its zone
  // last asks for its frame.
  @override
  void didUpdateWidget(GlassTabSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final count = widget.destinations.length;
    _rows.removeWhere((index, _) => index >= count);
    _presses.removeWhere((index, _) => index >= count);
  }

  @override
  void dispose() {
    _zones.dispose();
    _scroll.dispose();
    _layouts.dispose();
    _actionStates.dispose();
    super.dispose();
  }

  GlobalKey _rowKey(int index) => _rows.putIfAbsent(index, GlobalKey.new);

  // The rows' zones lie over the scroll view, not in it, so the focus does
  // not scroll a row into view by itself.
  void _reveal() {
    final zone = _zones.focusedZone;
    if (zone == _revealed) return;
    _revealed = zone;
    final row = zone == null ? null : _rows[zone]?.currentContext;
    if (row == null) return;
    for (final policy in const [
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    ]) {
      unawaited(Scrollable.ensureVisible(row, alignmentPolicy: policy));
    }
  }

  void _measured(double t, Size size) => _layouts.value++;

  InputZoneFrame? _frameOf(int index) {
    final host = _host.currentContext?.findRenderObject();
    final row = _rows[index]?.currentContext?.findRenderObject();
    if (host is! RenderBox ||
        row is! RenderBox ||
        !host.hasSize ||
        !row.hasSize ||
        !row.attached) {
      return null;
    }
    return InputZoneFrame(
      MatrixUtils.transformRect(
        row.getTransformTo(host),
        Offset.zero & row.size,
      ),
      borderRadius: BorderRadius.circular(_rowRadius),
    );
  }

  InputZone<int> _zone(int index) {
    final destination = widget.destinations[index];
    return InputZone<int>(
      id: index,
      interactions: _presses[index] ??= [
        PressInteraction(
          role: InteractionRole.content,
          onTap: (t) => widget.onDestinationSelected?.call(index),
        ),
      ],
      enabled: widget.onDestinationSelected != null && destination.enabled,
      semantics: SemanticsProperties(
        label: destination.semanticLabel ?? glassLabelTextOf(destination.label),
        button: true,
        selected: index == widget.selectedIndex,
        inMutuallyExclusiveGroup: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final look = _sidebarLook(context, widget.style);
    final rows = LayoutBuilder(
      builder: (context, constraints) => _build(context, constraints, look),
    );
    final panel = widget.panel;
    if (panel == null) return rows;
    final fill = look.backgroundColor;
    if (panel == GlassTabSidebarPanel.flush) {
      return CustomPaint(
        painter: _FlushPanel.of(
          context,
          look,
          fill: GlassColors.systemBackground,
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
    BoxConstraints constraints,
    GlassTabSidebarStyle look,
  ) {
    final media = MediaQuery.of(context);
    final tint = GlassTheme.tintOf(context);
    final room = look.room;
    _rowRadius = look.height / 2;
    final widths = _SideWidths(
      rail: widget.railWidth,
      minimum:
          widget.minimumWidth ?? GlassTabLayout.defaultSidebarWidth.minimum,
    );
    final width = constraints.maxWidth;
    final open = widths.openAt(width);
    final railInset = widths.railInset(look.height);
    final top =
        media.padding.top + GlassTabSidebar._railDrop(context) * (1 - open);
    final start = _lerp(railInset, room.start, open);
    final end = _lerp(railInset, room.end, open);
    final openWidth = widths.narrowestRow(room);
    final destinations = widget.destinations;
    final rowBuilder = widget.rowBuilder ?? _defaultRow;
    Widget tab(int index) => KeyedSubtree(
      key: _rowKey(index),
      child: rowBuilder(
        context,
        GlassTabSidebarRowDetails(
          destination: destinations[index],
          index: index,
          selected: index == widget.selectedIndex,
          quietSelection: widget.quietSelection,
          states: _zones.states(index),
          open: open,
          openWidth: openWidth,
          style: look,
        ),
      ),
    );

    Widget slot(Widget child) => _SideSlot(
      open: open,
      width: math.max(width - start - end, openWidth),
      child: child,
    );
    final action = widget.action;
    final actionRow = action == null
        ? null
        : RawGlassButton(
            onPressed: action.onPressed,
            semanticLabel: action.semanticLabel,
            statesController: _actionStates,
            builder: (context, details) => details.label,
            child: rowBuilder(
              context,
              GlassTabSidebarRowDetails(
                destination: GlassTabDestination(
                  icon: action.icon,
                  label: Text(action.semanticLabel),
                ),
                index: null,
                selected: false,
                quietSelection: widget.quietSelection,
                states: _actionStates,
                open: open,
                openWidth: openWidth,
                style: look,
              ),
            ),
          );
    final first = action?.atSidebarStart ?? false;
    final ends = [
      for (final (index, destination) in destinations.indexed)
        if (destination.atSidebarEnd) index,
    ];
    final leads = [
      for (final (index, destination) in destinations.indexed)
        if (!destination.atSidebarEnd) index,
    ];
    final header = widget.header;
    final footer = widget.footer;
    final rowsTop = top + room.top;
    final rowsBottom = media.padding.bottom + room.bottom;
    final onToggle = widget.onToggle;
    final strings = GlassLocalizations.of(context);
    final list = InputZones<int>(
      zones: [
        for (final index in [...leads, ...ends]) _zone(index),
      ],
      frameOf: _frameOf,
      frames: _frames,
      controller: _zones,
      arrows: InputZoneArrows.vertical,
      stops: InputZoneStops.one,
      current: widget.selectedIndex,
      activatesOnMove: true,
      excludeChildSemantics: false,
      child: KeyedSubtree(
        key: _host,
        // The sidebar's scroll is not the content's: the chrome's edges
        // follow the content alone.
        child: NotificationListener<Notification>(
          onNotification: (notification) {
            if (notification is ScrollMetricsNotification) _layouts.value++;
            return notification is ScrollNotification ||
                notification is ScrollMetricsNotification;
          },
          child: CustomScrollView(
            controller: _scroll,
            primary: false,
            slivers: [
              SliverPadding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  start,
                  rowsTop,
                  end,
                  rowsBottom,
                ),
                // The end group stands at the bottom of a sidebar tall
                // enough for both groups: the column is at least as tall as
                // the room between the paddings, and asks its rows for no
                // intrinsic height.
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
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        MotionMeasure(
                          onSize: _measured,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (header != null) slot(header),
                              if (first) ?actionRow,
                              for (final index in leads) tab(index),
                              if (!first) ?actionRow,
                            ],
                          ),
                        ),
                        MotionMeasure(
                          onSize: _measured,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final index in ends) tab(index),
                              if (footer != null) slot(footer),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Stack(
      children: [
        list,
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
            end: _lerp(
              widths.railInset(_Regular.circle),
              _Regular.circleEnd,
              open,
            ),
            child: _circle(
              onPressed: onToggle,
              semanticLabel:
                  widget.toggleSemanticLabel ??
                  (open == 0
                      ? strings.showSidebarLabel
                      : strings.hideSidebarLabel),
              color: tint,
              child: const GlassSidebarGlyph(),
            ),
          ),
      ],
    );
  }
}

// A header or footer of the sidebar: laid out no narrower than [width] and
// cut to the side, it fades and folds away with the titles toward the
// rail, where it is gone.
class _SideSlot extends StatelessWidget {
  const _SideSlot({
    required this.open,
    required this.width,
    required this.child,
  });

  final double open;
  final double width;
  final Widget child;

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

/// Builds a row of a [GlassTabSidebar] from its [details].
typedef GlassTabSidebarRowBuilder = Widget Function(
  BuildContext context,
  GlassTabSidebarRowDetails details,
);

/// A row of a [GlassTabSidebar] as its [GlassTabSidebar.rowBuilder] draws
/// it.
@immutable
final class GlassTabSidebarRowDetails {
  /// Describes a row.
  const GlassTabSidebarRowDetails({
    required this.destination,
    required this.index,
    required this.selected,
    required this.quietSelection,
    required this.states,
    required this.open,
    required this.openWidth,
    this.style = const GlassTabSidebarStyle(),
  });

  /// The tab the row shows; on the action's row, the action's icon with its
  /// semantic label for a title.
  final GlassTabDestination destination;

  /// The tab's position in [GlassTabSidebar.destinations], or null on the
  /// action's row.
  final int? index;

  /// Whether the row's tab is the selected one.
  final bool selected;

  /// Whether the selection is quiet ([GlassTabSidebar.quietSelection]).
  final bool quietSelection;

  /// The row's states as they change: pressed, hovered, focused, disabled.
  /// The sidebar does not build the row again as they change, so what
  /// follows them listens to them.
  final ValueListenable<Set<WidgetState>> states;

  /// How far the sidebar stands open: 0 on the rail, where the row is a
  /// circle's width, 1 from [GlassTabSidebar.minimumWidth] up, and between
  /// them while a fold springs the sidebar's width.
  final double open;

  /// The row's width at the narrowest sidebar with titles: content laid out
  /// at it and clipped by the row folds into the rail without reflowing, as
  /// the default row's title does.
  final double openWidth;

  /// The sidebar's style, its own over the theme's and the defaults, which
  /// a [GlassTabSidebarRow] draws the row in.
  final GlassTabSidebarStyle style;
}

/// The look of a [GlassTabSidebar]'s panel and rows, like Flutter's
/// `ButtonStyle`.
///
/// UIKit: the sidebar's `UIListContentConfiguration`s. SwiftUI: none.
/// Flutter: `NavigationRailThemeData`, `NavigationDrawerThemeData`.
///
/// A sidebar looks a field up in its own style, then in the theme's, then
/// in its defaults; [foregroundColor], [iconColor] and [textStyle] are
/// resolved per row, with [WidgetState.selected] on the selected one and
/// [WidgetState.disabled] on a disabled one, and a property that gives null
/// for a state leaves that state to the next one.
///
/// The defaults are UIKit's (tab sidebar passport): rows 44 tall, their
/// glyphs 24 in the accent, titles 17 points, medium where selected, the
/// selected row a pill of the accent, or a gray one while quiet. The
/// sidebar lays its rows out by the [rowHeight] and [padding] of its own
/// style: the rail centers its rows as circles [rowHeight] wide.
@immutable
class GlassTabSidebarStyle extends GlassStyle<GlassTabSidebarStyle>
    with _$GlassTabSidebarStyle {
  /// Creates a style.
  const GlassTabSidebarStyle({
    this.backgroundColor,
    this.separatorColor,
    this.indicatorColor,
    this.quietIndicatorColor,
    this.foregroundColor,
    this.iconColor,
    this.overlayColor,
    this.textStyle,
    this.iconSize,
    this.rowHeight,
    this.padding,
  });

  /// The theme's [GlassTabSidebarStyle] at [context], or null without one:
  /// the look between a sidebar's own style and its defaults.
  static GlassTabSidebarStyle? maybeOf(BuildContext context) =>
      GlassTheme.styleOf<GlassTabSidebarStyle>(context);

  /// What the sidebar's panel is filled with: the opaque fill of a
  /// [GlassTabSidebarPanel.flush] panel, the scaffold's background by
  /// default, and a tint over a glass one, which the button's glass
  /// crosses into as it morphs into the sidebar, none by default.
  final Color? backgroundColor;

  /// The hairline a [GlassTabSidebarPanel.flush] panel draws on the
  /// content's side; [GlassColors.separator] by default.
  final Color? separatorColor;

  /// The pill of the selected row; the accent by default.
  ///
  /// On an opaque pill the row's content takes the color that reads on it
  /// ([GlassThemeData.primaryContrastingColor] on the accent); on a
  /// translucent one, a wash, it keeps its own colors, as on the quiet
  /// pill.
  final Color? indicatorColor;

  /// The pill of the selected row while the selection is quiet
  /// ([GlassTabSidebar.quietSelection]); UIKit's gray by default.
  final Color? quietIndicatorColor;

  /// The color of a row's title: [GlassColors.label] by default, and on an
  /// opaque pill of the selected row the color that reads on it.
  final WidgetStateProperty<Color?>? foregroundColor;

  /// The color of a row's glyph: the accent by default, and on an opaque
  /// pill of the selected row the color that reads on it.
  final WidgetStateProperty<Color?>? iconColor;

  /// The wash over a row under a finger, a pointer or the focus, resolved
  /// with [WidgetState.pressed], [WidgetState.hovered] or
  /// [WidgetState.focused], as `ButtonStyle.overlayColor` is: UIKit's quiet
  /// gray by default, which reads on the page's ground; a row drawn on a
  /// fill of its own, such as an action on a capsule of the accent, gives
  /// one that reads there.
  final WidgetStateProperty<Color?>? overlayColor;

  /// The text style of a row's title: 17 points, medium on the selected
  /// row, by default.
  final WidgetStateProperty<TextStyle?>? textStyle;

  /// The size of a row's glyph: 24 by default.
  final double? iconSize;

  /// The height of a row, and the width of its circle on the rail: 44 by
  /// default.
  final double? rowHeight;

  /// The room around the rows inside the sidebar: from its leading and
  /// trailing sides, from the top of its safe area, which leaves the
  /// sidebar's button its row, and from the bottom of it. 20, 63, 16 and 20
  /// by default; the rail centers its rows instead of [padding]'s sides.
  final EdgeInsetsDirectional? padding;
}

GlassTabSidebarStyle _sidebarLook(
  BuildContext context,
  GlassTabSidebarStyle? style,
) => (style ?? const GlassTabSidebarStyle()).merge(
  GlassTabSidebarStyle.maybeOf(context),
);

// A tab sidebar's style with every field the rows are laid out by: the
// metrics the sidebar and its rows share.
extension on GlassTabSidebarStyle {
  double get height => rowHeight ?? _Regular.rowHeight;

  double get glyph => iconSize ?? _Regular.rowIconSize;

  EdgeInsetsDirectional get room => padding ?? _Regular.rowsPadding;

  // The glyph's center from the row's start on the open row: 30 on a row
  // 44 tall (tab sidebar passport), as far past the rail's center on any
  // other.
  double get openIconCenter =>
      height / 2 + _Regular.rowIconCenter - _Regular.rowHeight / 2;

  // The title's start from the glyph's center: 24 past a glyph 24 wide
  // (title at 54), as far past half the glyph on any other.
  double get titleFromIcon =>
      glyph / 2 +
      _Regular.rowTitleStart -
      _Regular.rowIconCenter -
      _Regular.rowIconSize / 2;
}

/// The row a [GlassTabSidebar] draws by default for [details].
///
/// It draws the glyph and the title in the sidebar's style
/// ([GlassTabSidebarRowDetails.style]), with [style] over it: by default 44
/// points tall, on a pill of the accent where the row's tab is selected,
/// its content in the color that reads on it
/// ([GlassThemeData.primaryContrastingColor]), or on a gray pill with its
/// content in its own colors where the selection is quiet. The badge
/// follows the title. Toward the rail the title fades and folds away on
/// [GlassTabSidebarRowDetails.openWidth], the pill becomes a circle around
/// the glyph, and the badge moves onto the circle's rim, up and toward the
/// end, a [GlassBadge] there a dot that leaves the glyph clear. It draws the
/// press, hover and focus ring of [GlassTabSidebarRowDetails.states].
/// Accessibility reads the row from the sidebar, so the row excludes what
/// it draws from semantics.
///
/// A [GlassTabSidebar.rowBuilder] can stack its own parts over it, or
/// give one row a look of its own with [style]; the sidebar's rail stays
/// laid out by the sidebar's row height.
class GlassTabSidebarRow extends StatelessWidget {
  /// Creates the default row for [details].
  const GlassTabSidebarRow({required this.details, this.style, super.key});

  /// The row it draws.
  final GlassTabSidebarRowDetails details;

  /// The row's own look over the sidebar's, or null for the sidebar's.
  final GlassTabSidebarStyle? style;

  @override
  Widget build(BuildContext context) {
    final look = style?.merge(details.style) ?? details.style;
    final destination = details.destination;
    final selected = details.selected;
    final quiet = details.quietSelection;
    final open = details.open;
    final tint = GlassTheme.tintOf(context);
    final states = {
      if (selected) WidgetState.selected,
      if (!destination.enabled) WidgetState.disabled,
    };
    final fill = !selected
        ? null
        : GlassDynamicColor.resolve(
            quiet
                ? look.quietIndicatorColor ?? _Regular.quietPill
                : look.indicatorColor ?? tint,
            context,
          );
    final onFill = fill != null && !quiet && fill.a == 1
        ? GlassTheme.contentColorOf(context)(fill)
        : null;
    final scale = GlassTextScale.of(context, max: _Regular.maxTextScale);
    final text =
        look.textStyle?.resolve(states) ??
        (selected ? _Regular.selectedRow : _Regular.row);
    final titleStyle = scale
        .resolve(text)
        .copyWith(
          color: GlassDynamicColor.resolve(
            look.foregroundColor?.resolve(states) ??
                onFill ??
                text.color ??
                GlassTheme.labelColorOf(context),
            context,
          ),
        );
    final glyphColor = GlassDynamicColor.resolve(
      look.iconColor?.resolve(states) ?? onFill ?? tint,
      context,
    );
    final icon = selected
        ? destination.selectedIcon ?? destination.icon
        : destination.icon;
    final badge = destination.badge;
    final height = look.height;
    final radius = height / 2;
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        child: GlassHighlightPaint.of(
          context,
          states: details.states,
          pressColor:
              look.overlayColor?.resolve({...states, WidgetState.pressed}) ??
              _Regular.quietPill,
          hoverColor: look.overlayColor?.resolve({
            ...states,
            WidgetState.hovered,
          }),
          focusColor: look.overlayColor?.resolve({
            ...states,
            WidgetState.focused,
          }),
          shape: LiquidRoundedSuperellipse(radius: radius),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: fill,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(radius),
              ),
            ),
            child: ClipRect(
              child: CustomMultiChildLayout(
                delegate: _RowLayout(
                  open: open,
                  openWidth: details.openWidth,
                  direction: Directionality.of(context),
                  look: look,
                ),
                children: [
                  LayoutId(
                    id: _RowPart.glyph,
                    child: Stack(
                      clipBehavior: Clip.none,
                      fit: StackFit.expand,
                      children: [
                        Center(
                          child: IconTheme.merge(
                            data: IconThemeData(
                              color: glyphColor,
                              size: look.glyph,
                            ),
                            child: icon,
                          ),
                        ),
                        if (badge != null && open < 1)
                          CustomSingleChildLayout(
                            delegate: _RailBadgeLayout(
                              reach: radius * math.sqrt1_2,
                              direction: Directionality.of(context),
                            ),
                            child: Opacity(
                              opacity: 1 - open,
                              child: GlassCompactBadges(child: badge),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (open > 0)
                    LayoutId(
                      id: _RowPart.title,
                      child: Opacity(
                        opacity: open,
                        child: Row(
                          children: [
                            Expanded(
                              child: scale.apply(
                                DefaultTextStyle(
                                  style: titleStyle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  child: destination.label,
                                ),
                              ),
                            ),
                            if (badge != null) ...[
                              badge,
                              const SizedBox(width: _Regular.rowEnd),
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _RowPart { glyph, title }

// A badge on the rail: a dot centered on the row circle's rim, up and
// toward the end at 45 degrees from the glyph's center, clear of the glyph.
class _RailBadgeLayout extends SingleChildLayoutDelegate {
  _RailBadgeLayout({required this.reach, required this.direction});

  final double reach;
  final TextDirection direction;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final x = direction == TextDirection.rtl
        ? size.width / 2 - reach
        : size.width / 2 + reach;
    return Offset(
      x - childSize.width / 2,
      size.height / 2 - reach - childSize.height / 2,
    );
  }

  @override
  bool shouldRelayout(_RailBadgeLayout oldDelegate) =>
      reach != oldDelegate.reach || direction != oldDelegate.direction;
}

// A default row: its glyph centered where the fold has carried it, and its
// title after it, laid out on the open row's width at least so it folds
// under the row's clip instead of reflowing.
class _RowLayout extends MultiChildLayoutDelegate {
  _RowLayout({
    required this.open,
    required this.openWidth,
    required this.direction,
    required this.look,
  });

  final double open;
  final double openWidth;
  final TextDirection direction;
  final GlassTabSidebarStyle look;

  @override
  void performLayout(Size size) {
    double from(double start, double extent) =>
        direction == TextDirection.rtl ? size.width - start - extent : start;
    final center = _lerp(look.height / 2, look.openIconCenter, open);
    final box = look.glyph + _Regular.rowIconBox - _Regular.rowIconSize;
    layoutChild(_RowPart.glyph, BoxConstraints.tight(Size.square(box)));
    positionChild(
      _RowPart.glyph,
      Offset(from(center - box / 2, box), (size.height - box) / 2),
    );
    if (!hasChild(_RowPart.title)) return;
    final start = center + look.titleFromIcon;
    final width = math.max<double>(0, math.max(size.width, openWidth) - start);
    layoutChild(
      _RowPart.title,
      BoxConstraints.tight(Size(width, size.height)),
    );
    positionChild(_RowPart.title, Offset(from(start, width), 0));
  }

  @override
  bool shouldRelayout(_RowLayout oldDelegate) =>
      open != oldDelegate.open ||
      openWidth != oldDelegate.openWidth ||
      direction != oldDelegate.direction ||
      look.height != oldDelegate.look.height ||
      look.glyph != oldDelegate.look.glyph;
}
