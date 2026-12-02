part of 'list.dart';

/// Paints a row's separator over it.
class _RowSeparator extends SingleChildRenderObjectWidget {
  const _RowSeparator({
    required this.color,
    required this.textStart,
    required this.editTextStart,
    required this.edit,
    required this.indent,
    required this.endIndent,
    required this.leadingWidth,
    required this.direction,
    required super.child,
  });

  final Color color;
  final double textStart;
  final double editTextStart;
  final ValueListenable<double>? edit;
  final double? indent;
  final double endIndent;
  final ValueListenable<double>? leadingWidth;
  final TextDirection direction;

  @override
  _RenderRowSeparator createRenderObject(BuildContext context) =>
      _RenderRowSeparator(
        color: color,
        textStart: textStart,
        editTextStart: editTextStart,
        edit: edit,
        indent: indent,
        endIndent: endIndent,
        leadingWidth: leadingWidth,
        direction: direction,
        following: followsMotion(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderRowSeparator renderObject,
  ) {
    renderObject.color = color;
    renderObject
      ..textStart = textStart
      ..editTextStart = editTextStart
      ..edit = edit
      ..indent = indent
      ..endIndent = endIndent;
    renderObject.leadingWidth = leadingWidth;
    renderObject.direction = direction;
    renderObject.following = followsMotion(context);
  }
}

class _RenderRowSeparator extends RenderProxyBox with RenderMotionFollowMixin {
  _RenderRowSeparator({
    required this._color,
    required this._textStart,
    required this._editTextStart,
    required this._edit,
    required this._indent,
    required this._endIndent,
    required this._leadingWidth,
    required this._direction,
    required bool following,
  }) {
    this.following = following;
    _hear();
  }

  Color _color;
  Color get color => _color;
  set color(Color value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  // Where the row's content starts, which the text starts at past a
  // leading slot.
  double _textStart;
  double get textStart => _textStart;
  set textStart(double value) {
    if (value == _textStart) return;
    _textStart = value;
    markNeedsPaint();
  }

  // Where the content starts in editing, and how far into editing the row
  // is: the text's start moves between the two.
  double _editTextStart;
  double get editTextStart => _editTextStart;
  set editTextStart(double value) {
    if (value == _editTextStart) return;
    _editTextStart = value;
    markNeedsPaint();
  }

  ValueListenable<double>? _edit;
  ValueListenable<double>? get edit => _edit;
  set edit(ValueListenable<double>? value) {
    if (identical(value, _edit)) return;
    _edit = value;
    _hear();
    markNeedsPaint();
  }

  // The style's start of the separator, or null to follow the text.
  double? _indent;
  double? get indent => _indent;
  set indent(double? value) {
    if (value == _indent) return;
    _indent = value;
    markNeedsPaint();
  }

  double _endIndent;
  double get endIndent => _endIndent;
  set endIndent(double value) {
    if (value == _endIndent) return;
    _endIndent = value;
    markNeedsPaint();
  }

  // The width of the row's leading slot, which moves the text and the
  // separator in.
  ValueListenable<double>? _leadingWidth;
  ValueListenable<double>? get leadingWidth => _leadingWidth;
  set leadingWidth(ValueListenable<double>? value) {
    if (identical(value, _leadingWidth)) return;
    _leadingWidth = value;
    _hear();
    markNeedsPaint();
  }

  TextDirection _direction;
  TextDirection get direction => _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsPaint();
  }

  void _hear() => motionFollow.hear([
    if (_leadingWidth case final width?) (width, markNeedsPaint),
    if (_edit case final edit?) (edit, markNeedsPaint),
  ]);

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final end = _endIndent;
    final ltr = _direction == TextDirection.ltr;
    final content = switch (_edit) {
      null => _textStart,
      final edit => lerpDouble(_textStart, _editTextStart, edit.value)!,
    };
    final text = switch (_leadingWidth) {
      null => content,
      final width => content + width.value + _Metrics.leadingGap,
    };
    final start = _indent ?? math.max(text, _Metrics.separatorStart);
    final left = ltr ? start : end;
    final right = size.width - (ltr ? end : start);
    final line = Paint();
    line.color = _color;
    context.canvas.drawRect(
      Rect.fromLTRB(
        left,
        size.height - _Metrics.separatorThickness,
        right,
        size.height,
      ).shift(offset),
      line,
    );
  }
}

