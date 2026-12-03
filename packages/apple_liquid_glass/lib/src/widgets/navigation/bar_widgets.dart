part of 'bar.dart';

class _LinkScope extends InheritedWidget {
  const _LinkScope({required this.link, required super.child});

  final GlassPageBarLink? link;

  @override
  bool updateShouldNotify(_LinkScope oldWidget) => false;
}

/// Gives the bars under it bars of their own, which draw in their own box
/// as bars outside any glass page route do, apart from the bars of the
/// page around them: for a column of a page that has bars of its own.
@internal
class GlassOwnBars extends StatelessWidget {
  /// Gives the bars of [child] bars of their own.
  const GlassOwnBars({required this.child, super.key});

  /// The content whose bars are its own.
  final Widget child;

  @override
  Widget build(BuildContext context) => _LinkScope(link: null, child: child);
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
@internal
class GlassBarSlot extends StatefulWidget {
  /// Gives [link]'s page a slot around [child].
  const GlassBarSlot({required this.link, required this.child, super.key});

  /// The page's link.
  final GlassPageBarLink link;

  /// The page's content.
  final Widget child;

  @override
  State<GlassBarSlot> createState() => _GlassBarSlotState();
}

class _GlassBarSlotState extends State<GlassBarSlot> {
  final _portal = OverlayPortalController();
  final _toolbarPortal = OverlayPortalController();
  ValueListenable<GlassPageBarLink?>? _painter;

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
        ? KeyedSubtree(
            key: key,
            child: GlassBarView(host: host, kind: kind),
          )
        : const SizedBox.shrink();
    // A portal reads its overlay child as a child of its own child's node,
    // ordered by where they stand, and each overlay child covers the whole
    // screen: the page's node starts at the bar's row, under the status bar,
    // so the navigation bar comes before it, and ends a point short of the
    // bottom, so the toolbar comes after it.
    return _LinkScope(
      link: link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) =>
            bar(GlassBarKind.navigation, host.viewKey),
        child: _PageSemantics(
          top: math.max(1, BarRoom.rowTopOf(context)),
          child: OverlayPortal(
            controller: _toolbarPortal,
            overlayChildBuilder: (context) =>
                bar(GlassBarKind.toolbar, host.toolbarViewKey),
            child: _PageSemantics(bottom: 1, child: widget.child),
          ),
        ),
      ),
    );
  }
}

/// The node of a page under its bars, [top] points short of its box's top
/// and [bottom] short of its bottom.
class _PageSemantics extends SingleChildRenderObjectWidget {
  const _PageSemantics({required super.child, this.top = 0, this.bottom = 0});

  final double top;
  final double bottom;

  @override
  _RenderPageSemantics createRenderObject(BuildContext context) =>
      _RenderPageSemantics(top: top, bottom: bottom);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPageSemantics renderObject,
  ) => renderObject
    ..top = top
    ..bottom = bottom;
}

class _RenderPageSemantics extends RenderProxyBox {
  _RenderPageSemantics({required this._top, required this._bottom});

  double _top;
  double get top => _top;
  set top(double value) {
    if (value == _top) return;
    _top = value;
    markNeedsSemanticsUpdate();
  }

  double _bottom;
  double get bottom => _bottom;
  set bottom(double value) {
    if (value == _bottom) return;
    _bottom = value;
    markNeedsSemanticsUpdate();
  }

  @override
  Rect get semanticBounds {
    final top = math.min(_top, size.height);
    return Rect.fromLTRB(
      0,
      top,
      size.width,
      math.max(top, size.height - _bottom),
    );
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..isSemanticBoundary = true
      ..explicitChildNodes = true;
  }
}

/// The bars of [host]: the navigation bar's row under the status bar and
/// the toolbar's row 28 points above the screen's bottom (24 in a window
/// compact in height), under a keyboard as a [GlassToolbar] stands, each
/// with its capsules and their buttons; with [only], that bar alone,
/// filling the box it is given.
///
/// Each bar builds in a [LayoutBuilder], so a page that declares while it
/// builds reaches it in the same frame.
@internal
class GlassBarView extends StatelessWidget {
  /// Creates the view of [host].
  const GlassBarView({
    required this.host,
    this.only,
    this.sides,
    this.kind,
    super.key,
  }) : assert(only == null || sides != null, 'One bar needs its sides');

  /// The bars.
  final GlassBarHost host;

  /// The one bar to draw in its place on the screen, or null for both.
  final GlassBarKind? kind;

  /// The one bar to draw in the given box, or null for both in their
  /// places on the screen.
  final GlassBarKind? only;

