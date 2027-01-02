part of 'bar.dart';

// Keeps an island that leaves built while it leaves, on the bar's own
// transitions and not the frame's. One that arrives or stays stands where it is
// laid out at once: the container moves and shows its glass, and a motion of
// its own here would only keep the frames coming, after the bar is built or its
// width changes.
final class const _BarIslandsPlanner() extends LayoutPlanner {
  static const _flip = LayoutPlanner.flip();

  @override
  MotionAnimation get animation => GlassContainerVariant.toolbar.spring;

  @override
  Map<Object, LayoutPlan> plan(LayoutChange change) => {
    for (final MapEntry(:key, :value) in _flip.plan(change).entries)
      key: change.entries[key] is LayoutLeaving ? value : const LayoutPlan(),
  };
}

class const _BackIntent() extends Intent;

// Runs the page's back while it has one: a page's own key, whether or not
// its bar draws the back button.
class _GoBack(final _GlassBarSlotState _slot) extends Action<_BackIntent> {
  @override
  bool isEnabled(_BackIntent intent) => _slot.widget.link.back != null;

  @override
  void invoke(_BackIntent intent) => _slot.widget.link.back?.call();
}

// The key that goes back from a glass page on [platform], as its back
// button does: command-[ on iOS and macOS, alt-left elsewhere, as browsers
// bind back on each.
SingleActivator _backKeyFor(TargetPlatform platform) => switch (platform) {
  TargetPlatform.iOS || TargetPlatform.macOS => const SingleActivator(
    LogicalKeyboardKey.bracketLeft,
    meta: true,
    includeRepeats: false,
  ),
  _ => const SingleActivator(
    LogicalKeyboardKey.arrowLeft,
    alt: true,
    includeRepeats: false,
  ),
};

/// The keys of a bar's buttons ([GlassBarButton.shortcut]) in the page around
/// [child], the bar.
@internal
class const BarKeys({
  /// The entries of the bar.
  required final List<GlassBarEntry> items,
  required final Widget child,
  super.key,
}) extends StatelessWidget {
  /// Answers the keys of [items].
  this;

  static final _press = <Type, Action<Intent>>{
    _PressIntent: CallbackAction<_PressIntent>(
      onInvoke: (intent) {
        if (intent.button.onPressed case final onPressed?) tellApp(onPressed);
        return null;
      },
    ),
  };

  @override
  Widget build(BuildContext context) => ScopeCommands(
    shortcuts: {
      for (final item in items)
        if (item case GlassBarButton(:final shortcut?, onPressed: != null))
          shortcut: _PressIntent(item),
    },
    actions: _press,
    child: child,
  );
}

class const _PressIntent(final GlassBarButton button) extends Intent;

class const _LinkScope({
  required final GlassPageBarLink? link,
  required final GlassBarRow? row,
  required final int turn,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_LinkScope oldWidget) =>
      !identical(link, oldWidget.link) ||
      !identical(row, oldWidget.row) ||
      turn != oldWidget.turn;
}

/// Gives the bars under it the page's [link], or null for bars of their own,
/// and a row for them and those of the parts of what [child] shows; or, where
/// it is not [own], both of what is around it.
class const _BarScope({
  required final Widget child,
  final GlassPageBarLink? link,
  final bool own = true,
}) extends StatefulWidget {
  @override
  State<_BarScope> createState() => _BarScopeState();
}

class _BarScopeState() extends State<_BarScope> {
  late final _row = GlassBarRow(
    schedule: (callback) => _clock.schedulePublish(callback),
    onTurned: () {
      if (mounted) setState(() {});
    },
  );
  late final MotionClock _clock;

  @override
  void initState() {
    super.initState();
    _clock = MotionClockScope.of(context);
  }

  @override
  Widget build(BuildContext context) {
    final around = widget.own
        ? null
        : context.dependOnInheritedWidgetOfExactType<_LinkScope>();
    final row = widget.own ? _row : around?.row;
    return _LinkScope(
      link: widget.own ? widget.link : around?.link,
      row: row,
      turn: row?.turn ?? 0,
      child: widget.child,
    );
  }
}

/// Gives the bars under it bars of their own, which draw in their own box
/// as bars outside any glass page route do, apart from the bars of the
/// page around them: for a part of a page that has bars of its own.
///
/// A part that comes to fill its page, as a child of an arrangement does in a
/// window made narrow, is [own] no more: its bars go over to the page's in that
/// frame, as they stand, and the page's hand their buttons over to the next
/// page's in a push. They come back the same way.
@internal
class const GlassOwnBars({
  /// The content whose bars are its own.
  required final Widget child,

  /// Whether they are, or those of the page around them.
  final bool own = true,
  super.key,
}) extends StatelessWidget {
  /// Gives the bars of [child] bars of their own.
  this;

  @override
  Widget build(BuildContext context) => _BarScope(own: own, child: child);
}

/// The z-slot a glass page route gives its navigator's bars: two
/// [OverlayPortal]s around the page's content, whose overlay children are
/// the navigation bar's view and the toolbar's while the page is the
/// host's painter.
///
/// The overlay children paint right above the route's page and below every
/// later route, inherit the route's themes, direction and media query,
/// and are neither painted nor hit while the route is offstage. They sit
/// outside the page's card and swipe: the bars stay while the page moves.
/// A screen reader reads the navigation bar, then the page, then the
/// toolbar, as VoiceOver reads a UIKit page. An overlay child is read as a
/// child of its portal's node, by where it stands: the navigation bar's
/// stands over the bar's band alone, so it is read before the page beside
/// it, and the toolbar's is read inside the page's node, after the page.
/// The column of an iPhone Duo comes with the toolbar, so after the page on
/// either side of it (device recordings, iOS 27.2 simulator: the order of the
/// accessibility tree). NEAR: Tab goes the same way.
@internal
class const GlassBarSlot({
  /// The page's link.
  required final GlassPageBarLink link,

  /// The page's content.
  required final Widget child,
  super.key,
}) extends StatefulWidget {
  /// Gives [link]'s page a slot around [child].
  this;

  @override
  State<GlassBarSlot> createState() => _GlassBarSlotState();
}

class _GlassBarSlotState() extends State<GlassBarSlot> {
  final _portal = OverlayPortalController();
  final _toolbarPortal = OverlayPortalController();
  ValueListenable<GlassPageBarLink?>? _painter;
  late final _back = _GoBack(this);

  @override
  void initState() {
    super.initState();
    _portal.show();
    _toolbarPortal.show();
    _follow();
  }

