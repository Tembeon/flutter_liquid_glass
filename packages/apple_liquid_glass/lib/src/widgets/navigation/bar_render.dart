part of 'bar.dart';

class const _BarItems({
  required final _Bar bar,
  required final InputZonesController<Object> zones,
  required final double sideInset,
  required final double bottomInset,
  required super.children,
}) extends MultiChildRenderObjectWidget {
  @override
  _RenderBarItems createRenderObject(BuildContext context) => _RenderBarItems(
    bar,
    rtl: context.isRightToLeft,
    sideInset: sideInset,
    bottomInset: bottomInset,
    zones: zones,
    look: GlassHighlightLook.of(context),
  )..following = followsMotion(context);

  // The bar rebuilds only for a change, which its layout applies.
  @override
  void updateRenderObject(BuildContext context, _RenderBarItems renderObject) {
    renderObject.rtl = context.isRightToLeft;
    renderObject.sideInset = sideInset;
    renderObject.bottomInset = bottomInset;
    renderObject.zones = zones;
    renderObject.look = GlassHighlightLook.of(context);
    renderObject.following = followsMotion(context);
    renderObject.markNeedsLayout();
  }
}

class _ItemData() extends ContainerBoxParentData<RenderBox> {}

/// Lays the bar's buttons out to measure them, hands the widths to the
/// host, and paints each where the host's motion puts it: moved, scaled,
/// faded and blurred, without a layout per frame, with the keyboard focus
/// ring and the hover response of its zone by the rule of
/// [GlassHighlights]: the ring outside the button's capsule, the hover a
/// glass body's wash over it (approximations, not measured). The zones
/// take the buttons' input; a custom item's own widget is hit, and read
/// by assistive technology, while its zone frame is live.
class _RenderBarItems(
  final _Bar bar, {
  required var bool _rtl,
  required var double _sideInset,
  required var double _bottomInset,
  required var InputZonesController<Object> _zones,
  required var GlassHighlightLook _look,
}) extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ItemData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ItemData>,
        MotionResolveHost,
        RenderMotionFollowMixin {
  // The frame in which the bar was laid out first since it came into sight, or
  // null out of sight.
  double? _seenFrom;

  bool get rtl => _rtl;
  set rtl(bool value) {
    if (value == _rtl) return;
    _rtl = value;
    markNeedsLayout();
  }

  double get sideInset => _sideInset;
  set sideInset(double value) {
    if (value == _sideInset) return;
    _sideInset = value;
    markNeedsLayout();
  }

  double get bottomInset => _bottomInset;
  set bottomInset(double value) {
    if (value == _bottomInset) return;
    _bottomInset = value;
    markNeedsLayout();
  }

  InputZonesController<Object> get zones => _zones;
  set zones(InputZonesController<Object> value) {
    if (identical(value, _zones)) return;
    _zones = value;
    for (final MapEntry(key: id, value: highlight) in _shown.entries) {
      highlight.statesListenable = value.states(id);
    }
  }

  GlassHighlightLook get look => _look;
  set look(GlassHighlightLook value) {
    if (value == _look) return;
    _look = value;
    for (final highlight in _shown.values) {
      highlight.look = value;
    }
  }

  final Map<RenderBox, LayerHandle<ContainerLayer>> _layers = {};
  final Map<RenderBox, LayerHandle<ContainerLayer>> _shared = {};
  final Map<RenderBox, LayerHandle<ContainerLayer>> _faded = {};
  final Map<Object, GlassHighlight> _shown = {};
  List<Object> _laidOut = const [];

  // The buttons' highlights, and the lift of every item's island, a search
  // field's too, which carries the item.
  void _hearHighlights() => motionFollow.hear([
    for (final highlight in _shown.values) (highlight, markNeedsPaint),
    for (final id in _laidOut) (bar.inputOf(id).island.lift, markNeedsPaint),
  ]);

  GlassHighlight _highlightOf(Object id) {
    if (_shown[id] case final highlight?) return highlight;
    final highlight = GlassHighlight(
      look: _look,
      statesListenable: _zones.states(id),
      clock: bar.motion.clock,
    );
    _shown[id] = highlight;
    _hearHighlights();
    return highlight;
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ItemData) child.parentData = _ItemData();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    bar.items = this;
  }

  @override
  void detach() {
    if (identical(bar.items, this)) bar.items = null;
    super.detach();
  }

  @override
  void dropChild(covariant RenderBox child) {
    _layers.remove(child)?.layer = null;
    _shared.remove(child)?.layer = null;
    _faded.remove(child)?.layer = null;
    super.dropChild(child);
  }

  @override
  void dispose() {
    for (final handle in [
      ..._layers.values,
      ..._shared.values,
      ..._faded.values,
    ]) {
      handle.layer = null;
    }
    super.dispose();
  }

  Object _idOf(RenderBox child) => (child as _RenderItemBox).id;

  /// What draws the content of the item [id], or null where the bar has none.
  _RenderContentBox? contentOf(Object id) {
    var child = firstChild;
    while (child != null) {
      if (child case final _RenderContentBox box when box.id == id) return box;
      child = childAfter(child);
    }
    return null;
  }

  // Whether the items are being laid out, when none of them may be marked
  // for layout by the motion: the layout lays out those that follow it.
  bool _laying = false;

  @override
  void performLayout() {
    _laying = true;
    try {
      _layOut();
    } finally {
      _laying = false;
    }
    // The resolve phase gives the pages their title rooms and lets the keyed
    // capsules take part in their identities in the frame they are laid out.
    scheduleResolve();
  }

  void _layOut() {
    bar.host._drainWithdrawals(by: bar);
    size = constraints.biggest;
    // A toolbar's box reaches above and below its row while its search
    // stands away; its items stand in the row.
    final row = switch (bar.kind) {
      GlassBarKind.navigation => size.height,
      GlassBarKind.toolbar || GlassBarKind.column => bar.metrics.capsuleHeight,
    };
    final widths = <Object, double>{};
    var child = firstChild;
    while (child != null) {
      final id = _idOf(child);
      final button = bar.buttons[id];
      if (button?.fills ?? false) {
        // Its capsule takes the room the bar leaves it, whatever its content,
        // which a fitted one's is measured in.
        widths[id] = 0;
      } else {
        child.layout(BoxConstraints(maxHeight: row), parentUsesSize: true);
        widths[id] = child.size.width;
      }
      if (button?.item case GlassBarButton() || null) _highlightOf(id);
      child = childAfter(child);
    }
    final before = _shown.length;
    _shown.removeWhere((id, _) => !widths.containsKey(id));
    final laidOut = widths.keys.toList();
    if (_shown.length != before || !listEquals(laidOut, _laidOut)) {
      _laidOut = laidOut;
      _hearHighlights();
    }
    // Once a frame: two pages may show one item, in rooms of their own.
    final fitted = <Object, double>{};
    final now = bar.host._now;
    if (!following) {
      _seenFrom = null;
    } else {
      _seenFrom ??= now;
    }
    bar.measured(
      widths,
      size.width,
      fit: (id, room) => fitted[id] ??= _fit(id, room),
      rtl: _rtl,
      sideInset: _sideInset,
      bottomInset: _bottomInset,
      shows: (_seenFrom ?? now) < now,
    );
    child = firstChild;
    while (child != null) {
      final id = _idOf(child);
      final button = bar.buttons[id];
      if (button?.follows ?? false) {
        final box = child as _RenderFollowingBox;
        if (box.isBehind) {
          invokeLayoutCallback<BoxConstraints>((_) => box.markNeedsLayout());
        }
        box.layout(const BoxConstraints());
      } else if ((button?.fills ?? false) && !fitted.containsKey(id)) {
        child.layout(bar.contentRoomOf(id), parentUsesSize: true);
      }
      child = childAfter(child);
    }
  }

  // How wide the content of a fitted title item is in [room].
  double _fit(Object id, double room) {
    bar._fitRooms[id] = room;
    var child = firstChild;
    while (child != null) {
      if (_idOf(child) == id) {
        child.layout(bar.contentRoomOf(id), parentUsesSize: true);
        return child.size.width;
      }
      child = childAfter(child);
    }
    return 0;
  }

  @override
  void resolve() {
    bar
      ..resolve()
      ..turnZooms();
    var child = firstChild;
    while (child != null) {
      if (child is _RenderFollowingBox) child._catchUp();
      if (child is _RenderContentBox) child.turn(bar.changedAt);
      child = childAfter(child);
    }
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final id = _idOf(child);
    final frame = bar.itemFrames[id];
    if (frame == null) return;
    if (bar.liftOf(id) case final lift?) transform.multiply(lift);
    final c = frame.center;
    transform.translateByDouble(c.dx, c.dy, 0, 1);
    if (frame.rotation != 0) transform.rotateZ(frame.rotation);
    transform.scaleByDouble(frame.scale, frame.scale, 1, 1);
    final half = child.size.center(Offset.zero);
    transform.translateByDouble(-half.dx, -half.dy, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    var child = lastChild;
    while (child != null) {
      final frame = bar.zoneFrameOf(_idOf(child));
      // The zones host hands a point in the zone it hit; the item, drawn
      // centred in its zone, reaches as far as the zone.
      if (frame != null && frame.live && frame.rect.contains(position)) {
        final box = Rect.fromCenter(
          center: frame.rect.center,
          width: child.size.width,
          height: child.size.height,
        );
        final reach = PressReach(minimumHit: frame.rect.size);
        final hit = result.addWithPaintOffset(
          offset: box.topLeft,
          position: reach.hitPoint(box, position) ?? position,
          hitTest: (result, transformed) =>
              child!.hitTest(result, position: transformed),
        );
        if (hit) return true;
      }
      child = childBefore(child);
    }
    return false;
  }

  // The items assistive technology reads: those whose zone frame is live.
  Set<Object> _read = const {};

  /// The motion moved the items: they paint again, and assistive
  /// technology hears of an item that came or went.
  void moved() {
    markNeedsPaint();
    final read = <Object>{};
    var child = firstChild;
    while (child != null) {
      final id = _idOf(child);
      if (bar.zoneFrameOf(id)?.live ?? false) read.add(id);
      child = childAfter(child);
    }
    if (setEquals(read, _read)) return;
    _read = read;
    markNeedsSemanticsUpdate();
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    var child = firstChild;
    while (child != null) {
      if (_read.contains(_idOf(child))) visitor(child);
      child = childAfter(child);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final drawn = <_DrawnItem>[];
    var child = firstChild;
    while (child != null) {
      final id = _idOf(child);
      final frame = bar.itemFrames[id];
      final handle = _layers.putIfAbsent(child, LayerHandle.new);
      final share = bar.shareOf(id);
      if (frame == null ||
          frame.presence <= 0 ||
          frame.scale <= 0 ||
          share <= 0 && !bar.paintsUnseen(id) ||
          bar.identityElsewhere(id)) {
        handle.layer = null;
        child = childAfter(child);
        continue;
      }
      final box = child;
      final origin = offset + frame.center - box.size.center(Offset.zero);
      // The lift and the scale, in the coordinates of the item's origin.
      Matrix4? transform;
      if (bar.liftOf(id) case final lift?) {
        transform = Matrix4.translationValues(
          offset.dx - origin.dx,
          offset.dy - origin.dy,
          0,
        );
        transform.multiply(lift);
        transform.translateByDouble(
          origin.dx - offset.dx,
          origin.dy - offset.dy,
          0,
          1,
        );
      }
      if (frame.scale != 1 || frame.rotation != 0) {
        final c = box.size.center(Offset.zero);
        transform ??= Matrix4.identity();
        transform.translateByDouble(c.dx, c.dy, 0, 1);
        if (frame.rotation != 0) transform.rotateZ(frame.rotation);
        transform.scaleByDouble(frame.scale, frame.scale, 1, 1);
        transform.translateByDouble(-c.dx, -c.dy, 0, 1);
      }
      // The item's capsule, in the layer's coordinates.
      final body = Rect.fromCenter(
        center: box.size.center(Offset.zero),
        width: bar.sizeOf(frame).width,
        height: bar.metrics.buttonHeight,
      );
      drawn.add(
        _DrawnItem(
          box,
          handle,
          origin: origin,
          transform: transform,
          clip: switch (bar.buttons[id]) {
            _Button(fills: true, field: false) => _clipOf(frame, body),
            _Button(fills: false) when _outgrows(frame) => _capsuleClipOf(
              frame,
              box.size.center(Offset.zero),
            ),
            _ => null,
          },
          opacity: frame.presence * share,
          blur: share > 0 ? GlassFrame.visibleBlur(frame.blur / 2) : 0,
          body: body,
          shape: bar.metricsOf(id).buttonShape,
          highlight: _shown[id],
        ),
      );
      child = childAfter(child);
    }
    final leaders = <RenderBox>{};
    for (var i = 0; i < drawn.length;) {
      var end = i + 1;
      while (end < drawn.length && drawn[i].sharesLayer(drawn[end])) {
        end++;
      }
      final run = drawn.sublist(i, end);
      if (run.length == 1) {
        _paintItem(
          context,
          run.single,
          opacity: run.single.opacity,
          blur: run.single.blur,
        );
      } else {
        // Items that blur alike, as those of one change do, share one layer
        // that blurs them together and fades them as the most shown of them:
        // an item's own layer would cost a pass to fade it and three more to
        // blur it. Those that fade further, as the items of a capsule that
        // leaves, fade the rest on a layer of their own inside it, a pass.
        final opacity = run.map((d) => d.opacity).reduce(math.max);
        _pushRun(
          context,
          _shared,
          leaders,
          run.first.box,
          opacity: opacity,
          blur: run.first.sigma,
          (context) {
            for (var j = 0; j < run.length;) {
              var k = j + 1;
              while (k < run.length && run[k].fadesAs(run[j])) {
                k++;
              }
              final faded = run.sublist(j, k);
              if (faded.first.fadesAsOpacity(opacity)) {
                for (final item in faded) {
                  _paintItem(context, item);
                }
              } else if (faded.length == 1) {
                _paintItem(
                  context,
                  faded.single,
                  opacity: faded.single.opacity / opacity,
                );
              } else {
                _pushRun(
                  context,
                  _faded,
                  leaders,
                  faded.first.box,
                  opacity: faded.first.opacity / opacity,
                  blur: 0,
                  (context) {
                    for (final item in faded) {
                      _paintItem(context, item);
                    }
                  },
                );
              }
              j = k;
            }
          },
        );
      }
      i = end;
    }
    for (final handles in [_shared, _faded]) {
      for (final MapEntry(key: box, value: handle) in handles.entries) {
        if (!leaders.contains(box)) handle.layer = null;
      }
    }
  }

  // A title item's content shows only within its capsule: in one yet too narrow
  // for it, up to the glass's edge.
  RRect _clipOf(BarItemFrame frame, Rect body) => RRect.fromRectAndRadius(
    Rect.fromCenter(
      center: body.center - frame.asideInItem,
      width: math.max(
        frame.drawn.width,
        math.min(
          body.width,
          frame.drawn.width + 2 * bar.metrics.capsulePadding,
        ),
      ),
      height: body.height,
    ),
    Radius.circular(
      math.min(body.height / 2, bar.metricsOf(frame.id).buttonCornerRadius),
    ),
  );

  // Whether the item is wider than its box is by now, or longer in a column.
  static bool _outgrows(BarItemFrame frame) =>
      frame.drawn.width < frame.size.width - MotionRest.length ||
      frame.drawn.height < frame.size.height - MotionRest.length;

  // The glass the item of [frame] stands on, where its middle is [middle] in
  // its own coordinates, which the swell of the glass scales; null for an item
  // on none.
  RRect? _capsuleClipOf(BarItemFrame frame, Offset middle) {
    if (!bar.hasGlass(frame.id) || frame.scale <= 0) return null;
    final capsule = bar._capsuleOf(frame.id)?.rect;
    if (capsule == null) return null;
    final rect = Rect.fromCenter(
      center:
          middle +
          (capsule.center + Offset(0, bar.rowTop) - frame.center) / frame.scale,
      width: capsule.width / frame.scale,
      height: capsule.height / frame.scale,
    );
    return RRect.fromRectAndRadius(
      rect,
      Radius.circular(
        bar.metricsOf(frame.id).cornerRadiusOf(capsule.size) / frame.scale,
      ),
    );
  }

  // Pushes the layer [handles] keeps for [leader] and paints into it, faded
  // by [opacity] and blurred by [blur] in the bar's coordinates.
  void _pushRun(
    PaintingContext context,
    Map<RenderBox, LayerHandle<ContainerLayer>> handles,
    Set<RenderBox> leaders,
    RenderBox leader,
    void Function(PaintingContext context) paint, {
    required double opacity,
    required double blur,
  }) {
    final handle = handles.putIfAbsent(leader, LayerHandle.new);
    final held = handle.layer;
    final layer = held is MotionTransitionLayer
        ? held
        : MotionTransitionLayer();
    layer.update(transform: null, clip: null, opacity: opacity, blur: blur);
    handle.layer = layer;
    leaders.add(leader);
    context.pushLayer(layer, (context, _) => paint(context), Offset.zero);
  }

  // One item on its layer: one whose blur the glass over the bar knows the
  // reach of, so an item that blurs in then lies in the copies of the glass
  // it is under, not in every copy of the frame. An item alone fades and
  // blurs on its own layer; one of a shared layer fades there only by what
  // the shared layer leaves to it.
  void _paintItem(
    PaintingContext context,
    _DrawnItem item, {
    double opacity = 1,
    double blur = 0,
  }) {
    final held = item.handle.layer;
    final layer = held is MotionTransitionLayer
        ? held
        : MotionTransitionLayer();
    layer.offset = item.origin;
    layer.update(
      transform: item.transform,
      clip: item.clip,
      opacity: opacity,
      blur: blur,
    );
    item.handle.layer = layer;
    context.pushLayer(layer, (context, _) {
      context.paintChild(item.box, Offset.zero);
      item.highlight?.paint(
        context.canvas,
        shape: item.shape,
        body: item.body,
      );
    }, Offset.zero);
  }

  @override
  bool get alwaysNeedsCompositing => true;
}

/// An item's source under its menu anchor: its own tap.
class const _ItemSource({
  required final VoidCallback onPressed,
  required final _ItemInput input,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_ItemSource> createState() => _ItemSourceState();
}

class _ItemSourceState() extends State<_ItemSource> {
  late final List<Interaction> _tap = [
    PressInteraction(
      onHighlightChanged: (t, {required highlighted}) =>
          widget.input.highlightGlyph(t, highlighted: highlighted),
      onTap: (_) => widget.onPressed(),
    ),
  ];

  @override
  Widget build(BuildContext context) => InputRegion(
    interactions: _tap,
    reach: glassButtonReach,
    child: GlassSource(
      description: const GlassSourceDescription(),
      child: widget.child,
    ),
  );
}

/// Reads its child, the menu of an item, to assistive technology only while
/// the menu shows; the item's zone reads the item throughout.
class const _OpenMenuSemantics({
  required final _Bar bar,
  required final Object id,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderOpenMenuSemantics createRenderObject(BuildContext context) =>
      _RenderOpenMenuSemantics(bar, id);
}

class _RenderOpenMenuSemantics(
  final _Bar bar,
  // The item's element is keyed by its id, so the id never changes.
  final Object id,
) extends RenderProxyBox {
  bool _open = false;

  void _check() {
    final open = bar.menuShows(id);
    if (open == _open) return;
    _open = open;
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _open = bar.menuShows(id);
    bar.frames.addListener(_check);
  }

  @override
  void detach() {
    bar.frames.removeListener(_check);
    super.detach();
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_open) super.visitChildrenForSemantics(visitor);
  }
}

/// An item's content, drawn in a layer of its own, so that the item can keep an
/// image of it as the page that gave it goes.
///
/// Where the bar goes on to another page that has the item too, what that page
/// gives it stands whole from the first frame. Only a title item, and any item
/// of a bar that cross-fades with its page, dissolves out of what it showed
/// ([_Bar.dissolves], [BarItemMotion.turn]): the two add up, so what both draw
/// alike stays as it is. On one page a button whose width changes with what it
/// shows does too, each growing or shrinking on the way ([_Bar.redraw]).
class const _ItemBox({
  required final _Bar bar,
  required final Object id,
  required final GlassPageBarLink page,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderContentBox createRenderObject(BuildContext context) =>
      _RenderContentBox(
        id,
        bar,
        page,
        pixelRatio: GlassTraitsInternal.viewPixelRatioAt(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderContentBox renderObject,
  ) {
    renderObject
      ..id = id
      ..pixelRatio = GlassTraitsInternal.viewPixelRatioAt(context)
      ..page = page;
  }
}

abstract class _RenderItemBox(var Object id) extends RenderProxyBox {}

/// An item's box in the bar. One that follows the motion ([_Button.follows]) is
/// as large as the bar draws the item now ([_Bar.fillSizeOf]) and is laid out
/// again on its own as that changes, the bar's other items staying as they are;
/// any other is as large as its content.
class _RenderFollowingBox(super.id, final _Bar _bar) extends _RenderItemBox {
  // The size the bar drew the item at as it was laid out, or null where it does
  // not follow the motion.
  Size? _followed;

  bool get _follows => _bar.buttons[id]?.follows ?? false;

  /// Whether the bar draws the item at another size than it was laid out at.
  bool get isBehind =>
      _follows && _followed != null && _followed != _bar.fillSizeOf(id);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _bar.frames.addListener(_catchUp);
  }

  @override
  void detach() {
    _bar.frames.removeListener(_catchUp);
    super.detach();
  }

  void _catchUp() {
    if (_bar._items?._laying ?? false) return;
    if (isBehind) markNeedsLayout();
  }

  @override
  void performLayout() {
    final followed = _followed = _follows ? _bar.fillSizeOf(id) : null;
    if (followed == null) return super.performLayout();
    size = constraints.constrain(followed);
    child?.layout(BoxConstraints.tight(size));
  }
}

class _RenderContentBox(
  super.id,
  super._bar,
  var GlassPageBarLink _page, {
  required var double pixelRatio,
}) extends _RenderFollowingBox {
  // What the item last drew for the page before, while it dissolves, and the
  // size its box had.
  ui.Image? _was;
  Size _wasSize = Size.zero;

  // Whether that shrinks and what the item shows now grows as they dissolve, as
  // on a page that stays.
  bool _shrinks = false;

  // Whether the frame's change has yet to dissolve it ([turn]).
  bool _waits = false;

  // Whether another page gives the content since this frame.
  bool _turns = false;

  // The size of the last paint, and whether anything has changed since.
  Size? _painted;
  bool _changed = false;

  final _layers = _DissolveLayers();

  /// How far around its box an item draws: a badge, the ground of a selected
  /// button.
  static const double _overhang = 16;

  // The scale a button's old look goes to and its new one comes from.
  //
  // Measured on the iOS 27.3 simulator, with Reduce Motion and without it.
  static const double _shrunk = 0.7;

  // Whether the page gave a button that takes another width for it.
  bool get _takesOther {
    final was = _painted;
    return was != null &&
        _bar.buttons[id]?.item is GlassBarButton &&
        (was.width - size.width).abs() >= MotionRest.length;
  }

  /// The page that gives the content, set before the content is: the layer
  /// still holds what the page before gave.
  GlassPageBarLink get page => _page;
  set page(GlassPageBarLink value) {
    if (identical(value, _page)) return;
    _page = value;
    _turns = true;
    // What draws in a layer of its own changes without a mark on this box.
    if (_changed || _holdsLayers) _keep();
  }

  bool get _holdsLayers {
    for (var at = layer?.firstChild; at != null; at = at.nextSibling) {
      if (at is ContainerLayer) return true;
    }
    return false;
  }

  @override
  bool get isRepaintBoundary => true;

  // An item both pages draw alike is not marked and keeps no image.
  @override
  void markNeedsPaint() {
    if (_turns) _keep();
    _changed = true;
    super.markNeedsPaint();
  }

  void _keep() {
    _turns = false;
    if (!_bar.dissolves(id)) {
      if (_was == null) return;
      _drop();
      return super.markNeedsPaint();
    }
    _shrinks = false;
    _take();
  }

  void _take() {
    final drawn = layer;
    final size = _painted;
    if (drawn is! OffsetLayer || size == null || size.isEmpty) return;
    // Reads past the renderer: an item keeps an image of its own content's
    // layer, not the backdrop, once as another page gives the content or its
    // own gives another. A dissolve under way is in it.
    final image = drawn.toImageSync(
      (Offset.zero & size).inflate(_overhang),
      pixelRatio: pixelRatio,
    );
    if (_was == null) _bar.frames.addListener(_moved);
    _was?.dispose();
    _was = image;
    _wasSize = size;
    _waits = true;
  }

  void _drop() {
    _was?.dispose();
    _was = null;
    _waits = false;
    _bar.frames.removeListener(_moved);
  }

  /// The frame's layout is over: what the page before gave dissolves with the
  /// change at [time], or is gone at once with none, and so does what the page
  /// itself gave a button that it gives another width now.
  void turn(double? time) {
    _turns = false;
    if (time != null && !_waits && _bar.redraws && _takesOther) {
      _shrinks = true;
      _take();
    }
    if (!_waits) return;
    _waits = false;
    if (time == null || !_shrinks && !_bar.dissolves(id)) {
      _drop();
    } else {
      _bar.motion.turn(time, id);
    }
  }

  void _moved() {
    if (_waits) return;
    if (_bar.motion.turnOf(id) == null) _drop();
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    if (_was != null) _bar.frames.addListener(_moved);
  }

  @override
  void detach() {
    _bar.frames.removeListener(_moved);
    super.detach();
  }

  @override
  void dispose() {
    _was?.dispose();
    _layers.drop();
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _painted = size;
    _changed = false;
    dissolve(context, offset, size, _layers, super.paint);
  }

  /// Draws [content], a box of [size] with what the item shows, over what the
  /// item goes from while it dissolves into that.
  void dissolve(
    PaintingContext context,
    Offset offset,
    Size size,
    _DissolveLayers layers,
    PaintingContextCallback content,
  ) {
    final was = _was;
    if (was == null) {
      layers.drop();
      content(context, offset);
      return;
    }
    final turned = _bar.motion.turnOf(id) ?? 1;
    final alpha = Color.getAlphaFromOpacity(turned);
    final middle = size.center(
      -(_bar.itemFrames[id]?.asideInItem ?? Offset.zero),
    );
    final wasScale = _shrinks ? lerpDouble(1, _shrunk, turned)! : 1.0;
    final from = Rect.fromCenter(
      center: middle,
      width: (_wasSize.width + 2 * _overhang) * wasScale,
      height: (_wasSize.height + 2 * _overhang) * wasScale,
    );
    final scale = _shrinks ? lerpDouble(_shrunk, 1, turned)! : 1.0;
    void grown(PaintingContext context, Offset offset) {
      layers.grown.layer = context.pushTransform(
        true,
        offset,
        Matrix4.translationValues(middle.dx, middle.dy, 0)
          ..scaleByDouble(scale, scale, 1, 1)
          ..translateByDouble(-middle.dx, -middle.dy, 0, 1),
        content,
        oldLayer: layers.grown.layer,
      );
    }

    // The two add up on a layer that holds nothing else.
    layers.both.layer = context.pushClipRect(
      true,
      offset,
      (Offset.zero & size).inflate(_overhang).expandToInclude(from),
      (context, offset) {
        layers.now.layer = context.pushOpacity(
          offset,
          alpha,
          scale == 1 ? content : grown,
          oldLayer: layers.now.layer,
        );
        context.canvas.drawImageRect(
          was,
          Offset.zero & Size(was.width.toDouble(), was.height.toDouble()),
          from.shift(offset),
          Paint()
            ..color = Color.fromARGB(255 - alpha, 255, 255, 255)
            ..blendMode = BlendMode.plus
            ..filterQuality = FilterQuality.low,
        );
      },
      clipBehavior: Clip.antiAliasWithSaveLayer,
      oldLayer: layers.both.layer,
    );
  }
}

/// The layers an item dissolves in ([_RenderContentBox.dissolve]).
final class _DissolveLayers() {
  final both = LayerHandle<ClipRectLayer>();
  final now = LayerHandle<OpacityLayer>();
  final grown = LayerHandle<TransformLayer>();

  void drop() {
    both.layer = null;
    now.layer = null;
    grown.layer = null;
  }
}

/// A menu's copy of what the bar's item [id] shows, which dissolves as the item
/// does: the menu may end, and the item take its place, on the way.
class const _ItemCopy({
  required final _Bar bar,
  required final Object id,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderItemCopy createRenderObject(BuildContext context) =>
      _RenderItemCopy(id, bar);

  @override
  void updateRenderObject(BuildContext context, _RenderItemCopy renderObject) {
    renderObject.id = id;
  }
}

class _RenderItemCopy(super.id, final _Bar _bar) extends _RenderItemBox {
  final _layers = _DissolveLayers();

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void dispose() {
    _layers.drop();
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final item = _bar.items?.contentOf(id);
    if (item == null) {
      _layers.drop();
      super.paint(context, offset);
    } else {
      item.dissolve(context, offset, size, _layers, super.paint);
    }
  }
}

/// A search field's box, which follows the motion.
class const _FieldBox({
  required final _Bar bar,
  required final Object id,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderFollowingBox createRenderObject(BuildContext context) =>
      _RenderFollowingBox(id, bar);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderFollowingBox renderObject,
  ) {
    renderObject.id = id;
  }
}

// An item of the bar as one frame draws it.
class const _DrawnItem(
  final RenderBox box,
  final LayerHandle<ContainerLayer> handle, {
  required final Offset origin,
  required final Matrix4? transform,
  required final RRect? clip,
  required final double opacity,
  required final double blur,
  required final Rect body,
  required final LiquidShape shape,
  required final GlassHighlight? highlight,
}) {
  int get _alpha => Color.getAlphaFromOpacity(opacity);

  // The blur on the bar's coordinates, where the item's scale applies to
  // it.
  double get sigma => blur * (transform?.getMaxScaleOnAxis() ?? 1);

  // Whether one layer can blur [other] with this item, or fade it where
  // neither blurs: neither clipped, and blurred alike, or faded alike and
  // unblurred. Blurring the two together blurs each, as a blur is linear and
  // items do not overlap.
  bool sharesLayer(_DrawnItem other) =>
      clip == null &&
      other.clip == null &&
      switch (blur > 0) {
        true => sigma == other.sigma,
        false => other.blur == 0 && _alpha < 255 && fadesAs(other),
      };

  bool fadesAs(_DrawnItem other) => _alpha == other._alpha;

  bool fadesAsOpacity(double opacity) =>
      _alpha == Color.getAlphaFromOpacity(opacity);
}