  /// Where [only]'s items stand from the box's sides ([BarRoom.sidesOf]).
  final BarSides? sides;

  @override
  Widget build(BuildContext context) {
    for (final bar in host._bars.values) {
      bar.tint = GlassTheme.tintOf(
        context,
        bar.itemStyleOf(context)?.prominentColor,
      );
      bar.disabledTint = GlassDynamicColor.resolve(
        GlassColors.systemGray4,
        context,
      );
    }
    final only = this.only;
    if (only != null) {
      final bar = host._bars[only]!;
      final sides = this.sides!;
      final inset = bar.kind == GlassBarKind.navigation
          ? BarRoom.navigationInsetOf(context)
          : GlassToolbar.sideInset;
      return Padding(
        padding: EdgeInsets.only(
          left: sides.left - inset,
          right: sides.right - inset,
        ),
        child: _Band(bar: bar),
      );
    }
    final navigation = host._bars[GlassBarKind.navigation]!;
    final toolbar = host._bars[GlassBarKind.toolbar]!;
    final (:top, sides: row) = BarRoom.navigationRowOf(context);
    final bottom = BarRoom.sidesOf(context, inset: toolbar.sideInset);
    final kind = this.kind;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (kind != GlassBarKind.toolbar)
          Positioned(
            top: top,
            left: row.left - BarRoom.navigationInsetOf(context),
            right: row.right - BarRoom.navigationInsetOf(context),
            height: GlassNavigationBar.heightOf(context),
            child: _Aside(
              slide: host.slide,
              rise: host.rise,
              child: _Band(bar: navigation),
            ),
          ),
        if (kind != GlassBarKind.navigation)
          Positioned(
            bottom: 0,
            left: bottom.left - toolbar.sideInset,
            right: bottom.right - toolbar.sideInset,
            child: Padding(
              padding: EdgeInsets.only(
                bottom: BarRoom.bottomOf(
                  context,
                  inset: GlassToolbar.bottomInsetOf(context),
                ),
              ),
              child: SizedBox(
                height: GlassToolbar.heightOf(context),
                child: _Band(bar: toolbar),
              ),
            ),
          ),
      ],
    );
  }
}

/// Cuts off what moves above the clipped box's top, and nothing below: a
/// pulled large title still follows the content down.
@internal
class BelowTop extends CustomClipper<Rect> {
  /// Creates the clipper.
  const BelowTop();

  @override
  Rect getClip(Size size) => const Rect.fromLTRB(-100000, 0, 100000, 100000);

  @override
  bool shouldReclip(BelowTop oldClipper) => false;
}

// One bar's row: its glass and its buttons, rebuilt during its layout. It
// owns the zones of the bar's items while it shows them.
class _Band extends StatefulWidget {
  const _Band({required this.bar});

  final _Bar bar;

  @override
  State<_Band> createState() => _BandState();
}

class _BandState extends State<_Band> {
  final _zones = InputZonesController<Object>();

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
    oldWidget.bar.letGo(_zones);
    bar.zones = _zones;
  }

  @override
  void dispose() {
    bar.letGo(_zones);
    _zones.dispose();
    super.dispose();
  }

  InputZone<Object> _zoneOf(BuildContext context, Object id, _Button button) {
    final input = bar.inputOf(id);
    final item = button.item;
    final action = _actionOf(button);
    final menu = action.menu != null;
    input.onPressed = action.onPressed;
    final hold = menu && action.onPressed != null;
    return InputZone<Object>(
      id: id,
      interactions: menu ? input.menuSource : input.press,
      enabled: action.enabled,
      reach: glassButtonReach,
      semantics: SemanticsProperties(
        label: switch (button.back) {
          final back? => back.labelIn(context),
          null => _labelOf(item!),
        },
        button: true,
        expanded: menu ? bar.menuShows(id) : null,
        onLongPress: hold ? input.menu.open : null,
      ),
    );
  }

  // An item's title, as UIKit's: what screen readers say and its overflow
  // row shows, the label's text even where the icon is what the bar draws.
  static String? _labelOf(GlassBarItem item) => switch (item) {
    GlassBarButton(:final semanticLabel, :final label, :final icon) ||
    GlassBarProminentButton(
      :final semanticLabel,
      :final label,
      :final icon,
    ) => semanticLabel ?? glassLabelTextOf(label) ?? glassLabelTextOf(icon),
    GlassBarCustomItem() => null,
  };

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      bar.view = context as Element;
      bar.moreLabel = GlassLocalizations.of(context).moreLabel;
      final roster = bar.roster();
      bar.keepInputs(roster.keys);
      bar.grow(roster.length + 2);
      final items = InputZones<Object>(
        // An item no page declares any more is leaving: it gets no zone,
        // which also keeps a hidden zone's stale semantics out of a bar
        // that moves to another route's overlay.
        zones: [
          for (final MapEntry(key: id, value: button) in roster.entries)
            if (button.item is! GlassBarCustomItem &&
                bar.measuredIds.contains(id))
              _zoneOf(context, id, button),
        ],
        frameOf: bar.zoneFrameOf,
        frames: bar.frames,
        controller: _zones,
        excludeChildSemantics: false,
        child: _BarItems(
          bar: bar,
          zones: _zones,
          children: [
            for (final MapEntry(key: id, value: button) in roster.entries)
              _BarItem(
                key: ValueKey(id),
                bar: bar,
                zones: _zones,
                id: id,
                button: button,
              ),
          ],
        ),
      );
      return MotionScope(
        motion: bar.motion,
        child: RepaintBoundary(
          child: Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              if (bar.kind == GlassBarKind.toolbar)
                _ToolbarIslands(bar: bar)
              else ...[
                _Surfaces(
                  frames: bar.container,
                  merge: const GlassMerge.spacing(GlassToolbar.fusion),
                ),
                _Surfaces(frames: bar.apart, merge: const GlassMerge.none()),
              ],
              if (bar.fade case final fade?)
                MotionTransition(opacity: fade, child: items)
              else
                items,
            ],
          ),
        ),
      );
    },
  );
}

