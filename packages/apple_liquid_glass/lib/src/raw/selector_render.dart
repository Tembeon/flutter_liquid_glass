part of 'selector.dart';

class _RowParentData() extends ContainerBoxParentData<RenderBox> {}

/// How much a fully lifted tab bar lens grows the items it shows: the held
/// item shows at 1.218 of its resting size while the swollen bar carries
/// the others at 1.052, so the lens adds 1.158, rounded to 0.16 (NEAR)
/// (iPhone 16 Pro, tab bar passport). A segmented control's lens shows
/// its label in place (0.996).
const double _tabBarMagnification = 0.16;

class _RenderSelectorRow({
  required var SelectorMotion _motion,
  required var _SelectorFrames _frames,
  required var SelectorLayout _selectorLayout,
  required var List<Object> _keys,
  required var List<Object> _ghosts,
  required var GlassSelectorCollapse? _collapse,
  required var bool _hasSelection,
  required var bool _hasLensChild,
  required var ValueListenable<GlassLensContent?> _lensContent,
  required var TextDirection _direction,
  required bool following,
}) extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RowParentData>,
        MotionResolveHost,
        RenderMotionFollowMixin {
  this {
    this.following = following;
    _hear();
  }

  SelectorMotion get motion => _motion;
  set motion(SelectorMotion value) {
    if (identical(value, _motion)) return;
    _motion = value;
    markNeedsLayout();
  }

  _SelectorFrames get frames => _frames;
  set frames(_SelectorFrames value) {
    if (identical(value, _frames)) return;
    _frames = value;
    _hear();
    _settle();
    markNeedsPaint();
  }

  // A layout equal to the last lays nothing out again: a parent that builds
  // a new one of the same values each time costs no layout.
  SelectorLayout get selectorLayout => _selectorLayout;
  set selectorLayout(SelectorLayout value) {
    if (value == _selectorLayout) return;
    _selectorLayout = value;
    markNeedsLayout();
  }

  List<Object> get keys => _keys;
  set keys(List<Object> value) {
    if (listEquals(value, _keys)) return;
    _keys = value;
    markNeedsLayout();
  }

  List<Object> get ghosts => _ghosts;
  set ghosts(List<Object> value) {
    if (listEquals(value, _ghosts)) return;
    _ghosts = value;
    markNeedsLayout();
  }

  GlassSelectorCollapse? get collapse => _collapse;
  set collapse(GlassSelectorCollapse? value) {
    if (identical(value, _collapse)) return;
    _collapse = value;
    _hear();
    markNeedsPaint();
  }

  bool get hasSelection => _hasSelection;
  set hasSelection(bool value) {
    if (value == _hasSelection) return;
    _hasSelection = value;
    markNeedsPaint();
  }

  bool get hasLensChild => _hasLensChild;
  set hasLensChild(bool value) {
    if (value == _hasLensChild) return;
    _hasLensChild = value;
    markNeedsLayout();
  }

  ValueListenable<GlassLensContent?> get lensContent => _lensContent;
  set lensContent(ValueListenable<GlassLensContent?> value) {
    if (identical(value, _lensContent)) return;
    _lensContent = value;
    _hear();
    _settle();
    markNeedsPaint();
  }

  TextDirection get direction => _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  void _hear() => motionFollow.hear([
    (_frames.lens, markNeedsPaint),
    (_frames.lens, _settle),
    (_frames.scaleX, _settle),
    (_frames.scaleY, _settle),
    (_frames.dim, markNeedsPaint),
    (_frames.items, markNeedsPaint),
    if (_collapse case final collapse?) ...[
      (collapse.morph, markNeedsPaint),
      if (collapse.press case final press?) (press, markNeedsPaint),
    ],
    (_lensContent, markNeedsPaint),
    (_lensContent, _settle),
  ]);

  bool _resting = true;

  // The items are repaint boundaries while the selector rests, so that a
  // selection repaints the items it changes and not every item. While the
  // chrome swells or a lifted lens bends the copies through its content,
  // every item paints each frame, and a layer each would only add to the
  // frame (tab bar passport, "Repaints"). The flip comes from the motion's
  // listeners, before the frame's compositing bits are worked out.
  void _settle() {
    final resting =
        _frames.scaleX.value == 1 &&
        _frames.scaleY.value == 1 &&
        (_frames.lens.value.lift <= GlassFrame.restingLift ||
            _lensContent.value == null);
    if (resting == _resting) return;
    _resting = resting;
    visitChildren((child) {
      if (child is _RenderItemLook) child.boundary = resting;
    });
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _settle();
    _moved = true;
    // Laid out again under the new parents in this frame, even where they
    // pass the same constraints.
    if (_resolvedAt != null) markNeedsLayout();
  }

  // The blur of the items that dissolve as the bar collapses, kept between
  // paints.
  final _othersBlur = LayerHandle<ImageFilterLayer>();

  @override
  void dispose() {
    _othersBlur.layer = null;
    super.dispose();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RowParentData) {
      child.parentData = _RowParentData();
    }
    if (child is _RenderItemLook) child.boundary = _resting;
  }

  RenderBox? get _lens => _hasLensChild ? lastChild : null;

  /// The items of the selector, without those fading out.
  Iterable<(RenderBox, RenderBox)> get _live => _items.take(_keys.length);

  /// Every item's regular look and the selected copy the lens shows, in
  /// order, then those of the items fading out.
  Iterable<(RenderBox, RenderBox)> get _items sync* {
    final lens = _lens;
    var child = firstChild;
    while (child != null && child != lens) {
      final selected = childAfter(child);
      if (selected == null || selected == lens) return;
      yield (child, selected);
      child = childAfter(selected);
    }
  }

  // UIKit sizes a tab by its regular title, not its bolder selected one.
  List<double> _itemExtents(double height) => [
    for (final (regular, selected) in _live)
      if (_selectorLayout is TabBarSelectorLayout)
        regular.getMaxIntrinsicWidth(height)
      else
        math.max(
          regular.getMaxIntrinsicWidth(height),
          selected.getMaxIntrinsicWidth(height),
        ),
  ];

  // Read only under a collapse, which only a tab bar takes.
  GlassTabBarMetrics get _tabBarMetrics => switch (_selectorLayout) {
    TabBarSelectorLayout(:final metrics) => metrics,
    SegmentedSelectorLayout() => GlassTabBarMetrics.compact,
  };

  double get _height => _selectorLayout.height;

  double _natural() => _selectorLayout.natural(_itemExtents(_height));

  @override
  double computeMinIntrinsicWidth(double height) => _natural();

  @override
  double computeMaxIntrinsicWidth(double height) => _natural();

  @override
  double computeMinIntrinsicHeight(double width) => _height;

  @override
  double computeMaxIntrinsicHeight(double width) => _height;

  SelectorGeometry _geometry(BoxConstraints constraints) {
    final layout = _selectorLayout;
    return layout.geometry(
      constraints.hasBoundedWidth ? constraints.maxWidth : double.infinity,
      constraints.constrain,
      _itemExtents(layout.height),
    );
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _geometry(constraints).size;

  Rect _shown(Rect slot) =>
      _direction == TextDirection.rtl ? mirroredIn(slot, size.width) : slot;

  // The box's offset in its box ancestors, up to the first that is not a
  // box (a sliver under a scroll, which moves without a layout).
  Offset _origin() {
    var offset = Offset.zero;
    RenderObject node = this;
    while (node.parent is RenderBox) {
      if (node.parentData case final BoxParentData data) offset += data.offset;
      node = node.parent!;
    }
    return offset;
  }

  ({SelectorGeometry geometry, Map<Object, Rect> rects, Offset origin})?
  _laidOut;

  // Where the box was at the last resolve, and whether it has been attached
  // since: a box moved under new parents (a tab bar whose circle comes or
  // goes) reads offsets they have not set yet.
  Offset? _resolvedAt;
  bool _moved = false;

  @override
  void performLayout() {
    final geometry = _geometry(constraints);
    size = geometry.size;
    final rects = <Object, Rect>{};
    var i = 0;
    for (final (regular, selected) in _items) {
      final Rect slot;
      if (i < _keys.length) {
        slot = _shown(geometry.slots[i]);
        rects[_keys[i]] = slot;
      } else {
        final ghost = _motion.items.laidOut(_ghosts[i - _keys.length]);
        slot = Offset.zero & (ghost?.size ?? Size.zero);
      }
      // A bar given no room lays its tabs out narrower than nothing.
      final room = Size(math.max(0, slot.width), math.max(0, slot.height));
      for (final child in [regular, selected]) {
        child.layout(BoxConstraints.tight(room));
        (child.parentData! as _RowParentData).offset = slot.topLeft;
      }
      i++;
    }
    _lens?.layout(BoxConstraints.tight(size));
    // The parents place the box after this layout: the offset read now is
    // the one it was drawn at, unless it moved under new parents.
    final origin = _moved ? _resolvedAt ?? _origin() : _origin();
    _moved = false;
    _laidOut = (geometry: geometry, rects: rects, origin: origin);
    scheduleResolve();
  }

  @override
  void resolve() {
    final laidOut = _laidOut;
    if (laidOut == null) return;
    _laidOut = null;
    final origin = _resolvedAt = _origin();
    _motion.layout(
      _motion.clock.now,
      laidOut.geometry,
      laidOut.rects,
      shift: origin - laidOut.origin,
      mirrored: _direction == TextDirection.rtl,
      animation: MotionTransaction.layoutAnimation,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final (item, _) in _live) {
      final hit = result.addWithPaintOffset(
        offset: (item.parentData! as _RowParentData).offset,
        position: position,
        hitTest: (result, local) => item.hitTest(result, position: local),
      );
      if (hit) return true;
    }
    return false;
  }

  // How far the selected glyph has travelled toward the circle from the tab
  // it stands on in [slot].
  // From where the item's glyph stands: the slot's center under a title,
  // the leading end of the item's content beside one, which the row knows
  // from the item's natural width and the bar's glyph size.
  Offset _glyphTravel(RenderBox item, Rect slot, double morph) {
    final metrics = _tabBarMetrics;
    final circle = _collapse!.circleIn(size);
    final x = metrics.titlesBeside
        ? slot.left +
              TabBarLayout.glyphCenterBeside(
                slot.width,
                item.getMaxIntrinsicWidth(_height),
                metrics.glyphSize,
                metrics,
                rtl: _direction == TextDirection.rtl,
              )
        : slot.center.dx;
    return (circle.center - Offset(x, metrics.glyphCenter)) * morph;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final morph = _collapse?.morph.value ?? 0;
    if (morph != 0) {
      final selected = _motion.selected;
      var i = 0;
      for (final (regular, copy) in _live) {
        if (i == selected && identical(child, copy)) {
          final travel = _glyphTravel(
            regular,
            (regular.parentData! as _RowParentData).offset & regular.size,
            morph,
          );
          transform.translateByDouble(travel.dx, travel.dy, 0, 1);
        }
        i++;
      }
    }
    super.applyPaintTransform(child, transform);
  }

  // UIKit draws the regular items under the lens, cut out where it sits,
  // and over the lens a selected copy of every item masked by it (tab bar
  // passport); the lifted lens bends the copy the way its renderer shows
  // content, and its glass bends the items around it.
  @override
  void paint(PaintingContext context, Offset offset) {
    final collapse = _collapse;
    final morph = collapse?.morph.value ?? 0;
    final frame = _frames.lens.value;
    final body = frame.bodyIn(size);
    final rect = body.drawnRect;
    final mask = _hasSelection || frame.opacity > 0
        ? RSuperellipse.fromRectAndRadius(
            rect,
            Radius.circular(body.drawnRadius),
          )
        : null;
    final cutter = morph == 0 && frame.opacity >= 1 ? mask : null;
    final dims = _frames.dim.value;
    final slots = <Rect>[];
    var i = 0;
    for (final (regular, _) in _items) {
      final live = i < _keys.length;
      final drawn = _motion.drawn(
        live ? _keys[i] : _ghosts[i - _keys.length],
      );
      final laid = (regular.parentData! as _RowParentData).offset;
      final slot = Rect.fromCenter(
        center: drawn?.$1.center ?? (laid & regular.size).center,
        width: regular.size.width,
        height: regular.size.height,
      );
      if (live) slots.add(slot);
      if (!live && drawn == null) {
        i++;
        continue;
      }
      void paintRegular(PaintingContext context, Offset offset) {
        if (cutter == null || !cutter.outerRect.overlaps(slot)) {
          context.paintChild(regular, offset + slot.topLeft);
          return;
        }
        // The slot outside the lens, without a path operation each frame:
        // even-odd leaves the slot less the lens and the lens past the slot,
        // which the slot's rect clips away.
        final cut = Path();
        cut.fillType = PathFillType.evenOdd;
        cut.addRect(slot);
        cut.addRSuperellipse(cutter);
        context.pushClipRect(
          needsCompositing,
          offset,
          slot,
          (context, offset) => context.pushClipPath(
            needsCompositing,
            offset,
            slot,
            cut,
            (context, offset) =>
                context.paintChild(regular, offset + slot.topLeft),
          ),
        );
      }

      final alpha = (drawn?.$2 ?? 1) * (i < dims.length ? dims[i] : 1);
      if (morph != 0) {
        // Drawn together below, where they dissolve as one.
      } else if (alpha < 1) {
        context.pushOpacity(
          offset,
          Color.getAlphaFromOpacity(alpha.clamp(0.0, 1.0)),
          paintRegular,
        );
      } else {
        paintRegular(context, offset);
      }
      i++;
    }
    if (morph != 0) _paintDissolving(context, offset, slots, morph);
    final copies = frame.opacity;
    final lift = frame.drawnLift;
    final lens = _lens;
    if (lens != null) context.paintChild(lens, offset);
    if (mask != null && copies > 0) {
      _paintCopies(
        context,
        offset,
        mask,
        slots,
        frame: frame,
        zoom: _selectorLayout is TabBarSelectorLayout
            ? 1 + _tabBarMagnification * lift
            : 1.0,
      );
    }
    if (morph != 0) _paintGlyph(context, offset, slots, morph, lift);
  }

  // The tabs, the selected one's regular look among them, go as one
  // snapshot whose top left rides the glass's, in right to left too, and
  // which scales, fades and blurs as the morph runs
  // ([TabBarMinimizeMotion.contentBlur]).
  void _paintDissolving(
    PaintingContext context,
    Offset offset,
    List<Rect> slots,
    double morph,
  ) {
    final progress = morph.clamp(0.0, 1.0);
    final left = 1 - progress;
    if (left <= 0) return;
    final body = _frames.body.value.bodyIn(size).drawnRect;
    final metrics = _tabBarMetrics;
    final scale = 1 + (metrics.minimizedSize / metrics.height - 1) * progress;
    final from = _motion.bar.topLeft;
    final transform = Matrix4.translationValues(body.left, body.top, 0);
    transform.scaleByDouble(scale, scale, 1, 1);
    transform.translateByDouble(-from.dx, -from.dy, 0, 1);
    void items(PaintingContext context, Offset offset) => context.pushTransform(
      needsCompositing,
      offset,
      transform,
      (context, offset) {
        var i = 0;
        for (final (regular, _) in _live) {
          context.paintChild(regular, offset + slots[i++].topLeft);
        }
      },
    );

    void dissolved(PaintingContext context, Offset offset) {
      final sigma = TabBarMinimizeMotion.contentBlur * progress;
      if (sigma <= 0) {
        _othersBlur.layer = null;
        return items(context, offset);
      }
      final layer = _othersBlur.layer ??= ImageFilterLayer();
      layer.imageFilter = ImageFilter.blur(sigmaX: sigma, sigmaY: sigma);
      context.pushLayer(layer, items, offset);
    }

    context.pushClipRSuperellipse(
      true,
      offset,
      body,
      RSuperellipse.fromRectAndRadius(
        body,
        Radius.circular(body.shortestSide / 2),
      ),
      (context, offset) => context.pushOpacity(
        offset,
        Color.getAlphaFromOpacity(left.clamp(0.0, 1.0)),
        dissolved,
      ),
    );
  }

  // The selected glyph travels to the circle and stands in it, lifted with
  // it under a finger. Once a finger carries the lens, the lens shows the
  // selected look, and this copy goes as it lands.
  void _paintGlyph(
    PaintingContext context,
    Offset offset,
    List<Rect> slots,
    double morph,
    double lift,
  ) {
    final selected = _motion.selected;
    if (selected < 0 || selected >= slots.length) return;
    final slot = slots[selected];
    final (regular, above) = _live.elementAt(selected);
    final travel = _glyphTravel(regular, slot, morph);
    final scale =
        1 +
        (_collapse!.press?.value ?? 0) *
            TabBarMinimizeMotion.pressGrowth *
            2 /
            _tabBarMetrics.minimizedSize;
    final center = Offset(slot.center.dx, _tabBarMetrics.glyphCenter) + travel;
    final transform = Matrix4.translationValues(center.dx, center.dy, 0);
    transform.scaleByDouble(scale, scale, 1, 1);
    transform.translateByDouble(
      -center.dx + travel.dx,
      -center.dy + travel.dy,
      0,
      1,
    );
    void glyph(PaintingContext context, Offset offset) => context.pushTransform(
      needsCompositing,
      offset,
      transform,
      (context, offset) => context.paintChild(above, offset + slot.topLeft),
    );
    final shows =
        1 -
        lift * (1 - morph / TabBarMinimizeMotion.lensGoneAt).clamp(0.0, 1.0);
    if (shows >= 1) return glyph(context, offset);
    context.pushOpacity(offset, Color.getAlphaFromOpacity(shows), glyph);
  }

  // The selected copy of every item the lens reaches, masked by the lens
  // and each magnified about its own slot by [zoom], so every item stays
  // on its slot while only the lens slides over it, as in UIKit. The lens
  // shows it the way its renderer shows content.
  void _paintCopies(
    PaintingContext context,
    Offset offset,
    RSuperellipse mask,
    List<Rect> slots, {
    required GlassFrame frame,
    required double zoom,
  }) {
    final bounds = mask.outerRect;
    void paintMasked(PaintingContext context, Offset offset) =>
        context.pushClipRSuperellipse(needsCompositing, offset, bounds, mask, (
          context,
          offset,
        ) {
          var i = 0;
          for (final (_, copy) in _live) {
            final slot = slots[i++];
            final transform = _copyTransform(slot.center, zoom);
            if (!MatrixUtils.transformRect(transform, slot).overlaps(bounds)) {
              continue;
            }
            context.pushTransform(
              needsCompositing,
              offset,
              transform,
              (context, offset) =>
                  context.paintChild(copy, offset + slot.topLeft),
            );
          }
        });
    final shown = _lensContent.value;
    void paintShown(PaintingContext context, Offset offset) => shown == null
        ? paintMasked(context, offset)
        : shown.paint(
            context,
            offset,
            frame: frame,
            size: size,
            content: paintMasked,
          );
    final opacity = frame.opacity;
    if (opacity >= 1) {
      paintShown(context, offset);
    } else {
      context.pushOpacity(
        offset,
        Color.getAlphaFromOpacity(opacity),
        paintShown,
      );
    }
  }

  // An item grows about its own slot by [zoom].
  static Matrix4 _copyTransform(Offset slot, double zoom) {
    final transform = Matrix4.translationValues(slot.dx, slot.dy, 0);
    transform.scaleByDouble(zoom, zoom, 1, 1);
    transform.translateByDouble(-slot.dx, -slot.dy, 0, 1);
    return transform;
  }
}