  @override
  void didUpdateWidget(GlassBarSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.link.host, widget.link.host)) _follow();
  }

  @override
  void dispose() {
    _painter?.removeListener(_painted);
    super.dispose();
  }

  void _follow() {
    _painter?.removeListener(_painted);
    _painter = widget.link.host.painter;
    _painter!.addListener(_painted);
  }

  // Another page's slot takes the bars, or this one does: a page's event,
  // not a frame of motion.
  void _painted() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final link = widget.link;
    final host = link.host;
    Widget bar(GlassBarKind kind, GlobalKey key) =>
        identical(host.painter.value, link)
        ? GlassMovableSubtree(
            key: key,
            // Its node lies in the overlay, whose direction is the locale's
            // and not that of a Directionality around the navigator.
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              textDirection: Directionality.of(context),
              child: GlassBarView(host: host, kind: kind),
            ),
          )
        : const SizedBox.shrink();
    // Made here and not in the portals' builders, which run again with any
    // change of the media query, as each frame of a keyboard's rise is: the
    // bars hear what they read of it themselves.
    final navigationBar = TabbedPart(
      order: 0,
      child: bar(GlassBarKind.navigation, host.viewKey),
    );
    final toolbar = TabbedPart(
      order: 2,
      child: bar(GlassBarKind.toolbar, host.toolbarViewKey),
    );
    // A portal reads its overlay child as a child of its own child's node,
    // ordered by where they stand, and each overlay child covers the whole
    // screen: the page's node starts at the bar's row, under the status bar,
    // so the navigation bar comes before it, and ends a point short of the
    // screen's end edge, so the toolbar comes after it. A node further along
    // the line comes later in either direction; one further down does only
    // left to right.
    return ScopeCommands(
      shortcuts: {_backKeyFor(defaultTargetPlatform): const _BackIntent()},
      actions: {_BackIntent: _back},
      answersInText: false,
      child: _BarScope(
        link: link,
        child: TabbedParts(
          child: OverlayPortal(
            controller: _portal,
            overlayChildBuilder: (_) => navigationBar,
            child: _PageSemantics(
              top: math.max(1, BarRoom.rowTopOf(context)),
              child: OverlayPortal(
                controller: _toolbarPortal,
                overlayChildBuilder: (_) => toolbar,
                child: _PageSemantics(
                  end: 1,
                  child: TabbedPart(order: 1, child: widget.child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Builds [bar] in the layout of the frame a page changes it in, once
/// ([_RenderBarBuild.buildAfter]).
class const _BarBuild({
  required final _Bar bar,
  required super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderBarBuild createRenderObject(BuildContext context) =>
      _RenderBarBuild(bar);

  @override
  void updateRenderObject(BuildContext context, _RenderBarBuild renderObject) =>
      renderObject.bar = bar;
}

class _RenderBarBuild(var _Bar _bar)
    extends RenderProxyBox
    with RenderObjectWithLayoutCallbackMixin {
  _Bar get bar => _bar;
  set bar(_Bar value) {
    if (identical(value, _bar)) return;
    if (attached) _leave();
    _bar = value;
    if (attached) value.build = this;
  }

  void _leave() {
    if (identical(_bar.build, this)) _bar.build = null;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _bar.build = this;
  }

  @override
  void detach() {
    _leave();
    super.detach();
  }

  /// Has each frame's layout reach the bar after [other]: the page, which may
  /// build in that layout, as in a [LayoutBuilder] or a lazy list, and stands
  /// elsewhere in the tree, or another bar.
  ///
  /// The bar is laid out after its page as an overlay child is after its
  /// [OverlayPortal]: by its depth, and with the page for what it is laid out
  /// from ([debugLayoutParent]).
  void standAfter(RenderObject other) {
    if (identical(other.owner, owner)) other.redepthChild(this);
  }

  // The page that changes the bar, while it does.
  RenderObject? _page;

  /// Has the bar build in this frame's layout, which [page] has changed.
  void buildAfter(RenderObject page) {
    _page = page;
    scheduleLayoutCallback();
    _page = null;
  }

  @override
  RenderObject? get debugLayoutParent => _page ?? super.debugLayoutParent;

  @override
  void layoutCallback() => _bar.buildInLayout();

  @override
  void performLayout() {
    runLayoutCallback();
    super.performLayout();
  }
}

/// The node of a page under its bars, [top] points short of its box's top
/// and [end] short of the edge its lines end at.
class const _PageSemantics({
  required super.child,
  final double top = 0,
  final double end = 0,
}) extends SingleChildRenderObjectWidget {
  EdgeInsets _insets(BuildContext context) => EdgeInsetsDirectional.only(
    top: top,
    end: end,
  ).resolve(Directionality.of(context));

  @override
  _RenderPageSemantics createRenderObject(BuildContext context) =>
      _RenderPageSemantics(_insets(context));

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPageSemantics renderObject,
  ) => renderObject.insets = _insets(context);
}

class _RenderPageSemantics(var EdgeInsets _insets) extends RenderProxyBox {
  EdgeInsets get insets => _insets;
  set insets(EdgeInsets value) {
    if (value == _insets) return;
    _insets = value;
    markNeedsSemanticsUpdate();
  }

  @override
  Rect get semanticBounds {
    final insets = EdgeInsets.fromLTRB(
      math.min(_insets.left, size.width),
      math.min(_insets.top, size.height),
      math.min(_insets.right, size.width),
      0,
    );
    return insets.deflateRect(Offset.zero & size);
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..isSemanticBoundary = true
      ..explicitChildNodes = true;
  }
}

// Where a bar's row stands across its box: the [sides] its outer items stand
// at, [inset] in from what the row's glass and items lie in, and the [bottom]
// under a toolbar's.
typedef _BarRow = ({BarSides sides, double inset, double bottom});

// The row of [bar] in the window of [context]. With the column beside it a
// toolbar's stands as high above the window's bottom as the column's groups
// end.
//
// Measured on the iOS 27.2 simulator (fold passport, "Tabs of navigation
// controllers").
_BarRow _rowOf(BuildContext context, _Bar bar) {
  final beside = bar.host._beside;
  final inset = glassBarSideInsetOf(context, bar.kind);
  return switch (bar.kind) {
    GlassBarKind.navigation => (
      sides: BarRoom.navigationRowOf(context).sides,
      inset: inset,
      bottom: 0,
    ),
    GlassBarKind.toolbar => (
      sides: BarRoom.itemSidesOf(context, inset: inset),
      inset: inset,
      bottom:
          beside?.foot ??
          BarRoom.bottomOf(
            context,
            inset: GlassToolbar.bottomInsetOf(context),
          ),
    ),
    GlassBarKind.column => (
      sides: (left: 0, right: 0),
      inset: 0,
      bottom: 0,
    ),
  };
}

/// A bar of [host]: the navigation bar's row under the status bar or the
/// toolbar's row above the screen's bottom ([GlassToolbar.bottomInsetOf]),
/// under a keyboard as a [GlassToolbar] stands, with its capsules and
/// their buttons; with [sides], filling the box it is given. With the toolbar
/// comes what the two bars give iPhone Duo's column.
///
/// It builds in a layout, so a page that declares while it builds reaches it in
/// the same frame.
@internal
class const GlassBarView({
  /// The bars.
  required final GlassBarHost host,

  /// The one to draw.
  required final GlassBarKind kind,

  /// Where its items stand from the sides of the box it is given
  /// ([BarRoom.sidesOf]), or null in its place on the screen.
  final BarSides? sides,

  /// The space between a toolbar drawn in a box and the bottom of that box.
  final double bottom = 0,
  super.key,
}) extends StatelessWidget {
  /// Creates the view of [host]'s bar of [kind].
  this
    : assert(kind != GlassBarKind.column, 'The column comes with the toolbar');

  @override
  Widget build(BuildContext context) {
    final bar = host._bars[kind]!;
    return _BarBuild(
      bar: bar,
      child: switch (sides) {
        final sides? => _Band(
          bar: bar,
          row: (
            sides: sides,
            inset: glassBarSideInsetOf(context, kind),
            bottom: bottom,
          ),
        ),
        null => _placed(context, bar),
      },
    );
  }

  Widget _placed(BuildContext context, _Bar bar) {
    if (kind == GlassBarKind.navigation) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: BarRoom.rowTopOf(context),
            left: 0,
            right: 0,
            height: GlassNavigationBar.heightOf(context),
            child: _Aside(
              shift: host._stand.shift,
              child: _Band(bar: bar),
            ),
          ),
        ],
      );
    }
    final GlassBarColumn(
      :side,
      :reservedWidth,
      :hasRoom,
    ) = GlassBarColumnScope.maybeOf(context)?.owner == null
        ? GlassEnvironment.of(context).barColumn
        : GlassBarColumn.none;
    final column = host._bars[GlassBarKind.column]!;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: _Band(bar: bar),
        ),
        if (hasRoom)
          Positioned(
            top: 0,
            bottom: 0,
            left: side == GlassBarColumnSide.left ? 0 : null,
            right: side == GlassBarColumnSide.right ? 0 : null,
            width: reservedWidth,
            child: _BarBuild(
              bar: column,
              child: _Band(bar: column),
            ),
          ),
      ],
    );
  }
}

/// Cuts off what moves above the clipped box's top, and nothing below: a
/// pulled large title still follows the content down.
@internal
class const BelowTop() extends CustomClipper<Rect> {
  /// Creates the clipper.
  this;

  @override
  Rect getClip(Size size) => const Rect.fromLTRB(-100000, 0, 100000, 100000);

  @override
  bool shouldReclip(BelowTop oldClipper) => false;
}

// One bar's glass and its buttons, rebuilt during its layout. It owns the
// zones of the bar's items while it shows them. The bar stands in [row], or
// where the window has it ([_rowOf]) as its pages declared it by then.
class const _Band({required final _Bar bar, final _BarRow? row})
    extends StatefulWidget {
  @override
  State<_Band> createState() => _BandState();
}

// [child] in the traits, the theme and the renderer of a page that wears
// [look], or in those at [context], which is another place than the one it is
// drawn at.
Widget _asAtPage(BuildContext context, GlassBarLook? look, Widget child) {
  final renderer = look?.renderer ?? GlassRendererScope.maybeOf(context);
  return GlassTraitsPlace(
    traits: look?.traits ?? GlassTraits.of(context),
    child: GlassThemePlace(
      theme: look?.theme ?? GlassTheme.maybeOf(context),
      child: renderer == null
          ? child
          : GlassRendererScope(renderer: renderer, child: child),
    ),
  );
}

class _BandState() extends State<_Band> with RowActionsClaim<_Band> {
  final _zones = InputZonesController<Object>();
  late final _largeContent = LargeContentStage<Object>(
    this,
    itemAt: _itemUnder,
    contentOf: _largeContentOf,
    lift: _lift,
    isEnabled: _isEnabled,
  );
  // The band keeps its state as a renderer comes around it or goes.
  final _band = GlobalKey();
  Map<Object, _Button> _roster = const {};
  late _Contents _contents = _Contents(bar);

  _Bar get bar => widget.bar;

  @override
  void initState() {
    super.initState();
    bar.zones = _zones;
  }

  @override
  void didUpdateWidget(_Band oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.bar, bar)) return;
    oldWidget.bar.letGo(_zones, _largeContent, leaves: false);
    bar.zones = _zones;
    _contents = _Contents(bar);
    _islands = _islandsOf(bar);
  }

  // The bar's islands, the same widget while the bar is: the band's
  // builds leave them as they are, and the bar builds them again itself
  // once it has measured, once a frame ([_Bar.islandsView]).
  late Widget _islands = _islandsOf(bar);

  static Widget _islandsOf(_Bar bar) => _MarkedBuilder(
    build: (context) {
      bar.islandsView = context as Element;
      return _BarIslands(bar: bar);
    },
  );

  @override
  void dispose() {
    bar.letGo(_zones, _largeContent);
    _zones.dispose();
    _largeContent.dispose();
    super.dispose();
  }

  // The items of the page the bar shows, a list for each run, as the band last
  // built them.
  GlassPageBarLink? _page;
  List<List<Object>> _runs = const [];

  /// The item that takes the focus from one its page has replaced, as Done does
  /// from Edit: null where no item goes with the focus, or none takes its
  /// place.
  Object? _takesFocus() {
    final page = bar.host._shown;
    final before = identical(page, _page) ? _runs : const <List<Object>>[];
    final after = [
      if (page != null)
        for (final run in bar._made(page).runs)
          [
            for (final capsule in run)
              for (final (id, _) in capsule) id,
          ],
    ];
    _page = page;
    _runs = after;
    final focused = _zones.focusedZone;
    if (focused == null || after.any((run) => run.contains(focused))) {
      return null;
    }
    final at = before.indexWhere((run) => run.contains(focused));
    if (at < 0 || after.isEmpty) return null;
    // Runs count from the end they stand at.
    final trailing = at > 0 && at == before.length - 1;
    final run = trailing
        ? after.last
        : at < after.length
        ? after[at]
        : const <Object>[];
    final was = before[at];
    final place = was.indexOf(focused);
    final previous = was.take(place).where(run.contains).lastOrNull;
    final next = was.skip(place + 1).where(run.contains).firstOrNull;
    final between = [
      for (final id
          in run
              .take(next == null ? run.length : run.indexOf(next))
              .skip(previous == null ? 0 : run.indexOf(previous) + 1))
        if (!was.contains(id)) id,
    ];
    return trailing ? between.lastOrNull : between.firstOrNull;
  }

  InputZone<Object> _zoneOf(
    BuildContext context,
    Object id,
    _Button button, {
    required bool takesFocus,
  }) {
    final input = bar.inputOf(id);
    final item = button.item;
    final action = _actionOf(button);
    final menu = action.menu != null;
    input.onPressed = action.onPressed;
    final hold = menu && action.onPressed != null;
    final selected = item is GlassBarButton && item.isSelected;
    input.follow(
      item is GlassBarButton ? item.statesController : null,
      _zones,
      enabled: action.enabled,
      selected: selected,
    );
    input.showLargeContentOn(_largeContent);
    return InputZone<Object>(
      id: id,
      interactions: menu ? input.menuSource : input.press,
      enabled: action.enabled,
      states: {if (selected) WidgetState.selected},
      focusNode: item is GlassBarButton ? item.focusNode : null,
      autofocus: takesFocus,
      reach: glassButtonReach,
      semantics: SemanticsProperties(
        label: switch (button.back) {
          final back? => back.labelIn(context),
          null => _labelOf(item!),
        },
        tooltip: button.tooltip,
        value: switch (item) {
          GlassBarButton(:final badge) => badgeValueOf(badge, context),
          _ => null,
        },
        selected: switch (item) {
          GlassBarButton(isSelected: true) => true,
          _ => null,
        },
        button: true,
        // An open menu is read alone.
        expanded: menu ? false : null,
        onLongPress: hold ? input.menu.open : onRowLongPress,
        customSemanticsActions: rowActions,
      ),
    );
  }

  // An item's title, as UIKit's: what screen readers say and its overflow
  // row shows, the label's text even where the icon is what the bar draws.
  static String? _labelOf(GlassBarItem item) => switch (item) {
    GlassBarButton(
      :final semanticLabel,
      :final label,
      :final icon,
      :final tooltip,
    ) =>
      semanticLabel ??
          glassLabelTextOf(label) ??
          glassLabelTextOf(icon) ??
          tooltip,
    GlassBarCustomItem() || GlassBarSearchItem() => null,
  };

  Object? _itemUnder(LargeContentTouch touch) {
    final items = bar.items;
    if (items == null) return null;
    final position = items.globalToLocal(touch.globalPosition);
    final id = _zones.zoneAt(position) ?? _disabledAt(position);
    return id == null || bar.menuShows(id) ? null : id;
  }

  Object? _disabledAt(Offset position) {
    for (final id in _roster.keys) {
      if (_isEnabled(id) || !bar.reachableIds.contains(id)) continue;
      final frame = bar.zoneFrameOf(id);
      if (frame == null || !frame.live) continue;
      if (glassButtonReach.hitRect(frame.rect).contains(position)) return id;
    }
    return null;
  }

  bool _isEnabled(Object id) => switch (_roster[id]) {
    _Button(item: GlassBarButton() || null) && final button => _actionOf(
      button,
    ).enabled,
    _ => true,
  };

  Widget? _largeContentOf(BuildContext context, Object id) =>
      switch (_roster[id]) {
        _Button(:final back?) => LargeContentCard(
          title: back.labelIn(context),
          icon: const GlassBackChevron(),
          enabled: _isEnabled(id),
        ),
        _Button(item: final GlassBarButton item) => switch (item.icon) {
          final icon? => LargeContentCard(
            title: _labelOf(item),
            icon: icon,
            enabled: _isEnabled(id),
          ),
          null => LargeContentCard.of(
            item.label,
            title: _labelOf(item),
            enabled: _isEnabled(id),
          ),
        },
        _ => null,
      };

  void _lift(Object id) {
    final input = bar.inputOf(id);
    tellApp(input.onPressed ?? input.menu.open);
  }

  // What the hint of [button] says, or null for no hint.
  static String? _hintOf(_Button button) => switch (button) {
    _Button(:final tooltip?) => tooltip,
    _Button(:final GlassBarButton item) when item.shortcut != null => _labelOf(
      item,
    ),
    _ => null,
  };

  // The hint of the button at [position]; none over one whose menu is open.
  GlassTooltipConfiguration? _hintAt(
    Offset position,
    Map<Object, _Button> roster,
  ) {
    final id = _zones.zoneAt(position);
    if (id == null || bar.menuShows(id)) return null;
    final button = roster[id];
    final message = button == null ? null : _hintOf(button);
    return message == null
        ? null
        : GlassTooltipConfiguration(
            message,
            rect: bar.zoneFrameOf(id)?.rect,
            shortcut: switch (button?.item) {
              GlassBarButton(:final shortcut?) => Text(shortcut.label),
              _ => null,
            },
          );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      bar
        ..view = context as Element
        ..window.read(context);
      final localizations = GlassLocalizations.of(context);
      bar.moreLabel = localizations.moreLabel;
      bar.closeLabel = localizations.closeButtonLabel;
      final roster = _roster = bar.roster();
      bar.keepInputs(roster.keys);
      _largeContent.follow(context);
      _contents.follow(roster);
      var taking = _takesFocus();
      if (roster[taking] case final button? when _actionOf(button).enabled) {
        // The focus rests in the scope around the bar until the item shows.
        FocusManager.instance.primaryFocus?.unfocus();
      } else {
        taking = null;
      }
      // An item no page declares any more keeps its zoom source: what zooms
      // back into it goes with it.
      for (final MapEntry(key: id, value: button) in roster.entries) {
        if (!bar.reachableIds.contains(id)) continue;
        bar.inputOf(id).zoomFrom(bar, button.page, switch (button.item) {
          GlassBarButton(:final zoomSource) => zoomSource,
          _ => null,
        });
      }
      final (:sides, :inset, :bottom) = widget.row ?? _rowOf(context, bar);
      final items = InputZones<Object>(
        // An item no page declares any more is leaving: it gets no zone,
        // which also keeps a hidden zone's stale semantics out of a bar
        // that moves to another route's overlay. Custom content and a
        // search field take their own input.
        zones: [
          for (final MapEntry(key: id, value: button) in roster.entries)
            if (button.item case GlassBarButton() || null
                when bar.reachableIds.contains(id))
              _zoneOf(context, id, button, takesFocus: id == taking),
        ],
        frameOf: bar.zoneFrameOf,
        frames: bar.frames,
        controller: _zones,
        excludeChildSemantics: false,
        arrows: bar.kind == GlassBarKind.column
            ? InputZoneArrows.vertical
            : InputZoneArrows.horizontal,
        child: _BarItems(
          bar: bar,
          zones: _zones,
          sideInset: inset,
          bottomInset: bottom,
          children: [
            for (final MapEntry(key: id, value: button) in roster.entries)
              _BarItem(
                key: ValueKey(id),
                bar: bar,
                zones: _zones,
                id: id,
                button: button,
                content: _contents[id],
              ),
          ],
        ),
      );
      final band = Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          _islands,
          items,
          if (roster.values.any((button) => _hintOf(button) != null))
            _HintPlace(
              shows: (position) => _hintAt(position, roster) != null,
              child: GlassTooltipArea(
                configurationAt: (position) => _hintAt(position, roster),
                child: const SizedBox.expand(),
              ),
            ),
          _largeContent.over(null),
          // The bar builds again as another page's slot takes it.
          if (bar.host.painter.value case final page?
              when bar.kind == GlassBarKind.navigation)
            _TitlePlace(page),
          if (_contents.covered case final covered when covered.isNotEmpty)
            _CoveredContents(covered),
        ],
      );
      final view = _asAtPage(
        context,
        bar.look,
        KeyedSubtree(
          key: _band,
          child: MotionScope(
            motion: bar.motion,
            child: RepaintBoundary(
              child: switch (bar.fade) {
                final fade? => MotionTransition(opacity: fade, child: band),
                null => band,
              },
            ),
          ),
        ),
      );
      final across = EdgeInsets.only(
        left: sides.left - inset,
        right: sides.right - inset,
      );
      if (bar.kind != GlassBarKind.toolbar) {
        return Padding(padding: across, child: view);
      }
      final reach = MediaQuery.sizeOf(context).height;
      if (reach != bar.reach) {
        bar.reach = reach;
        bar._raised();
      }
      // A toolbar's band is as tall as the capsules of the look it wears,
      // which a page's new look changes with no build of the view, and
      // reaches as far as its search stands away ([_Bar.raise]).
      return Padding(
        padding: across.copyWith(bottom: math.max(0, bottom - bar.sink)),
        child: SizedBox(
          height: bar.raise + bar.metrics.capsuleHeight + bar.sink,
          child: view,
        ),
      );
    },
  );
}

