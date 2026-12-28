import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/painting/screen_place.dart';
import 'package:liquid_glass_renderer/src/rendering/ancestor_clip.dart';
import 'package:liquid_glass_renderer/src/rendering/clip_shape.dart';
import 'package:liquid_glass_renderer/src/rendering/follower_transform.dart';
import 'package:liquid_glass_renderer/src/rendering/shape_cut.dart';

/// Retains clip ancestry common to every contributor in one glass pass.
///
/// These layers sit outside the pass's moving OffsetLayer: scrolling moves
/// material through a viewport, not the viewport through the material.
@internal
class RetainedGlassClip {
  RenderBox? _owner;
  Offset _paintOffset = Offset.zero;
  final List<_ClipEntry> _entries = [];
  List<List<RenderObject>> _clipsOfShapes = const [];
  bool _hasIndividualClips = false;
  Map<RenderBox, RRect?> _cuts = const {};

  bool get hasIndividualClips => _hasIndividualClips;

  void update(RenderBox owner, Iterable<RenderBox> shapes) {
    _owner = owner;
    final clipsOfShapes = [
      for (final shape in shapes) [..._clipsAbove(shape, owner)],
    ];
    _clipsOfShapes = [
      for (final clips in clipsOfShapes) [for (final clip in clips) clip.node],
    ];
    final all = {for (final nodes in _clipsOfShapes) ...nodes};
    final common = [
      if (clipsOfShapes.firstOrNull case final clips?)
        for (final clip in clips.reversed)
          if (_clipsOfShapes.every((nodes) => nodes.contains(clip.node))) clip,
    ];
    _hasIndividualClips = all.length != common.length;
    final around = {for (final clip in common) clip.node};
    _cuts = {
      if (_hasIndividualClips)
        for (final shape in shapes) shape: _cutOf(shape, owner, around),
    };
    if (common.length == _entries.length &&
        common.indexed.every((at) => _entries[at.$1].source == at.$2)) {
      return;
    }
    _clearClips();
    _entries.addAll(common.map(_ClipEntry.new));
  }

  /// Whether the render objects that clip [shapes], those of the last
  /// [update], are still the ones it found: a box that clips only what
  /// overflows it starts and stops as it is laid out.
  bool holds(RenderBox owner, Iterable<RenderBox> shapes) {
    var shapeAt = 0;
    for (final shape in shapes) {
      if (shapeAt == _clipsOfShapes.length) return false;
      final nodes = _clipsOfShapes[shapeAt++];
      var at = 0;
      for (final clip in _clipsAbove(shape, owner)) {
        if (at == nodes.length || nodes[at++] != clip.node) return false;
      }
      if (at != nodes.length) return false;
    }
    return true;
  }

  /// What the clips around [shape] and not around every shape of the last
  /// [update] left of it then, in the owner's coordinates; null where there are
  /// none.
  RRect? cutOf(RenderBox shape) => _cuts[shape];

  /// Whether the clips [cutOf] tells of now cut each shape where they did, all
  /// moved [by] as the shapes are.
  bool cutsMoved(Offset by) {
    final owner = _owner;
    if (!_hasIndividualClips || owner == null) return true;
    final around = {for (final entry in _entries) entry.source.node};
    return _cuts.entries.every(
      (cut) => isShapeCutMoved(_cutOf(cut.key, owner, around), cut.value, by),
    );
  }

  static RRect? _cutOf(
    RenderBox shape,
    RenderBox owner,
    Set<RenderObject> around,
  ) {
    RRect? cut;
    for (final (:node, :child) in _clipsAbove(shape, owner)) {
      if (around.contains(node)) continue;
      final clip = shapeCutOf(
        clipOf(node, child)!.shape(),
        transformToNow(node, owner),
      );
      cut = cut == null ? clip : shapeCutIn(cut, clip);
    }
    return cut;
  }

  void sync() {
    final owner = _owner;
    if (owner == null || !owner.attached) return;
    for (final entry in _entries) {
      entry.sync(owner, _paintOffset);
    }
  }

