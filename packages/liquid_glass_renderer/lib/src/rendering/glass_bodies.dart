import 'dart:ui' show ClipOp;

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
  ///
  /// Their outlines lie [_grown] past their edges in the layer, those of a path
  /// shape and of a field on them.
  const GlassBodies(
    this._drawn, {
    required this._joins,
    this._field,
    this._grown = 0,
  }) : _casting = false;

  /// The bodies of the shapes [_drawn] with their [_joins] as they cast a
  /// shadow that is [_grown] past them: no ground casts it twice, and a shape
  /// that is cut casts it whole, as the clips that cut the shape cut its
  /// shadow.
  const GlassBodies.casting(
    this._drawn, {
    required this._joins,
    this._grown = 0,
  }) : _field = null,
       _casting = true;

  final List<FrameShape> _drawn;
  final List<GlassJoin> _joins;
  final LiquidGlassField? _field;
  final double _grown;
  final bool _casting;

  /// The outline of the shapes at [places], with what they form where they
  /// join.
  Path outlineOf(List<int> places) {
    if (_field case final field?) return field.edge;
    var outline = Path();
    final combined = <Path>[];
    for (final body in apart(places)) {
      final joins = _joinsOf(body);
      final ownPath = body.any(_hasOwnPath);
      if (joins.isEmpty && ownPath) {
        combined.add(_shapeOutline(body.single));
        continue;
      }
      // Where others draw a part of a join, no shape reaches into it, and it
      // not into them.
      if (ownPath || joins.any((join) => _sharesWithOthers(join, body))) {
        combined.add(_pieced(body, joins));
        continue;
      }
      _addWhole(outline, body, joins);
    }
    // A path's own fill says what it holds, and may leave holes.
    for (final path in combined) {
      outline = Path.combine(PathOperation.union, outline, path);
    }
    return outline;
  }

  /// Fills what [outlineOf] of [places] covers with [paint].
  ///
  /// Where others draw a part of a join, the other shapes of the body still
  /// fill their own outlines and not the traced ones [outlineOf] is pieced of,
  /// so that nothing moves at their edges as others come into the body.
  void fill(Canvas canvas, List<int> places, Paint paint) {
    if (_field case final field?) return canvas.drawPath(field.edge, paint);
    for (final body in apart(places)) {
      final joins = _joinsOf(body);
      final shared = [
        for (final join in joins)
          if (_sharesWithOthers(join, body)) join,
      ];
      if (shared.isEmpty || body.any(_hasOwnPath)) {
        canvas.drawPath(outlineOf(body), paint);
        continue;
      }
      canvas.save();
      for (final join in shared) {
        canvas.clipRect(join.rect, clipOp: ClipOp.difference);
      }
      final outline = Path();
      _addWhole(outline, body, [
        for (final join in joins)
          if (!shared.contains(join)) join,
      ]);
      canvas
        ..drawPath(outline, paint)
        ..restore();
      for (final join in shared) {
        canvas
          ..save()
          ..clipRect(join.rect)
          ..drawPath(_joinOutline(join, body), paint)
          ..restore();
      }
    }
  }

  /// Fills what [outlineOf] of [places] covers, each shape with what [colorOf]
  /// says of its place, and mixed where shapes of several looks join.
  void fillEach(
    Canvas canvas,
    List<int> places,
    Color Function(int place) colorOf,
  ) {
    if (_field case final field?) {
      return canvas.drawPath(
        field.edge,
        Paint()..color = colorOf(places.first),
      );
    }
    for (final body in apart(places)) {
      final colors = {for (final place in body) colorOf(place)};
      if (colors.length == 1) {
        fill(canvas, body, Paint()..color = colors.single);
        continue;
      }
      final joins = _joinsOf(body);
      canvas.save();
      for (final join in joins) {
        canvas.clipRect(join.rect, clipOp: ClipOp.difference);
      }
      for (final place in body) {
        canvas.drawPath(
          _shapeOutline(place),
          Paint()..color = colorOf(place),
        );
      }
      canvas.restore();
      for (final join in joins) {
        canvas
          ..save()
          ..clipRect(join.rect);
        _clipToCuts(canvas, join.members);
        canvas.clipPath(join.field.edge);
        join.paintColors(canvas, [
          for (final look in join.looks) colorOf(look.members.first),
        ]);
        canvas.restore();
      }
    }
  }

  void _clipToCuts(Canvas canvas, List<int> places) {
    for (final place in places) {
      if (_drawn[place].cut case final cut?) canvas.clipRRect(cut);
    }
  }

  /// Strokes the edge of what [outlineOf] of [places] covers with [paint]:
  /// around each body once, where its shapes join too, and not along what a
  /// clip cuts off.
  void stroke(Canvas canvas, List<int> places, Paint paint) {
    if (_field case final field?) return canvas.drawPath(field.edge, paint);
    for (final body in apart(places)) {
      final joins = _joinsOf(body);
      canvas.save();
      for (final join in joins) {
        canvas.clipRect(join.rect, clipOp: ClipOp.difference);
      }
      for (final place in body) {
        canvas.save();
        _clipToCuts(canvas, [place]);
        canvas
          ..drawPath(_wholeOutline(place), paint)
          ..restore();
      }
      canvas.restore();
      for (final join in joins) {
        canvas
          ..save()
          ..clipRect(join.rect);
        _clipToCuts(canvas, join.members);
        canvas
          ..drawPath(_joinOutline(join, body), paint)
          ..restore();
      }
    }
  }

  List<GlassJoin> _joinsOf(List<int> body) => [
    for (final join in _joins)
      if (join.members.any(body.contains)) join,
  ];

  bool _hasOwnPath(int place) {
    final drawn = _drawn[place];
    return drawn.body != null || _cuts(drawn);
  }

  static bool _sharesWithOthers(GlassJoin join, List<int> body) =>
      !join.members.every(body.contains);

  void _addWhole(Path outline, List<int> body, List<GlassJoin> joins) {
    for (final place in body) {
      outline.addPath(_shapeOutline(place), Offset.zero);
    }
    for (final join in joins) {
      outline.addPath(_joinOutline(join, body), Offset.zero);
    }
  }

  bool _cuts(FrameShape drawn) => !_casting && drawn.isCut;

  Path _shapeOutline(int place) {
    final drawn = _drawn[place];
    final outline = _wholeOutline(place);
    return _cuts(drawn) ? drawn.cutTo(outline) : outline;
  }

  // The outline of the shape at [place], whatever cuts it.
  Path _wholeOutline(int place) {
    final drawn = _drawn[place];
    var box = Offset.zero & drawn.shape.renderObject.paintSize;
    if (_grown != 0) box = box.inflate(_grown / drawn.scale);
    return switch (drawn.body) {
      final body? => body.path.transform(drawn.toLayer.storage),
      null =>
        drawn.shape.shape
            .getOuterPath(box)
            .transform(_unmirrored(drawn).storage),
    };
  }

  // What the shapes of [body] draw of [join].
  Path _joinOutline(GlassJoin join, List<int> body) => join.outlineOf(
    join.looks.where((look) => body.contains(look.members.first)),
    grown: _grown,
    apart: _casting,
  );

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

  /// [places] apart by the bodies they form.
  List<List<int>> apart(List<int> places) =>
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
