part of 'package:apple_liquid_glass/src/raw/swipe_actions.dart';

/// The row over its actions, cut to the row's place while it is moved.
///
/// A swipe neither lays out nor paints the row: its own layer moves
/// ([_SwipedRow]), and the actions stand in the strip under it, laid out as
/// tight as the row ([_ActionStrip]).
class const _Swipe({
  required final _ActionStrip strip,
  required final _SwipedRow row,

  /// The row's focus, and the box of the region that has it.
  required final HeldStopNode stop,
  required final RenderObject? Function() region,
  super.key,
}) extends SlottedMultiChildRenderObjectWidget<_SwipeSlot, RenderBox> {
  @override
  Iterable<_SwipeSlot> get slots => _SwipeSlot.values;

  @override
  Widget childForSlot(_SwipeSlot slot) => switch (slot) {
    _SwipeSlot.strip => strip,
    _SwipeSlot.row => row,
  };

  @override
  _RenderSwipe createRenderObject(BuildContext context) =>
      _RenderSwipe(stop, region);
}

enum _SwipeSlot() {
  strip,
  row,
}

class _RenderSwipe(
  @override final HeldStopNode stop,
  final RenderObject? Function() _region,
) extends RenderBox
    with
        SlottedContainerRenderObjectMixin<_SwipeSlot, RenderBox>,
        MotionResolveHost,
        HeldStopsHost {
  @override
  RenderObject? get anchor => _region();

  _RenderActionStrip get _strip =>
      childForSlot(_SwipeSlot.strip)! as _RenderActionStrip;

  _RenderSwipedRow get _row =>
      childForSlot(_SwipeSlot.row)! as _RenderSwipedRow;

  @override
  double computeMinIntrinsicWidth(double height) =>
      _row.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _row.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _row.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _row.getMaxIntrinsicHeight(width);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _row.getDryLayout(constraints);

  @override
  void performLayout() {
    _row.layout(constraints, parentUsesSize: true);
    size = _row.size;
    _strip.layout(BoxConstraints.tight(size));
  }

  /// Has the row stand where its motion has it now, in this frame.
  void follow() => _row._follow();

  /// Where the shown action [index] of a side stands, or null.
  Rect? actionRect(int index, {required bool leading}) =>
      _strip.actionRect(index, leading: leading);

  /// Whether a touch at [position] is a tap that closes the row: the row is
  /// open and the touch is away from its actions.
  bool closesAt(Offset position) => _row.moved && !_strip.showsAt(position);

  @override
  bool hitTestSelf(Offset position) => _row.moved;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      _row.moved
      ? _strip.hitTest(result, position: position)
      : _row.hitTest(result, position: position);

  // The row marks this paint too as it leaves its place and comes back.
  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_row.moved) {
      context.paintChild(_row, offset);
      return;
    }
    context.pushClipRect(needsCompositing, offset, Offset.zero & size, (
      context,
      offset,
    ) {
      context
        ..paintChild(_strip, offset)
        ..paintChild(_row, offset);
    });
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) => visitor(_row);
}