  /// Intersection of the enabled clips' bounds in the owner's coordinates,
  /// as of the last [sync], or `null` when none clips.
  Rect? get ownerBounds {
    Rect? result;
    for (final entry in _entries) {
      final bounds = entry.ownerBounds;
      if (bounds == null) continue;
      result = result?.intersect(bounds) ?? bounds;
    }
    return result;
  }

  void pushLayer(
    PaintingContext context,
    ContainerLayer effect,
    PaintingContextCallback painter,
    Offset offset,
  ) {
    _paintOffset = offset;
    sync();
    void push(PaintingContext context, Offset offset, int index) {
      if (index == _entries.length) {
        context.pushLayer(effect, painter, offset);
      } else {
        _entries[index].push(
          context,
          (context, offset) => push(context, offset, index + 1),
          offset,
        );
      }
    }

    push(context, offset, 0);
  }

  /// Whether [paintWithIndividualClips] clips [a] and [b] alike.
  bool clipsAlike(RenderBox a, RenderBox b) {
    final owner = _owner;
    if (owner == null || !_hasIndividualClips) return true;
    List<RenderObject> clips(RenderBox shape) => [
      for (final clip in _clipsAbove(shape, owner)) clip.node,
    ];
    return listEquals(clips(a), clips(b));
  }

  void paintWithIndividualClips(
    Canvas canvas,
    RenderBox shape,
    Offset effectTranslation,
    VoidCallback painter,
  ) {
    final owner = _owner;
    if (owner == null || !hasIndividualClips) {
      painter();
      return;
    }
    final clips = [
      for (final clip in _clipsAbove(shape, owner))
        if (!_entries.any((entry) => entry.source.node == clip.node)) clip,
    ].reversed.toList();
    final clipContext = _CanvasClipContext(canvas);

    void paint(int index) {
      if (index == clips.length) {
        painter();
        return;
      }
      final clip = clips[index];
      final (:behavior, :shape) = clipOf(clip.node, clip.child)!;
      final transform = Matrix4.translationValues(
        -effectTranslation.dx,
        -effectTranslation.dy,
        0,
      )..multiply(transformToNow(clip.node, owner));
      final inverse = invertPlane(transform);
      if (inverse == null) return;
      canvas
        ..save()
        ..transform(transform.storage);
      void descend() {
        canvas.transform(inverse.storage);
        paint(index + 1);
      }

      shape().clipAndPaint(clipContext, behavior, descend);
      canvas.restore();
    }

    paint(0);
  }

  void dispose() => _clearClips();

  void _clearClips() {
    for (final entry in _entries) {
      entry.dispose();
    }
    _entries.clear();
  }
}

// A render object that clips a shape, and its child the shape lies in.
typedef _ClipSource = ({RenderObject node, RenderObject child});

Iterable<_ClipSource> _clipsAbove(RenderBox shape, RenderBox owner) sync* {
  RenderObject child = shape;
  for (
    var node = shape.parent;
    node != null && node != owner;
    child = node, node = node.parent
  ) {
    if (clipOf(node, child) != null) yield (node: node, child: child);
  }
}

class _CanvasClipContext extends ClipContext {
  _CanvasClipContext(this.canvas);

  @override
  final Canvas canvas;
}

class _ClipEntry {
  _ClipEntry(this.source) {
    handle.layer = NativeClipLayer();
    forward.layer = TransformLayer(transform: Matrix4.identity());
    inverse.layer = TransformLayer(transform: Matrix4.identity());
  }

  final _ClipSource source;
  final handle = LayerHandle<NativeClipLayer>();
  final forward = LayerHandle<TransformLayer>();
  final inverse = LayerHandle<TransformLayer>();
  Matrix4? _transform;
  Offset? _offset;

  CustomClipper<Path>? _clipper;
  Size? _clipperSize;
  Path? _clipperPath;

  void _reclip() => _clipperPath = null;

