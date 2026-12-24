import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drawn.dart';
import 'package:apple_liquid_glass/src/motion/widgets/follow.dart';
import 'package:apple_liquid_glass/src/motion/widgets/layout_item.dart';
import 'package:flutter/foundation.dart';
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
/// See also:
///
///  * `MotionSize`, a box whose own size travels, which moves what stands
///    around it.
///  * `MotionLayout.adoptItemOf`, to draw the frame yourself, as glass that
///    changes its shape does.
class const MotionItemSize({
  /// The child, whose size changes.
  required final Widget child,
  super.key,
}) extends StatelessWidget {
  /// Lays [child] out at the size of its moving frame.
  this;

  @override
  Widget build(BuildContext context) => _Natural(
    child: _Stretched(item: LayoutItemScope.of(context), child: child),
  );
}

/// Learns the size the child wants and holds the box of [_RenderStretched] to
/// it, so that a frame's new size inside lays out nothing around it.
class const _Natural({required super.child})
    extends SingleChildRenderObjectWidget {
  @override
  _RenderNatural createRenderObject(BuildContext context) => _RenderNatural();

  // A child held to a size on the way does not say by itself that it wants
  // another one.
  @override
  void updateRenderObject(BuildContext context, _RenderNatural renderObject) =>
      renderObject.askAgain();
}

class _RenderNatural() extends RenderProxyBox {
  /// Lays the child out for the size it wants, if a frame of the way holds it
  /// to another.
  void askAgain() {
    if ((child as _RenderStretched?)?.held ?? false) markNeedsLayout();
  }

  @override
  void performLayout() {
    final child = this.child! as _RenderStretched;
    child.layout(constraints, parentUsesSize: true);
    size = child.size;
    if (child.stretches && !constraints.isTight) {
      child.layout(BoxConstraints.tight(size), parentUsesSize: true);
    }
  }
}

class const _Stretched({
  required final ValueListenable<LayoutItem>? item,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderStretched createRenderObject(BuildContext context) =>
      _RenderStretched(item);

  @override
  void updateRenderObject(BuildContext context, _RenderStretched renderObject) {
    renderObject.item = item;
  }
}

class _RenderStretched(var ValueListenable<LayoutItem>? _item)
    extends RenderShiftedBox
    with RenderMotionFollowMixin {
  this : super(null) {
    _hear();
  }

  /// The item of the layout around it, or null outside of one.
  ValueListenable<LayoutItem>? get item => _item;
  set item(ValueListenable<LayoutItem>? value) {
    if (identical(value, _item)) return;
    _item = value;
    _hear();
    markNeedsLayout();
  }

  void _hear() => motionFollow.hear([
    if (_item case final item?) (item, _itemChanged),
  ]);

  // Too small a difference to see: a fiftieth of a point.
  static bool _same(Size a, Size b) =>
      (a.width - b.width).abs() < 0.02 && (a.height - b.height).abs() < 0.02;

  // The size of the frame the child is drawn in, or null where that is the
  // size it was laid out at.
  Size? get _frame {
    if (_item == null || !hasSize) return null;
    final Size(:width, :height) = _item!.value.rect.size;
    final frame = Size(width < 0 ? 0 : width, height < 0 ? 0 : height);
    return _same(frame, size) ? null : frame;
  }

  Size? _drawn;

  /// Whether the child is laid out at a size on the way.
  bool get held => _drawn != null;

  /// Whether the frame has another size than the layout gave this box.
  bool get stretches => _placed && _frame != null;

  // Until the motion has laid the item out it has no frame to follow.
  bool get _placed => _item?.value.rect != Rect.zero;

  void _itemChanged() {
    if (!_placed || _frame == _drawn) return;
    // There, the child may be as large as it wants again.
    if (_frame == null) (parent! as _RenderNatural).askAgain();
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final child = this.child!;
    if (constraints.isTight) size = constraints.smallest;
    _drawn = constraints.isTight && _placed ? _frame : null;
    final at = child.parentData! as BoxParentData;
    if (_drawn case final drawn?) {
      child.layout(BoxConstraints.tight(drawn));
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
