part of 'page_route.dart';

class const _Zoom({
  required final GlassZoomHost host,
  required final ZoomPageMotion motion,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_Zoom> createState() => _ZoomState();
}

/// The page's zoom out of its source and back, and its drag to dismiss.
class _ZoomState() extends State<_Zoom> {
  late final _input = _ZoomDrag(this);
  late final _pinch = _ZoomPinch(this);
  late final List<Interaction> _interactions = [_input, _pinch];
  bool _phone = true;
  double _portraitWidth = 402;
  late final _press = _SourcePress(host.source);
  late final _pose = motion.select((m) {
    final shown = m.isShown;
    final rests = shown && m.isSettled;
    final at = m.drawnOn(
      rests ? ZoomFrame.unpressed : _press.part(shown: shown),
    );
    return (
      rect: at.rect,
      radius: at.radius,
      fade: m.fade,
      look: m.lookOpacity,
      lookOnTop: m.isLookOnTop,
      background: _backgroundOf(host.source),
      ground: m.groundOpacity,
      content: at.content,
      lookAt: at.look,
      dimming: m.dimming,
      opacity: rests ? 1.0 : m.opacity,
      covers: m.coversBackdrop,
      rests: rests,
    );
  });
  late final _lookSize = motion.select((m) => m.lookSize);
  late final _lookShows = motion.select((m) => m.lookOpacity > 0);
  late final _shared = MatchedZoom(progress: motion.select((m) => m.reach));

  bool _begun = false;
  VoidCallback? _cancelStart;

  GlassZoomHost get host => widget.host;
  PresentationRouteMixin<Object?> get route => host.route;
  ZoomPageMotion get motion => widget.motion;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resize();
    if (_begun) return;
    _begun = true;
    // A page added without a push, as a navigator's first, stands in place.
    if (route.animation?.status == AnimationStatus.completed) {
      motion.showInPlace(motion.clock.now);
      return;
    }
    _cancelStart = _startOnFirstFrame(motion, host.presented);
  }

  @override
  void dispose() {
    _cancelStart?.call();
    motion.pageGone();
    super.dispose();
  }

  void _resize() {
    final size = MediaQuery.sizeOf(context);
    final corners = WindowCorners.of(context);
    motion.displayRadius = corners.card.topLeft.x;
    motion.windowRadius = corners.restOf(size).topLeft.x;
    motion.resize(motion.clock.now, size);
  }

  bool get _canPop =>
      motion.takesDrag && route.canDismiss(DismissTrigger.interaction);

  void _dragStarted(double t, Offset from) {
    motion.dragStart(t, from);
    route.beginInteraction();
  }

  void _edgePanStarted(
    double t,
    Offset position, {
    required Offset from,
    required TextDirection textDirection,
  }) {
    motion.edgePanStart(t, position, from: from, textDirection: textDirection);
    route.beginInteraction();
  }

  void _pinchStarted(double t, Offset focal) {
    motion.pinchStart(t, focal);
    route.beginInteraction();
  }

  // The finger lifted moving at [velocity], or a pinch ended with none.
  void _released(double t, {Offset velocity = Offset.zero}) {
    if (motion.dragEnd(t, velocity: velocity)) {
      host.released?.call(t);
      route.dismiss(DismissTrigger.interaction);
      // A PopScope vetoed the pop, or a page came over this one under the
      // finger: it returns.
      if (motion.isDragging) motion.stay(t);
    }
    // After the pop, so that the focus goes to what it revealed.
    route.endInteraction();
  }

  // A cancelled touch chose nothing: the page returns wherever it stands.
  void _cancelled(double t) {
    motion.stay(t);
    route.endInteraction();
  }

  Matrix4 _placeLook(Size size) =>
      _placed(Rect.zero, motion.placeLook(size, _pose.value.rect));

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    _phone = GlassEnvironment.of(context).formFactor == GlassFormFactor.phone;
    _portraitWidth = size.shortestSide;
    final hasLook = zoomSourceOf(host.source) != null;
    return InputRegion(
      interactions: _interactions,
      child: _ZoomBox(
        pose: _pose,
        lookSize: _lookSize,
        page: size,
        pixelRatio: GlassTraitsInternal.viewPixelRatioAt(context),
        dimColor:
            GlassDynamicColor.maybeResolve(
              host.dimmingColor() ?? GlassTheme.colorSchemeOf(context)?.dimming,
              context,
            ) ??
            const Color.fromRGBO(0, 0, 0, _ZoomLook.dimmingOpacity),
        coverColor: GlassTheme.colorsOf(context).background,
        children: [
          SlotPage(
            child: _ZoomTargets(
              motion: motion,
              child: MatchedZoomScope(
                source: host.source,
                part: MatchedZoomPart.page,
                zoom: _shared,
                child: widget.child,
              ),
            ),
          ),
          if (hasLook)
            IgnorePointer(
              child: MatchedZoomScope(
                source: host.source,
                part: MatchedZoomPart.look,
                zoom: _shared,
                child: ZoomSourceLook(
                  host.source,
                  shows: _lookShows,
                  moves: _pose,
                  placed: _placeLook,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Tells [motion] where the [GlassZoomTarget] in its page is: of several, as
/// the photos of a pager between two, the one that shows most of itself.
class const _ZoomTargets({
  required final ZoomPageMotion motion,
  super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderZoomTargets createRenderObject(BuildContext context) =>
      _RenderZoomTargets(motion);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderZoomTargets renderObject,
  ) => renderObject.motion = motion;
}

class _RenderZoomTargets(var ZoomPageMotion _motion)
    extends RenderProxyBox
    with MotionResolveHost {
  this {
    _motion.target = _shown;
  }

  final _targets = <_RenderZoomTarget>{};

  ZoomPageMotion get motion => _motion;
  set motion(ZoomPageMotion value) {
    if (identical(value, _motion)) return;
    _motion.target = null;
    _motion = value..target = _shown;
  }

  @override
  bool get resolvesEveryFrame => _targets.isNotEmpty && _motion.followsTarget;

  @override
  void resolve() => _motion.followTarget(_motion.clock.now);

  ZoomTarget? _shown() {
    _RenderZoomTarget? shown;
    var most = 0.0;
    for (final target in _targets) {
      if (!target.hasSize) continue;
      final seen = _seenOf(target);
      if (seen > most) (shown, most) = (target, seen);
    }
    if (shown == null) return null;
    return (
      of: shown,
      rect: MatrixUtils.transformRect(
        transformBetween(shown, this),
        Offset.zero & shown.size,
      ),
    );
  }

  // How much of [target] the page shows, in square points of the page.
  double _seenOf(_RenderZoomTarget target) {
    var seen = Offset.zero & target.size;
    RenderObject child = target;
    while (!identical(child, this)) {
      final parent = child.parent!;
      if (!parent.paintsChild(child)) return 0;
      final way = Matrix4.identity();
      parent.applyPaintTransform(child, way);
      seen = MatrixUtils.transformRect(way, seen);
      if (parent.describeApproximatePaintClip(child) case final clip?) {
        seen = seen.intersect(clip);
      }
      if (seen.isEmpty) return 0;
      child = parent;
    }
    seen = seen.intersect(Offset.zero & size);
    return seen.isEmpty ? 0 : seen.width * seen.height;
  }

  @override
  void dispose() {
    _motion.target = null;
    super.dispose();
  }
}

/// The render object of a [GlassZoomTarget], known to the zoomed page it
/// stands in, if any.
class _RenderZoomTarget({required var bool _isCopy}) extends RenderProxyBox {
  _RenderZoomTargets? _page;

  /// Whether this is a second build of the page's content.
  bool get isCopy => _isCopy;
  set isCopy(bool value) {
    if (value == _isCopy) return;
    _leave();
    _isCopy = value;
    if (attached) _join();
  }

  void _join() {
    if (_isCopy) return;
    var at = parent;
    while (at != null && at is! _RenderZoomTargets) {
      at = at.parent;
    }
    _page = (at as _RenderZoomTargets?)?.._targets.add(this);
  }

  void _leave() {
    _page?._targets.remove(this);
    _page = null;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _join();
  }

  @override
  void detach() {
    _leave();
    super.detach();
  }
}

/// Where the zoom draws its container and what it shows in it, as the
/// motion has it this frame.
typedef _ZoomPose = ({
  Rect rect,
  double radius,
  double fade,
  double look,
  bool lookOnTop,
  Color? background,
  double ground,
  ZoomPlacement content,
  ZoomPlacement lookAt,
  double dimming,
  double opacity,
  bool covers,
  bool rests,
});

/// The zoom's container over the page underneath: the source's look and the
/// page, placed, clipped and faded by the [pose], with the dimming or the
/// commit's cover and the container's shadow under them.
class const _ZoomBox({
  required final ValueListenable<_ZoomPose> pose,
  required final ValueListenable<Size> lookSize,
  required final Size page,
  required final double pixelRatio,
  required final Color dimColor,
  required final Color coverColor,
  super.children,
}) extends MultiChildRenderObjectWidget {
  @override
  _RenderZoom createRenderObject(BuildContext context) => _RenderZoom(
    pose: pose,
    lookSize: lookSize,
    page: page,
    pixelRatio: pixelRatio,
    dimColor: dimColor,
    coverColor: coverColor,
  )..following = followsMotion(context);

  @override
  void updateRenderObject(BuildContext context, _RenderZoom renderObject) {
    renderObject.pose = pose;
    renderObject.lookSize = lookSize;
    renderObject.page = page;
    renderObject.pixelRatio = pixelRatio;
    renderObject.dimColor = dimColor;
    renderObject.coverColor = coverColor;
    renderObject.following = followsMotion(context);
  }
}

// Where [placement] draws what is in the container at [rect].
Matrix4 _placed(Rect rect, ZoomPlacement placement) {
  final ZoomPlacement(:scale, :shift) = placement;
  final at = rect.topLeft + shift;
  final transform = Matrix4.translationValues(at.dx, at.dy, 0);
  transform.scaleByDouble(scale, scale, 1, 1);
  return transform;
}

class _ZoomParentData() extends ContainerBoxParentData<RenderBox> {}

/// Paints the zoom from its pose without building or laying out: the page
/// is laid out once at the page's size and the look at the source's, and
/// each frame only places, clips and fades them. At rest the page paints
/// as it is, with nothing of the zoom around it.
class _RenderZoom({
  required var ValueListenable<_ZoomPose> _pose,
  required var ValueListenable<Size> _lookSize,
  required var Size _page,
  required var double _pixelRatio,
  required var Color _dimColor,
  required var Color _coverColor,
}) extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ZoomParentData>,
        RenderMotionFollowMixin
    implements MotionVeil, PresentationOutline {
  this {
    _hear();
  }

  final _zoomFade = LayerHandle<OpacityLayer>();
  final _clip = LayerHandle<ClipRRectLayer>();
  final _contentClip = LayerHandle<ClipRectLayer>();
  final _contentFade = LayerHandle<OpacityLayer>();
  final _contentPlace = LayerHandle<TransformLayer>();
  final _lookFade = LayerHandle<OpacityLayer>();
  final _lookPlace = LayerHandle<TransformLayer>();
  bool _rested = false;

  ValueListenable<_ZoomPose> get pose => _pose;
  set pose(ValueListenable<_ZoomPose> value) {
    if (identical(value, _pose)) return;
    _pose = value;
    _hear();
    markNeedsPaint();
  }

  ValueListenable<Size> get lookSize => _lookSize;
  set lookSize(ValueListenable<Size> value) {
    if (identical(value, _lookSize)) return;
    _lookSize = value;
    _hear();
    markNeedsLayout();
  }

  Size get page => _page;
  set page(Size value) {
    if (value == _page) return;
    _page = value;
    markNeedsLayout();
  }

  double get pixelRatio => _pixelRatio;
  set pixelRatio(double value) {
    if (value == _pixelRatio) return;
    _pixelRatio = value;
    markNeedsPaint();
  }

  Color get dimColor => _dimColor;
  set dimColor(Color value) {
    if (value == _dimColor) return;
    _dimColor = value;
    markNeedsPaint();
  }

  Color get coverColor => _coverColor;
  set coverColor(Color value) {
    if (value == _coverColor) return;
    _coverColor = value;
    markNeedsPaint();
  }

  void _hear() => motionFollow.hear([
    (_pose, _posed),
    (_lookSize, markNeedsLayout),
  ]);

  // The page's semantics move with it once it rests or leaves its rest, as
  // a screen reader reads a page that stands still.
  void _posed() {
    markNeedsPaint();
    final rests = _pose.value.rests;
    if (rests == _rested) return;
    _rested = rests;
    markNeedsSemanticsUpdate();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ZoomParentData) {
      child.parentData = _ZoomParentData();
    }
  }

  RenderBox? get _look => firstChild == null ? null : childAfter(firstChild!);

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    firstChild?.layout(BoxConstraints.tight(_page));
    _look?.layout(BoxConstraints.tight(_lookSize.value));
  }

  RRect _container(_ZoomPose pose) =>
      RRect.fromRectAndRadius(pose.rect, Radius.circular(pose.radius));

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final pose = _pose.value;
    if (pose.rests) return;
    transform.multiply(
      identical(child, firstChild)
          ? _placed(pose.rect, pose.content)
          : _placed(pose.rect, pose.lookAt),
    );
  }

  @override
  double fadeOf(RenderObject child) {
    final pose = _pose.value;
    if (pose.rests) return 1;
    if (!identical(child, firstChild)) return pose.opacity * pose.look;
    // The look over the page leaves this much of it to be seen.
    return pose.opacity * pose.fade * (pose.lookOnTop ? 1 - pose.look : 1);
  }

  @override
  bool blursOrClips(RenderObject child) => !_pose.value.rests;

  @override
  SourceGeometry? get container {
    final pose = _pose.value;
    if (pose.rests) return SourceGeometry(rect: Offset.zero & size);
    if (pose.opacity < 1) return null;
    return SourceGeometry(
      rect: pose.rect,
      borderRadius: BorderRadius.circular(pose.radius),
    );
  }

  // While the page fades in over the look, that look hides what lies below, and
  // the rest of the container shows it through the page.
  @override
  SourceGeometry? get solid {
    final container = this.container;
    final pose = _pose.value;
    if (container == null || pose.rests) return container;
    final filled = pose.fade >= 1 || _fillsGround(pose);
    if (!filled && (pose.lookOnTop || pose.look < 1)) return null;
    if (filled) return container;
    final look = _lookIn(pose).intersect(pose.rect);
    return look.isEmpty
        ? null
        : SourceGeometry(rect: look, borderRadius: container.borderRadius);
  }

  @override
  double get faded {
    final pose = _pose.value;
    return pose.rests ? 0 : (pose.opacity * pose.fade).clamp(0.0, 1.0);
  }

  Rect _lookIn(_ZoomPose pose) => MatrixUtils.transformRect(
    _placed(pose.rect, pose.lookAt),
    Offset.zero & _lookSize.value,
  );

  // The look is a copy of the source, which screen readers find where it
  // is.
  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (firstChild case final page?) visitor(page);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final page = firstChild;
    if (page == null) return false;
    final pose = _pose.value;
    if (pose.rests) return page.hitTest(result, position: position);
    if (!_container(pose).contains(position)) return false;
    return result.addWithPaintTransform(
      transform: _placed(pose.rect, pose.content),
      position: position,
      hitTest: (result, local) => page.hitTest(result, position: local),
    );
  }

  void _drop() {
    _zoomFade.layer = null;
    _clip.layer = null;
    _contentClip.layer = null;
    _contentFade.layer = null;
    _contentPlace.layer = null;
    _lookFade.layer = null;
    _lookPlace.layer = null;
  }

  @override
  void dispose() {
    _drop();
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final page = firstChild;
    if (page == null) return;
    final pose = _pose.value;
    if (pose.rests) {
      _drop();
      context.paintChild(page, offset);
      return;
    }
    final alpha = Color.getAlphaFromOpacity(pose.opacity.clamp(0.0, 1.0));
    if (alpha == 0) return _drop();
    if (alpha == 255) {
      _zoomFade.layer = null;
      return _paintZoom(context, offset, page, pose);
    }
    _zoomFade.layer = context.pushOpacity(
      offset,
      alpha,
      (context, offset) => _paintZoom(context, offset, page, pose),
      oldLayer: _zoomFade.layer,
    );
  }

  void _paintZoom(
    PaintingContext context,
    Offset offset,
    RenderBox page,
    _ZoomPose pose,
  ) {
    final dimming = pose.dimming;
    if (dimming > 0) {
      final canvas = context.canvas;
      final under = pose.covers ? _coverColor : _dimColor;
      final paint = Paint();
      paint.color = under.withValues(alpha: under.a * dimming);
      canvas.drawRect(offset & size, paint);
      if (!pose.covers) {
        final shadow = Paint();
        shadow.color = const Color(
          0xFF000000,
        ).withValues(alpha: _ZoomLook.shadowOpacity * dimming);
        shadow.maskFilter = const MaskFilter.blur(
          BlurStyle.normal,
          _ZoomLook.shadowSigma,
        );
        canvas.drawRRect(
          _container(
            pose,
          ).shift(offset + const Offset(0, _ZoomLook.shadowOffset)),
          shadow,
        );
      }
    }
    _clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      pose.rect,
      _container(pose),
      (context, offset) {
        _paintGround(context, offset, pose, pose.ground);
        if (!pose.lookOnTop) _paintLook(context, offset, pose);
        _paintContent(context, offset, page, pose);
        if (pose.lookOnTop) _paintLook(context, offset, pose);
      },
      oldLayer: _clip.layer,
    );
  }

  void _paintContent(
    PaintingContext context,
    Offset offset,
    RenderBox page,
    _ZoomPose pose,
  ) {
    final shows = Color.getAlphaFromOpacity(pose.fade) > 0;
    final covered = shows && pose.lookOnTop && _fillsGround(pose);
    void faded(PaintingContext context, Offset offset) => _paintFaded(
      context,
      offset,
      page,
      covered ? 1 : pose.fade,
      _placed(pose.rect, pose.content),
      _contentFade,
      _contentPlace,
    );

    if (covered) {
      _contentClip.layer = null;
      faded(context, offset);
      _paintGround(context, offset, pose, 1 - pose.fade);
      return;
    }
    final within = _withinLook(pose);
    if (within == null) {
      _contentClip.layer = null;
      return faded(context, offset);
    }
    _contentClip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      within,
      faded,
      oldLayer: _contentClip.layer,
    );
  }

  // What shows of a page whose look goes on past its sides, or null where it
  // does not. The two show the same there, and between them the page's ground:
  // its edge and that of what lies on it are each softened by themselves over
  // the pixel they share. So the page ends before that pixel.
  Rect? _withinLook(_ZoomPose pose) {
    if (pose.lookOnTop || pose.look <= 0) return null;
    final Rect(:left, :top, :right, :bottom) = MatrixUtils.transformRect(
      _placed(pose.rect, pose.content),
      Offset.zero & _page,
    );
    final look = _lookIn(
      pose,
    ).intersect(pose.rect).deflate(precisionErrorTolerance);
    final sides = (
      left: left > look.left,
      top: top > look.top,
      right: right < look.right,
      bottom: bottom < look.bottom,
    );
    if (sides == (left: false, top: false, right: false, bottom: false)) {
      return null;
    }
    // A hard clip goes to the nearest whole pixel.
    final half = 0.5 / _pixelRatio;
    return Rect.fromLTRB(
      left + (sides.left ? half : -1),
      top + (sides.top ? half : -1),
      right - (sides.right ? half : -1),
      bottom - (sides.bottom ? half : -1),
    );
  }

  // Whether the source's background is whole under the page: then one that
  // fades shows the same through it as that color drawn over the page, which
  // takes no pass of its own.
  bool _fillsGround(_ZoomPose pose) =>
      pose.background?.a == 1 && pose.ground >= 1;

  void _paintGround(
    PaintingContext context,
    Offset offset,
    _ZoomPose pose,
    double opacity,
  ) {
    final color = pose.background;
    if (color == null || opacity <= 0) return;
    final paint = Paint();
    paint.color = color.withValues(alpha: color.a * opacity);
    context.canvas.drawRect(pose.rect.shift(offset), paint);
  }

  void _paintLook(PaintingContext context, Offset offset, _ZoomPose pose) {
    final look = _look;
    if (look == null) {
      _lookFade.layer = null;
      _lookPlace.layer = null;
      return;
    }
    _paintFaded(
      context,
      offset,
      look,
      pose.look,
      _placed(pose.rect, pose.lookAt),
      _lookFade,
      _lookPlace,
    );
  }

  void _paintFaded(
    PaintingContext context,
    Offset offset,
    RenderBox child,
    double opacity,
    Matrix4 placement,
    LayerHandle<OpacityLayer> fade,
    LayerHandle<TransformLayer> place,
  ) {
    final alpha = Color.getAlphaFromOpacity(opacity.clamp(0.0, 1.0));
    if (alpha == 0) {
      fade.layer = null;
      place.layer = null;
      return;
    }
    void placed(PaintingContext context, Offset offset) {
      place.layer = context.pushTransform(
        needsCompositing,
        offset,
        placement,
        (context, offset) => context.paintChild(child, offset),
        oldLayer: place.layer,
      );
    }

    if (alpha == 255) {
      fade.layer = null;
      placed(context, offset);
      return;
    }
    fade.layer = context.pushOpacity(
      offset,
      alpha,
      placed,
      oldLayer: fade.layer,
    );
  }
}

/// The drag that dismisses a zoomed page: a touch that moves down or
/// toward the trailing side past UIKit's slop takes the page, and so does
/// one on the leading edge that moves inward as the navigation's edge pan
/// does ([NavigationPopMotion.edgeHysteresis], no cones); the page follows
/// the finger and, on release, pops into its source or returns.
///
/// A scroll view under the finger keeps the swipes that scroll it from where
/// it stands as the finger lands, and leaves the others to the page, as UIKit
/// refuses the zoom's swipe only while a scroll view it tracks can still
/// scroll toward its top, or toward its leading edge.
//
// NEAR: every scroll view under the finger counts; which of them UIKit tracks
// is not measured.
final class _ZoomDrag(final _ZoomState _zoom) extends Interaction {
  this : super(role: InteractionRole.gesture);

  bool _touching = false;
  TextDirection _textDirection = TextDirection.ltr;
  Offset _start = Offset.zero;
  Offset _last = Offset.zero;
  double _downTime = 0;
  bool _fromEdge = false;
  bool _dragging = false;
  // The ways a scroll view under the finger still scrolls.
  Set<AxisDirection> _scrolls = const {};
  // How far the finger goes before the page takes it: over a scroll view that
  // starts sooner than UIKit's pan does, as on Android, no farther than that.
  double _slop = ZoomPageTuning.panSlop;
  double _edgeSlop = NavigationPopMotion.edgeHysteresis;

  @override
  Set<InputKind> get takes => const {InputKind.pointer, InputKind.trackpadPan};

  @override
  Set<Axis> get dragAxes => const {Axis.horizontal, Axis.vertical};

  @override
  bool get dragged => _dragging;

  @override
  bool get goesBeforeDrags {
    if (!_touching || !_fromEdge || _dragging) return false;
    final travel = _last.dx - _start.dx;
    final inward = _textDirection == TextDirection.rtl ? -travel : travel;
    return inward > -InteractionSession.panHysteresis;
  }

  @override
  bool goesBeforeScrolls(Axis axis) =>
      _touching &&
      !_dragging &&
      (axis == Axis.horizontal && goesBeforeDrags ||
          !_scrolls.contains(_way(axis)));

  // The way a swipe along [axis] takes the page.
  AxisDirection _way(Axis axis) => switch (axis) {
    Axis.vertical => AxisDirection.down,
    Axis.horizontal => textDirectionToAxisDirection(_textDirection),
  };

  @override
  bool accepts(PointerDownInput down) => super.accepts(down) && _zoom._canPop;

  InteractionUpdate _fail() {
    _touching = false;
    return const InteractionUpdate(fails: true);
  }

  /// A pinch took the page: the finger no longer drags it, even once the
  /// pinch ends.
  void yieldToPinch() => _touching = false;

  // Another page may have come over this one since the touch.
  bool get _mayBegin => _zoom._canPop && _zoom.host.dismissShouldBegin();

  @override
  InteractionUpdate handle(InteractionInput input) {
    final motion = _zoom.motion;
    switch (input) {
      case PointerDownInput() when accepts(input):
        _touching = true;
        _textDirection = input.textDirection;
        _start = input.position;
        _last = input.position;
        _downTime = input.time;
        _scrolls = input.innerScrollDirections;
        _slop = input.innerScrollAxes.isEmpty
            ? ZoomPageTuning.panSlop
            : math.min(ZoomPageTuning.panSlop, input.arenaSlop);
        _edgeSlop = _edgeSlopOf(input);
        final x = input.readingMirror.map(input).position.dx;
        _fromEdge =
            !input.isTrackpadPan &&
            x <=
                NavigationPopMotion.edgeWidth(
                  _zoom._portraitWidth,
                  phone: _zoom._phone,
                );
        _dragging = false;
      case PointerMoveInput() when _touching:
        final last = _last;
        _last = input.position;
        final delta = input.position - _start;
        if (!_dragging) {
          if (_fromEdge) {
            final travel = _textDirection == TextDirection.rtl
                ? -delta.dx
                : delta.dx;
            if (travel > NavigationPopMotion.edgeHysteresis) {
              if (!_mayBegin) return _fail();
              _dragging = true;
              _zoom._edgePanStarted(
                input.time,
                _start,
                from: last,
                textDirection: _textDirection,
              );
              motion.dragUpdate(input.time, input.position);
              return const InteractionUpdate(verdict: .recognized);
            }
            final drift = NavigationPopMotion.edgeDrift(input.time - _downTime);
            if (delta.dy.abs() > drift) {
              _fromEdge = false;
            } else if (delta.dy.abs() < delta.dx.abs() ||
                motion.allowsDrag(
                      delta,
                      textDirection: _textDirection,
                      slop: _slop,
                    ) !=
                    true) {
              // The edge pan still waits; a swipe down may take the touch.
              if (travel <= _edgeSlop) break;
              return const InteractionUpdate(verdict: .recognized);
            }
          }
          final allowed = motion.allowsDrag(
            delta,
            textDirection: _textDirection,
            slop: _slop,
          );
          if (allowed == null) break;
          final way = _way(
            delta.dy.abs() >= delta.dx.abs() ? Axis.vertical : Axis.horizontal,
          );
          if (!allowed || _scrolls.contains(way) || !_mayBegin) return _fail();
          _dragging = true;
          _zoom._dragStarted(input.time, _start);
          motion.dragUpdate(input.time, input.position);
          return const InteractionUpdate(verdict: .recognized);
        }
        motion.dragUpdate(input.time, input.position);
      case PointerUpInput() when _touching:
        _touching = false;
        if (!_dragging) return const InteractionUpdate(fails: true);
        _dragging = false;
        motion.dragUpdate(input.time, input.position);
        _zoom._released(input.time, velocity: input.velocity);
      case PointerCancelInput() when _touching:
        _touching = false;
        if (_dragging) {
          _dragging = false;
          _zoom._cancelled(input.time);
        }
        return const InteractionUpdate(fails: true);
      default:
    }
    return InteractionUpdate.none;
  }
}

/// The pinch that dismisses a zoomed page: two fingers on the page that
/// draw together take it once they stand closer than they began, and the
/// page shrinks with them about the point between them, as UIKit's pinch
/// does; on release it pops into its source or returns. It hears every
/// finger beside the page's other input, which hears only the first.
final class _ZoomPinch(final _ZoomState _zoom) extends Interaction {
  this : super(role: InteractionRole.observer);

  final Map<int, Offset> _fingers = {};
  double _span = 0;
  Offset _focal = Offset.zero;
  bool _refused = false;
  bool pinching = false;

  @override
  bool accepts(PointerDownInput down) =>
      super.accepts(down) && (_fingers.isNotEmpty || _zoom._canPop);

  (double, Offset)? get _pair {
    if (_fingers.length < 2) return null;
    final [a, b, ...] = _fingers.values.toList();
    return ((a - b).distance, (a + b) / 2);
  }

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput(:final pointer, :final position):
        if (_fingers.length >= 2) break;
        if (_fingers.isEmpty) _refused = false;
        _fingers[pointer] = position;
        if (_pair case (final span, final focal)) {
          _span = span;
          _focal = focal;
        }
      case PointerMoveInput(:final pointer, :final position)
          when _fingers.containsKey(pointer):
        _fingers[pointer] = position;
        final (span, focal) = _pair ?? (0.0, Offset.zero);
        if (_span <= 0 || span <= 0) break;
        final scale = span / _span;
        if (!pinching) {
          if (scale >= 1 || _refused || _zoom._input.dragged) break;
          if (!_zoom._canPop || !_zoom.host.dismissShouldBegin()) {
            _refused = true;
            break;
          }
          pinching = true;
          _zoom._input.yieldToPinch();
          _zoom._pinchStarted(input.time, _focal);
        }
        _zoom.motion.pinchUpdate(input.time, scale, focal);
      case PointerUpInput(:final pointer) || PointerCancelInput(:final pointer)
          when _fingers.containsKey(pointer):
        _fingers.remove(pointer);
        _span = 0;
        if (pinching) {
          pinching = false;
          if (input is PointerCancelInput) {
            _zoom._cancelled(input.time);
          } else {
            _zoom._released(input.time);
          }
        }
      default:
    }
    return InteractionUpdate.none;
  }
}

