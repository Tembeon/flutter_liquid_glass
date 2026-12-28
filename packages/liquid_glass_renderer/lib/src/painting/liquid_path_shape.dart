part of 'package:liquid_glass_renderer/src/painting/liquid_shape.dart';

/// A shape whose outline is any path: a speech bubble with its tail, a star,
/// a logo.
///
/// ```dart
/// Path bubble(Size size) => Path()
///   ..addRRect(
///     RRect.fromLTRBR(
///       0,
///       0,
///       size.width,
///       size.height - 14,
///       const Radius.circular(22),
///     ),
///   )
///   ..moveTo(52, size.height - 24)
///   ..lineTo(20, size.height)
///   ..lineTo(24, size.height - 24)
///   ..close();
///
/// const message = LiquidGlass(
///   shape: LiquidPathShape(bubble),
///   child: SizedBox(width: 220, height: 90),
/// );
/// ```
///
/// Glass, shadow, touch glow, clip and hit test of the child all follow the
/// outline, in full and in fake glass. Its fill says what is inside, as where
/// a canvas fills it: contours that overlap make one body where they run the
/// same way around, as the tail and the box above do, and under
/// [PathFillType.evenOdd] an inner contour is a hole. A path that
/// encloses nothing draws no glass. Any border of Flutter's is a path too:
/// `(size) => const StarBorder().getOuterPath(Offset.zero & size)`.
///
/// It lerps into any other [LiquidShape] and from any
/// ([ShapeBorder.lerp]): the outlines are followed from one point to its
/// match on the other, and a contour the other lacks shrinks to a point.
///
/// ## Cost
///
/// Glass measures the outline once for each size it takes, on a grid of at
/// most about ten thousand nodes: a bubble of 300 by 200 takes about 2 ms in
/// a debug build, and holds 180 KB. Glass of one [pathOf] and one size shares
/// what was measured, so keep the function outside `build`: a top-level or
/// static function equals itself, and a closure made in `build` is measured
/// anew each time. Moving, turning or scaling the glass measures nothing. A
/// size that animates, or a morph, measures each frame: about 1 ms at 160 by
/// 90 in a debug build, 2 at 300 by 200 and 3 to 4 at 1000 by 700. Larger
/// glass, or several that change at once, change size by a scale
/// (`LiquidGlassShapeFrame.scaleX`), which measures nothing.
///
/// In a `LiquidGlassBlendGroup` it fuses with every other shape, a path or
/// not, as they fuse with each other. A blend above 20 measures more ground
/// around the outline, once.
///
/// ## Limits
///
/// * What the path has outside its box, such as a tail that hangs below a
///   message, is glass like the rest, but the child is hit inside its box
///   alone, as every box of Flutter's.
/// * Details finer than the grid, two logical pixels on glass up to 200 by
///   200 and wider on larger glass, are rounded off in the glass, not in the
///   clip.
final class LiquidPathShape extends LiquidShape {
  /// The shape whose outline in a box of some size [pathOf] gives.
  ///
  /// The glass ignores [side]; see [LiquidShape].
  const LiquidPathShape(
    Path Function(Size size) pathOf, {
    super.side = BorderSide.none,
  }) : _pathOf = pathOf,
       _morph = null;

  LiquidPathShape._morphed(LiquidShape from, LiquidShape to, double t)
    : _pathOf = null,
      _morph = _Morph(from, to, t),
      super(side: BorderSide.lerp(from.side, to.side, t));

  const LiquidPathShape._(this._pathOf, this._morph, {super.side});

  final Path Function(Size size)? _pathOf;
  final _Morph? _morph;

  /// The outline in a box of a given size whose top left lies at the origin,
  /// closed: an open contour is filled as if closed.
  ///
  /// Two shapes are equal when their functions are.
  Path Function(Size size) get pathOf => _pathOf ?? _morph!.pathOf;

  @override
  OutlinedBorder get _equivalentOutlinedBorder => this;

  /// The outline in [rect], as a path of the caller's own.
  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      bodyIn(rect.size).path.shift(rect.topLeft);

