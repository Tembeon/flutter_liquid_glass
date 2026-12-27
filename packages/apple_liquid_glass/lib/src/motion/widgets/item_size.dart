import 'dart:math' as math;

import 'package:apple_liquid_glass/src/motion/widgets/drawn.dart';
import 'package:apple_liquid_glass/src/motion/widgets/follow.dart';
import 'package:apple_liquid_glass/src/motion/widgets/layout_item.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Lays [child] out at the size its moving frame has, for a child of a
/// `MotionLayout`, a `MotionDragLayout` or a `SliverMotionList` whose size
/// changes too: a tile that goes from half the row to the whole of it.
///
/// SwiftUI: a view that takes the size its animated frame proposes. Flutter:
/// [AnimatedContainer], in a layout that slides.
///
/// ```dart
/// MotionLayout(
///   layoutBuilder: (context, children) => Wrap(children: children),
///   children: [
///     for (final tile in tiles)
///       MotionItemSize(
///         key: ValueKey(tile.id),
///         child: SizedBox(width: tile.isWide ? 320 : 154, child: tile.card),
///       ),
///   ],
/// )
/// ```
///
/// Without it a child is laid out once, at its new size, and drawn there
/// around the middle of its moving frame, which costs no layout but shows the
/// new size at once. With it the child wraps and draws its corners at each
/// size on the way, and a change on the way carries on from the size shown.
///
/// The layout around it is told the new size alone, once. A frame of the
/// change lays [child] out and paints it again, and builds nothing. So [child]
/// has to do with each size between the two, and one that a bouncy spring
/// takes past them.
///
/// At rest, and outside of such a layout, it is its child and nothing else.
///
/// With an [axis] the child takes the frame's size along it alone, as a row of
/// a list does, which is as wide as the list at once.
///
/// See also:
///
///  * `MotionSize`, a box whose own size travels, which moves what stands
///    around it.
///  * `MotionLayout.adoptItemOf`, to draw the frame yourself, as glass that
///    changes its shape does.
class const MotionItemSize({
  /// The child, whose size changes.
  required final Widget child,

  /// The axis along which the child takes the size of its frame; null takes
  /// both.
  final Axis? axis,
  super.key,
}) extends StatelessWidget {
  /// Lays [child] out at the size of its moving frame.
  this;

  @override
  Widget build(BuildContext context) => _Natural(
    child: _Stretched(
      entry: LayoutItemScope.entryOf(context),
      axis: axis,
      child: child,
    ),
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(EnumProperty<Axis>('axis', axis, defaultValue: null));
  }
}

/// Learns the size the child wants and holds the box of [_RenderStretched] to
/// it, so that a frame's new size inside lays out nothing around it.
class const _Natural({required super.child})
    extends SingleChildRenderObjectWidget {
  @override
  _RenderNatural createRenderObject(BuildContext context) => _RenderNatural();
}

class _RenderNatural() extends RenderProxyBox {
  @override
  void performLayout() {
    final child = this.child! as _RenderStretched;
    child.asks(constraints);
    size = child.size;
    if (child.stretches && !constraints.isTight) {
      child.layout(BoxConstraints.tight(size), parentUsesSize: true);
    }
  }
}