  CustomClipper<Path>? get _clipperNow => switch (source.node) {
    RenderClipPath(:final clipper) ||
    RenderPhysicalShape(:final clipper) => clipper,
    _ => null,
  };

  // A path is a clip of its own each time a clipper gives it.
  ClipShape _shapeOf(NodeClip clip) {
    final clipper = _clipperNow;
    if (clipper == null) return clip.shape();
    if (!identical(clipper, _clipper)) {
      final old = _clipper;
      old?.removeListener(_reclip);
      clipper.addListener(_reclip);
      _clipper = clipper;
      if (old == null ||
          old.runtimeType != clipper.runtimeType ||
          clipper.shouldReclip(old)) {
        _clipperPath = null;
      }
    }
    final size = (source.node as RenderBox).size;
    if (_clipperPath == null || _clipperSize != size) {
      _clipperPath = clipper.getClip(size);
      _clipperSize = size;
    }
    return PathClip(_clipperPath!);
  }

  void sync(RenderBox owner, Offset offset) {
    final layer = handle.layer!;
    final node = source.node;
    final clip = node.attached ? clipOf(node, source.child) : null;
    layer.enabled = clip != null;
    if (clip == null) return;
    final shape = _shapeOf(clip);
    layer.clipBehavior = clip.behavior;
    final transform = transformToNow(node, owner);
    if (layer.shape == shape &&
        _offset == offset &&
        MatrixUtils.matrixEquals(_transform, transform)) {
      return;
    }
    _offset = offset;
    _transform = transform;
    final ownerTransform = Matrix4.translationValues(offset.dx, offset.dy, 0)
      ..multiply(transform);
    final toClip = invertPlane(ownerTransform);
    // A clip squashed flat leaves nothing of the glass under it to show.
    if (toClip == null) {
      forward.layer!.transform = Matrix4.identity();
      inverse.layer!.transform = Matrix4.identity();
      layer.shape = const RectClip(Rect.zero);
      return;
    }
    forward.layer!.transform = ownerTransform;
    inverse.layer!.transform = toClip;
    layer.shape = shape;
  }

  Rect? get ownerBounds {
    final transform = _transform;
    final shape = handle.layer!.shape;
    if (!handle.layer!.enabled ||
        transform == null ||
        shape == null ||
        !isRectilinearTransform(transform)) {
      return null;
    }
    return MatrixUtils.transformRect(transform, shape.bounds);
  }

  void push(
    PaintingContext context,
    PaintingContextCallback painter,
    Offset offset,
  ) {
    context.pushLayer(forward.layer!, (context, offset) {
      context.pushLayer(handle.layer!, (context, offset) {
        context.pushLayer(inverse.layer!, painter, offset);
      }, offset);
    }, offset);
  }

  void dispose() {
    _clipper?.removeListener(_reclip);
    _clipper = null;
    forward.layer = null;
    handle.layer = null;
    inverse.layer = null;
  }
}

@internal
class NativeClipLayer extends ContainerLayer {
  ClipShape? _shape;
  ClipShape? get shape => _shape;
  set shape(ClipShape value) {
    if (_shape == value) return;
    _shape = value;
    markNeedsAddToScene();
  }

  Clip _clipBehavior = Clip.hardEdge;
  Clip get clipBehavior => _clipBehavior;
  set clipBehavior(Clip value) {
    if (_clipBehavior == value) return;
    _clipBehavior = value;
    markNeedsAddToScene();
  }

  bool _enabled = false;
  bool get enabled => _enabled;
  set enabled(bool value) {
    if (_enabled == value) return;
    _enabled = value;
    markNeedsAddToScene();
  }

  /// The shape while the clip is on.
  ClipShape? get drawnShape => _enabled ? _shape : null;

  @override
  void addToScene(ui.SceneBuilder builder) {
    final shape = drawnShape;
    if (shape == null) {
      engineLayer = null;
      addChildrenToScene(builder);
      return;
    }
    engineLayer = shape.push(builder, _clipBehavior, oldLayer: engineLayer);
    addChildrenToScene(builder);
    builder.pop();
  }
}
