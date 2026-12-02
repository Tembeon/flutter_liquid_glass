part of 'page_route.dart';

/// A page in a slide, as a card with the display's corners: the page on
/// top when [top], moved by its progress, with a light shadow while it
/// moves; otherwise the page below, moved aside and dimmed with the page
/// above's progress. Under a cross-fade either fades instead.
class _Card extends SingleChildRenderObjectWidget {
  const _Card({
    required this.presence,
    required this.fade,
    required this.top,
    super.child,
  });

  final ValueListenable<double> presence;
  final ValueListenable<PageFadeOpacity?> fade;
  final bool top;

  @override
  _RenderCard createRenderObject(BuildContext context) => _RenderCard(
    presence: presence,
    fade: fade,
    radius: _cardRadius(context),
    rtl: context.isRightToLeft,
    top: top,
    following: followsMotion(context),
  );

  @override
  void updateRenderObject(BuildContext context, _RenderCard renderObject) {
    renderObject.presence = presence;
    renderObject.fade = fade;
    renderObject.radius = _cardRadius(context);
    renderObject.rtl = context.isRightToLeft;
    renderObject.following = followsMotion(context);
  }
}

/// Paints the card from the progress without building or laying out.
class _RenderCard extends RenderProxyBox with RenderMotionFollowMixin {
  _RenderCard({
    required this._presence,
    required this._fade,
    required this._radius,
    required this._rtl,
    required this.top,
    required bool following,
  }) {
    this.following = following;
    _hear();
  }

  final bool top;
  final _clip = LayerHandle<ClipRRectLayer>();
  final _offset = LayerHandle<OffsetLayer>();
  final _opacity = LayerHandle<OpacityLayer>();
  final _transform = LayerHandle<TransformLayer>();

  // Null for a page below with no glass page above it: it paints as it is.
  ValueListenable<double>? _presence;
  ValueListenable<double>? get presence => _presence;
  set presence(ValueListenable<double>? value) {
    if (identical(value, _presence)) return;
    if ((value == null) != (_presence == null)) {
      markNeedsCompositingBitsUpdate();
    }
    _presence = value;
    _hear();
    markNeedsPaint();
  }

  // How far the page has receded under a zooming page above it.
  ValueListenable<double>? _recede;
  ValueListenable<double>? get recede => _recede;
  set recede(ValueListenable<double>? value) {
    if (identical(value, _recede)) return;
    if ((value == null) != (_recede == null)) {
      markNeedsCompositingBitsUpdate();
    }
    _recede = value;
    _hear();
    markNeedsPaint();
  }

  ValueListenable<PageFadeOpacity?>? _fade;
  ValueListenable<PageFadeOpacity?>? get fade => _fade;
  set fade(ValueListenable<PageFadeOpacity?>? value) {
    if (identical(value, _fade)) return;
    _fade = value;
    _hear();
    markNeedsPaint();
  }

  void _hear() => motionFollow.hear([
    if (_presence case final presence?) (presence, _moved),
    if (_fade case final fade?) (fade, _moved),
    if (_recede case final recede?) (recede, _moved),
  ]);

  // The shift is the page's paint transform, so its semantics move too:
  // once at rest, as a screen reader reads a page that stands still.
  void _moved() {
    markNeedsPaint();
    final p = _presence?.value;
    if (p == null || p == 0 || p == 1) markNeedsSemanticsUpdate();
  }

  bool get _fading => _fade?.value != null;

  BorderRadius _radius;
  BorderRadius get radius => _radius;
  set radius(BorderRadius value) {
    if (value == _radius) return;
    _radius = value;
    markNeedsPaint();
  }

  bool _rtl;
  bool get rtl => _rtl;
  set rtl(bool value) {
    if (value == _rtl) return;
    _rtl = value;
    markNeedsPaint();
  }

  @override
  void dispose() {
    _clip.layer = null;
    _offset.layer = null;
    _opacity.layer = null;
    _transform.layer = null;
    super.dispose();
  }

  double get _shift {
    final p = _presence?.value;
    if (p == null) return 0;
    final width = size.width;
    if (top) return (1 - p) * width * (_rtl ? -1 : 1);
    final aside = width - (_underneathKeeps * width).round();
    return -aside * p.clamp(0.0, 1.0) * (_rtl ? -1 : 1);
  }

  @override
  bool get alwaysNeedsCompositing =>
      child != null && (_presence != null || _recede != null);

  // The page's scale under a zooming page: it recedes about its center by
  // [_recedeInset] of its width, to [_recedeFloor] at most.
  double get _scale {
    final r = _recede?.value ?? 0;
    if (r <= 0) return 1;
    final width = size.width;
    final full = width <= 0
        ? 1.0
        : math.max(_recedeFloor, (width - _recedeInset) / width);
    return 1 - (1 - full) * r.clamp(0.0, 1.0);
  }