// The navigation bar a width aside by [slide] while a page that hides it
// comes or goes, and [rise] points above its place while the toolbar's
// search has it out of the way.
class _Aside extends SingleChildRenderObjectWidget {
  const _Aside({required this.slide, required this.rise, required super.child});

  final ValueListenable<double> slide;
  final ValueListenable<double> rise;

  @override
  _RenderAside createRenderObject(BuildContext context) =>
      _RenderAside(slide, rise, rtl: context.isRightToLeft);

  @override
  void updateRenderObject(BuildContext context, _RenderAside renderObject) {
    renderObject.slide = slide;
    renderObject.rise = rise;
    renderObject.rtl = context.isRightToLeft;
  }
}

class _RenderAside extends RenderProxyBox {
  _RenderAside(this._slide, this._rise, {required this._rtl});

  ValueListenable<double> _rise;
  ValueListenable<double> get rise => _rise;
  set rise(ValueListenable<double> value) {
    if (identical(value, _rise)) return;
    if (attached) {
      _rise.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _rise = value;
    markNeedsPaint();
  }

  ValueListenable<double> _slide;
  ValueListenable<double> get slide => _slide;
  set slide(ValueListenable<double> value) {
    if (identical(value, _slide)) return;
    if (attached) {
      _slide.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _slide = value;
    markNeedsPaint();
  }

  bool _rtl;
  bool get rtl => _rtl;
  set rtl(bool value) {
    if (value == _rtl) return;
    _rtl = value;
    markNeedsPaint();
  }

  final _offset = LayerHandle<OffsetLayer>();

  Offset get _shift =>
      Offset(_slide.value * size.width * (_rtl ? -1 : 1), _rise.value);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _slide.addListener(markNeedsPaint);
    _rise.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _slide.removeListener(markNeedsPaint);
    _rise.removeListener(markNeedsPaint);
    super.detach();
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

// WIP, bars-on-public-islands U6 spike: the toolbar's glass as an app
// draws it, one container of the toolbar variant, an island per item at its
// slice of its capsule and a union per capsule; the items still draw on the
// bar's own layer above.
class _ToolbarIslands extends StatelessWidget {
  const _ToolbarIslands({required this.bar});

  final _Bar bar;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: GlassContainer(
      spacing: GlassToolbar.fusion,
      variant: GlassContainerVariant.toolbar,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          for (final capsule in bar.islandLayout)
            if (!bar.bare.contains(capsule.id))
              for (final (item, box) in _slices(capsule))
                Positioned.fromRect(
                  key: ValueKey((capsule.segment, item)),
                  rect: box,
                  child: GlassIsland(
                    id: (capsule.segment, item),
                    union: bar.motion.capsuleOf(item)?.id ?? capsule.id,
                    glass: Glass.regular(
                      tint: switch (bar.prominent[capsule.id]) {
                        true => bar.tint,
                        false => bar.disabledTint,
                        null => null,
                      },
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
        ],
      ),
    ),
  );

  // Each item's box: its capsule cut between its items, so the union of
  // the boxes is the capsule.
  static List<(Object, Rect)> _slices(GlassBarCapsuleLayout capsule) {
    final items = [...capsule.items]
      ..sort((a, b) => a.rect.left.compareTo(b.rect.left));
    final rect = capsule.rect;
    return [
      for (var k = 0; k < items.length; k++)
        (
          items[k].id,
          Rect.fromLTRB(
            k == 0
                ? rect.left
                : (items[k - 1].rect.right + items[k].rect.left) / 2,
            rect.top,
            k == items.length - 1
                ? rect.right
                : (items[k].rect.right + items[k + 1].rect.left) / 2,
            rect.bottom,
          ),
        ),
    ];
  }
}

class _Surfaces extends StatelessWidget {
  const _Surfaces({required this.frames, required this.merge});

  final List<ValueNotifier<GlassFrame>> frames;
  final GlassMerge merge;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: GlassGroup(
      merge: merge,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          for (final frame in frames)
            GlassSurface.written(
              frame: frame,
              child: const SizedBox.expand(),
            ),
        ],
      ),
    ),
  );
}