class const _Stretched({
  required final LayoutItemEntry? entry,
  required final Axis? axis,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderStretched createRenderObject(BuildContext context) =>
      _RenderStretched(entry, axis);

  @override
  void updateRenderObject(BuildContext context, _RenderStretched renderObject) {
    renderObject
      ..entry = entry
      ..axis = axis;
  }
}

class _RenderStretched(
  var LayoutItemEntry? _entry,
  var Axis? _axis,
) extends RenderShiftedBox with RenderMotionFollowMixin {
  this : super(null) {
    _hear();
  }

  /// The item of the layout around it, or null outside of one.
  LayoutItemEntry? get entry => _entry;
  set entry(LayoutItemEntry? value) {
    if (identical(value, _entry)) return;
    _entry = value;
    _around = null;
    _hear();
    markNeedsLayout();
  }

  Axis? get axis => _axis;
  set axis(Axis? value) {
    if (value == _axis) return;
    _axis = value;
    markNeedsLayout();
  }

  void _hear() => motionFollow.hear([
    if (_entry case final entry?) (entry.item, _itemChanged),
  ]);

  // Too small a difference to see: a fiftieth of a point.
  static const double _unseen = 0.02;

  static bool _same(Size a, Size b) =>
      (a.width - b.width).abs() < _unseen &&
      (a.height - b.height).abs() < _unseen;

  // How much larger than this box the layout has the item, as by a margin
  // around it.
  Offset? _around;

  // Whether what the frame grows and shrinks by is the child's. A list that
  // takes an item's room away, as from one that is carried, or gives it back,
  // leaves the child as it is: the change of [_around] tells, until the item
  // comes to rest.
  bool _follows = true;

  // Whether this box has a size that the motion has not laid the item out with
  // yet.
  bool _asks = false;

  void _lookAround() {
    if (_asks || !hasSize) return;
    final laid = _entry?.laidOut?.size;
    if (laid == null) return;
    final around = laid - size as Offset;
    final last = _around;
    if (last == null || _same(_entry!.item.value.rect.size, laid)) {
      _around = around;
      _follows = around.dx > -_unseen && around.dy > -_unseen;
    } else if ((around - last).distance > _unseen) {
      _around = around;
      _follows = false;
    }
  }

  /// Lays the child out for the size it wants to have.
  void asks(BoxConstraints constraints) {
    _lookAround();
    final last = hasSize ? size : null;
    layout(constraints, parentUsesSize: true);
    if (last == null) {
      // A box that is new in an item that is not takes it as it finds it.
      _lookAround();
    } else if (size != last) {
      _asks = true;
    }
  }

  // The size of the frame the child is drawn in, or null where that is the
  // size it was laid out at.
  Size? get _frame {
    if (_entry == null || !hasSize || !_follows) return null;
    final Size(:width, :height) =
        _entry!.item.value.rect.size - (_around ?? Offset.zero) as Size;
    final frame = Size(
      _axis == Axis.vertical ? size.width : math.max(0, width),
      _axis == Axis.horizontal ? size.height : math.max(0, height),
    );
    return _same(frame, size) ? null : frame;
  }

  Size? _drawn;

  /// Whether the child is laid out at a size on the way.
  bool get held => _drawn != null;

  /// Whether the frame has another size than the layout gave this box.
  bool get stretches => _placed && _frame != null;

  // Until the motion has laid the item out it has no frame to follow.
  bool get _placed => _entry?.item.value.rect != Rect.zero;

  void _itemChanged() {
    if (!_placed) return;
    _asks = false;
    _lookAround();
    if (_frame == _drawn) return;
    // There, the child may be as large as it wants again.
    if (_frame != null) return super.markNeedsLayout();
    markNeedsLayout();
  }

  // A child held to a size on the way may want another one now: the box around
  // this one is as large as the child wants to be, and does not hear of it.
  @override
  void markNeedsLayout() {
    super.markNeedsLayout();
    if (held) (parent as _RenderNatural?)?.markNeedsLayout();
  }

  // What the child's constraints leave it to be smaller or larger by, which
  // nobody sees: held to one size to the last digit, it would keep to itself
  // that what is in it has changed. Both ways, as the child may have a least or
  // a largest size of its own right there.
  static const double _slack = 1e-10;

  @override
  void performLayout() {
    final child = this.child!;
    if (constraints.isTight) size = constraints.smallest;
    _drawn = constraints.isTight && _placed ? _frame : null;
    final at = child.parentData! as BoxParentData;
    if (_drawn case final drawn?) {
      child.layout(
        BoxConstraints.tight(drawn).copyWith(
          minHeight: math.max(0, drawn.height - _slack),
          maxHeight: drawn.height + _slack,
        ),
        parentUsesSize: true,
      );
      // The layout draws this box around the middle of the moving frame.
      at.offset = (size - drawn as Offset) / 2;
      return;
    }
    child.layout(constraints, parentUsesSize: true);
    size = child.size;
    at.offset = Offset.zero;
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      child!.getDryLayout(constraints);

  // A layout that takes touches where it put the child has them on its whole
  // place, whatever size the child is drawn at.
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final drawn = _drawn;
    if (drawn == null || drawn.isEmpty || size.isEmpty || _takesDrawn) {
      return super.hitTestChildren(result, position: position);
    }
    return result.addWithPaintTransform(
      transform: Matrix4.diagonal3Values(
        size.width / drawn.width,
        size.height / drawn.height,
        1,
      ),
      position: position,
      hitTest: (result, position) => child!.hitTest(result, position: position),
    );
  }

  bool get _takesDrawn {
    var node = parent;
    while (node != null && node is! LayoutProbeBox) {
      node = node.parent;
    }
    return node is LayoutProbeBox && node.hitPolicy == MotionHitPolicy.drawn;
  }
}