/// A row's text and its detail: side by side when each fits beside the
/// other on one line, the detail at the trailing edge, and the detail under
/// the text otherwise, or always while [stacked].
class _ValueRow extends MultiChildRenderObjectWidget {
  _ValueRow({
    required this.stacked,
    required Widget text,
    required Widget detail,
  }) : super(children: [text, detail]);

  final bool stacked;

  @override
  _RenderValueRow createRenderObject(BuildContext context) => _RenderValueRow(
    stacked: stacked,
    direction: Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, _RenderValueRow renderObject) {
    renderObject.stacked = stacked;
    renderObject.direction = Directionality.of(context);
  }
}

class _ValueRowParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderValueRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ValueRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ValueRowParentData> {
  _RenderValueRow({required this._stacked, required this._direction});

  // What floating point leaves of two widths that fit exactly.
  static const double _fitTolerance = 1e-3;

  bool _stacked;
  bool get stacked => _stacked;
  set stacked(bool value) {
    if (value == _stacked) return;
    _stacked = value;
    markNeedsLayout();
  }

  TextDirection _direction;
  TextDirection get direction => _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  RenderBox get _text => firstChild!;
  RenderBox get _detail => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ValueRowParentData) {
      child.parentData = _ValueRowParentData();
    }
  }

  bool _stacks(double width) =>
      _stacked ||
      _text.getMaxIntrinsicWidth(double.infinity) +
              _Metrics.gap +
              _detail.getMaxIntrinsicWidth(double.infinity) >
          width + _fitTolerance;

  double _widthOf(BoxConstraints constraints) => constraints.hasBoundedWidth
      ? constraints.maxWidth
      : getMaxIntrinsicWidth(double.infinity);

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _text.getMinIntrinsicWidth(double.infinity),
    _detail.getMinIntrinsicWidth(double.infinity),
  );

  @override
  double computeMaxIntrinsicWidth(double height) {
    final text = _text.getMaxIntrinsicWidth(double.infinity);
    final detail = _detail.getMaxIntrinsicWidth(double.infinity);
    return _stacked ? math.max(text, detail) : text + _Metrics.gap + detail;
  }

  double _height(double width, double Function(RenderBox, double) of) {
    if (_stacks(width)) {
      return of(_text, width) + _Metrics.stackedDetailGap + of(_detail, width);
    }
    final detail = _detail.getMaxIntrinsicWidth(double.infinity);
    return math.max(
      of(_text, math.max(0, width - _Metrics.gap - detail)),
      of(_detail, detail),
    );
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _height(width, (child, width) => child.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _height(width, (child, width) => child.getMaxIntrinsicHeight(width));

  // Lays the children out with [layout] and gives this row's size and
  // where the text and the detail go in it.
  (Size, Offset, Offset) _place(
    BoxConstraints constraints,
    ChildLayouter layout,
  ) {
    final width = _widthOf(constraints);
    final ltr = _direction == TextDirection.ltr;
    final detail = layout(_detail, BoxConstraints(maxWidth: width));
    if (_stacks(width)) {
      final text = layout(_text, BoxConstraints.tightFor(width: width));
      final size = constraints.constrain(
        Size(
          width,
          text.height + _Metrics.stackedDetailGap + detail.height,
        ),
      );
      return (
        size,
        Offset.zero,
        Offset(
          ltr ? 0 : width - detail.width,
          text.height + _Metrics.stackedDetailGap,
        ),
      );
    }
    final double textWidth = math.max(0, width - _Metrics.gap - detail.width);
    final text = layout(_text, BoxConstraints.tightFor(width: textWidth));
    final size = constraints.constrain(
      Size(width, math.max(text.height, detail.height)),
    );
    return (
      size,
      Offset(ltr ? 0 : width - textWidth, (size.height - text.height) / 2),
      Offset(
        ltr ? width - detail.width : 0,
        (size.height - detail.height) / 2,
      ),
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _place(constraints, ChildLayoutHelper.dryLayoutChild).$1;

  @override
  void performLayout() {
    final (size, text, detail) = _place(
      constraints,
      ChildLayoutHelper.layoutChild,
    );
    this.size = size;
    (_text.parentData! as _ValueRowParentData).offset = text;
    (_detail.parentData! as _ValueRowParentData).offset = detail;
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// A row's leading slot: [_Metrics.leadingWidth] wide with the symbol
/// centered, or as wide as a wider image, which it never squeezes.
class _LeadingSlot extends SingleChildRenderObjectWidget {
  const _LeadingSlot({required this.width, required super.child});

  // The slot's least width at the text size.
  final double width;

  @override
  _RenderLeadingSlot createRenderObject(BuildContext context) =>
      _RenderLeadingSlot(width);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLeadingSlot renderObject,
  ) => renderObject.width = width;
}

class _RenderLeadingSlot extends RenderShiftedBox {
  _RenderLeadingSlot(this._width) : super(null);

  double _width;
  double get width => _width;
  set width(double value) {
    if (value == _width) return;
    _width = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.constrain(Size(_width, 0));
      return;
    }
    child.layout(constraints.loosen(), parentUsesSize: true);
    size = constraints.constrain(
      Size(
        math.max(_width, child.size.width),
        child.size.height,
      ),
    );
    (child.parentData! as BoxParentData).offset = Offset(
      (size.width - child.size.width) / 2,
      (size.height - child.size.height) / 2,
    );
  }
}

/// Sizes a label as tall as a `UILabel` with its text: each line's height
/// rounded up to the device pixel, where the text engine rounds it to a
/// whole point (20.33 points for 17 point SF Pro at 3x).
class _LabelHeight extends SingleChildRenderObjectWidget {
  const _LabelHeight({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLabelHeight(GlassTraits.of(context).viewPixelRatio);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderLabelHeight).pixelRatio = GlassTraits.of(context)
        .viewPixelRatio;
  }
}

class _RenderLabelHeight extends RenderProxyBox {
  _RenderLabelHeight(this._pixelRatio);

  // The engine reports line heights in single precision: a line of
  // exactly 47 pixels can come back a millionth of a pixel over.
  static const double _pixelTolerance = 1e-3;

  double _pixelRatio;
  double get pixelRatio => _pixelRatio;
  set pixelRatio(double value) {
    if (value == _pixelRatio) return;
    _pixelRatio = value;
    markNeedsLayout();
  }

  double? _line;

  double _height(double height) {
    final line = _line;
    if (line == null) return height;
    final rounded = line.roundToDouble();
    if (rounded <= 0) return height;
    final lines = (height / rounded).round();
    if (lines < 1 || (lines * rounded - height).abs() > 0.01) return height;
    return (lines * line * _pixelRatio - _pixelTolerance).ceilToDouble() /
        _pixelRatio;
  }

  static RenderParagraph? _paragraph(RenderBox child) {
    RenderObject? box = child;
    while (box is RenderProxyBox) {
      box = box.child;
    }
    return box is RenderParagraph && box.size == child.size ? box : null;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _height(super.computeMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _height(super.computeMaxIntrinsicHeight(width));

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    final size = child.getDryLayout(constraints);
    return constraints.constrain(Size(size.width, _height(size.height)));
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      _line = null;
      size = constraints.smallest;
      return;
    }
    child.layout(constraints, parentUsesSize: true);
    _line = _paragraph(
      child,
    )?.getFullHeightForCaret(const TextPosition(offset: 0));
    size = constraints.constrain(
      Size(child.size.width, _height(child.size.height)),
    );
  }
}

/// A lifted row's shadow outside its card, black at 0.2 with a blur of 16,
/// 2 down, scaled by [lift] as it lands; inside the card nothing, as the
/// lifted fill shows what lies under it. Every row has one, so lifting a
/// row keeps its elements, and the touch that lifted it.
class _LiftShadow extends SingleChildRenderObjectWidget {
  const _LiftShadow({
    required this.lift,
    required this.radius,
    required Widget super.child,
  });

  final ValueListenable<double>? lift;
  final BorderRadius radius;

  @override
  _RenderLiftShadow createRenderObject(BuildContext context) =>
      _RenderLiftShadow(lift, radius);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLiftShadow renderObject,
  ) {
    renderObject
      ..lift = lift
      ..radius = radius;
  }
}

class _RenderLiftShadow extends RenderProxyBox {
  _RenderLiftShadow(this._lift, this._radius);

  ValueListenable<double>? _lift;
  ValueListenable<double>? get lift => _lift;
  set lift(ValueListenable<double>? value) {
    if (identical(value, _lift)) return;
    if (attached) _lift?.removeRenderListener(markNeedsPaint);
    _lift = value;
    if (attached) _lift?.addRenderListener(markNeedsPaint);
    markNeedsPaint();
  }

  BorderRadius _radius;
  BorderRadius get radius => _radius;
  set radius(BorderRadius value) {
    if (value == _radius) return;
    _radius = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _lift?.addRenderListener(markNeedsPaint);
  }

  @override
  void detach() {
    _lift?.removeRenderListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final lift = _lift?.value ?? 0;
    if (lift > 0) {
      final card = _radius.toRRect(offset & size);
      const reach = _Metrics.liftShadowBlur * 3;
      final outside = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(card.outerRect.inflate(reach))
        ..addRRect(card);
      final canvas = context.canvas;
      canvas.save();
      canvas.clipPath(outside);
      final shadow = Paint();
      shadow.color = Color.fromRGBO(
        0,
        0,
        0,
        _Metrics.liftShadowOpacity * lift,
      );
      shadow.maskFilter = MaskFilter.blur(
        BlurStyle.normal,
        _Metrics.liftShadowBlur * lift,
      );
      canvas.drawRRect(
        card.shift(Offset(0, _Metrics.liftShadowOffset * lift)),
        shadow,
      );
      canvas.restore();
    }
    super.paint(context, offset);
  }
}

/// A row's content inset at its start and end, moving from [start] and
/// [end] to [editStart] and [editEnd] as the row goes into editing
/// ([progress]), laid out again each frame of the change.
class _EditPadding extends SingleChildRenderObjectWidget {
  const _EditPadding({
    required this.start,
    required this.editStart,
    required this.end,
    required this.editEnd,
    required this.progress,
    required this.direction,
    required Widget super.child,
  });

  final double start;
  final double editStart;
  final double end;
  final double editEnd;
  final ValueListenable<double> progress;
  final TextDirection direction;

  @override
  _RenderEditPadding createRenderObject(BuildContext context) =>
      _RenderEditPadding(
        start: start,
        editStart: editStart,
        end: end,
        editEnd: editEnd,
        progress: progress,
        direction: direction,
        following: followsMotion(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderEditPadding renderObject,
  ) {
    renderObject
      ..start = start
      ..editStart = editStart
      ..end = end
      ..editEnd = editEnd
      ..progress = progress
      ..direction = direction
      ..following = followsMotion(context);
  }
}

class _RenderEditPadding extends RenderShiftedBox with RenderMotionFollowMixin {
  _RenderEditPadding({
    required this._start,
    required this._editStart,
    required this._end,
    required this._editEnd,
    required this._progress,
    required this._direction,
    required bool following,
  }) : super(null) {
    this.following = following;
    _hear();
  }

  double _start;
  double get start => _start;
  set start(double value) {
    if (value == _start) return;
    _start = value;
    markNeedsLayout();
  }

  double _editStart;
  double get editStart => _editStart;
  set editStart(double value) {
    if (value == _editStart) return;
    _editStart = value;
    markNeedsLayout();
  }

  double _end;
  double get end => _end;
  set end(double value) {
    if (value == _end) return;
    _end = value;
    markNeedsLayout();
  }

  double _editEnd;
  double get editEnd => _editEnd;
  set editEnd(double value) {
    if (value == _editEnd) return;
    _editEnd = value;
    markNeedsLayout();
  }

  ValueListenable<double> _progress;
  ValueListenable<double> get progress => _progress;
  set progress(ValueListenable<double> value) {
    if (identical(value, _progress)) return;
    _progress = value;
    _hear();
    markNeedsLayout();
  }

  TextDirection _direction;
  TextDirection get direction => _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  void _hear() => motionFollow.hear([(_progress, markNeedsLayout)]);

  EdgeInsets get _insets {
    final p = _progress.value;
    final start = lerpDouble(_start, _editStart, p)!;
    final end = lerpDouble(_end, _editEnd, p)!;
    return _direction == TextDirection.ltr
        ? EdgeInsets.only(left: start, right: end)
        : EdgeInsets.only(left: end, right: start);
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      child?.getMinIntrinsicHeight(math.max(0, width - _insets.horizontal)) ??
      0;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      child?.getMaxIntrinsicHeight(math.max(0, width - _insets.horizontal)) ??
      0;

  @override
  double computeMinIntrinsicWidth(double height) =>
      (child?.getMinIntrinsicWidth(height) ?? 0) + _insets.horizontal;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      (child?.getMaxIntrinsicWidth(height) ?? 0) + _insets.horizontal;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final insets = _insets;
    final inner = child?.getDryLayout(constraints.deflate(insets)) ?? Size.zero;
    return constraints.constrain(
      Size(inner.width + insets.horizontal, inner.height),
    );
  }

  @override
  void performLayout() {
    final insets = _insets;
    final child = this.child;
    if (child == null) {
      size = constraints.constrain(Size(insets.horizontal, 0));
      return;
    }
    child.layout(constraints.deflate(insets), parentUsesSize: true);
    (child.parentData! as BoxParentData).offset = Offset(insets.left, 0);
    size = constraints.constrain(
      Size(child.size.width + insets.horizontal, child.size.height),
    );
  }
}

/// A box that lays out a sliver at its whole length, as a list section
/// does in a column: no viewport, no scrolling of its own, every row built.
///
/// It has no intrinsic size and no dry layout, as a viewport has none: a
/// sliver lays out only at a scroll offset in a viewport's extent. Asking
/// asserts in debug and gets zero in release, as from a viewport.
class _SliverBox extends SingleChildRenderObjectWidget {
  const _SliverBox({required Widget sliver}) : super(child: sliver);

  @override
  _RenderSliverBox createRenderObject(BuildContext context) =>
      _RenderSliverBox(Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, _RenderSliverBox renderObject) {
    renderObject.textDirection = Directionality.of(context);
  }
}

class _RenderSliverBox extends RenderBox
    with RenderObjectWithChildMixin<RenderSliver> {
  _RenderSliverBox(this._textDirection);

  TextDirection _textDirection;
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! SliverPhysicalParentData) {
      child.parentData = SliverPhysicalParentData();
    }
  }

  static const _noIntrinsics =
      'A GlassListSection has no intrinsic size: its rows lay out as '
      'slivers, which have none. Give it a width, or use a '
      'GlassSliverListSection in a scroll view.';

  @override
  double computeMinIntrinsicWidth(double height) {
    assert(RenderObject.debugCheckingIntrinsics, _noIntrinsics);
    return 0;
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    assert(RenderObject.debugCheckingIntrinsics, _noIntrinsics);
    return 0;
  }

  @override
  double computeMinIntrinsicHeight(double width) {
    assert(RenderObject.debugCheckingIntrinsics, _noIntrinsics);
    return 0;
  }

  @override
  double computeMaxIntrinsicHeight(double width) {
    assert(RenderObject.debugCheckingIntrinsics, _noIntrinsics);
    return 0;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    assert(
      debugCannotComputeDryLayout(reason: _noIntrinsics),
      _noIntrinsics,
    );
    return Size.zero;
  }

  @override
  void performLayout() {
    final sliver = child;
    if (sliver == null) {
      size = constraints.smallest;
      return;
    }
    sliver.layout(
      SliverConstraints(
        axisDirection: AxisDirection.down,
        growthDirection: GrowthDirection.forward,
        userScrollDirection: ScrollDirection.idle,
        scrollOffset: 0,
        precedingScrollExtent: 0,
        overlap: 0,
        remainingPaintExtent: double.infinity,
        crossAxisExtent: constraints.maxWidth,
        crossAxisDirection: _textDirection == TextDirection.ltr
            ? AxisDirection.right
            : AxisDirection.left,
        viewportMainAxisExtent: double.infinity,
        remainingCacheExtent: double.infinity,
        cacheOrigin: 0,
      ),
      parentUsesSize: true,
    );
    size = constraints.constrain(
      Size(constraints.maxWidth, sliver.geometry!.scrollExtent),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final sliver = child;
    if (sliver != null && sliver.geometry!.visible) {
      context.paintChild(sliver, offset);
    }
  }

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {}

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final sliver = child;
    if (sliver == null) return false;
    return sliver.hitTest(
      SliverHitTestResult.wrap(result),
      mainAxisPosition: position.dy,
      crossAxisPosition: position.dx,
    );
  }
}