  /// The outline in [rect] less the part of [side] inside it.
  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect.deflate(math.max(0, side.strokeInset)));

  @override
  void paintInterior(
    Canvas canvas,
    Rect rect,
    Paint paint, {
    TextDirection? textDirection,
  }) => canvas.drawPath(getOuterPath(rect), paint);

  /// Strokes [side] along the outline.
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none) return;
    final path = getOuterPath(rect);
    void stroke(double width, Path clip) {
      if (width <= 0) return;
      canvas
        ..save()
        ..clipPath(clip)
        ..drawPath(path, side.toPaint()..strokeWidth = width * 2)
        ..restore();
    }

    if (side.width <= 0) {
      canvas.drawPath(path, side.toPaint());
      return;
    }
    stroke(side.strokeInset, path);
    if (side.strokeOutset > 0) {
      stroke(
        side.strokeOutset,
        Path.combine(
          PathOperation.difference,
          Path()..addRect(path.getBounds().inflate(side.strokeOutset + 1)),
          path,
        ),
      );
    }
  }

  @override
  LiquidPathShape copyWith({BorderSide? side}) =>
      LiquidPathShape._(_pathOf, _morph, side: side ?? this.side);

  /// The shape with its [side] scaled: its outline follows its box.
  @override
  LiquidPathShape scale(double t) => copyWith(side: side.scale(t));

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) =>
      a is LiquidShape ? _between(a, this, t) : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) =>
      b is LiquidShape ? _between(this, b, t) : super.lerpTo(b, t);

  static LiquidShape _between(LiquidShape a, LiquidShape b, double t) {
    if (t == 0 || a == b) return a;
    return t == 1 ? b : LiquidPathShape._morphed(_stopped(a), _stopped(b), t);
  }

  static LiquidShape _stopped(LiquidShape shape) => switch (shape) {
    LiquidPathShape(_morph: _Morph(:final stopped?), :final side) =>
      LiquidPathShape(stopped, side: side),
    _ => shape,
  };

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is LiquidPathShape &&
      other._pathOf == _pathOf &&
      other._morph == _morph;

  @override
  int get hashCode => Object.hash(side, _pathOf, _morph);

  @override
  String toString() => switch (_morph) {
    null => 'LiquidPathShape($_pathOf, side: $side)',
    _Morph(:final from, :final to, :final t) =>
      'LiquidPathShape($t from $from to $to, side: $side)',
  };
}

/// Measures the field of [path] on nodes [step] apart, [margin] of them around
/// it, or gives null where it encloses nothing.
@internal
typedef MeasureField = LiquidGlassField? Function(
  Path path, {
  required double step,
  required int margin,
});

/// The outline of a shape in a box of one size, and what glass measures of it.
@internal
final class PathShapeBody {
  /// The body of [path] in a box of [size], its field by [measure].
  PathShapeBody(
    this.size,
    this.path, {
    this._measure = measuredField,
    this._bounds,
  });

  /// The size of the box.
  final Size size;

  /// The outline: one path for the life of the body, which no one changes.
  final Path path;

  final MeasureField _measure;
  final Rect? _bounds;

  /// The rect around the outline ([outlineBounds]).
  late final Rect bounds = _bounds ?? outlineBounds(path);

  /// The outline measured, or null where it encloses nothing.
  LiquidGlassField? get field => fieldFusing(0);

  LiquidGlassField? _field;
  int _margin = 0;

  /// The outline measured far enough around it for glass that fuses at a blend
  /// of [blend] logical pixels, or null where it encloses nothing.
  ///
  /// It is measured once, and again only for a wider blend than any before;
  /// its nodes then lie where they did.
  LiquidGlassField? fieldFusing(double blend) {
    if (_margin > 0 && _field == null) return null;
    final step = math.max(stepIn(size), bounds.longestSide / _longestRow);
    final margin = _marginFor(blend, step);
    if (margin <= _margin) return _field;
    // A blend that grows from frame to frame measures every few nodes.
    final wide = _margin == 0 ? margin : math.max(margin, _margin + 4);
    _margin = wide;
    return _field = size.isEmpty
        ? null
        : _measure(path, step: step, margin: wide);
  }