// The zoom's dimming and the container's shadow (navigation passport).
abstract final class _ZoomLook() {
  /// The opacity of the black dimming over the page underneath (a 50
  /// percent grey reads 128 -> 109 on the device, whatever the drag).
  static const double dimmingOpacity = 0.15;

  /// The opacity of the container's black shadow (the grey page darkens
  /// from 109 to 89 at the container's edge).
  static const double shadowOpacity = 0.36;

  /// The Gaussian sigma of the container's shadow in points (the
  /// darkening falls to a third 20 points out and to nothing by 60).
  static const double shadowSigma = 30;

  /// How far below the container its shadow sits, in points.
  static const double shadowOffset = 4;
}

/// One look of a source in a [ZoomSourceLook]: laid out at the size the zoom
/// gives it for as long as [shown] is [of] what this one is, and from then on
/// as it was, [placed] as a look of that size.
///
/// It draws nothing where [shown] is past its [turn] before the zoom has
/// [drawn] it.
class const _LookPicture({
  required final _ShownSource shown,
  required final int turn,
  required final int of,
  required final Set<int> drawn,
  required final Matrix4 Function(Size size) placed,
  required final Listenable? moves,
  required super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderLookPicture createRenderObject(BuildContext context) =>
      _RenderLookPicture(
        shown: shown,
        turn: turn,
        of: of,
        drawn: drawn,
        placed: placed,
        moves: moves,
      )..following = followsMotion(context);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLookPicture renderObject,
  ) => renderObject
    ..shown = shown
    ..turn = turn
    ..of = of
    ..drawn = drawn
    ..placed = placed
    ..moves = moves
    ..following = followsMotion(context);
}

