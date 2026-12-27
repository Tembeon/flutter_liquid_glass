import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' show RenderTwoDimensionalViewport;
import 'package:liquid_glass_renderer/src/painting/rects.dart';
import 'package:liquid_glass_renderer/src/painting/screen_place.dart';
import 'package:liquid_glass_renderer/src/rendering/clip_shape.dart';
import 'package:liquid_glass_renderer/src/rendering/follower_transform.dart';

/// How a render object clips what it paints: how it cuts, and what it keeps,
/// worked out when called.
typedef NodeClip = ({Clip behavior, ClipShape Function() shape});

/// How [node] clips its [child] as it is laid out now, or null where it does
/// not: the one list of the clip render objects glass knows.
///
/// A box that is not in it, one of an app's own say, clips to the rect its
/// [RenderObject.describeApproximatePaintClip] tells.
NodeClip? clipOf(RenderObject node, RenderObject child) {
  final clip = switch (node) {
    RenderClipRect() => _rectClip(node),
    RenderClipRRect() => _roundedClip(node),
    RenderClipRSuperellipse() => _superellipseClip(node),
    RenderClipOval() => _ovalClip(node),
    RenderClipPath() => _pathClip(node.clipBehavior, node.clipper, node.size),
    RenderPhysicalShape() => _pathClip(
      node.clipBehavior,
      node.clipper,
      node.size,
    ),
    RenderPhysicalModel() => _modelClip(node),
    // What it tells of itself is meant for the semantics of its slivers.
    RenderViewportBase() =>
      _overflows(node) ? _boxClip(node.clipBehavior, node.size) : null,
    RenderFlow() => _boxClip(node.clipBehavior, node.size),
    // These clip what overflows them and do not tell of it.
    RenderFittedBox() => _overflowClip(node.clipBehavior, node),
    RenderAnimatedSize() => _overflowClip(node.clipBehavior, node),
    RenderWrap() => _overflowClip(node.clipBehavior, node),
    RenderTwoDimensionalViewport() => _overflowClip(node.clipBehavior, node),
    RenderStack() => _toldClip(node.clipBehavior, node, child),
    RenderFlex() => _toldClip(node.clipBehavior, node, child),
    RenderConstraintsTransformBox() => _toldClip(
      node.clipBehavior,
      node,
      child,
    ),
    RenderListWheelViewport() => _toldClip(node.clipBehavior, node, child),
    _ => _toldClip(Clip.hardEdge, node, child),
  };
  return clip == null || clip.behavior == Clip.none ? null : clip;
}

NodeClip _rectClip(RenderClipRect node) => (
  behavior: node.clipBehavior,
  shape: () => RectClip(
    node.clipper?.getClip(node.size) ?? Offset.zero & node.size,
  ),
);

NodeClip _roundedClip(RenderClipRRect node) => (
  behavior: node.clipBehavior,
  shape: () => RRectClip(
    node.clipper?.getClip(node.size) ??
        node.borderRadius
            .resolve(node.textDirection)
            .toRRect(Offset.zero & node.size),
  ),
);

NodeClip _superellipseClip(RenderClipRSuperellipse node) => (
  behavior: node.clipBehavior,
  shape: () => RSuperellipseClip(
    node.clipper?.getClip(node.size) ??
        node.borderRadius
            .resolve(node.textDirection)
            .toRSuperellipse(Offset.zero & node.size),
  ),
);

NodeClip _ovalClip(RenderClipOval node) => (
  behavior: node.clipBehavior,
  shape: () => OvalClip(
    node.clipper?.getClip(node.size) ?? Offset.zero & node.size,
  ),
);

NodeClip _pathClip(Clip behavior, CustomClipper<Path>? clipper, Size size) => (
  behavior: behavior,
  shape: () => switch (clipper?.getClip(size)) {
    final path? => PathClip(path),
    null => RectClip(Offset.zero & size),
  },
);

NodeClip _modelClip(RenderPhysicalModel node) => (
  behavior: node.clipBehavior,
  shape: () => switch (node.shape) {
    BoxShape.rectangle => RRectClip(
      (node.borderRadius ?? BorderRadius.zero).toRRect(
        Offset.zero & node.size,
      ),
    ),
    BoxShape.circle => OvalClip(Offset.zero & node.size),
  },
);

NodeClip _boxClip(Clip behavior, Size size) =>
    _rectOf(behavior, Offset.zero & size);

NodeClip? _overflowClip(Clip behavior, RenderBox node) =>
    behavior != Clip.none && _laysPastItself(node)
    ? _boxClip(behavior, node.size)
    : null;

NodeClip? _toldClip(Clip behavior, RenderObject node, RenderObject child) {
  final clip = node.describeApproximatePaintClip(child);
  return clip == null ? null : _rectOf(behavior, clip);
}

NodeClip _rectOf(Clip behavior, Rect clip) =>
    (behavior: behavior, shape: () => RectClip(finiteRect(clip)));

/// The clip [ancestor] paints around [child], in [ancestor]'s coordinates,
/// or `null` when it does not clip: the clip layers the framework pushes,
/// which Impeller derives a pass's coverage from.
Rect? paintClipOfAncestor(RenderObject ancestor, RenderObject child) =>
    switch (ancestor) {
      RenderView(:final size) => Offset.zero & size,
      _ => clipOf(ancestor, child)?.shape().bounds,
    };