  /// Whether the outline was asked for as a field, so measured.
  @visibleForTesting
  bool get debugMeasured => _margin > 0;

  // How many nodes lie around the outline for a fusion at [blend].
  //
  // Past the grid the geometry pass goes on from the nearest point of the
  // edge it knows (sdf.glsl, getPathSample), which is up to a third of a
  // pixel long 10 pixels out, 2 at 20 and 4 at 40, and counts by the share
  // the shape has in the union there. NEAR, measured on a bubble, a star, an
  // oval and a cut box of 100 by 100 that fuse with their like: the outline of
  // the two lies within 0.1 pixels of where a grid without end has it at a
  // blend of 20, with the three nodes a lone path has, and within 0.3 at 40
  // and at 80 with these. The nodes added are at most as many as the largest
  // body has, which a long thin one reaches; its far sides are straight.
  int _marginFor(double blend, double step) {
    final wanted = ((blend / 2 - 4) / step).ceil();
    if (wanted <= measuredFieldMargin) return measuredFieldMargin;
    final sides = (bounds.width + bounds.height) / step + 14;
    final most = (math.sqrt(sides * sides + 4 * _nodes) - sides) / 4;
    return math.min(wanted, measuredFieldMargin + most.floor());
  }

  static const double _nodes = 10000;

  // The most nodes an outline spans along an axis, which with its margin fit
  // the smallest texture every device takes.
  static const double _longestRow = 1900;

  /// How far apart the nodes of a body lie in a box of [size]: two logical
  /// pixels follow corners of a few pixels' radius. A big body takes a longer
  /// step, so it is measured in about as many nodes as one of 200 by 200, and
  /// a small one a shorter one.
  static double stepIn(Size size) => math.max(
    math.min(2, size.shortestSide / 10),
    math.sqrt(size.width * size.height / _nodes),
  );
}

/// What glass takes a [LiquidPathShape] by.
@internal
extension MeasuredPathShape on LiquidPathShape {
  // The bodies of each outline, the newest last. Glass that rests holds its
  // own size, glass that changes size a few of the latest.
  static Expando<List<PathShapeBody>> _bodies = Expando();
  static const int _kept = 4;

  /// Forgets every outline measured so far: a hot reload changes what a
  /// [LiquidPathShape.pathOf] draws, and not the function.
  static void debugForget() {
    _bodies = Expando();
    _MatchedOutlines._latest.clear();
  }

  /// The outline in a box of [size], the same one for equal sizes.
  PathShapeBody bodyIn(Size size) {
    final box = steadySize(size);
    final bodies = _bodies[_morph ?? _pathOf!] ??= [];
    for (final body in bodies) {
      if (body.size == box) return body;
    }
    // The function's path may be one its owner keeps or adds to.
    final body = PathShapeBody(box, Path.from(pathOf(box)));
    if (bodies.length >= _kept) bodies.removeAt(0);
    bodies.add(body);
    return body;
  }
}

// An outline part of the way from one shape's to another's.
@immutable
final class _Morph {
  _Morph(this.from, this.to, this.t);

  final LiquidShape from;
  final LiquidShape to;
  final double t;

  /// The outline as it was last drawn, for another morph to go on from where
  /// this one itself began in one that was stopped; null for one that did not,
  /// or was never drawn.
  ///
  /// Held whole, a morph turned to another shape in every frame, as under a
  /// finger, would hold and work out all those before it.
  late final Path Function(Size size)? stopped = _stoppedOutline();

  Path Function(Size size)? _stoppedOutline() {
    final began = switch (from) {
      LiquidPathShape(:final _morph) => _morph != null,
      _ => false,
    };
    final body = MeasuredPathShape._bodies[this]?.lastOrNull;
    if (!began || body == null || body.size.isEmpty) return null;
    final PathShapeBody(size: drawn, :path) = body;
    return (size) => size == drawn
        ? path
        : path.transform(
            Float64List(16)
              ..[0] = size.width / drawn.width
              ..[5] = size.height / drawn.height
              ..[10] = 1
              ..[15] = 1,
          );
  }

  Path pathOf(Size size) => _MatchedOutlines.of(from, to, size).at(t);