class _BarItem extends StatelessWidget {
  const _BarItem({
    required this.bar,
    required this.zones,
    required this.id,
    required this.button,
    super.key,
  });

  final _Bar bar;

  // The zones of the band that builds the item: its menu holds the item's.
  final InputZonesController<Object> zones;
  final Object id;
  final _Button button;

  // The item's zone in the bar's InputZones takes its input and speaks for
  // it, so its glyph is not read on its own.
  @override
  Widget build(BuildContext context) {
    if (button.item case GlassBarCustomItem(:final child)) {
      return _ItemBox(id: id, child: child);
    }
    final item = button.item;
    final glyph = ExcludeSemantics(child: _glyphOf(context, button));
    final zoom = item is GlassBarButton ? item.zoomSource : null;
    final content = zoom == null
        ? glyph
        : GlassZoomSource(
            source: zoom,
            borderRadius: _metricsOf(context).buttonHeight / 2,
            child: glyph,
          );
    final action = _actionOf(button);
    final menu = action.menu;
    if (menu == null) return _ItemBox(id: id, child: content);
    // The menu's source takes the touches; its keys and focus are the
    // zone's, so it is no stop of its own. Its open menu lies in its
    // semantics, so they are read while it shows.
    return _ItemBox(
      id: id,
      child: _OpenMenuSemantics(
        bar: bar,
        id: id,
        child: ExcludeFocusTraversal(
          child: GlassMenuAnchorInternal.create(
            menuChildren: menu,
            order: action.order,
            semanticLabel: _BandState._labelOf(item!),
            controller: bar.inputOf(id).menu,
            scalesOnPress: false,
            sourceOf: (overlay) => bar.menuSource(id, overlay),
            heldSource: zones.sourceOf(id),
            sourceLook: _CapsuleLook(
              bar: bar,
              item: id,
              glyphs: {
                for (final MapEntry(key: id, value: button)
                    in bar.buttons.entries)
                  if (button.item is! GlassBarCustomItem)
                    id: _glyphOf(context, button),
              },
            ),
            child: _ItemSource(
              onPressed: action.onPressed ?? bar.inputOf(id).menu.open,
              semanticLabel: _BandState._labelOf(item),
              child: content,
            ),
          ),
        ),
      ),
    );
  }

  // The bar's buttons in the window of [context]: the bar learns them at
  // its first layout, after its items first build.
  GlassBarMetrics _metricsOf(BuildContext context) => bar.metricsAt(context);