/// The row, moved by the offset on a layer of its own, while it is swiped over
/// the swiped color, whose end toward the actions is round. At rest it adds
/// nothing.
class const _SwipedRow({
  required final MotionSelection<double> offset,
  required final MotionSelection<bool> swiped,
  required final bool rtl,
  required final Color? color,

  /// Drawn over the row while it has the focus itself, or null.
  required final Decoration? focus,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderSwipedRow createRenderObject(BuildContext context) => _RenderSwipedRow(
    offset: offset,
    swiped: swiped,
    rtl: rtl,
    color: color,
    focus: focus,
  )..following = followsMotion(context);

  @override
  void updateRenderObject(BuildContext context, _RenderSwipedRow renderObject) {
    renderObject
      ..offset = offset
      ..swiped = swiped
      ..rtl = rtl
      ..color = color
      ..focus = focus
      ..following = followsMotion(context);
  }
}

class _RenderSwipedRow({
  required var MotionSelection<double> _offset,
  required var MotionSelection<bool> _swiped,
  required var bool _rtl,
  required var Color? _color,
  required var Decoration? _focus,
}) extends RenderProxyBox with RenderMotionFollowMixin {
  this {
    _hear();
  }

  Decoration? get focus => _focus;
  set focus(Decoration? value) {
    if (value == _focus) return;
    _focus = value;
    _dropPainter();
    markNeedsPaint();
  }

  BoxPainter? _painter;

  void _dropPainter() {
    _painter?.dispose();
    _painter = null;
  }

  @override
  void detach() {
    _dropPainter();
    super.detach();
  }

  MotionSelection<double> get offset => _offset;
  set offset(MotionSelection<double> value) {
    if (identical(value, _offset)) return;
    _offset = value;
    _hear();
    _follow();
  }

  MotionSelection<bool> get swiped => _swiped;
  set swiped(MotionSelection<bool> value) {
    if (identical(value, _swiped)) return;
    _swiped = value;
    _hear();
    _ground();
  }

  bool get rtl => _rtl;
  set rtl(bool value) {
    if (value == _rtl) return;
    _rtl = value;
    _follow();
  }

  Color? get color => _color;
  set color(Color? value) {
    if (value == _color) return;
    _color = value;
    if (moved) markNeedsPaint();
  }

  void _hear() => motionFollow.hear([(_offset, _follow), (_swiped, _ground)]);

  // Whether the row was painted as a swiped one.
  bool _grounded = false;

  void _ground() {
    if (moved && _swiped.value != _grounded) markNeedsPaint();
  }

  // Where the row stands: positive toward the right.
  double _shift = 0;

  /// Whether the row is moved off its place.
  bool get moved => _shift != 0;

  void _follow() {
    final from = _shift;
    _shift = _rtl ? -_offset.value : _offset.value;
    if (_shift == from) return;
    if (_shift.sign == from.sign) {
      markNeedsCompositedLayerUpdate();
    } else {
      markNeedsCompositingBitsUpdate();
      markNeedsPaint();
    }
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _follow();
  }

  /// The corner of a swiped row's ground at its end toward the actions, as the
  /// system gives a swiped cell's background: a row 53 tall all but ends in a
  /// half circle, a taller one does not.
  ///
  /// Measured on the iOS 27.2 simulator.
  static const double _corner = 26;

  @override
  bool get isRepaintBoundary => moved;

  @override
  OffsetLayer updateCompositedLayer({
    required covariant TransformLayer? oldLayer,
  }) =>
      (oldLayer ?? TransformLayer())
        ..transform = Matrix4.translationValues(_shift, 0, 0);

  @override
  void paint(PaintingContext context, Offset offset) {
    _grounded = moved && _swiped.value;
    if (_color case final color? when _grounded) {
      final round = Radius.circular(math.min(_corner, size.height / 2));
      final towardRight = _shift < 0;
      context.canvas.drawRRect(
        RRect.fromRectAndCorners(
          offset & size,
          topRight: towardRight ? round : Radius.zero,
          bottomRight: towardRight ? round : Radius.zero,
          topLeft: towardRight ? Radius.zero : round,
          bottomLeft: towardRight ? Radius.zero : round,
        ),
        Paint()..color = color,
      );
    }
    super.paint(context, offset);
    if (_focus case final focus?) {
      (_painter ??= focus.createBoxPainter(markNeedsPaint)).paint(
        context.canvas,
        offset,
        ImageConfiguration(
          size: size,
          textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
        ),
      );
    }
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    super.applyPaintTransform(child, transform);
    transform.translateByDouble(_shift, 0, 0, 1);
  }
}

/// How each action of the open side shows, from the outermost, and how far from
/// their edge they and the ground under them reach: to the row, or below all of
/// a swiped one, which covers them.
typedef _Presence = ({List<SwipeLook> looks, double ground});

/// The actions of a row, the trailing ones first, as wide as the row: it lays
/// out those of the open side at the widths and places [SwipeActionsMotion]
/// gives them.
class const _ActionStrip({
  required final SwipeActionsMotion motion,
  required final MotionSelection<SwipeStrip> strip,
  required final MotionSelection<_Presence> presence,
  required final bool rtl,
  required final int trailingCount,
  required final _CompactSides compact,
  required final VoidCallback onLayout,
  required final Color? revealColor,
  required super.children,
}) extends MultiChildRenderObjectWidget {
  @override
  MultiChildRenderObjectElement createElement() => _ActionStripElement(this);

  @override
  _RenderActionStrip createRenderObject(BuildContext context) =>
      _RenderActionStrip(
        motion: motion,
        strip: strip,
        presence: presence,
        rtl: rtl,
        trailingCount: trailingCount,
        compact: compact,
        onLayout: onLayout,
        revealColor: revealColor,
      )..following = followsMotion(context);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderActionStrip renderObject,
  ) {
    renderObject
      ..motion = motion
      ..strip = strip
      ..presence = presence
      ..rtl = rtl
      ..trailingCount = trailingCount
      ..compact = compact
      ..onLayout = onLayout
      ..revealColor = revealColor
      ..following = followsMotion(context);
  }
}