  @override
  bool operator ==(Object other) =>
      other is _Morph && other.from == from && other.to == to && other.t == t;

  @override
  int get hashCode => Object.hash(from, to, t);
}

// Two outlines in one box as polygons of matched points.
final class _MatchedOutlines {
  _MatchedOutlines._(this._from, this._to, this._size, this._contours);

  factory _MatchedOutlines._match(LiquidShape from, LiquidShape to, Size size) {
    final box = Offset.zero & size;
    final a = _Contour.all(from.getOuterPath(box));
    final b = _Contour.all(to.getOuterPath(box));
    final contours = <(Float64List, Float64List)>[];
    for (final hole in const [false, true]) {
      final here = a.where((contour) => contour.hole == hole).toList();
      final there = b.where((contour) => contour.hole == hole).toList();
      for (var i = 0; i < math.max(here.length, there.length); i++) {
        contours.add(
          i >= there.length
              ? here[i].toPoint()
              : i >= here.length
              ? there[i].fromPoint()
              : here[i].matched(there[i]),
        );
      }
    }
    return _MatchedOutlines._(from, to, size, contours);
  }

  factory _MatchedOutlines.of(LiquidShape from, LiquidShape to, Size size) {
    for (final match in _latest) {
      if (match._size == size && match._from == from && match._to == to) {
        return match;
      }
    }
    final match = _MatchedOutlines._match(from, to, size);
    if (_latest.length >= _kept) _latest.removeAt(0);
    _latest.add(match);
    return match;
  }

  final LiquidShape _from;
  final LiquidShape _to;
  final Size _size;

  // The points of each contour of one outline, x then y, beside their
  // matches of the other.
  final List<(Float64List, Float64List)> _contours;

  // A morph asks for the same two outlines frame after frame, and a few may
  // run at once.
  static final List<_MatchedOutlines> _latest = [];
  static const int _kept = 8;

  Path at(double t) {
    final path = Path();
    for (final (from, to) in _contours) {
      double mix(int i) => from[i] + (to[i] - from[i]) * t;
      path.moveTo(mix(0), mix(1));
      for (var i = 2; i < from.length; i += 2) {
        path.lineTo(mix(i), mix(i + 1));
      }
      path.close();
    }
    return path;
  }
}

// A closed contour as a polygon, wound the same way as every other outer one,
// a hole the other way.
final class _Contour {
  _Contour._(this._points, this._length, this.hole);

  factory _Contour._wound(List<Offset> polygon, {required bool hole}) {
    final points = <(double, double, double)>[];
    double measure(Iterable<Offset> along) {
      points.clear();
      var length = 0.0;
      Offset? last;
      for (final point in along) {
        if (last != null) length += (point - last).distance;
        points.add((point.dx, point.dy, length));
        last = point;
      }
      return length + (along.first - last!).distance;
    }

    var length = measure(polygon);
    if ((_areaOf(points) < 0) != hole) length = measure(polygon.reversed);
    return _Contour._(List.of(points), length, hole);
  }

  // x, y and how far along the contour, of [_length], each point lies.
  final List<(double, double, double)> _points;
  final double _length;
  final bool hole;

  double get _area => _areaOf(_points).abs();

  static double _areaOf(List<(double, double, double)> points) {
    var area = 0.0;
    for (var i = 0; i < points.length; i++) {
      final (x, y, _) = points[i];
      final (nx, ny, _) = points[(i + 1) % points.length];
      area += x * ny - nx * y;
    }
    return area / 2;
  }

  /// The contours of the body [path] fills, the largest first.
  static List<_Contour> all(Path path) {
    // Overlapping contours as the one outline around them.
    final simple = Path.combine(PathOperation.union, path, Path());
    final polygons = <List<Offset>>[];
    for (final metric in simple.computeMetrics()) {
      final count = math.max(8, metric.length.ceil());
      final points = [
        for (var i = 0; i < count; i++)
          metric.getTangentForOffset(metric.length * i / count)!.position,
      ];
      final corners = _straightened(points);
      if (corners.length > 2) polygons.add(corners);
    }
    final contours = <_Contour>[];
    for (final (i, polygon) in polygons.indexed) {
      var around = 0;
      for (final (j, other) in polygons.indexed) {
        if (i != j && _holds(other, polygon.first)) around++;
      }
      contours.add(_Contour._wound(polygon, hole: around.isOdd));
    }
    return contours..sort((a, b) => b._area.compareTo(a._area));
  }

