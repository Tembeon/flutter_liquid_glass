import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/painting/rects.dart';
import 'package:liquid_glass_renderer/src/rendering/live_paint_size.dart';
import 'package:liquid_glass_renderer/src/rendering/render_liquid_glass_geometry.dart';
import 'package:liquid_glass_renderer/src/rendering/transform_tracking_render_object_mixin.dart';
import 'package:meta/meta.dart';

/// Where what a picture holds lies: `rects` in the coordinates of what
/// `boundary`, the layer of the repaint boundary around it, holds.
@internal
typedef PaintedInk = ({Layer boundary, List<Rect> rects});

/// What the render objects of a type paint of their own, beside their
/// children, which they paint in the order they visit them.
@internal
enum OwnPaint {
  /// Nothing.
  none,

  /// Something, but nothing before their children.
  over,

  /// Anything.
  any,
}

/// What lies in the picture that ends where a layer of glass begins, read
/// off the render objects that painted it.
///
/// A picture holds all a repaint boundary paints between two of its layers,
/// and its own bounds are the boundary's. The render objects say more: only
/// what comes before the glass, from the nearest thing with a layer of its own
/// on, painted into it.
@internal
final class PaintedInkWalk {
  /// Starts at [_glass], the render object [_cut] is the layer of or of the
  /// repaint boundary around it.
  PaintedInkWalk(this._glass, this._cut, this._layerOf, this._ownPaintOf);

  final RenderObject _glass;
  final Layer _cut;
  final Layer? Function(RenderObject object) _layerOf;
  final OwnPaint Function(RenderObject object) _ownPaintOf;

  // The render objects a walk reads before it gives up: a row of a list holds
  // tens.
  static const int _most = 96;

  int _read = 0;
  bool _unsure = false;

  // Whether what was read last has a layer before the picture, which began
  // after it.
  bool _began = false;

  // What painted into the picture, each beside how many of [_steps] up the
  // coordinates it is in lie.
  final _ink = <(Rect, int)>[];

  // The place of each render object on the way up in its parent.
  final _steps = <Matrix4>[];

  /// The ink, or null where a render object the walk met may paint anywhere
  /// or under all it holds.
  PaintedInk? find() {
    var at = _glass;
    while (!identical(_layerOf(at), _cut)) {
      if (at.parent case final above?) {
        at = above;
      } else {
        return null;
      }
    }
    for (var above = at.parent; above != null; above = at.parent) {
      // It says where it stood in the last scene, not where it stands.
      if (above is RenderFollowerLayer) return null;
      _steps.add(_placeOf(at, above));
      if (!_began) {
        if (_ownPaint(above, _ownPaintOf) == OwnPaint.any) return null;
        _collectLast(above, Matrix4.identity(), before: at);
        if (_unsure) return null;
      }
      if (above.isRepaintBoundary) {
        final boundary = _layerOf(above);
        return boundary == null
            ? null
            : (boundary: boundary, rects: _inkOfBoundary());
      }
      at = above;
    }
    return null;
  }

  List<Rect> _inkOfBoundary() {
    final toBoundary = Matrix4.identity();
    final placed = <Rect>[];
    var step = _steps.length;
    for (final (rect, at) in _ink.reversed) {
      while (step > at) {
        toBoundary.multiply(_steps[--step]);
      }
      placed.add(MatrixUtils.transformRect(toBoundary, rect));
    }
    return placed;
  }

  // The children of [parent] from the last back, or from the one painted
  // before [before] on.
  //
  // Flutter's own boxes visit their children as their links have them, and a
  // walk along the links meets only those near the glass, not the thousand
  // rows of a long column. What another type visits only visiting it tells.
  Iterable<RenderObject> _childrenBack(
    RenderObject parent,
    RenderObject? before,
  ) sync* {
    if (parent is ContainerRenderObjectMixin &&
        _ownPaint(parent, _ownPaintOf) == OwnPaint.none) {
      var child = before == null ? parent.lastChild : _linkedBefore(before);
      while (child != null) {
        yield child;
        child = _linkedBefore(child);
      }
      return;
    }
    final children = <RenderObject>[];
    parent.visitChildren(children.add);
    if (before != null) children.length = children.indexOf(before);
    yield* children.reversed;
  }