  Matrix4 get _receded {
    final s = _scale;
    final c = size.center(Offset.zero);
    return Matrix4.identity()
      ..translateByDouble(c.dx * (1 - s), c.dy * (1 - s), 0, 1)
      ..scaleByDouble(s, s, 1, 1);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_scale != 1) {
      transform.multiply(_receded);
    } else if (!_fading) {
      transform.translateByDouble(_shift, 0, 0, 1);
    }
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_scale != 1) {
      return result.addWithPaintTransform(
        transform: _receded,
        position: position,
        hitTest: (result, local) => super.hitTest(result, position: local),
      );
    }
    return result.addWithPaintOffset(
      offset: _fading ? Offset.zero : Offset(_shift, 0),
      position: position,
      hitTest: (result, local) => super.hitTest(result, position: local),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    final p = _presence?.value;
    if (child == null) return;
    if (_scale != 1) {
      _clip.layer = null;
      _offset.layer = null;
      _opacity.layer = null;
      _transform.layer = context.pushTransform(
        needsCompositing,
        offset,
        _receded,
        super.paint,
        oldLayer: _transform.layer,
      );
      return;
    }
    _transform.layer = null;
    if (p == null) {
      _clip.layer = null;
      _offset.layer = null;
      _opacity.layer = null;
      super.paint(context, offset);
      return;
    }
    if (_fade?.value case final fade?) {
      _clip.layer = null;
      _offset.layer = null;
      final shown = top ? fade.page : fade.below;
      _opacity.layer = context.pushOpacity(
        offset,
        Color.getAlphaFromOpacity(shown.clamp(0.0, 1.0)),
        super.paint,
        oldLayer: _opacity.layer,
      );
      return;
    }
    _opacity.layer = null;
    final resting = top ? p >= 1 : p <= 0;
    if (resting) {
      _clip.layer = null;
      _offset.layer = null;
      super.paint(context, offset);
      return;
    }
    final box = Offset.zero & size;
    final card = _radius.toRRect(box);
    final at = offset.translate(_shift, 0);
    final layer = _offset.layer ??= OffsetLayer();
    layer.offset = at;
    context.pushLayer(layer, (context, offset) {
      if (top) {
        final shadow = Paint();
        shadow.color = const Color(0xFF000000).withValues(
          alpha: _cardShadowOpacity,
        );
        shadow.maskFilter = const MaskFilter.blur(
          BlurStyle.normal,
          _cardShadowRadius / 2,
        );
        context.canvas.drawRRect(
          card.shift(
            offset + const Offset(0, _cardShadowOffset),
          ),
          shadow,
        );
      }
      _clip.layer = context.pushClipRRect(
        needsCompositing,
        offset,
        box,
        card,
        (context, offset) {
          context.paintChild(child, offset);
          if (!top) {
            final dim = Paint();
            dim.color = const Color(0xFF000000).withValues(
              alpha: _underDimOpacity * p.clamp(0.0, 1.0),
            );
            context.canvas.drawRect(offset & size, dim);
          }
        },
        oldLayer: _clip.layer,
      );
    }, Offset.zero);
  }
}

/// The page under the card of a glass page pushed above it, moved aside
/// and dimmed with that page's progress, or as it is while none is: the
/// page keeps its place in the tree as pages above it come and go.
class _Covered extends SingleChildRenderObjectWidget {
  const _Covered({required this.cover, super.child});

  final ValueListenable<GlassPageRoute<Object?>?> cover;

  @override
  _RenderCovered createRenderObject(BuildContext context) => _RenderCovered(
    cover: cover,
    radius: _cardRadius(context),
    rtl: context.isRightToLeft,
    following: followsMotion(context),
  );

  @override
  void updateRenderObject(BuildContext context, _RenderCovered renderObject) {
    renderObject.cover = cover;
    renderObject.radius = _cardRadius(context);
    renderObject.rtl = context.isRightToLeft;
    renderObject.following = followsMotion(context);
  }
}

/// How much narrower the page under a zooming page grows as it recedes, and
/// the smallest share of its size it recedes to, as iOS 27 draws it: 0.9138
/// of a 402 point page.
const double _recedeInset = 104 / 3;
const double _recedeFloor = 0.8;

class _RenderCovered extends _RenderCard {
  _RenderCovered({
    required this._cover,
    required super.radius,
    required super.rtl,
    required super.following,
  }) : super(
         presence: null,
         fade: null,
         top: false,
       );

  ValueListenable<GlassPageRoute<Object?>?> _cover;
  ValueListenable<GlassPageRoute<Object?>?> get cover => _cover;
  set cover(ValueListenable<GlassPageRoute<Object?>?> value) {
    if (identical(value, _cover)) return;
    if (attached) _cover.removeListener(_covered);
    _cover = value;
    if (attached) _cover.addListener(_covered);
    _covered();
  }

  // A zooming page above makes this one recede instead of moving it.
  void _covered() {
    final cover = _cover.value;
    final zooms = cover?._zooms ?? false;
    presence = zooms ? null : cover?._progress;
    fade = zooms ? null : cover?._fade;
    recede = zooms ? cover?._recede : null;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _cover.addListener(_covered);
    _covered();
  }

  @override
  void detach() {
    _cover.removeListener(_covered);
    super.detach();
  }
}
