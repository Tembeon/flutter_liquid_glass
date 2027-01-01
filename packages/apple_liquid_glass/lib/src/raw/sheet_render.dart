part of 'sheet.dart';

/// Tells the sheet that its container is laid out, in the frame that did it,
/// wherever its law stands in another size or was last told of another place.
class const _SheetMeasure({
  required final _SheetViewState view,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderSheetMeasure createRenderObject(BuildContext context) =>
      _RenderSheetMeasure(view);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSheetMeasure renderObject,
  ) => renderObject._measure();
}

class _RenderSheetMeasure(final _SheetViewState _view)
    extends RenderProxyBox
    with MotionResolveHost {
  // While a sheet asks which one a touch comes down to, every sheet is in its
  // path. In any other path a touch beside the sheet is the page's alone.
  static bool _asked = false;

  _SheetPlace? _told;

  /// Whether a touch at [global] comes down to this sheet, and to no other one
  /// over it.
  bool isReachedAt(Offset global) {
    final result = HitTestResult();
    _asked = true;
    try {
      RendererBinding.instance.hitTestInView(
        result,
        global,
        View.of(_view.context).viewId,
      );
    } finally {
      _asked = false;
    }
    return identical(
      result.path
          .map((entry) => entry.target)
          .whereType<_RenderSheetMeasure>()
          .firstOrNull,
      this,
    );
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (super.hitTest(result, position: position)) return true;
    if (_asked && size.contains(position)) {
      result.add(BoxHitTestEntry(this, position));
    }
    return false;
  }

  void _measure() {
    if (hasSize && _differs) markNeedsLayout();
  }

  bool get _differs => _told != _view._place || size != _view._size;

  @override
  void performLayout() {
    super.performLayout();
    if (_differs) scheduleResolve();
  }

  @override
  void resolve() {
    if (!_differs) return;
    _told = _view._place;
    _view._sized(size);
  }
}