  Widget _glyphOf(BuildContext context, _Button button) {
    final look = bar.itemStyleOf(context);
    final item = button.item;
    final enabled = _actionOf(button).enabled;
    final prominent = item is GlassBarProminentButton;
    final styled = prominent
        ? look?.prominentForegroundColor ??
              (enabled
                  ? GlassTheme.contentColorOf(context)(bar.tint!)
                  : _disabledIconColor)
        : look?.foregroundColor?.resolve({
            if (!enabled) WidgetState.disabled,
          });
    final selected = item is GlassBarButton && item.selected;
    final own = item is GlassBarButton ? item.tint : null;
    final tint = GlassTheme.tintOf(context, own);
    final color = selected && enabled
        ? GlassTheme.contentColorOf(context)(tint)
        : GlassDynamicColor.resolve(
            (enabled ? own : null) ??
                styled ??
                (enabled
                    ? GlassTheme.labelColorOf(context)
                    : _disabledIconColor),
            context,
          );
    final text = GlassTextScale.of(context).resolve(
      barLabelStyle
          .copyWith(fontWeight: prominent ? FontWeight.w600 : null)
          .merge(look?.textStyle)
          .copyWith(
            color: styled == null && !enabled
                ? GlassDynamicColor.resolve(_disabledLabelColor, context)
                : color,
          ),
    );
    if (button.back case final back?) {
      final metrics = _metricsOf(context);
      final rtl = context.isRightToLeft;
      // A title too long for the bar leaves the chevron alone.
      final shown = switch (back.shown) {
        final title?
            when GlassTextScale.of(context)
                    .measure(
                      title,
                      barLabelStyle,
                      textDirection: Directionality.of(context),
                      maxLines: 1,
                    )
                    .size
                    .width <=
                _maxBackTitle =>
          title,
        _ => null,
      };
      return Row(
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
            Text(title, style: text, maxLines: 1),
            SizedBox(width: metrics.backTrailingPadding),
          ] else
            SizedBox(width: metrics.backChevronInset),
        ],
      );
    }
    final glyph = IconTheme.merge(
      data: IconThemeData(size: _metricsOf(context).iconSize, color: color),
      child: DefaultTextStyle(
        style: text,
        maxLines: 1,
        child: _glyphOfItem(item)!,
      ),
    );
    final badge = item is GlassBarButton ? item.badge : null;
    if (!selected && badge == null) return glyph;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (selected)
          Positioned(
            left: -_selectedOutset,
            right: -_selectedOutset,
            top: 0,
            bottom: 0,
            child: OverflowBox(
              minHeight: _selectedHeight,
              maxHeight: _selectedHeight,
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
            end: -_badgeOutset.dx,
            top: -_badgeOutset.dy,
            child: FractionalTranslation(
              translation: Offset(context.isRightToLeft ? -0.5 : 0.5, -0.5),
              child: badge,
            ),
          ),
      ],
    );
  }

  // A selected item's capsule: 7 points past its glyph at each side and
  // 35.33 tall (iOS 27.2 simulator).
  static const double _selectedOutset = 7;
  static const double _selectedHeight = 35.33;

  // Where a badge's center stands from the glyph's trailing top corner
  // (iOS 27.2 simulator).
  static const _badgeOutset = Offset(2.83, 2.5);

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

/// The glyphs of [item]'s capsule, each where it stands in the capsule: what
/// rides the capsule's shape as it shrinks into a menu. An item with a custom
/// view has no copy to ride it, so it is left out.
class _CapsuleLook extends StatelessWidget {
  const _CapsuleLook({
    required this.bar,
    required this.item,
    required this.glyphs,
  });

  final _Bar bar;
  final Object item;
  final Map<Object, Widget> glyphs;

  @override
  Widget build(BuildContext context) {
    final size = bar.capsuleSize(item);
    if (size == null) return const SizedBox.shrink();
    return SizedBox.fromSize(
      size: size,
      child: Stack(
        children: [
          for (final (id, rect) in bar.capsuleItems(item))
            if (glyphs[id] case final glyph?)
              Positioned.fromRect(
                rect: rect,
                child: Center(child: glyph),
              ),
        ],
      ),
    );
  }
}

/// The chevron of a back button as a bar item's icon, in the icon theme's
/// color and pointing to the leading edge, for an item that goes back where
/// the bar gives no back button, such as the first page of a column's
/// navigator:
///
/// ```dart
/// GlassBarButton(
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
class GlassBackChevron extends StatelessWidget {
  /// Creates the chevron.
  const GlassBackChevron({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    width:
        GlassNavigationBarStyle.maybeOf(context)?.metrics?.backChevronWidth ??
        GlassBarMetrics.navigation.backChevronWidth,
    height: _BarItem._chevronHeight,
    child: CustomPaint(
      painter: GlassChevronPainter(
        color: IconTheme.of(context).color ?? GlassTheme.labelColorOf(context),
        pointsLeft: !context.isRightToLeft,
      ),
    ),
  );
}

/// The overflow button's glyph: three dots, as iOS draws SF Symbols'
/// `ellipsis` at the bar's 17 point symbols (dots 3.42 across, 6.67 apart,
/// measured from the symbol), in a box 24 wide that pads the button to
/// UIKit's 38.
class _MoreGlyph extends StatelessWidget {
  const _MoreGlyph();

  static const double _width = 24;
  static const double _dot = 3.42;
  static const double _pitch = 6.67;

  @override
  Widget build(BuildContext context) {
    final icon = IconTheme.of(context);
    return SizedBox(
      width: _width,
      height: icon.size,
      child: CustomPaint(
        painter: _DotsPainter(icon.color ?? const Color(0xFF000000)),
      ),
    );
  }
}

class _DotsPainter extends CustomPainter {
  const _DotsPainter(this.color);

  final Color color;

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