class _RenderLookPicture({
  required var _ShownSource shown,
  required var int turn,
  required var int of,
  required var Set<int> drawn,
  required var Matrix4 Function(Size size) placed,
  required var Listenable? _moves,
}) extends RenderProxyBox with RenderMotionFollowMixin {
  this {
    _hear();
  }

  Size _laidOut = Size.zero;

  // The size it was last given that shows anything: a sheet at rest gives none.
  Size _own = Size.zero;

  Listenable? get moves => _moves;
  set moves(Listenable? value) {
    if (identical(value, _moves)) return;
    _moves = value;
    _hear();
    _moved();
  }

  void _hear() => motionFollow.hear([
    if (_moves case final moves?) (moves, _moved),
  ]);

  bool get _asLaidOut => _laidOut == size || _laidOut.isEmpty || size.isEmpty;

  void _moved() {
    if (hasSize && !_asLaidOut) markNeedsPaint();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    // The zoom knows of another look, and gives that one's size, a frame before
    // this one is told to go.
    final stays = shown.of == of;
    if (stays && !size.isEmpty) _own = size;
    _laidOut = stays ? size : _own;
    child?.layout(BoxConstraints.tight(_laidOut));
  }

  // From where the zoom draws a look of the size it gives now to where it draws
  // one of this one's.
  Matrix4 get _place =>
      (Matrix4.tryInvert(placed(size)) ?? Matrix4.zero())
        ..multiply(placed(_laidOut));

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (!_asLaidOut) transform.multiply(_place);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (shown.turn == turn) {
      drawn.add(turn);
    } else if (!drawn.contains(turn)) {
      layer = null;
      return;
    }
    if (_asLaidOut) {
      layer = null;
      return super.paint(context, offset);
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      _place,
      super.paint,
      oldLayer: layer as TransformLayer?,
    );
  }
}
