part of 'package:apple_liquid_glass/src/widgets/navigation/split_view.dart';

// A column side by side reads the size class of its own width, the window
// buttons at the window's edges it touches, and what the hardware covers in
// its own coordinates: a status cluster beside the column still tells its
// rows they share the status row. Its navigation bars keep the window's.
class _ColumnEnvironment extends StatelessWidget {
  const _ColumnEnvironment({
    required this.bars,
    required this.left,
    required this.width,
    required this.whole,
    required this.ownWidth,
    required this.child,
  });

  // The navigation bar of the window around the view.
  final NavigationBarSize bars;

  // Where the column's box starts in the view's, and how wide it is.
  final double left;
  final double width;

  // The view's width.
  final double whole;

  // The column's width past what covers its leading side.
  final double ownWidth;

  final Widget child;

  static const double _tolerance = 0.5;

  @override
  Widget build(BuildContext context) {
    final environment = GlassEnvironment.of(context);
    final buttons = environment.windowControls;
    final right = left + width;
    return NavigationBarWindow(
      size: bars,
      child: GlassEnvironmentOverride(
        horizontalSizeClass: ownWidth >= GlassEnvironment.regularWidthFrom
            ? GlassSizeClass.regular
            : GlassSizeClass.compact,
        windowControls: GlassWindowControls(
          left: left <= _tolerance ? buttons.left : null,
          right: right >= whole - _tolerance ? buttons.right : null,
          lineCenter: buttons.lineCenter,
        ),
        occlusions: [
          for (final occlusion in environment.occlusions)
            occlusion.shift(Offset(-left, 0)),
        ],
        child: child,
      ),
    );
  }
}

// A column as a glass page of the collapsed stack; the page's latest child
// shows.
class _SplitLayout extends MultiChildRenderObjectWidget {
  const _SplitLayout({
    required this.state,
    required this.direction,
    required super.children,
  });

  final _GlassSplitViewState state;
  final TextDirection direction;

  @override
  _RenderSplit createRenderObject(BuildContext context) =>
      _RenderSplit(state, direction);

  @override
  void updateRenderObject(BuildContext context, _RenderSplit renderObject) {
    renderObject
      ..direction = direction
      ..markNeedsLayout();
  }
}

class _SplitParentData extends ContainerBoxParentData<RenderBox> {}

// Lays out the secondary column, the primary column and the divider, in
// that order, from the split view's live widths: a frame of the sidebar's
// slide or of a drag lays out again without a build.
class _RenderSplit extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SplitParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SplitParentData> {
  _RenderSplit(this._state, this._direction);

  final _GlassSplitViewState _state;

  TextDirection get direction => _direction;
  TextDirection _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  double get _reveal => _state._reveal.value.clamp(0.0, 1.0);

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SplitParentData) {
      child.parentData = _SplitParentData();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _state._reveal.addRenderListener(markNeedsLayout);
    _state._share.addRenderListener(markNeedsLayout);
    _state._drag.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _state._reveal.removeRenderListener(markNeedsLayout);
    _state._share.removeRenderListener(markNeedsLayout);
    _state._drag.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    final width = size.width;
    final height = size.height;
    final inset = _state._inset(width);
    final primaryWidth = inset + _state._laidOut(width - inset);
    final shown = primaryWidth * _reveal;
    final secondary = firstChild!;
    final primary = childAfter(secondary)!;
    final divider = childAfter(primary);
    double x(double start, double extent) =>
        _direction == TextDirection.ltr ? start : width - start - extent;
    secondary.layout(
      BoxConstraints.tight(Size(width - shown, height)),
    );
    (secondary.parentData! as _SplitParentData).offset = Offset(
      x(shown, width - shown),
      0,
    );
    primary.layout(
      BoxConstraints.tight(Size(primaryWidth, height)),
    );
    (primary.parentData! as _SplitParentData).offset = Offset(
      x(shown - primaryWidth, primaryWidth),
      0,
    );
    if (divider != null) {
      const zone = GlassSplitView.dividerWidth;
      divider.layout(
        BoxConstraints.tight(Size(zone, height)),
      );
      (divider.parentData! as _SplitParentData).offset = Offset(
        x(shown - zone / 2, zone),
        0,
      );
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final secondary = firstChild!;
    final primary = childAfter(secondary)!;
    context.paintChild(
      secondary,
      offset + (secondary.parentData! as _SplitParentData).offset,
    );
    if (_reveal > 0) {
      context.paintChild(
        primary,
        offset + (primary.parentData! as _SplitParentData).offset,
      );
    }
    if (childAfter(primary) case final divider?) {
      context.paintChild(
        divider,
        offset + (divider.parentData! as _SplitParentData).offset,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final secondary = firstChild!;
    final primary = childAfter(secondary)!;
    for (final child in [
      ?childAfter(primary),
      if (_reveal > 0) primary,
      secondary,
    ]) {
      final offset = (child.parentData! as _SplitParentData).offset;
      final hit = result.addWithPaintOffset(
        offset: offset,
        position: position,
        hitTest: (result, transformed) =>
            child.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    final secondary = firstChild!;
    final primary = childAfter(secondary)!;
    visitor(secondary);
    if (_reveal > 0) visitor(primary);
    if (childAfter(primary) case final divider?) visitor(divider);
  }
}