// The hints over a bar's buttons: a mouse finds them where a button [shows]
// one, and every touch goes on to the buttons and to what lies under the bar.
class const _HintPlace({
  required final bool Function(Offset position) shows,
  required Widget super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderHintPlace createRenderObject(BuildContext context) =>
      _RenderHintPlace(shows);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderHintPlace renderObject,
  ) => renderObject.shows = shows;
}

class _RenderHintPlace(var bool Function(Offset position) shows)
    extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (shows(position)) super.hitTest(result, position: position);
    return false;
  }
}

// Where a screen reader reads the inline title of [link]'s page: between the
// bar's leading and trailing items, as the title stands, though the page
// draws it ([GlassBarTitleNode]).
class const _TitlePlace(final GlassPageBarLink link)
    extends LeafRenderObjectWidget {
  @override
  _RenderTitlePlace createRenderObject(BuildContext context) =>
      _RenderTitlePlace(link);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTitlePlace renderObject,
  ) => renderObject.link = link;
}

class _RenderTitlePlace(var GlassPageBarLink _link) extends RenderBox {
  GlassPageBarLink get link => _link;
  set link(GlassPageBarLink value) {
    if (identical(value, _link)) return;
    if (attached) _leave();
    _link = value;
    if (attached) value.inlineTitle._placeAt(this);
    markNeedsSemanticsUpdate();
  }

