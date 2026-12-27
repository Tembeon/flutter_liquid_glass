part of 'page_route.dart';

/// A page in a slide, as a card with the display's corners: the page on
/// top when [top], moved by its progress, with a light shadow while it
/// moves; otherwise the page below, moved aside and dimmed with the page
/// above's progress. Under a cross-fade either fades instead.
class const _Card({
  required final ValueListenable<double> presence,
  required final ValueListenable<PageFadeOpacity?> fade,
  required final bool top,

  /// The route whose page this card comes around and goes from, as the
  /// framework asks for it, where that page has a place of its own without it.
  final Route<Object?>? around,
  super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderCard createRenderObject(BuildContext context) =>
      _RenderCard(
          presence: presence,
          fade: fade,
          radius: displayCornersOf(context),
          pixels: GlassTraits.of(context).viewPixelRatio,
          rtl: context.isRightToLeft,
          top: top,
        )
        ..around = around
        ..following = followsMotion(context);

  @override
  void updateRenderObject(BuildContext context, _RenderCard renderObject) {
    renderObject.around = around;
    renderObject.presence = presence;
    renderObject.fade = fade;
    renderObject.radius = displayCornersOf(context);
    renderObject.pixels = GlassTraits.of(context).viewPixelRatio;
    renderObject.rtl = context.isRightToLeft;
    renderObject.following = followsMotion(context);
  }
}

/// Paints the card from the progress without building or laying out.
class _RenderCard({
  required var ValueListenable<double>? _presence,
  required var ValueListenable<PageFadeOpacity?>? _fade,
  required var BorderRadius _radius,
  required var double _pixels,
  required var bool _rtl,
  required final bool top,
}) extends RenderProxyBox with RenderMotionFollowMixin implements MotionVeil {
  this {
    _hear();
  }

  /// The route whose page moves out of this card as the card goes.
  Route<Object?>? around;

  // The page keeps its semantics as it moves, and they their parent in this
  // card until its new place is read, which it is not under another page: the
  // next layout in it then sent the framework's geometry pass into the card
  // that had gone, which asserts. A page that shows is read in its new place at
  // once, and keeps its nodes, one of which a screen reader may stand on.
  @override
  void detach() {
    super.detach();
    if (around case final route? when !route.isCurrent) child?.clearSemantics();
  }

  final _clip = LayerHandle<ClipRSuperellipseLayer>();
  final _offset = LayerHandle<OffsetLayer>();
  final _opacity = LayerHandle<OpacityLayer>();
  final _transform = LayerHandle<TransformLayer>();

  // Null for a page below with no glass page above it: it paints as it is.
  ValueListenable<double>? get presence => _presence;
  set presence(ValueListenable<double>? value) {
    if (identical(value, _presence)) return;
    if ((value == null) != (_presence == null)) {
      markNeedsCompositingBitsUpdate();
    }
    _presence = value;
    _hear();
    _moved();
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
    _moved();
  }

  ValueListenable<PageFadeOpacity?>? get fade => _fade;
  set fade(ValueListenable<PageFadeOpacity?>? value) {
    if (identical(value, _fade)) return;
    _fade = value;
    _hear();
    _moved();
  }

  Iterable<Listenable> get _others => const [];

  void _hear() => motionFollow.hear([
    for (final other in _others) (other, _moved),
    if (_presence case final presence?) (presence, _moved),
    if (_fade case final fade?) (fade, _moved),
    if (_recede case final recede?) (recede, _moved),
  ]);

  // The shift is the page's paint transform, so its semantics move too:
  // once at rest, as a screen reader reads a page that stands still, and as
  // the page above goes and takes the shift with it.
  void _moved() {
    markNeedsPaint();
    final p = _progress;
    if (p == null || p == 0 || p == 1) markNeedsSemanticsUpdate();
  }

  // What the card draws of [presence], [fade] and [recede] now.
  double? get _progress => _presence?.value;
  PageFadeOpacity? get _faded => _fade?.value;
  double get _receding => _recede?.value ?? 0;

  bool get _fading => _faded != null;

  @override
  double fadeOf(RenderObject child) => switch (_faded) {
    final fade? when _progress != null => _shownBy(fade),
    _ => 1,
  };

  @override
  bool blursOrClips(RenderObject child) => !_fading && !_rests;

  // Whether the page lies where its route puts it once nothing moves.
  bool get _rests => switch (_progress) {
    null => true,
    final p => top ? p == 1 : p <= 0,
  };

  double _shownBy(PageFadeOpacity fade) =>
      (top ? fade.page : fade.below).clamp(0.0, 1.0);

  BorderRadius get radius => _radius;
  set radius(BorderRadius value) {
    if (value == _radius) return;
    _radius = value;
    markNeedsPaint();
  }

  // The view's device pixels per logical pixel.
  double get pixels => _pixels;
  set pixels(double value) {
    if (value == _pixels) return;
    _pixels = value;
    markNeedsPaint();
  }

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

  // The size the page was laid out at last, zero before: what is in it may ask
  // where it stands while it lays out alone, as a text field does, when a
  // render object may not read its parent's size, or before the page is laid
  // out, as a focused field in a split view's column that stacks under another.
  Size _laidOut = Size.zero;

  @override
  void performLayout() {
    super.performLayout();
    _laidOut = size;
  }

  // On the device's pixels, where a page draws as it does at rest and its
  // glass moves along with it.
  double get _shift {
    final p = _progress;
    if (p == null) return 0;
    final width = _laidOut.width;
    final aside = width - (_underneathKeeps * width).round();
    final shift = top ? (1 - p) * width : -aside * p.clamp(0.0, 1.0);
    return onDevicePixels(_rtl ? -shift : shift, _pixels);
  }

  @override
  bool get alwaysNeedsCompositing =>
      child != null && (_presence != null || _recede != null);

  // The page's scale under a zooming page: it recedes about its center by
  // [_recedeInset] of its width, to [_recedeFloor] at most.
  double get _scale {
    final r = _receding;
    if (r <= 0) return 1;
    final width = _laidOut.width;
    final full = width <= 0
        ? 1.0
        : math.max(_recedeFloor, (width - _recedeInset) / width);
    return 1 - (1 - full) * r.clamp(0.0, 1.0);
  }

  Matrix4 get _receded {
    final s = _scale;
    final c = _laidOut.center(Offset.zero);
    return Matrix4.identity()
      ..translateByDouble(c.dx * (1 - s), c.dy * (1 - s), 0, 1)
      ..scaleByDouble(s, s, 1, 1);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_scale != 1) transform.multiply(_receded);
    if (!_fading) transform.translateByDouble(_shift, 0, 0, 1);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_scale == 1) return _hitTestMoved(result, position);
    return result.addWithPaintTransform(
      transform: _receded,
      position: position,
      hitTest: _hitTestMoved,
    );
  }

  bool _hitTestMoved(BoxHitTestResult result, Offset position) =>
      result.addWithPaintOffset(
        offset: _fading ? Offset.zero : Offset(_shift, 0),
        position: position,
        hitTest: (result, local) => super.hitTest(result, position: local),
      );

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    if (_scale == 1) {
      _transform.layer = null;
      return _paintMoved(context, offset);
    }
    _transform.layer = context.pushTransform(
      needsCompositing,
      offset,
      _receded,
      _paintMoved,
      oldLayer: _transform.layer,
    );
  }

  void _paintMoved(PaintingContext context, Offset offset) {
    final p = _progress;
    if (p == null) {
      _clip.layer = null;
      _offset.layer = null;
      _opacity.layer = null;
      super.paint(context, offset);
      return;
    }
    if (_faded case final fade?) {
      _clip.layer = null;
      _offset.layer = null;
      _opacity.layer = context.pushOpacity(
        offset,
        Color.getAlphaFromOpacity(_shownBy(fade)),
        super.paint,
        oldLayer: _opacity.layer,
      );
      return;
    }
    _opacity.layer = null;
    if (_rests) {
      _clip.layer = null;
      _offset.layer = null;
      super.paint(context, offset);
      return;
    }
    final box = Offset.zero & size;
    final card = RSuperellipse.fromRectAndCorners(
      box,
      topLeft: _radius.topLeft,
      topRight: _radius.topRight,
      bottomLeft: _radius.bottomLeft,
      bottomRight: _radius.bottomRight,
    );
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
        LiquidRoundedSuperellipse.vertical(
          top: _radius.topLeft.x,
          bottom: _radius.bottomLeft.x,
        ).paintInterior(
          context.canvas,
          box.shift(offset + const Offset(0, _cardShadowOffset)),
          shadow,
        );
      }
      _clip.layer = context.pushClipRSuperellipse(
        needsCompositing,
        offset,
        box,
        card,
        (context, offset) {
          context.paintChild(child!, offset);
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
class const _Covered({
  required final ValueListenable<List<GlassPageRoute<Object?>>> covers,
  super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderCovered createRenderObject(BuildContext context) => _RenderCovered(
    covers: covers,
    radius: displayCornersOf(context),
    pixels: GlassTraits.of(context).viewPixelRatio,
    rtl: context.isRightToLeft,
  )..following = followsMotion(context);

  @override
  void updateRenderObject(BuildContext context, _RenderCovered renderObject) {
    renderObject.covers = covers;
    renderObject.radius = displayCornersOf(context);
    renderObject.pixels = GlassTraits.of(context).viewPixelRatio;
    renderObject.rtl = context.isRightToLeft;
    renderObject.following = followsMotion(context);
  }
}

/// How much narrower the page under a zooming page grows as it recedes, and
/// the smallest share of its size it recedes to.
///
/// The inset is measured on the iOS 27.2 simulator: the page shrinks to
/// 0.9138 of a 402 point page (navigation pages passport, "Recheck"). The
/// floor is not measured.
const double _recedeInset = 104 / 3;
const double _recedeFloor = 0.8;

class _RenderCovered({
  required var ValueListenable<List<GlassPageRoute<Object?>>> _covers,
  required super.radius,
  required super.pixels,
  required super.rtl,
}) extends _RenderCard {
  this
    : super(
        presence: null,
        fade: null,
        top: false,
      );

  ValueListenable<List<GlassPageRoute<Object?>>> get covers => _covers;
  set covers(ValueListenable<List<GlassPageRoute<Object?>>> value) {
    if (identical(value, _covers)) return;
    if (attached) _covers.removeListener(_covered);
    _covers = value;
    if (attached) _covers.addListener(_covered);
    _covered();
  }

  // The pages still on their way out that change this one as its cover does.
  List<GlassPageRoute<Object?>> _leaving = const [];

  // A zooming page above makes this one recede instead of moving it. Where one
  // of the two kinds comes in as one of the other still goes, it does both.
  void _covered() {
    // What a page with a transition of its own does to this one is around it.
    final covers = [
      for (final page in _covers.value)
        if (page._transition == null) page,
    ];
    final cover = covers.lastOrNull;
    final zooms = cover?._zooms ?? false;
    final leaving = [
      for (final page in covers)
        if (!identical(page, cover)) page,
    ];
    final left = !listEquals(leaving, _leaving);
    _leaving = leaving;
    presence = zooms ? null : cover?._progress;
    fade = zooms ? null : cover?._fade;
    recede = zooms ? cover?._recede : null;
    _hear();
    if (left) _moved();
  }

  @override
  Iterable<Listenable> get _others => [
    for (final page in _leaving) ...[
      if (page._zooms) page._recede else ...[page._progress, page._fade],
    ],
  ];

  // How far the page is away under the top one and those of the leaving that
  // zoom, or do not, with it: what each leaves of its way back is a share of
  // what the others do.
  double _under(
    double top,
    double Function(GlassPageRoute<Object?> page) of, {
    bool zooming = false,
  }) {
    var kept = 1 - top;
    for (final page in _leaving) {
      if (page._zooms == zooming) kept *= 1 - of(page).clamp(0.0, 1.0);
    }
    return 1 - kept;
  }

  @override
  double? get _progress {
    final top = super._progress;
    if (top == null && _leaving.every((page) => page._zooms)) return null;
    return _under(
      top ?? 0,
      (page) => page._fade.value == null ? page._progress.value : 0,
    );
  }

  // Before the first frame of its push a page neither slides nor fades: one
  // still on its way out fades this one alone.
  @override
  PageFadeOpacity? get _faded {
    final fade = super._faded;
    if (fade == null &&
        !_leaving.any((page) => !page._zooms && page._fade.value != null)) {
      return null;
    }
    return PageFadeOpacity(
      page: fade?.page ?? 1,
      below:
          1 -
          _under(
            1 - (fade?.below ?? 1),
            (page) => 1 - (page._fade.value?.below ?? 1),
          ),
    );
  }

  @override
  double get _receding =>
      _under(super._receding, (page) => page._recede.value, zooming: true);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _covers.addListener(_covered);
    _covered();
  }

  @override
  void detach() {
    _covers.removeListener(_covered);
    super.detach();
  }
}

/// A page in the transition of the app's own that [route] comes in by: the page
/// of [route] when [incoming], else the one it covers.
class const _Posed({
  required final GlassPageRoute<Object?> route,
  required final ContentTransition transition,
  required final bool incoming,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_Posed> createState() => _PosedState();
}

class _PosedState() extends State<_Posed> {
  late MotionSelection<MotionPose> _pose;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(_Posed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.route, widget.route)) _follow();
  }

  void _follow() {
    final _Posed(:route, :incoming) = widget;
    final direction = Directionality.of(context);
    _pose = route._motion.select(
      (_) =>
          incoming ? _poseOf(route, direction) : _poseUnder(route, direction),
    );
  }

  @override
  Widget build(BuildContext context) => _InPose(
    pose: _pose,
    alignment: widget.transition.alignment,
    child: widget.child,
  );
}

// How the page of [route] looks in the transition of the app's own it comes in
// by.
MotionPose _poseOf(GlassPageRoute<Object?> route, TextDirection direction) =>
    switch (route._motion) {
      PageMotion(crossFade: final fade?) => MotionPose(opacity: fade.page),
      // A cross-fade starts with the push's first frame, from nothing.
      PageSlideMotion(crossFades: true, awaitsStart: true) => const MotionPose(
        opacity: 0,
      ),
      // It stays for its bars alone, whatever a transition leaves of it.
      PageSlideMotion(isOut: true) => const MotionPose(opacity: 0),
      // The ends stand still, whatever a transition answers there.
      PageMotion(progress: 1) => MotionPose.identity,
      PageMotion(:final progress) => route._transition!.wornAt(
        progress,
        direction: direction,
      ),
    };

// How the page under that of [route] looks as it goes out by the transition,
// [share] of the way there.
MotionPose _poseUnder(
  GlassPageRoute<Object?> route,
  TextDirection direction, [
  double share = 1,
]) {
  if (route._fade.value case final fade?) {
    return MotionPose(opacity: 1 - (1 - fade.below) * share);
  }
  final progress = route._progress.value * share;
  return switch (route._motion) {
    PageSlideMotion(crossFades: true, awaitsStart: true) => MotionPose.identity,
    _ when progress == 0 => MotionPose.identity,
    _ => route._transition!.wornAt(
      progress,
      direction: direction,
      incoming: false,
    ),
  };
}

/// A page under pages with transitions of the app's own: it goes out by each of
/// them that still shows, in one place in the tree as they come and go.
class const _PosedUnder({
  required final ValueListenable<List<GlassPageRoute<Object?>>> covers,
  required final MotionClock clock,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_PosedUnder> createState() => _PosedUnderState();
}

class _PosedUnderState() extends State<_PosedUnder> {
  late final _over = MotionSignal(_posing(), clock: widget.clock);
  late MotionSelection<MotionPose> _pose;

  @override
  void initState() {
    super.initState();
    widget.covers.addListener(_covered);
  }

  List<GlassPageRoute<Object?>> _posing() => [
    for (final page in widget.covers.value)
      if (page._transition != null) page,
  ];

  void _covered() => _over.write(widget.clock.now, _posing());

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final direction = Directionality.of(context);
    _pose = MotionSelection(() => _under(direction), clock: widget.clock);
  }

  // The page above, last, has what it leaves of the way to those still on
  // theirs out: it takes over from where they had this one.
  MotionPose _under(TextDirection direction) {
    var pose = MotionPose.identity;
    var share = 1.0;
    for (final page in _over.value.reversed) {
      final under = _poseUnder(page, direction, share);
      pose = pose.compose(
        _aboutCenter(under, page._transition!.alignment.resolve(direction)),
      );
      share *= 1 - page._progress.value.clamp(0.0, 1.0);
    }
    return pose;
  }

  // The page's, zero before its first layout.
  Size _size = Size.zero;

  // [pose] about [pivot] as one about the center, where poses with pivots of
  // their own add up.
  MotionPose _aboutCenter(MotionPose pose, Alignment pivot) {
    if (pose.scale == 1 && pose.rotation == 0) return pose;
    final from = pivot.alongSize(_size) - _size.center(Offset.zero);
    final turned = Offset.fromDirection(
      from.direction + pose.rotation,
      from.distance * pose.scale,
    );
    return pose.compose(MotionPose(offset: from - turned));
  }

  @override
  void dispose() {
    widget.covers.removeListener(_covered);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _InPose(
    pose: _pose,
    alignment: Alignment.center,
    child: MotionMeasure(
      onSize: (_, size) => _size = size,
      child: widget.child,
    ),
  );
}

/// A page as [pose] has it, cut to the display's corners while it moves, where
/// a page at rest is cut by the display itself.
class const _InPose({
  required final MotionSelection<MotionPose> pose,
  required final AlignmentGeometry alignment,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => MotionTransition(
    pose: pose,
    alignment: alignment,
    child: _Corners(
      pose: pose,
      radius: displayCornersOf(context),
      child: child,
    ),
  );
}

class const _Corners({
  required final ValueListenable<MotionPose> pose,
  required final BorderRadius radius,
  super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderCorners createRenderObject(BuildContext context) =>
      _RenderCorners(pose, radius)..following = followsMotion(context);

  @override
  void updateRenderObject(BuildContext context, _RenderCorners renderObject) =>
      renderObject
        ..cut(pose, radius)
        ..following = followsMotion(context);
}

class _RenderCorners(
  var ValueListenable<MotionPose> _pose,
  var BorderRadius _radius,
) extends RenderProxyBox with RenderMotionFollowMixin {
  this {
    _hear();
  }

  final _clip = LayerHandle<ClipRSuperellipseLayer>();
  bool _cuts = false;

  void _hear() => motionFollow.hear([(_pose, _posed)]);

  void _posed() {
    if (_pose.value.isIdentity == _cuts) markNeedsPaint();
  }

  /// Cuts the page to [radius] while [pose] changes how it looks.
  void cut(ValueListenable<MotionPose> pose, BorderRadius radius) {
    if (identical(pose, _pose) && radius == _radius) return;
    _pose = pose;
    _radius = radius;
    _hear();
    markNeedsPaint();
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _cuts = !_pose.value.isIdentity;
    if (!_cuts || _radius == BorderRadius.zero) {
      _clip.layer = null;
      super.paint(context, offset);
      return;
    }
    final box = Offset.zero & size;
    _clip.layer = context.pushClipRSuperellipse(
      needsCompositing,
      offset,
      box,
      RSuperellipse.fromRectAndCorners(
        box,
        topLeft: _radius.topLeft,
        topRight: _radius.topRight,
        bottomLeft: _radius.bottomLeft,
        bottomRight: _radius.bottomRight,
      ),
      super.paint,
      oldLayer: _clip.layer,
    );
  }
}