/// Lays the sheet's content out from its top as tall as the sheet is by itself,
/// so that what the sheet gives way under a shorter one is cut off it: content
/// that fits its detent overflows nowhere on the way, and lays nothing out.
class const _SheetRoom({
  required final ValueListenable<_Frame> frame,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderSheetRoom createRenderObject(BuildContext context) =>
      _RenderSheetRoom(frame);
}

class _RenderSheetRoom(
  // The view's own notifier, which lives as long as the view.
  final ValueListenable<_Frame> _frame,
) extends RenderProxyBox {
  double _laidOut = -1;

  void _changed() {
    if (_frame.value.room != _laidOut) markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _frame.addRenderListener(_changed);
  }

  @override
  void detach() {
    _frame.removeRenderListener(_changed);
    super.detach();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    final room = _laidOut = _frame.value.room;
    child?.layout(
      BoxConstraints.tight(Size(size.width, math.max(size.height, room))),
    );
  }
}

/// Lays the sheet out as tall as its frame and draws it moved, scaled and
/// clipped to its body and its glass by the frame, laying out again only when
/// its height changes.
class const _SheetBox({
  required final ValueListenable<_Frame> frame,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderSheetBox createRenderObject(BuildContext context) =>
      _RenderSheetBox(frame);
}

class _RenderSheetBox(
  // The view's own notifier, which lives as long as the view.
  final ValueListenable<_Frame> _frame,
) extends RenderProxyBox with RenderMotionFollowMixin {
  double _laidOut = -1;
  Matrix4? _placed;
  final _transform = LayerHandle<TransformLayer>();
  final _clip = LayerHandle<ClipRSuperellipseLayer>();
  final _glassClip = LayerHandle<ClipPathLayer>();

  void _changed() {
    final frame = _frame.value;
    if (frame.height != _laidOut) {
      markNeedsLayout();
    } else {
      markNeedsPaint();
    }
    // Where a screen reader finds the sheet follows [applyPaintTransform],
    // which a move by paint alone leaves stale before Flutter 3.50: once the
    // sheet stands, on its way under a finger or on a spring.
    if (frame.transform != _placed) {
      _placed = frame.transform;
      markNeedsSemanticsAtRest();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _frame.addRenderListener(_changed);
  }

  @override
  void detach() {
    _frame.removeRenderListener(_changed);
    super.detach();
  }

  @override
  void dispose() {
    _transform.layer = null;
    _clip.layer = null;
    _glassClip.layer = null;
    super.dispose();
  }

  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  void performLayout() {
    size = constraints.biggest;
    final h = _frame.value.height;
    _laidOut = h;
    child?.layout(BoxConstraints.tight(Size(size.width, math.max(0, h))));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    final frame = _frame.value;
    if (frame.hidden) return false;
    return result.addWithPaintTransform(
      transform: frame.transform,
      position: position,
      hitTest: (result, local) =>
          frame.body.contains(local) && child.hitTest(result, position: local),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.multiply(_frame.value.transform);
  }

  // The glass renderer places a resting sheet's backdrop pass from its
  // ancestors' clips, as Impeller sizes the pass; without this clip the
  // sheet's glass sits off by the sheet's inset at rest.
  @override
  Rect? describeApproximatePaintClip(RenderObject child) {
    final frame = _frame.value;
    return MatrixUtils.transformRect(frame.transform, frame.body.outerRect);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final frame = _frame.value;
    if (frame.hidden) {
      _transform.layer = null;
      _clip.layer = null;
      _glassClip.layer = null;
      return;
    }
    if (frame.glassEdge case final edge?) {
      _glassClip.layer = context.pushClipPath(
        needsCompositing,
        offset,
        edge.getBounds(),
        edge,
        (context, offset) => _paintSheet(context, offset, child, frame),
        oldLayer: _glassClip.layer,
      );
    } else {
      _glassClip.layer = null;
      _paintSheet(context, offset, child, frame);
    }
  }

  void _paintSheet(
    PaintingContext context,
    Offset offset,
    RenderBox child,
    _Frame frame,
  ) {
    _transform.layer = context.pushTransform(
      needsCompositing,
      offset,
      frame.transform,
      (context, offset) {
        _clip.layer = context.pushClipRSuperellipse(
          needsCompositing,
          offset,
          Offset.zero & child.size,
          frame.body,
          (context, offset) {
            context.paintChild(child, offset);
            // Cut to the body again, not by the layer's clip alone: past a
            // backdrop read in the content Impeller may have dropped it.
            if (frame.cover.a > 0) {
              context.canvas
                ..save()
                ..clipRSuperellipse(frame.body.shift(offset))
                ..drawRect(
                  offset & child.size,
                  Paint()..color = frame.cover,
                )
                ..restore();
            }
          },
          oldLayer: _clip.layer,
        );
      },
      oldLayer: _transform.layer,
    );
  }
}

abstract final class _SheetLook() {
  /// The drag handle's size in unscaled points.
  static const Size dragHandleSize = glassSheetDragHandleSize;

  /// The distance from the sheet's top edge to the drag handle's center.
  static const double dragHandleOffset = 8;
}

// The band's drawing in its own element below the sheet's scopes: it reads
// the detent through GlassSheet.of, so a detent change rebuilds it alone.
class const _SheetDragHandlePart({
  required final RawGlassSheetDragHandleBuilder? builder,
  required final bool shown,
  required final List<GlassSheetDetent> detents,
  required final ValueListenable<Set<WidgetState>> statesListenable,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final builder = this.builder;
    if (builder == null) return const SizedBox.shrink();
    return builder(
      context,
      RawGlassSheetDragHandleDetails(
        shown: shown,
        detent: GlassSheet.of(context).detent,
        detents: detents,
        statesListenable: statesListenable,
      ),
    );
  }
}

typedef _LookPose = ({Size size, Size over, double opacity});

/// Draws the source's look over a sheet that zooms, as the zoom poses it:
/// laid out at the source's own size, stretched over the container from the
/// sheet's top leading corner and faded; nothing while the sheet does not
/// zoom. It takes no touches.
class const _ZoomLook({
  required final ValueListenable<_LookPose?> look,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderZoomLook createRenderObject(BuildContext context) =>
      _RenderZoomLook(look);
}

class _RenderZoomLook(
  // The view's own selection, which lives as long as the view.
  final ValueListenable<_LookPose?> _look,
) extends RenderProxyBox {
  Size? _laidAt;
  final _fade = LayerHandle<OpacityLayer>();
  final _scale = LayerHandle<TransformLayer>();

  void _changed() {
    if (_look.value?.size != _laidAt) {
      markNeedsLayout();
    } else {
      markNeedsPaint();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _look.addRenderListener(_changed);
  }

  @override
  void detach() {
    _look.removeRenderListener(_changed);
    super.detach();
  }

  @override
  void dispose() {
    _fade.layer = null;
    _scale.layer = null;
    super.dispose();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    final at = _laidAt = _look.value?.size;
    child?.layout(BoxConstraints.tight(at ?? Size.zero));
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.multiply(_stretch(_look.value));
  }

  // From the size the look is laid out at: the source may show another by now,
  // and the layout at that one comes with the next frame.
  Matrix4 _stretch(_LookPose? look) {
    final size = _laidAt;
    if (look == null || size == null || size.isEmpty) {
      return Matrix4.identity();
    }
    return Matrix4.diagonal3Values(
      look.over.width / size.width,
      look.over.height / size.height,
      1,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    final look = _look.value;
    if (child == null || look == null || look.opacity <= 0) {
      _fade.layer = null;
      _scale.layer = null;
      return;
    }
    _fade.layer = context.pushOpacity(
      offset,
      (look.opacity.clamp(0.0, 1.0) * 255).round(),
      (context, offset) {
        _scale.layer = context.pushTransform(
          needsCompositing,
          offset,
          _stretch(look),
          (context, offset) => context.paintChild(child, offset),
          oldLayer: _scale.layer,
        );
      },
      oldLayer: _fade.layer,
    );
  }
}

/// The sheet's content under the source's look ([_ZoomLook]), which shows as
/// much of it as it leaves uncovered.
class const _UnderLook({
  required final ValueListenable<_LookPose?> look,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderUnderLook createRenderObject(BuildContext context) =>
      _RenderUnderLook(look);
}

class _RenderUnderLook(
  // The view's own selection, which lives as long as the view.
  final ValueListenable<_LookPose?> _look,
) extends RenderProxyBox implements MotionVeil {
  @override
  double fadeOf(RenderObject child) =>
      1 - (_look.value?.opacity ?? 0).clamp(0.0, 1.0);

  @override
  bool blursOrClips(RenderObject child) => false;
}

// Shows as much of [child] as [shown] says: of the sheet's content as the sheet
// grows out of a glass source and shrinks back into it
// (SheetMotionLiquid.liquid), and of the whole sheet as it zooms
// (SheetZoom.opacity).
class const _Shown({
  required final ValueListenable<double> shown,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderShown createRenderObject(BuildContext context) => _RenderShown(shown);
}

class _RenderShown(
  // The view's own selection, which lives as long as the view.
  final ValueListenable<double> _shown,
) extends RenderProxyBox implements MotionVeil {
  final _fade = LayerHandle<OpacityLayer>();
  bool _fading = false;

  @override
  double fadeOf(RenderObject child) => _shown.value.clamp(0.0, 1.0);

  @override
  bool blursOrClips(RenderObject child) => false;

  void _changed() {
    final fading = _shown.value < 1;
    if (fading != _fading) {
      _fading = fading;
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _fading = _shown.value < 1;
    _shown.addRenderListener(_changed);
  }

  @override
  void detach() {
    _shown.removeRenderListener(_changed);
    super.detach();
  }

  @override
  void dispose() {
    _fade.layer = null;
    super.dispose();
  }

  @override
  bool get alwaysNeedsCompositing => child != null && _fading;

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    final shown = _shown.value.clamp(0.0, 1.0);
    if (child == null || shown <= 0) {
      _fade.layer = null;
      return;
    }
    if (shown >= 1) {
      _fade.layer = null;
      context.paintChild(child, offset);
      return;
    }
    _fade.layer = context.pushOpacity(
      offset,
      (shown * 255).round(),
      (context, offset) => context.paintChild(child, offset),
      oldLayer: _fade.layer,
    );
  }
}

// The fill of the fused glass of a liquid zoom: none, as the sheet draws its
// docked fill itself, over that glass.
final class const _NoFill() implements ValueListenable<double> {
  @override
  double get value => 0;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