  void _leave() {
    final title = _link.inlineTitle;
    if (identical(title._place, this)) title._placeAt(null);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _link.inlineTitle._placeAt(this);
  }

  @override
  void detach() {
    _leave();
    super.detach();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  // Never empty, as an empty node is dropped, and the title with it.
  @override
  Rect get semanticBounds {
    final room = _link.inlineTitle.room.value ?? (start: 0, end: size.width);
    return Rect.fromLTRB(
      room.start,
      0,
      math.max(room.start + 1, room.end),
      math.max(1, size.height),
    );
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..isSemanticBoundary = true
      ..traversalParentIdentifier = _link;
  }
}

/// The node of the inline title of [link]'s page, which the page draws in
/// its bar's row: read in the bar's order while the bar shows the page, and
/// in the page otherwise.
@internal
class const GlassBarTitleNode({
  /// The page's end of its bar.
  required final GlassPageBarLink link,
  required super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  /// Creates the node around the title [child].
  this;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTitleNode(link);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderTitleNode).link = link;
}

class _RenderTitleNode(var GlassPageBarLink _link) extends RenderProxyBox {
  GlassPageBarLink get link => _link;
  set link(GlassPageBarLink value) {
    if (identical(value, _link)) return;
    if (attached) _link.inlineTitle._leave(this);
    _link = value;
    if (attached) value.inlineTitle._node = this;
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _link.inlineTitle._node = this;
    // The bar may have moved in the frame that moves this one, and its place
    // changed while nobody was here to hear of it.
    markNeedsSemanticsUpdate();
  }

