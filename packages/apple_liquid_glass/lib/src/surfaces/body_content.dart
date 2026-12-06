import 'package:apple_liquid_glass/foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

/// The content of a glass body its frame moves at paint: drawn, touched and
/// read by a screen reader only while the body shows, and found by a screen
/// reader where the frame draws it.
@internal
mixin RenderGlassBodyContent on RenderProxyBox {
  /// The frame the body is drawn by now.
  GlassFrame get bodyFrame;

  // The body as the screen reader last read it. A change of the box's size
  // reaches the screen reader through layout.
  bool? _readShown;
  Size? _readSize;
  Matrix4? _readMoved;

  /// Tells a screen reader of a frame that shows, hides or moves the
  /// content. Where it finds the content follows [applyPaintTransform],
  /// which a move by paint alone leaves stale before Flutter 3.50.
  ///
  /// A frame may change while another object lays out, where this box's
  /// size cannot be read, so the move is measured at the size the screen
  /// reader last read.
  @protected
  void bodyFramed() {
    final read = _readShown;
    final size = _readSize;
    if (read == null || size == null) return;
    final frame = bodyFrame;
    if (frame.opacity > 0 == read &&
        MatrixUtils.matrixEquals(frame.bodyIn(size).childToBox, _readMoved)) {
      return;
    }
    _readShown = null;
    markNeedsSemanticsUpdate();
  }

  @override
  bool paintsChild(RenderBox child) => bodyFrame.opacity > 0;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      bodyFrame.opacity > 0 &&
      super.hitTestChildren(result, position: position);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    final frame = bodyFrame;
    final shown = frame.opacity > 0;
    final size = hasSize ? this.size : null;
    _readShown = shown;
    _readSize = size;
    _readMoved = size == null ? null : frame.bodyIn(size).childToBox;
    if (shown) super.visitChildrenForSemantics(visitor);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (bodyFrame.bodyIn(size).childToBox case final toBox?) {
      transform.multiply(toBox);
    }
  }
}