/// Whether [box] lays a child of its own past its bounds.
bool _laysPastItself(RenderBox box) {
  final bounds = (Offset.zero & box.size).inflate(ScreenPlace.tolerance);
  var past = false;
  box.visitChildren((child) {
    if (past || child is! RenderBox || !child.hasSize || child.size.isEmpty) {
      return;
    }
    final place = Matrix4.identity();
    box.applyPaintTransform(child, place);
    past = !encloses(
      bounds,
      MatrixUtils.transformRect(place, Offset.zero & child.size),
    );
  });
  return past;
}

/// Whether [viewport]'s content paints past its bounds, by the rule the
/// viewport's own `hasVisualOverflow` follows: a sliver laid out with visual
/// overflow, or a shrink-wrapping viewport scrolled before its start.
bool _overflows(RenderViewportBase viewport) {
  if (viewport is RenderShrinkWrappingViewport && viewport.offset.pixels < 0) {
    return true;
  }
  for (var child = viewport.firstChild; child != null;) {
    if (child.geometry?.hasVisualOverflow ?? false) return true;
    child = viewport.childAfter(child);
  }
  return false;
}

/// Intersection of the paint clips above [node], in [node]'s coordinates, or
/// `null` when nothing above it clips.
///
/// The root view is skipped: its bounds are the screen, which is the texture
/// edge. Clips under a rotation or skew are skipped too, as their bounding
/// box would overstate what they keep.
Rect? localPaintClipAbove(RenderObject node) =>
    _clipAbove(node, FrameAncestors.current).bounds;

// With [memo] the walk ends at the first repaint boundary, and what clips
// above that is worked out once for all the glass inside it.
ClipAbove _clipAbove(RenderObject node, FrameAncestors? memo) {
  Rect? bounds;
  var turned = false;
  // Chrome asks every frame through a tree with few clips: only a clip pays
  // for the transforms below it.
  Matrix4? toMapped;
  var mapped = node;
  Matrix4 climbTo(RenderObject ancestor) {
    final below = toMapped;
    if (below != null && identical(mapped, ancestor)) return below;
    final step = transformToNow(mapped, ancestor);
    if (below != null) step.multiply(below);
    mapped = ancestor;
    return toMapped = step;
  }

  void narrow(Rect clip, Matrix4 toAncestor) {
    final toNode = invertPlane(toAncestor);
    if (toNode == null) return;
    final local = MatrixUtils.transformRect(toNode, clip);
    bounds = bounds?.intersect(local) ?? local;
  }

  var child = node;
  for (
    var ancestor = child.parent;
    ancestor != null && ancestor.parent != null;
    child = ancestor, ancestor = ancestor.parent
  ) {
    if (paintClipOfAncestor(ancestor, child) case final clip?) {
      final toAncestor = climbTo(ancestor);
      if (isRectilinearTransform(toAncestor)) {
        narrow(clip, toAncestor);
      } else {
        turned = true;
      }
    }
    if (memo != null && ancestor.isRepaintBoundary) {
      final boundary = ancestor;
      final above = memo.clipAbove(boundary, () => _clipAbove(boundary, memo));
      final clip = above.bounds;
      if (clip == null && !above.turned) break;
      final toBoundary = climbTo(boundary);
      final straight = isRectilinearTransform(toBoundary);
      // A turn below the boundary may undo one above it.
      if (!straight && above.turned) return _clipAbove(node, null);
      turned = turned || above.turned || !straight;
      if (straight && clip != null) {
        // Clips that miss each other show nothing, and leave a rect inside
        // out, which mapping would turn back.
        clip.isEmpty ? bounds = Rect.zero : narrow(clip, toBoundary);
      }
      break;
    }
  }
  return (bounds: bounds, turned: turned);
}

/// Whether [transform] only scales and translates, so it maps rects to rects.
bool isRectilinearTransform(Matrix4 transform) {
  final m = transform.storage;
  const epsilon = ScreenPlace.tolerance;
  return m[1].abs() < epsilon &&
      m[4].abs() < epsilon &&
      m[3].abs() < epsilon &&
      m[7].abs() < epsilon;
}

/// Intersection of every ancestor clip of [node] in screen coordinates, or
/// `null` when nothing above [node] clips.
///
/// Each clip is mapped to the screen as [RenderObject.getTransformTo] with a
/// null target maps its owner, in one walk from the root down.
Rect? screenClipAbove(RenderObject node) {
  final path = <RenderObject>[node];
  for (
    var ancestor = node.parent;
    ancestor != null;
    ancestor = ancestor.parent
  ) {
    path.add(ancestor);
  }
  Rect? result;
  final toScreen = Matrix4.identity();
  for (var i = path.length - 1; i > 0; i--) {
    final ancestor = path[i];
    final child = path[i - 1];
    final clip = paintClipOfAncestor(ancestor, child);
    if (clip != null) {
      final screenClip = MatrixUtils.transformRect(toScreen, clip);
      result = result?.intersect(screenClip) ?? screenClip;
    }
    // As getTransformTo(null) does, leave out the root view's own transform
    // (the device pixel ratio).
    if (i < path.length - 1) {
      applyPaintTransformNow(ancestor, child, toScreen);
    }
  }
  return result;
}