  static RenderObject? _linkedBefore(RenderObject child) =>
      (child.parentData! as ContainerParentDataMixin).previousSibling;

  static Matrix4 _placeOf(RenderObject child, RenderObject parent) {
    final place = Matrix4.identity();
    // The layer of a view carries the transform the view applies.
    if (parent is! RenderView) parent.applyPaintTransform(child, place);
    return place;
  }

  // Reads the children of [parent] painted before [before], or all of them,
  // from the last back to the one the picture began after.
  void _collectLast(
    RenderObject parent,
    Matrix4 place, {
    RenderObject? before,
  }) {
    for (final child in _childrenBack(parent, before)) {
      if (!parent.paintsChild(child)) continue;
      final inner = place.clone();
      parent.applyPaintTransform(child, inner);
      _collect(child, inner);
      if (_unsure || _began) return;
    }
  }

  void _collect(RenderObject object, Matrix4 place) {
    if (!_isLaidOut(object)) return;
    if (++_read > _most) {
      _unsure = true;
      return;
    }
    final layered = identical(_layerOf(object)?.parent, _cut.parent);
    if (object.isRepaintBoundary) {
      _began = layered;
      if (!layered) _add(place, object.paintBounds);
      return;
    }
    // Glass lies in layers of its own.
    if (_ownPaint(object, _ownPaintOf) != OwnPaint.none &&
        object is! TransformTrackingRenderObjectMixin) {
      if (_mayPaintAnywhere(object)) {
        _unsure = true;
        return;
      }
      _add(place, _boundsOf(object));
    }
    _collectLast(object, place);
    _began |= layered;
  }

  void _add(Matrix4 place, Rect rect) =>
      _ink.add((MatrixUtils.transformRect(place, rect), _steps.length));
}

/// The repaint boundaries right under one, by their layers, which do not say
/// whose they are.
@internal
Map<Layer, RenderObject> boundariesUnder(
  RenderObject boundary,
  Layer? Function(RenderObject object) layerOf,
) {
  final found = <Layer, RenderObject>{};
  void visit(RenderObject object) {
    if (!object.isRepaintBoundary) return object.visitChildren(visit);
    if (layerOf(object) case final layer?) found[layer] = object;
  }

  boundary.visitChildren(visit);
  return found;
}

/// What the render objects of a repaint boundary say it paints past its bounds,
/// which are the bounds of its pictures.
///
/// A shadow, a badge hung over a corner or a child moved by a transform
/// paints there. A painter that draws past its own size does so untold.
@internal
final class PaintedPast {
  /// Asks what [_boundary] holds.
  PaintedPast(this._boundary, this._ownPaintOf);

  final RenderObject _boundary;
  final OwnPaint Function(RenderObject object) _ownPaintOf;

  // The render objects a walk reads before it gives up.
  static const int _most = 512;

  // The render objects a walk that gave up had read, each after what holds it:
  // while they stand where they stood, the next walk would give up as well.
  final _tooMany = <(RenderObject, RenderObject)>[];

  /// A rect in the boundary's coordinates that holds all it paints; null
  /// where it stays inside its bounds, or holds more than [_most] render
  /// objects that may not.
  Rect? read() {
    if (_holdsTooMany()) return null;
    final canvas = _boundary.paintBounds;
    final held = canvas.inflate(precisionErrorTolerance);
    var painted = canvas;
    void visit(RenderObject object, Matrix4 place, Rect? clip) {
      if (!_isLaidOut(object)) return;
      if (_ownPaint(object, _ownPaintOf) != OwnPaint.none) {
        final own = MatrixUtils.transformRect(place, _boundsOf(object));
        final shown = clip == null ? own : own.intersect(clip);
        if (!shown.isEmpty) painted = painted.expandToInclude(shown);
      }
      object.visitChildren((child) {
        if (_tooMany.length == _most) return;
        if (child.isRepaintBoundary || !object.paintsChild(child)) return;
        var shown = clip;
        if (object.describeApproximatePaintClip(child) case final cut?) {
          final here = MatrixUtils.transformRect(place, finiteRect(cut));
          shown = clip == null ? here : here.intersect(clip);
          if (shown.isEmpty || encloses(held, shown)) return;
        }
        _tooMany.add((object, child));
        final inner = place.clone();
        object.applyPaintTransform(child, inner);
        visit(child, inner, shown);
      });
    }

    visit(_boundary, Matrix4.identity(), null);
    if (_tooMany.length == _most) return null;
    _tooMany.clear();
    return painted == canvas ? null : painted;
  }

