import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_field.dart';
import 'package:liquid_glass_renderer/src/rendering/frame_shapes.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_joins.dart';
import 'package:meta/meta.dart';

/// The bodies that the drawn shapes of a layer form: one of them all where the
/// layer has a field, and else, for glass that draws each shape by itself,
/// those they form where they join ([GlassJoin]). It names a shape by its place
/// in [FrameShapes.drawn].
@internal
final class GlassBodies {
  /// The bodies of the shapes [_drawn] with their [_joins], or of [_field].
  const GlassBodies(this._drawn, {required this._joins, this._field});

  final List<FrameShape> _drawn;
  final List<GlassJoin> _joins;
  final LiquidGlassField? _field;

  /// The outline of the shapes at [places], with what they form where they
  /// join.
  Path outlineOf(List<int> places) {
    if (_field case final field?) return field.edge;
    var outline = Path();
    final combined = <Path>[];
    for (final body in _bodiesOf(places)) {
      final joins = [
        for (final join in _joins)
          if (join.members.any(body.contains)) join,
      ];
      final ownPath = body.any((place) {
        final drawn = _drawn[place];
        return drawn.body != null || drawn.isCut;
      });
      if (joins.isEmpty && ownPath) {
        combined.add(_shapeOutline(body.single));
        continue;
      }
      // Where others draw a part of a join, no shape reaches into it.
      if (ownPath || joins.any((join) => !_drawsAllOf(join, body))) {
        combined.add(_pieced(body, joins));
        continue;
      }
      for (final place in body) {
        outline.addPath(_shapeOutline(place), Offset.zero);
      }
      for (final join in joins) {
        outline.addPath(join.field.edge, Offset.zero);
      }
    }
    // A path's own fill says what it holds, and may leave holes.
    for (final path in combined) {
      outline = Path.combine(PathOperation.union, outline, path);
    }
    return outline;
  }

  Path _shapeOutline(int place) {
    final drawn = _drawn[place];
    if (drawn.body case final body?) {
      return drawn.cutTo(body.path.transform(drawn.toLayer.storage));
    }
    return drawn.cutTo(
      drawn.shape.shape
          .getOuterPath(Offset.zero & drawn.shape.renderObject.paintSize)
          .transform(_unmirrored(drawn).storage),
    );
  }

  bool _drawsAllOf(GlassJoin join, List<int> body) =>
      join.looks.every((look) => body.contains(look.members.first));

  // What the shapes of [body] draw of [join].
  Path _joinOutline(GlassJoin join, List<int> body) {
    if (_drawsAllOf(join, body)) return join.field.edge;
    final outline = Path();
    for (final look in join.looks) {
      if (body.contains(look.members.first)) {
        outline.addPath(look.cell, Offset.zero);
      }
    }
    return outline;
  }

  // The outline of the shapes of [body] and of [joins], theirs, in pieces that
  // share no ground: each join's inside its rect, and the shapes' outside it.
  // Around its rect a join runs within a hair of its shapes, and what
  // Path.combine makes of two such outlines can be anything.
  Path _pieced(List<int> body, List<GlassJoin> joins) {
    final outline = Path()..fillType = PathFillType.evenOdd;
    for (final place in body) {
      var piece = _shapeOutline(place);
      for (final join in joins) {
        if (!join.members.contains(place)) continue;
        piece = Path.combine(
          PathOperation.difference,
          piece,
          Path()..addRect(join.rect),
        );
      }
      outline.addPath(piece, Offset.zero);
    }
    for (final join in joins) {
      outline.addPath(
        Path.combine(
          PathOperation.intersect,
          _joinOutline(join, body),
          Path()..addRect(join.rect),
        ),
        Offset.zero,
      );
    }
    return outline;
  }

  /// What [outlineOf] of [places] covers.
  Rect boundsOf(List<int> places) =>
      _field?.edge.getBounds() ?? _boundsOfShapes(places)!;

  /// What the boxes of all the shapes cover, with their joins: null for no
  /// shapes.
  Rect? get bounds =>
      _boundsOfShapes(List.generate(_drawn.length, (place) => place));

  Rect? _boundsOfShapes(List<int> places) {
    Rect? bounds;
    void include(Rect rect) => bounds = bounds?.expandToInclude(rect) ?? rect;
    for (final place in places) {
      include(_drawn[place].boundsInLayer);
    }
    for (final join in _joins) {
      if (join.members.any(places.contains)) {
        include(join.field.edge.getBounds());
      }
    }
    return bounds;
  }

  // [places] apart by the bodies they form.
  List<List<int>> _bodiesOf(List<int> places) =>
      _apart(places, [for (final join in _joins) join.members]);

  /// [places] apart by the bodies they form in one look, whose shapes show
  /// their backdrop through one filter.
  List<List<int>> ofOneLook(List<int> places) => _apart(places, [
    for (final join in _joins)
      for (final look in join.looks) look.members,
  ]);

  static List<List<int>> _apart(List<int> places, List<List<int>> united) {
    final bodies = [
      for (final place in places) [place],
    ];
    for (final members in united) {
      final meeting = [
        for (final body in bodies)
          if (body.any(members.contains)) body,
      ];
      if (meeting.length < 2) continue;
      bodies
        ..removeWhere(meeting.contains)
        ..add([for (final body in meeting) ...body]..sort());
    }
    return bodies;
  }

  // [drawn]'s transform into the layer without a mirroring, which every
  // shape takes across into itself: outlines that wind against each other
  // cut a hole in their union where they overlap.
  static Matrix4 _unmirrored(FrameShape drawn) {
    if (drawn.basis.determinant > 0) return drawn.toLayer;
    final width = drawn.shape.renderObject.paintSize.width;
    return drawn.toLayer.clone()
      ..translateByDouble(width, 0, 0, 1)
      ..scaleByDouble(-1, 1, 1, 1);
  }
}
