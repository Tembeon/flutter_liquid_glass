import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:flutter/rendering.dart';

/// A fill as a frame shows it: the rect it covers, cut by the clips around
/// it, and how opaque it is drawn.
typedef PaintedFill = ({Rect whole, Rect shown, double opacity});

/// What [root] draws now of the fills of [color], in [root]'s coordinates:
/// every transform, clip and opacity between the two counted, whether a
/// canvas or a layer wears it, which the getters of a finder do not say.
List<PaintedFill> paintedFills(RenderBox root, Color color) {
  final canvas = _FillCanvas(color);
  final context = _FillContext(canvas);
  if (root.isRepaintBoundary) {
    context.paintChild(root, Offset.zero);
  } else {
    root.paint(context, Offset.zero);
  }
  return canvas.fills;
}

final class _State(
  final Matrix4 transform,
  final Rect clip,
  final double opacity,
);

class _FillCanvas(final Color color) implements Canvas {
  final List<PaintedFill> fills = [];
  final List<_State> _saved = [];
  _State _state = _State(Matrix4.identity(), Rect.largest, 1);

  void _fill(Rect rect, Paint paint) {
    if (paint.color.toARGB32() | 0xFF000000 != color.toARGB32() | 0xFF000000) {
      return;
    }
    final whole = MatrixUtils.transformRect(_state.transform, rect);
    fills.add((
      whole: whole,
      shown: whole.intersect(_state.clip),
      opacity: _state.opacity * paint.color.a,
    ));
  }

  void _clip(Rect rect) => _state = _State(
    _state.transform,
    _state.clip.intersect(MatrixUtils.transformRect(_state.transform, rect)),
    _state.opacity,
  );

  void fade(double opacity) => _state = _State(
    _state.transform,
    _state.clip,
    _state.opacity * opacity,
  );

  @override
  void save() => _saved.add(_state);

  @override
  void saveLayer(Rect? bounds, Paint paint) {
    save();
    fade(paint.color.a);
  }

  @override
  void restore() => _state = _saved.removeLast();

  @override
  int getSaveCount() => _saved.length;

  @override
  void transform(Float64List matrix4) => _state = _State(
    _state.transform.multiplied(Matrix4.fromFloat64List(matrix4)),
    _state.clip,
    _state.opacity,
  );

  @override
  void translate(double dx, double dy) =>
      transform(Matrix4.translationValues(dx, dy, 0).storage);

  @override
  void scale(double sx, [double? sy]) =>
      transform(Matrix4.diagonal3Values(sx, sy ?? sx, 1).storage);

  @override
  void clipRect(
    Rect rect, {
    ui.ClipOp clipOp = ui.ClipOp.intersect,
    bool doAntiAlias = true,
  }) => _clip(rect);

  @override
  void clipRRect(RRect rrect, {bool doAntiAlias = true}) =>
      _clip(rrect.outerRect);

  @override
  void clipRSuperellipse(
    RSuperellipse rsuperellipse, {
    bool doAntiAlias = true,
  }) => _clip(rsuperellipse.outerRect);

  @override
  void clipPath(Path path, {bool doAntiAlias = true}) =>
      _clip(path.getBounds());

  @override
  void drawRect(Rect rect, Paint paint) => _fill(rect, paint);

  @override
  void drawRRect(RRect rrect, Paint paint) => _fill(rrect.outerRect, paint);

  @override
  void drawRSuperellipse(RSuperellipse rsuperellipse, Paint paint) =>
      _fill(rsuperellipse.outerRect, paint);

  @override
  void drawPath(Path path, Paint paint) {
    if (paint.style == PaintingStyle.fill) _fill(path.getBounds(), paint);
  }

  // What is drawn otherwise is no fill.
  @override
  void noSuchMethod(Invocation invocation) {}
}

class _FillContext(final _FillCanvas _canvas) extends PaintingContext {
  this : super(ContainerLayer(), Rect.largest);

  @override
  Canvas get canvas => _canvas;

  void _within(VoidCallback paint) {
    _canvas.save();
    paint();
    _canvas.restore();
  }

  // A child on a layer of its own wears what the layer adds.
  @override
  void paintChild(RenderObject child, Offset offset) {
    if (!child.isRepaintBoundary) {
      child.paint(this, offset);
      return;
    }
    final layer = child.updateCompositedLayer(oldLayer: null);
    _within(() {
      _canvas.translate(offset.dx, offset.dy);
      _wear(layer);
      child.paint(this, Offset.zero);
    });
    layer.dispose();
  }

  void _wear(ContainerLayer layer) {
    switch (layer) {
      case MotionTransitionLayer(:final total, :final clip, :final alpha):
        _canvas.transform(total.storage);
        if (clip != null) _canvas.clipRRect(clip);
        _canvas.fade((alpha ?? 255) / 255);
      case OpacityLayer(:final alpha):
        _canvas.fade((alpha ?? 255) / 255);
      case TransformLayer(:final transform):
        _canvas.transform(transform!.storage);
      default:
    }
  }

  @override
  void pushLayer(
    ContainerLayer childLayer,
    PaintingContextCallback painter,
    Offset offset, {
    Rect? childPaintBounds,
  }) => _within(() {
    _wear(childLayer);
    painter(this, offset);
  });

  @override
  ClipRectLayer? pushClipRect(
    bool needsCompositing,
    Offset offset,
    Rect clipRect,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.hardEdge,
    ClipRectLayer? oldLayer,
  }) {
    _within(() {
      _canvas.clipRect(clipRect.shift(offset));
      painter(this, offset);
    });
    return null;
  }

  @override
  ClipRRectLayer? pushClipRRect(
    bool needsCompositing,
    Offset offset,
    Rect bounds,
    RRect clipRRect,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.antiAlias,
    ClipRRectLayer? oldLayer,
  }) {
    _within(() {
      _canvas.clipRRect(clipRRect.shift(offset));
      painter(this, offset);
    });
    return null;
  }

  @override
  ClipRSuperellipseLayer? pushClipRSuperellipse(
    bool needsCompositing,
    Offset offset,
    Rect bounds,
    RSuperellipse clipRSuperellipse,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.antiAlias,
    ClipRSuperellipseLayer? oldLayer,
  }) {
    _within(() {
      _canvas.clipRSuperellipse(clipRSuperellipse.shift(offset));
      painter(this, offset);
    });
    return null;
  }

  @override
  ClipPathLayer? pushClipPath(
    bool needsCompositing,
    Offset offset,
    Rect bounds,
    Path clipPath,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.antiAlias,
    ClipPathLayer? oldLayer,
  }) {
    _within(() {
      _canvas.clipPath(clipPath.shift(offset));
      painter(this, offset);
    });
    return null;
  }

  @override
  TransformLayer? pushTransform(
    bool needsCompositing,
    Offset offset,
    Matrix4 transform,
    PaintingContextCallback painter, {
    TransformLayer? oldLayer,
  }) {
    _within(() {
      _canvas
        ..translate(offset.dx, offset.dy)
        ..transform(transform.storage)
        ..translate(-offset.dx, -offset.dy);
      painter(this, offset);
    });
    return null;
  }

  @override
  OpacityLayer pushOpacity(
    Offset offset,
    int alpha,
    PaintingContextCallback painter, {
    OpacityLayer? oldLayer,
  }) {
    _within(() {
      _canvas.fade(alpha / 255);
      painter(this, offset);
    });
    return OpacityLayer();
  }

  @override
  void addLayer(Layer layer) {}

  @override
  void setIsComplexHint() {}

  @override
  void setWillChangeHint() {}
}