  // Leaves out the points that lie on the line between those around them.
  static List<Offset> _straightened(List<Offset> points) {
    const straight = 0.02;
    final kept = <Offset>[points.first];
    var from = 0;
    for (var to = 2; to <= points.length; to++) {
      final a = points[from];
      final b = points[to % points.length];
      final line = b - a;
      final length = line.distance;
      var holds = length > 0;
      for (var i = from + 1; i < to && holds; i++) {
        final off = points[i] - a;
        holds =
            (off.dx * line.dy - off.dy * line.dx).abs() <= straight * length &&
            off.dx * line.dx + off.dy * line.dy <= length * length;
      }
      if (!holds) {
        kept.add(points[to - 1]);
        from = to - 1;
      }
    }
    return kept;
  }

  static bool _holds(List<Offset> polygon, Offset at) {
    var inside = false;
    for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      final a = polygon[i];
      final b = polygon[j];
      if ((a.dy > at.dy) != (b.dy > at.dy) &&
          at.dx < (b.dx - a.dx) * (at.dy - a.dy) / (b.dy - a.dy) + a.dx) {
        inside = !inside;
      }
    }
    return inside;
  }

  // The point [share] of the way along from the start.
  (double, double) _at(double share) {
    final along = (share - share.floorToDouble()) * _length;
    var low = 0;
    var high = _points.length;
    while (high - low > 1) {
      final middle = (low + high) >> 1;
      if (_points[middle].$3 <= along) {
        low = middle;
      } else {
        high = middle;
      }
    }
    final (x, y, from) = _points[low];
    final (nx, ny, _) = _points[high % _points.length];
    final to = high == _points.length ? _length : _points[high].$3;
    final part = to > from ? (along - from) / (to - from) : 0.0;
    return (x + (nx - x) * part, y + (ny - y) * part);
  }

  (Float64List, Float64List) toPoint() {
    final points = Float64List(_points.length * 2);
    var cx = 0.0;
    var cy = 0.0;
    for (final (i, (x, y, _)) in _points.indexed) {
      points[i * 2] = x;
      points[i * 2 + 1] = y;
      cx += x / _points.length;
      cy += y / _points.length;
    }
    final point = Float64List(points.length);
    for (var i = 0; i < point.length; i += 2) {
      point[i] = cx;
      point[i + 1] = cy;
    }
    return (points, point);
  }

  (Float64List, Float64List) fromPoint() {
    final (points, point) = toPoint();
    return (point, points);
  }

  // The points of both contours, each beside the point as far along the
  // other, whose start is where the two then lie nearest each other.
  (Float64List, Float64List) matched(_Contour other) {
    const tries = 64;
    final here = [for (var i = 0; i < tries; i++) _at(i / tries)];
    final there = [for (var i = 0; i < tries; i++) other._at(i / tries)];
    var turn = 0.0;
    var least = double.infinity;
    for (var start = 0; start < tries; start++) {
      var sum = 0.0;
      for (var i = 0; i < tries; i++) {
        final (x, y) = here[i];
        final (ox, oy) = there[(i + start) % tries];
        sum += (x - ox) * (x - ox) + (y - oy) * (y - oy);
      }
      if (sum < least) {
        least = sum;
        turn = start / tries;
      }
    }
    final shares = <double>[
      for (final (_, _, along) in _points) along / _length,
      for (final (_, _, along) in other._points)
        (along / other._length - turn) % 1.0,
    ]..sort();
    final from = <double>[];
    final to = <double>[];
    var last = -1.0;
    for (final share in shares) {
      if (share - last < 1e-9) continue;
      last = share;
      final (x, y) = _at(share);
      final (ox, oy) = other._at(share + turn);
      from
        ..add(x)
        ..add(y);
      to
        ..add(ox)
        ..add(oy);
    }
    return (Float64List.fromList(from), Float64List.fromList(to));
  }
}