  bool _holdsTooMany() {
    if (_tooMany.isEmpty) return false;
    for (final (parent, child) in _tooMany) {
      if (!identical(child.parent, parent) || !parent.paintsChild(child)) {
        _tooMany.clear();
        return false;
      }
    }
    return true;
  }
}

// What [object] paints of its own: a shape of glass and what follows a live
// frame of it hold a box and paint nothing but their children.
OwnPaint _ownPaint(
  RenderObject object,
  OwnPaint Function(RenderObject object) ownPaintOf,
) => switch (object) {
  RenderLiquidGlassGeometry() || LivePaintSize() => OwnPaint.none,
  _ => ownPaintOf(object),
};

// A child a parent leaves out of its layout, as an overlay does what an
// opaque entry covers, has no bounds.
bool _isLaidOut(RenderObject object) => switch (object) {
  RenderBox(:final hasSize) => hasSize,
  RenderSliver(:final geometry) => geometry != null,
  _ => true,
};

// Whether [object] may paint past [_boundsOf]: a follower says where it draws
// once the scene is built, a painter of the app's may draw past its size, and
// an elevation casts a shadow of the platform's.
bool _mayPaintAnywhere(RenderObject object) => switch (object) {
  RenderFollowerLayer() || RenderCustomPaint() => true,
  RenderPhysicalModel(:final elevation) ||
  RenderPhysicalShape(:final elevation) => elevation > 0,
  _ => false,
};

// Where [object] paints of its own, as far as it says.
Rect _boundsOf(RenderObject object) {
  switch (object) {
    case RenderParagraph(:final textSize, :final text):
      return _withShadows(
        object.paintBounds.expandToInclude(Offset.zero & textSize),
        _shadowsIn(text),
      );
    case RenderDecoratedBox(:final decoration) ||
        RenderDecoratedSliver(:final decoration):
      final (shadows, border) = switch (decoration) {
        BoxDecoration(:final boxShadow, :final border) => (boxShadow, border),
        ShapeDecoration(:final shadows, :final shape) => (shadows, shape),
        _ => (null, null),
      };
      final bounds = object.paintBounds;
      return _withShadows(
        bounds,
        shadows ?? const [],
      ).expandToInclude(bounds.inflate(math.max(0, _outsetOf(border))));
    default:
      return object.paintBounds;
  }
}

Rect _withShadows(Rect box, List<ui.Shadow> shadows) {
  var bounds = box;
  for (final shadow in shadows) {
    final spread = shadow is BoxShadow ? shadow.spreadRadius : 0;
    bounds = bounds.expandToInclude(
      box.shift(shadow.offset).inflate(spread + shadow.blurRadius),
    );
  }
  return bounds;
}

List<ui.Shadow> _shadowsIn(InlineSpan text) {
  final shadows = <ui.Shadow>[];
  text.visitChildren((span) {
    if (span.style?.shadows case final own?) shadows.addAll(own);
    return true;
  });
  return shadows;
}

// How far [border] draws past the box it borders.
double _outsetOf(ShapeBorder? border) => switch (border) {
  OutlinedBorder(:final side) => side.strokeOutset,
  Border(:final top, :final right, :final bottom, :final left) => _most([
    top,
    right,
    bottom,
    left,
  ]),
  BorderDirectional(:final top, :final end, :final bottom, :final start) =>
    _most([top, end, bottom, start]),
  _ => 0,
};

double _most(List<BorderSide> sides) =>
    sides.map((side) => side.strokeOutset).reduce(math.max);