// The actions of a closed row are not drawn; like an IndexedStack's
// hidden children, they are offstage to finders.
class _ActionStripElement(_ActionStrip super.widget)
    extends MultiChildRenderObjectElement {
  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    final strip = renderObject as _RenderActionStrip;
    for (final (i, child) in children.indexed) {
      if (strip.showsChild(i)) visitor(child);
    }
  }
}

class _ActionParentData() extends ContainerBoxParentData<RenderBox> {
  // Where the action stands, or null while it does not show.
  Rect? rect;
}

class _RenderActionStrip({
  required var SwipeActionsMotion motion,
  required var MotionSelection<SwipeStrip> _strip,
  required var MotionSelection<_Presence> _presence,
  required var bool _rtl,
  required var int _trailingCount,

  /// Which sides' actions stand as narrow as they go; this object writes
  /// it as it lays out.
  required var _CompactSides compact,

  /// Called as the motion has the widths of the actions, before they are laid
  /// out where it says.
  required var VoidCallback onLayout,
  required var Color? _revealColor,
}) extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ActionParentData>,
        RenderMotionFollowMixin {
  this {
    _hear();
  }

  /// How much shorter than the strip a button's room stands, and how far
  /// the strip its buttons center on stands in from the row's top and
  /// bottom (swipe actions passport: in a table row 53 tall the strip is 52
  /// from 0.67 down, its buttons 44 tall, 4 below its top).
  static const double _roomInset = 8;
  static const double _stripTop = 0.67;
  static const double _stripBottom = 0.33;

  double get _height => size.height - _stripTop - _stripBottom;

  double get _room => math.max(0, _height - _roomInset);

  MotionSelection<SwipeStrip> get strip => _strip;
  set strip(MotionSelection<SwipeStrip> value) {
    if (identical(value, _strip)) return;
    _strip = value;
    _hear();
    _follow();
  }

  MotionSelection<_Presence> get presence => _presence;
  set presence(MotionSelection<_Presence> value) {
    if (identical(value, _presence)) return;
    _presence = value;
    _hear();
    markNeedsPaint();
  }

  bool get rtl => _rtl;
  set rtl(bool value) {
    if (value == _rtl) return;
    _rtl = value;
    markNeedsLayout();
  }

  int get trailingCount => _trailingCount;
  set trailingCount(int value) {
    if (value == _trailingCount) return;
    _trailingCount = value;
    markNeedsLayout();
  }

  Color? get revealColor => _revealColor;
  set revealColor(Color? value) {
    if (value == _revealColor) return;
    _revealColor = value;
    _show();
  }

  void _hear() => motionFollow.hear([(_strip, _follow), (_presence, _show)]);

  void _show() {
    if (_presence.value.ground > 0) markNeedsPaint();
  }

  // Whether the strip shows actions.
  bool _open = false;

  void _follow() {
    _opens();
    markNeedsLayout();
  }

  void _opens() {
    final open = _strip.value.buttons.isNotEmpty;
    if (open == _open) return;
    _open = open;
    markNeedsCompositingBitsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _follow();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ActionParentData) {
      child.parentData = _ActionParentData();
    }
  }

  List<RenderBox> get _actions {
    final actions = <RenderBox>[];
    var child = firstChild;
    while (child != null) {
      actions.add(child);
      child = childAfter(child);
    }
    return actions;
  }

  static Rect? _rectOf(RenderBox action) =>
      (action.parentData! as _ActionParentData).rect;

  /// Whether action child [index] shows.
  bool showsChild(int index) {
    final actions = _actions;
    return index < actions.length && _rectOf(actions[index]) != null;
  }

  /// Where action [index] of a side stands, or null while it does not show.
  /// Read from the motion: the input zones ask as they hear it change, before
  /// the layout that follows.
  Rect? actionRect(int index, {required bool leading}) =>
      switch (_buttonOf(_strip.value, index, leading: leading)) {
        final button? => _placeOf(button, leading: leading),
        null => null,
      };

  // Button [index] of a side in [strip], or null while nothing of it shows.
  static SwipeButton? _buttonOf(
    SwipeStrip strip,
    int index, {
    required bool leading,
  }) {
    if (leading != (strip.side == GlassSwipeSide.leading)) return null;
    final button = strip.buttons.elementAtOrNull(index);
    return button != null && button.shows ? button : null;
  }

  Rect _placeOf(SwipeButton button, {required bool leading}) => Rect.fromCenter(
    center: Offset(
      // A side's first button stands at its edge.
      leading == _rtl ? size.width - button.center : button.center,
      _stripTop + _height / 2,
    ),
    width: button.width,
    height: _room,
  );

  /// Whether an action shows at [position].
  bool showsAt(Offset position) =>
      _actions.any((action) => _rectOf(action)?.contains(position) ?? false);

  @override
  bool get sizedByParent => true;

  @override
  bool get isRepaintBoundary => _open;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.biggest;

  @override
  void performLayout() {
    final actions = _actions;
    final room = _room;
    final trailing = _wholes(
      actions.take(_trailingCount).toList(),
      height: room,
      inset: motion.trailingInset,
    );
    final leading = _wholes(
      actions.skip(_trailingCount).toList(),
      height: room,
      inset: motion.leadingInset,
    );
    if (compact.trailing.value != trailing.compact ||
        compact.leading.value != leading.compact) {
      // The looks read it as they lay out, below.
      invokeLayoutCallback<BoxConstraints>((_) {
        compact.trailing.value = trailing.compact;
        compact.leading.value = leading.compact;
      });
    }
    motion.layOut(
      motion.clock.now,
      width: size.width,
      trailing: trailing.widths,
      leading: leading.widths,
    );
    onLayout();
    _opens();
    final strip = motion.strip;
    for (final (i, action) in actions.indexed) {
      final leading = i >= _trailingCount;
      final index = leading ? i - _trailingCount : i;
      final button = _buttonOf(strip, index, leading: leading);
      final whole = (leading
          ? motion.leadingButtons
          : motion.trailingButtons)[index];
      action.layout(
        BoxConstraints.tightFor(width: button?.width ?? whole, height: room),
      );
      (action.parentData! as _ActionParentData).rect = button == null
          ? null
          : _placeOf(button, leading: leading);
    }
  }

  // UIKit's widths for one side's actions: all as wide as the widest where
  // the row holds them so, else each as wide as its own where the row holds
  // that, else each as narrow as it goes, also where the strip is wider than
  // the row then, whose list cuts it.
  ({List<double> widths, bool compact}) _wholes(
    List<RenderBox> side, {
    required double height,
    required double inset,
  }) {
    if (side.isEmpty) return (widths: const [], compact: false);
    final room =
        size.width - inset - SwipeActionsMotion.gap * (side.length + 1);
    final own = [for (final box in side) box.getMaxIntrinsicWidth(height)];
    final widest = own.reduce(math.max);
    if (widest * side.length <= room) {
      return (widths: List.filled(side.length, widest), compact: false);
    }
    if (own.fold<double>(0, (sum, w) => sum + w) <= room) {
      return (widths: own, compact: false);
    }
    final least = [for (final box in side) box.getMinIntrinsicWidth(height)];
    return (widths: least, compact: true);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final action in _actions) {
      final rect = _rectOf(action);
      if (rect == null || !rect.contains(position)) continue;
      return result.addWithPaintOffset(
        offset: rect.topLeft,
        position: position,
        hitTest: (result, local) => action.hitTest(result, position: local),
      );
    }
    return false;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final (:looks, :ground) = _presence.value;
    void paintStrip(PaintingContext context, Offset offset) {
      if (_revealColor case final reveal?) {
        context.canvas.drawRect(offset & size, Paint()..color = reveal);
      }
      // The first lies under the others, which fade over it as it stretches.
      for (final (i, action) in _actions.indexed) {
        _paintAction(context, offset, action, _lookOf(looks, i));
      }
    }

    if (ground >= size.width) {
      paintStrip(context, offset);
      return;
    }
    final leading = _strip.value.side == GlassSwipeSide.leading;
    context.pushClipRect(
      needsCompositing,
      offset,
      Offset(leading == _rtl ? size.width - ground : 0, 0) &
          Size(ground, size.height),
      paintStrip,
    );
  }

  static void _paintAction(
    PaintingContext context,
    Offset offset,
    RenderBox action,
    SwipeLook look,
  ) {
    final rect = _rectOf(action);
    final (:scale, :opacity) = look;
    if (rect == null || scale <= 0 || opacity <= 0) return;
    void paintWhole(PaintingContext context, Offset offset) =>
        context.paintChild(action, offset + rect.topLeft);
    void paintScaled(PaintingContext context, Offset offset) => scale == 1
        ? paintWhole(context, offset)
        : context.pushTransform(
            action.needsCompositing,
            offset,
            _scaled(rect, scale),
            paintWhole,
          );
    opacity >= 1
        ? paintScaled(context, offset)
        : context.pushOpacity(offset, (opacity * 255).round(), paintScaled);
  }

  // How action child [i] of the open side shows, whose looks [looks] holds.
  SwipeLook _lookOf(List<SwipeLook> looks, int i) =>
      looks.elementAtOrNull(i < _trailingCount ? i : i - _trailingCount) ??
      (scale: 0, opacity: 0);

  // [scale] about the center of [rect].
  static Matrix4 _scaled(Rect rect, double scale) =>
      Matrix4.translationValues(rect.center.dx, rect.center.dy, 0)
        ..scaleByDouble(scale, scale, 1, 1)
        ..translateByDouble(-rect.center.dx, -rect.center.dy, 0, 1);

  @override
  bool paintsChild(RenderBox child) => _rectOf(child) != null;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final rect = _rectOf(child);
    // An action that does not show takes no room, as one scaled to nothing.
    if (rect == null) {
      transform.scaleByDouble(0, 0, 1, 1);
      return;
    }
    final (:scale, opacity: _) = _lookOf(
      _presence.value.looks,
      _actions.indexOf(child),
    );
    transform
      ..multiply(_scaled(rect, math.max(0, scale)))
      ..translateByDouble(rect.left, rect.top, 0, 1);
  }
}
