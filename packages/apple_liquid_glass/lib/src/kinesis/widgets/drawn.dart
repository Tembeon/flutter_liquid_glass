import 'package:apple_liquid_glass/src/kinesis/widgets/input_zone.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/transition.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

/// Where content that moves takes touches while it moves.
///
/// At rest all three hit it where it is drawn. Content under one percent
/// opacity ([InputZoneFrame.minimumOpacity]) takes no touch, as UIKit's hit
/// test skips a view of alpha under 0.01: under [drawn] the opacity it is
/// drawn at, under [model] the one its values head for.
///
/// See also:
///
///  * [MotionSemanticsPolicy], when accessibility reads it.
///  * `MotionTransition`, `Matched`, `MotionLayout`, `SliverMotionList` and
///    `MotionContentTransition`, which take one.
enum MotionHitPolicy() {
  /// Where it is drawn, as `RenderTransform` hits its child: a press lands
  /// on what is under the finger.
  drawn,

  /// Where its values head: the place and look it rests at once they
  /// arrive, as UIKit hit-tests a view's model layer while it animates.
  model,

  /// Nowhere until it rests, and a press where it is drawn reaches nothing
  /// under it either, as UIKit drops a touch on a view that animates
  /// without `allowUserInteraction`. Its ancestors still hear it, as they
  /// hear a press an `AbsorbPointer` takes.
  none,
}

/// When accessibility reads content that moves.
///
/// Content drawn fully transparent is not read either way.
///
/// See also:
///
///  * [MotionHitPolicy], where it takes touches.
enum MotionSemanticsPolicy() {
  /// Where it rests: read again once it rests and whenever it turns
  /// invisible or visible, so a screen reader's focus does not chase it.
  atRest,

  /// Where it is drawn, read again in every frame it moves.
  everyFrame,
}

/// A box that draws its child where a motion puts it: moved, clipped, faded
/// and blurred on one [MotionTransitionLayer] while it is a repaint
/// boundary, hit as its [hitPolicy] says and read as its [semanticsPolicy]
/// says.
///
/// A box answers what it draws now, where its values head, whether it moves
/// and whether its child is gone, and calls [drawnChanged] when any of it
/// changes.
@internal
mixin RenderMotionDrawnMixin on RenderProxyBox {
  /// The move, scale and turn the child is drawn with, or null at identity.
  @protected
  Matrix4? get drawnTransform;

  /// The rounded clip the child is drawn in, or null.
  @protected
  RRect? get drawnClip => null;

  /// The opacity the child is drawn at.
  @protected
  double get drawnOpacity => 1;

  /// The blur sigma the child is drawn with.
  @protected
  double get drawnBlur => 0;

  /// The move the child heads for, or null at identity.
  @protected
  Matrix4? get modelTransform => null;

  /// The clip the child heads for, or null.
  @protected
  RRect? get modelClip => drawnClip;

  /// The opacity the child heads for.
  @protected
  double get modelOpacity => 1;

  /// Whether the child is on its way: what it heads for is not where it is
  /// drawn yet.
  @protected
  bool get moving;

  /// Whether the child is gone from here, leaving or displaced: it takes no
  /// touch and is not read.
  @protected
  bool get absent => false;

  /// Where the child takes touches while it moves.
  MotionHitPolicy get hitPolicy => _hitPolicy;
  MotionHitPolicy _hitPolicy = MotionHitPolicy.drawn;
  set hitPolicy(MotionHitPolicy value) => _hitPolicy = value;

  /// When accessibility reads the child while it moves.
  MotionSemanticsPolicy get semanticsPolicy => _semanticsPolicy;
  MotionSemanticsPolicy _semanticsPolicy = MotionSemanticsPolicy.atRest;
  set semanticsPolicy(MotionSemanticsPolicy value) {
    if (value == _semanticsPolicy) return;
    _semanticsPolicy = value;
    markNeedsSemanticsUpdate();
  }

  bool? _wasRead;

  bool get _read =>
      !absent && !MotionTransitionLayer.transparentAt(drawnOpacity);

  /// Marks what a change of the look needs: the layer, or the paint while
  /// the box is no repaint boundary; and the semantics when the child turns
  /// invisible or visible, when it rests, or in every frame under
  /// [MotionSemanticsPolicy.everyFrame].
  @protected
  void drawnChanged() {
    markNeedsCompositedLayerUpdate();
    final read = _read;
    if (read != _wasRead ||
        !moving ||
        _semanticsPolicy == MotionSemanticsPolicy.everyFrame) {
      _wasRead = read;
      markNeedsSemanticsUpdate();
    }
  }

  @override
  OffsetLayer updateCompositedLayer({
    required covariant MotionTransitionLayer? oldLayer,
  }) {
    final layer = oldLayer ?? MotionTransitionLayer();
    layer.update(
      transform: drawnTransform,
      clip: drawnClip,
      opacity: drawnOpacity,
      blur: drawnBlur,
    );
    return layer;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    super.applyPaintTransform(child, transform);
    if (drawnTransform case final move?) transform.multiply(move);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_read) super.visitChildrenForSemantics(visitor);
  }

  // Where the child is hit now, or null where it takes no touch; a place
  // the child does not take presses at swallows them.
  ({Matrix4? move, RRect? clip, bool takes})? get _hitPlace {
    if (absent) return null;
    final moving = this.moving;
    if (moving && _hitPolicy == MotionHitPolicy.model) {
      if (modelOpacity < InputZoneFrame.minimumOpacity) return null;
      return (move: modelTransform, clip: modelClip, takes: true);
    }
    if (drawnOpacity < InputZoneFrame.minimumOpacity) return null;
    return (
      move: drawnTransform,
      clip: drawnClip,
      takes: !moving || _hitPolicy != MotionHitPolicy.none,
    );
  }

  // As RenderTransform does, a moved child is hit where it is placed, not
  // within this box's own untransformed size.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final place = _hitPlace;
    if (place == null) return false;
    if (place.move == null) return super.hitTest(result, position: position);
    return hitTestChildren(result, position: position);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final place = _hitPlace;
    if (place == null) return false;
    bool inside(BoxHitTestResult result, Offset position) {
      final clip = place.clip;
      if (clip != null && !clip.contains(position)) return false;
      if (!place.takes) return size.contains(position);
      return super.hitTestChildren(result, position: position);
    }

    final move = place.move;
    if (move == null) return inside(result, position);
    return result.addWithPaintTransform(
      transform: move,
      position: position,
      hitTest: inside,
    );
  }
}