  @override
  void detach() {
    _link.inlineTitle._leave(this);
    super.detach();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.isSemanticBoundary = true;
    if (_link.inlineTitle._place != null) {
      config.traversalChildIdentifier = _link;
    }
  }
}

// Builds its child in layout as a [LayoutBuilder] does, though only when
// marked: a new size alone builds nothing, so past the frame it comes in,
// the bar, which marks it in its items' resolve phase, builds it at most
// once a frame.
class const _MarkedBuilder({
  required final Widget Function(BuildContext context) build,
}) extends AbstractLayoutBuilder<void> {
  @override
  Widget Function(BuildContext context, void _) get builder =>
      (context, _) => build(context);

  @override
  _RenderMarkedBuilder createRenderObject(BuildContext context) =>
      _RenderMarkedBuilder();
}

class _RenderMarkedBuilder()
    extends RenderProxyBox
    with
        RenderObjectWithLayoutCallbackMixin,
        RenderAbstractLayoutBuilderMixin<void, RenderBox> {
  @override
  void get layoutInfo {}

  @override
  void performLayout() {
    runLayoutCallback();
    super.performLayout();
  }
}

// The navigation bar where it is drawn ([_BarStand.shift]).
class const _Aside({
  required final ValueListenable<_BarShift> shift,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderAside createRenderObject(BuildContext context) =>
      _RenderAside(shift, rtl: context.isRightToLeft);

  @override
  void updateRenderObject(BuildContext context, _RenderAside renderObject) {
    renderObject.shift = shift;
    renderObject.rtl = context.isRightToLeft;
  }
}

class _RenderAside(
  var ValueListenable<_BarShift> _by, {
  required var bool _rtl,
}) extends RenderProxyBox with RenderMotionFollowMixin {
  this {
    _hear();
  }

  void _hear() => motionFollow.hear([(_by, _shifted)]);

  // Assistive technology is told where the bar is once it is back in place.
  void _shifted() {
    markNeedsPaint();
    if (_by.value == (slide: 0.0, rise: 0.0)) markNeedsSemanticsUpdate();
  }

  ValueListenable<_BarShift> get shift => _by;
  set shift(ValueListenable<_BarShift> value) {
    if (identical(value, _by)) return;
    _by = value;
    _hear();
    markNeedsPaint();
  }

  bool get rtl => _rtl;
  set rtl(bool value) {
    if (value == _rtl) return;
    _rtl = value;
    markNeedsPaint();
  }

  final _offset = LayerHandle<OffsetLayer>();

  Offset get _shift {
    final (:slide, :rise) = _by.value;
    return Offset(slide * size.width * (_rtl ? -1 : 1), rise);
  }

  @override
  void dispose() {
    _offset.layer = null;
    super.dispose();
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(_shift.dx, _shift.dy, 0, 1);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: _shift,
        position: position,
        hitTest: (result, local) => super.hitTest(result, position: local),
      );

  @override
  void paint(PaintingContext context, Offset offset) {
    final shift = _shift;
    if (shift == Offset.zero) {
      _offset.layer = null;
      super.paint(context, offset);
      return;
    }
    final layer = _offset.layer ??= OffsetLayer();
    layer.offset = offset + shift;
    context.pushLayer(layer, super.paint, Offset.zero);
  }
}

/// How close glass items come before they fuse: the spacing of the glass
/// container a bar's capsules share, constant through item changes.
///
/// Measured on an iPhone 16 Pro and the iOS simulator (bars passport,
/// "Container spacing").
const double _fusion = 12;

/// The bar's glass as an app draws it: one container of the toolbar
/// variant over the bar's box, an island per item that draws glass at its
/// slice of its capsule, and a union per capsule. The items draw above, on
/// the bar's own layer, carried by each island's lift.
class const _BarIslands({required final _Bar bar}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (bar.islandsCarry != Offset.zero) {
      bar.islands.carry(bar.islandsCarry);
      bar.islandsCarry = Offset.zero;
    }
    bar
      ..islandsLook = bar.look
      ..carryWidened();
    final placed = [
      for (final capsule in bar.islandLayout)
        for (final (item, slice) in bar.slicesOf(capsule))
          if (bar.hasGlass(item))
            (
              capsule,
              (bar.epochOf(item), capsule.segment, item),
              item,
              slice,
              bar.islandIdentityOf(capsule, item),
            ),
    ];
    _CapsuleUnion unionOf(GlassBarCapsuleLayout capsule, Object item) =>
        _CapsuleUnion(
          bar.epochIn(capsule),
          bar.motion.capsuleOf(item)?.id ?? capsule.id,
          capsule.segment,
        );
    final unions = <_CapsuleUnion, Set<Object>>{};
    for (final (capsule, _, item, _, _) in placed) {
      (unions[unionOf(capsule, item)] ??= {}).add(item);
    }
    bar.hideHeldUnions(unions);
    return IgnorePointer(
      child: GlassContainer(
        spacing: _fusion,
        variant: GlassContainerVariant.toolbar,
        controller: bar.islands,
        child: MotionLayout(
          planner: const _BarIslandsPlanner(),
          layoutBuilder: (context, children) => CustomMultiChildLayout(
            delegate: _SliceLayout({
              for (final (_, id, _, slice, _) in placed)
                id: slice.shift(Offset(0, bar.rowTop)),
            }),
            children: children,
          ),
          children: [
            for (final (capsule, id, item, _, (identity, namespace)) in placed)
              LayoutId(
                key: ValueKey(id),
                id: id,
                child: _Lean(
                  bar: bar,
                  item: item,
                  child: GlassIslandInternal.drawn(
                    id: identity,
                    namespace: namespace,
                    union: unionOf(capsule, item),
                    shape: bar.metricsOf(item).capsuleShape,
                    glass: bar.glassOf(context, item),
                    body: bar.bodyOf(context, item),
                    controller: bar.inputOf(item).island,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The body of a capsule as the app draws it with [builder], in the traits, the
/// theme and the renderer of the page its items are of.
@immutable
class const _CapsuleBody(
  final GlassBarCapsuleBuilder builder, {
  required final GlassBarLook look,
  required final Glass glass,
  required final bool isProminent,
  required final bool isSearchField,
}) extends GlassIslandBody {
  @override
  Widget build(BuildContext context, ValueListenable<GlassFrame> frame) =>
      _asAtPage(
        context,
        look,
        Builder(
          builder: (context) => builder(
            context,
            GlassBarCapsuleDetails(
              frame: frame,
              glass: glass,
              isProminent: isProminent,
              isSearchField: isSearchField,
            ),
          ),
        ),
      );

  @override
  bool operator ==(Object other) =>
      other is _CapsuleBody &&
      other.builder == builder &&
      other.glass == glass &&
      other.isProminent == isProminent &&
      other.isSearchField == isSearchField &&
      other.look.traits == look.traits &&
      other.look.theme == look.theme &&
      other.look.renderer == look.renderer;

  @override
  int get hashCode => Object.hash(builder, glass, isProminent, isSearchField);
}

/// The union the islands of a capsule draw: the capsule's id, in the bar's
/// generation of islands.
@immutable
class const _CapsuleUnion(
  final int epoch,
  final Object id,

  /// The end of the bar the capsule stands at, which its body keeps to as it
  /// leaves; no part of which union it is.
  final Object? segment,
) {
  @override
  bool operator ==(Object other) =>
      other is _CapsuleUnion && other.epoch == epoch && other.id == id;

  @override
  int get hashCode => Object.hash(epoch, id);
}

// Leans an island with its capsule while a finger drags its page
// ([_Bar.leanOf]): by its paint transform alone, so a frame of the drag
// builds and lays out nothing.
class const _Lean({
  required final _Bar bar,
  required final Object item,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderLean createRenderObject(BuildContext context) =>
      _RenderLean(bar, item);

  @override
  void updateRenderObject(BuildContext context, _RenderLean renderObject) =>
      renderObject
        ..bar = bar
        ..item = item;
}

final class _RenderLean(var _Bar _bar, var Object _item)
    extends RenderProxyBox {
  _Bar get bar => _bar;
  set bar(_Bar value) {
    if (identical(value, _bar)) return;
    if (attached) _bar._leanBoxes.remove(this);
    _bar = value;
    if (attached) _bar._leanBoxes.add(this);
    markNeedsPaint();
  }

  Object get item => _item;
  set item(Object value) {
    if (value == _item) return;
    _item = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _bar._leanBoxes.add(this);
  }

  @override
  void detach() {
    _bar._leanBoxes.remove(this);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final lean = _bar.leanOf(_item);
    if (lean == null) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      lean,
      super.paint,
      oldLayer: layer is TransformLayer ? layer! as TransformLayer : null,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_bar.leanOf(_item) case final lean?) transform.multiply(lean);
  }
}

final class _SliceLayout(final Map<Object, Rect> _slices)
    extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    for (final MapEntry(key: id, value: slice) in _slices.entries) {
      layoutChild(id, BoxConstraints.tight(slice.size));
      positionChild(id, slice.topLeft);
    }
  }

  @override
  bool shouldRelayout(_SliceLayout oldDelegate) =>
      !mapEquals(oldDelegate._slices, _slices);
}

class const _BarItem({
  required final _Bar bar,
  // The zones of the band that builds the item: its menu holds the item's.
  required final InputZonesController<Object> zones,
  required final Object id,
  required final _Button button,

  // What a custom item shows.
  final _Content? content,
  super.key,
}) extends StatelessWidget {
  // The item's zone in the bar's InputZones takes its input and speaks for
  // it, so its glyph is not read on its own.
  @override
  Widget build(BuildContext context) {
    switch (button.item) {
      case GlassBarCustomItem():
        return _ItemBox(
          bar: bar,
          id: id,
          page: button.page,
          child: content?.subtree,
        );
      case final GlassBarSearchItem item:
        return _FieldBox(
          bar: bar,
          id: id,
          child: _SearchSlot(bar: bar, id: id, page: button.page, item: item),
        );
      case _:
    }
    return _ItemBox(
      bar: bar,
      id: id,
      page: button.page,
      child: KeptChild(
        around: (glyph) => _buttonOf(context, glyph),
        child: _glyphOf(context, id, button),
      ),
    );
  }

  // The button around [glyph], whose widgets come and go with its parameters
  // and the settings.
  Widget _buttonOf(BuildContext context, Widget glyph) {
    final item = button.item;
    final own = item is GlassBarButton
        ? _asZoomSource(item.zoomSource, glyph)
        : glyph;
    // A filling capsule lays its item out as wide as it stands, or as its glyph
    // where it is fitted; the glyph stands in its middle, as the menu's copy of
    // the capsule draws it.
    final filled = button.fills
        ? Center(widthFactor: button.fitted ? 1 : null, child: own)
        : own;
    final action = _actionOf(button);
    final showsLarge = GlassTextScale.of(context).isAccessibilitySize;
    final drawn = ExcludeSemantics(
      child: showsLarge
          ? InputRegion(
              interactions: bar.inputOf(id).disabledPress,
              enabled: !action.enabled,
              reach: glassButtonReach,
              child: filled,
            )
          : filled,
    );
    // Keyed as Flutter's back buttons are, so `find.backButton()` finds the
    // bar's own and one an app makes of the chevron.
    final isBack =
        button.back != null ||
        item is GlassBarButton && item.icon is GlassBackChevron;
    final found = isBack
        ? KeyedSubtree(key: StandardComponentType.backButton.key, child: drawn)
        : drawn;
    // With what its own page puts beside it: the page over that one has its
    // items in the bar meanwhile, and there the button only goes out.
    if ((item, bar.pageItemsOf(id)) case (
      GlassBarButton(zoomSource: final zoom?),
      final beside?,
    )) {
      giveZoomLook(
        zoom,
        _asAtPage(
          context,
          null,
          _capsuleLook(
            context,
            id,
            of: beside,
            glass: bar.glassOf(context, id),
            body: bar.bodyOf(context, id),
          ),
        ),
        by: id,
      );
    }
    final menu = action.menu;
    final controller = bar.inputOf(id).menu;
    // A menu that goes with its page closes into the item, which may have none
    // on the next.
    if (menu == null && !controller.goesWithPage) return found;
    // The menu's source takes the touches; its keys and focus are the
    // zone's, so it is no stop of its own, and the zone reads it. Its open
    // menu lies in its semantics, so they are read while it shows.
    return _OpenMenuSemantics(
      bar: bar,
      id: id,
      child: ExcludeFocusTraversal(
        child: MenuControlRead(
          controller: controller,
          child: LargeContentScope(
            press: bar.inputOf(id).largeContent,
            shows: showsLarge,
            child: GlassMenuAnchor(
              key: ValueKey(bar.inputOf(id).menuPlace),
              menuChildren: menu ?? const [],
              menuOrder: action.order,
              enabled: menu != null,
              onClose: menu == null ? bar.rebuild : null,
              semanticLabel: item == null ? null : _BandState._labelOf(item),
              controller: controller,
              scalesOnTouch: false,
              sourceOf: (overlay) => bar.menuSource(id, overlay),
              heldSource: zones.sourceOf(id),
              sourceLook: _capsuleLook(context, id),
              sourceGlassBuilder: bar.bodyOf(context, id)?.build,
              child: menu == null
                  ? found
                  : _ItemSource(
                      onPressed: action.onPressed ?? controller.open,
                      input: bar.inputOf(id),
                      child: found,
                    ),
            ),
          ),
        ),
      ),
    );
  }

  // What a button that a page or a sheet zooms out of shares with that goes
  // with the zoom, forth and back.
  static Widget _asZoomSource(MotionSource? source, Widget glyph) =>
      source == null
      ? glyph
      : MatchedZoomScope(
          source: source,
          part: MatchedZoomPart.source,
          child: glyph,
        );

  // The capsule [id] stands in, as a presentation that holds it draws it in
  // the bar's place: the glyphs of its items, those [of] the ones given where
  // any are, over its [glass], or what draws it, [body], where the presentation
  // draws no glass of its own.
  Widget _capsuleLook(
    BuildContext context,
    Object id, {
    Set<Object>? of,
    Glass? glass,
    _CapsuleBody? body,
  }) => _CapsuleLook(
    bar: bar,
    item: id,
    glass: glass,
    body: body,
    glyphs: {
      for (final MapEntry(key: id, value: button) in bar.buttons.entries)
        if (of?.contains(id) ?? true)
          if (button.item case GlassBarButton() || null)
            id: _glyphOf(context, id, button),
    },
  );

  // A finger dims the glyph wherever it is drawn: in the bar, and by what grows
  // out of its capsule. Measured on the iOS 27.3 simulator: a label and a
  // symbol, each alone in its capsule; a prominent button's stays as it is, as
  // it does outside a bar. NEAR: of several in one capsule the pressed one
  // alone.
  Widget _dimming(Object id, Widget glyph, {required bool prominent}) =>
      PressDim(
        dims: !prominent,
        pressed: bar.inputOf(id).dim,
        opacity: PressedLabelMotion.barOpacity,
        child: glyph,
      );

  Widget _glyphOf(BuildContext context, Object id, _Button button) {
    final barLook = bar._lookIn(id);
    final look = barLook?.itemStyle;
    final item = button.item;
    final enabled = _actionOf(button).enabled;
    final prominent = item is GlassBarButton && item.prominent;
    final styled = prominent
        ? look?.prominentForegroundColor ??
              (enabled
                  ? GlassTheme.contentColorOf(context)(
                      bar.prominentTintOf(context, id) ??
                          GlassTheme.tintOf(context),
                    )
                  : _disabledIconColor)
        : look?.foregroundColor?.resolve({
            if (!enabled) WidgetState.disabled,
          });
    final selected = item is GlassBarButton && item.isSelected;
    final own = item is GlassBarButton ? item.tint : null;
    final tint = GlassTheme.tintOf(context, color: own);
    final color = selected && enabled
        ? GlassTheme.contentColorOf(context)(tint)
        : GlassDynamicColor.resolve(
            (enabled && !prominent ? own : null) ??
                styled ??
                (enabled
                    ? GlassTheme.colorsOf(context).label
                    : _disabledIconColor),
            context,
          );
    final scale = glassBarTextScaleOf(context, GlassTextRole.body).inRow;
    final text = scale.resolve(
      barLabelStyleOf(context)
          .copyWith(fontWeight: prominent ? FontWeight.w600 : null)
          .merge(look?.textStyle)
          .copyWith(
            color: styled == null && !enabled
                ? GlassDynamicColor.resolve(_disabledLabelColor, context)
                : color,
          ),
    );
    if (button.back case final back?) {
      final metrics = bar.metrics;
      final rtl = context.isRightToLeft;
      // A title too long for the bar leaves the chevron alone.
      final shown = switch (back.shown) {
        final title?
            when scale
                    .measure(
                      title,
                      text,
                      textDirection: Directionality.of(context),
                      maxLines: 1,
                    )
                    .size
                    .width <=
                _maxBackTitle =>
          title,
        _ => null,
      };
      final row = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: metrics.backChevronInset),
          SizedBox(
            width: metrics.backChevronWidth,
            height: _chevronHeight,
            child: CustomPaint(
              painter: GlassChevronPainter(color: color, pointsLeft: !rtl),
            ),
          ),
          if (shown case final title?) ...[
            SizedBox(width: metrics.backChevronGap),
            Flexible(
              child: ClipRect(
                child: Text(
                  title,
                  style: text.alone,
                  textScaler: scale.scaler,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                ),
              ),
            ),
            SizedBox(width: metrics.backTrailingPadding),
          ] else
            SizedBox(width: metrics.backChevronInset),
        ],
      );
      final drawn = _dimming(id, row, prominent: false);
      final builder = barLook?.itemStyle?.builder;
      if (builder == null) return drawn;
      final item = GlassBarButton(
        icon: const GlassBackChevron(),
        label: shown == null ? null : Text(shown),
        semanticLabel: back.labelIn(context),
        tooltip: back.tooltip,
        onPressed: back.onPressed,
      );
      return _built(
        id,
        builder,
        (states) => GlassBarItemDetails(
          item: item,
          isBackButton: true,
          states: states,
          foregroundColor: color,
          child: drawn,
        ),
        enabled: enabled,
        selected: false,
      );
    }
    final glyph = _dimming(
      id,
      _GlyphMetrics(
        metrics: bar.metrics,
        child: IconTheme.merge(
          data: IconThemeData(size: bar.metrics.iconSize, color: color),
          child: DefaultTextStyle(
            style: text,
            maxLines: 1,
            child: scale.apply(_glyphOfItem(item)!),
          ),
        ),
      ),
      prominent: prominent,
    );
    final badge = item is GlassBarButton ? item.badge : null;
    final drawn = !selected && badge == null
        ? glyph
        : _selectedAndBadged(
            context,
            glyph,
            badge,
            enabled: enabled,
            tint: tint,
            selected: selected,
          );
    final builder = barLook?.itemStyle?.builder;
    if (builder == null || item is! GlassBarButton) return drawn;
    return _built(
      id,
      builder,
      (states) => GlassBarItemDetails(
        item: item,
        states: states,
        foregroundColor: color,
        child: drawn,
      ),
      enabled: enabled,
      selected: selected,
    );
  }

  // What the app builds in the place of the button [id], again as its states
  // change.
  Widget _built(
    Object id,
    GlassBarItemBuilder builder,
    GlassBarItemDetails Function(Set<WidgetState> states) details, {
    required bool enabled,
    required bool selected,
  }) => zones.withStates(
    id,
    (context, zone) => builder(
      context,
      details(_itemStates(zone, enabled: enabled, selected: selected)),
    ),
  );

  Widget _selectedAndBadged(
    BuildContext context,
    Widget glyph,
    Widget? badge, {
    required bool enabled,
    required Color tint,
    required bool selected,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (selected)
          Positioned(
            left: -bar.metrics.selectedIndicatorOutset,
            right: -bar.metrics.selectedIndicatorOutset,
            top: 0,
            bottom: 0,
            child: OverflowBox(
              minHeight: bar.metrics.selectedIndicatorHeight,
              maxHeight: bar.metrics.selectedIndicatorHeight,
              child: SizedBox.expand(
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: enabled
                        ? tint
                        : GlassDynamicColor.resolve(
                            GlassColors.tertiarySystemFill,
                            context,
                          ),
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
            ),
          ),
        glyph,
        if (badge != null)
          PositionedDirectional(
            end: -bar.metrics.badgeOffset.dx,
            top: -bar.metrics.badgeOffset.dy,
            child: FractionalTranslation(
              translation: Offset(context.isRightToLeft ? -0.5 : 0.5, -0.5),
              child: badge,
            ),
          ),
      ],
    );
  }

  static const double _chevronHeight = 23;

  // The widest a back button's title shows: a wider one leaves the chevron
  // alone (214 points showed, 251.67 did not; iOS 27.2 simulator).
  static const double _maxBackTitle = 250;

  // UIKit tints a disabled item, icon, title and prominent glyph alike,
  // tertiaryLabel (0.698 and 0.549 under Increase Contrast), which the
  // bar's glass renders far dimmer on a label than on an icon; these draw
  // the measured peaks over the capsule (bars passport, disabled items;
  // iOS 27.2 simulator under Increase Contrast).
  static const _disabledIconColor = GlassDynamicColor.withBrightnessAndContrast(
    color: Color(0x55000000),
    darkColor: Color(0x3CFFFFFF),
    highContrastColor: Color(0x8A000000),
    darkHighContrastColor: Color(0x7FFFFFFF),
  );
  static const _disabledLabelColor =
      GlassDynamicColor.withBrightnessAndContrast(
        color: Color(0x19000000),
        darkColor: Color(0x12FFFFFF),
        highContrastColor: Color(0x4D000000),
        darkHighContrastColor: Color(0x31FFFFFF),
      );
}

/// The glyphs of [item]'s capsule, each where it stands in the capsule, over
/// the capsule's [glass] if given: what rides the capsule's shape as it
/// shrinks into a menu, whose own glass is the capsule's, and what a page or
/// sheet zoomed out of the item draws as it grows out of the capsule and
/// lands in it. An item with a custom view has no copy to ride it, so it is
/// left out.
class const _CapsuleLook({
  required final _Bar bar,
  required final Object item,
  required final Map<Object, Widget> glyphs,
  final Glass? glass,

  /// What draws the capsule in the place of its [glass], or null for the glass.
  final _CapsuleBody? body,
}) extends StatelessWidget implements MenuFadingLook {
  @override
  double get presence => switch (bar._capsuleOf(item)) {
    null => 0,
    BarCapsuleFrame(leaving: false) => 1,
    BarCapsuleFrame(apart: true, :final opacity) => opacity,
    // One that rides into another of its bar stays whole to its end there, as
    // the items in it fade.
    BarCapsuleFrame() => bar.itemFrames[item]?.presence ?? 0,
  };

  @override
  double get glassPresence =>
      bar.menuGlassPresence(item) * (bar.fade?.value ?? 1);

  @override
  Widget build(BuildContext context) {
    final size = bar.capsuleSize(item);
    if (size == null) return const SizedBox.shrink();
    final items = [
      for (final (id, _) in bar.lookItems(item))
        if (glyphs.containsKey(id)) id,
    ];
    return SizedBox.fromSize(
      size: size,
      child: Stack(
        children: [
          if (glass case final glass?)
            Positioned.fill(
              child: switch (body) {
                final body? => body.build(
                  context,
                  StillGlassFrame(
                    GlassFrame(shape: bar.metricsOf(item).capsuleShape),
                  ),
                ),
                null => GlassSurface(
                  glass: glass,
                  shape: bar.metricsOf(item).capsuleShape,
                  child: const SizedBox.expand(),
                ),
              },
            ),
          Positioned.fill(
            child: _CapsuleFlow(
              delegate: _CapsuleItems(
                bar,
                item,
                items,
                source: MenuLookScope.maybeOf(context),
              ),
              children: [
                for (final id in items)
                  KeyedSubtree(
                    key: ValueKey(id),
                    child: glass == null
                        ? _ItemCopy(bar: bar, id: id, child: glyphs[id])
                        : glyphs[id]!,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Draws the items of a capsule in the middle of its look. The capsule may take
/// or lose items while it is held: each of those is as the bar's motion has it
/// now.
class _CapsuleItems(
  final _Bar bar,

  /// An item of the capsule.
  final Object item,

  /// The item each child draws.
  final List<Object> ids, {

  /// What the menu that draws the look has of the capsule. Null where a page or
  /// a sheet draws it, as it grows out of the capsule and lands in it: with the
  /// items it had and will have, whole, however far the bars are on their way
  /// from one page to the other.
  required final ValueListenable<MenuSource>? source,
}) extends FlowDelegate {
  this : super(repaint: Listenable.merge([bar.frames.inFrame, source]));

  // As the bar lays it out: a title item in the room its capsule leaves it,
  // and any other as wide as its content, as a column's button is narrower
  // than the chevron with the space around it.
  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) {
    final id = ids[i];
    final height = bar.itemFrames[id]?.size.height ?? constraints.maxHeight;
    return bar.buttons[id]?.fills ?? false
        ? bar.contentRoomOf(id).loosen().copyWith(maxHeight: height)
        : BoxConstraints(maxHeight: height);
  }

  /// Where the item [id], laid out at [child], is drawn in a look of [size]
  /// now, and how much of it shows.
  ({Matrix4 transform, double opacity})? _poseOf(
    Object id,
    Size child, {
    required Size size,
  }) {
    final capsule = bar._lookCapsuleOf(item);
    final frame = bar.itemFrames[id];
    final center = bar
        .lookItems(item)
        .where((each) => each.$1 == id)
        .firstOrNull
        ?.$2;
    if (capsule == null || frame == null || center == null) return null;
    final at =
        size.center(center) -
        switch (source) {
          final source? => bar.menuLookMiddle(item, capsule, source.value),
          null => capsule.rect.size.center(Offset.zero),
        };
    final zooms = source == null;
    final leaves = bar.itemFrames[item]?.leaving ?? false;
    final half = child.center(Offset.zero);
    // The next page's, which its own bar draws.
    if (zooms && leaves && !frame.leaving && !capsule.leaving) return null;
    final share = 1 - (bar.motion.handedOf(id) ?? 0.0);
    if (capsule.leaving || zooms && (leaves || !frame.leaving)) {
      final corner = at - half;
      return (
        transform: Matrix4.translationValues(corner.dx, corner.dy, 0),
        opacity: share,
      );
    }
    if (frame.presence <= 0) return null;
    return (
      transform: Matrix4.translationValues(at.dx, at.dy, 0)
        ..rotateZ(frame.rotation)
        ..scaleByDouble(frame.scale, frame.scale, 1, 1)
        ..translateByDouble(-half.dx, -half.dy, 0, 1),
      opacity: frame.presence * share,
    );
  }

  @override
  void paintChildren(FlowPaintingContext context) {
    for (final (i, id) in ids.indexed) {
      final pose = _poseOf(id, context.getChildSize(i)!, size: context.size);
      if (pose == null) continue;
      context.paintChild(i, opacity: pose.opacity, transform: pose.transform);
    }
  }

  @override
  bool shouldRepaint(_CapsuleItems oldDelegate) => true;

  @override
  bool shouldRelayout(_CapsuleItems oldDelegate) => true;
}

/// The items of a capsule's look, told apart from a [Flow] by where they are
/// between two paints: a [Flow] has each where it painted it last, and nowhere
/// before its first paint, and what follows an item, as a `Matched` in it does,
/// asks before the frame's paint.
class const _CapsuleFlow({
  required _CapsuleItems super.delegate,
  required super.children,
}) extends Flow {
  this : super.unwrapped(clipBehavior: Clip.none);

  @override
  _RenderCapsuleFlow createRenderObject(BuildContext context) =>
      _RenderCapsuleFlow(delegate: delegate, clipBehavior: clipBehavior);
}

class _RenderCapsuleFlow({required super.delegate, super.clipBehavior})
    extends RenderFlow {
  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final items = delegate as _CapsuleItems;
    var i = 0;
    for (
      var before = childBefore(child);
      before != null;
      before = childBefore(before)
    ) {
      i++;
    }
    final pose = items._poseOf(items.ids[i], child.size, size: size);
    if (pose != null) transform.multiply(pose.transform);
  }
}

/// The chevron of a back button as a bar item's icon, in the icon theme's
/// color and pointing to the leading edge, for an item that goes back where
/// the bar gives no back button, such as the first page of a column's
/// navigator:
///
/// ```dart
/// GlassBarItem(
///   icon: const GlassBackChevron(),
///   semanticLabel: GlassLocalizations.of(context).backButtonLabel,
///   onPressed: () => Navigator.of(context).maybePop(),
/// )
/// ```
///
/// See also:
///
///  * [GlassNavigationBar], whose back button draws it.
///  * [GlassBarButton], the item to put it in.
class const GlassBackChevron({super.key}) extends StatelessWidget {
  /// Creates the chevron.
  this;

  @override
  Widget build(BuildContext context) => SizedBox(
    width:
        (context.dependOnInheritedWidgetOfExactType<_GlyphMetrics>()?.metrics ??
                GlassTheme.styleOf<GlassNavigationBarStyle>(context)?.metrics ??
                GlassBarMetrics.navigation)
            .backChevronWidth,
    height: _BarItem._chevronHeight,
    child: CustomPaint(
      painter: GlassChevronPainter(
        color: glyphColorOf(context),
        pointsLeft: !context.isRightToLeft,
      ),
    ),
  );
}

// The metrics of the bar a glyph stands in, which a [GlassBackChevron] in
// the glyph takes before the theme's.
class const _GlyphMetrics({
  required final GlassBarMetrics metrics,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_GlyphMetrics oldWidget) =>
      metrics != oldWidget.metrics;
}

/// The overflow button's glyph: three dots, as iOS draws SF Symbols'
/// `ellipsis` at the bar's 17 point symbols (dots 3.42 across, 6.67 apart,
/// measured from the symbol), in a box 24 wide that pads the button to
/// UIKit's 38.
class const _MoreGlyph() extends StatelessWidget {
  static const double _width = 24;
  static const double _dot = 3.42;
  static const double _pitch = 6.67;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _width,
    height: IconTheme.of(context).size,
    child: CustomPaint(painter: _DotsPainter(glyphColorOf(context))),
  );
}

class const _DotsPainter(final Color color) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()..color = color;
    for (final i in const [-1, 0, 1]) {
      canvas.drawCircle(
        center + Offset(i * _MoreGlyph._pitch, 0),
        _MoreGlyph._dot / 2,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DotsPainter oldDelegate) => oldDelegate.color != color;
}
