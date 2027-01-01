part of 'continuity.dart';

class _State(
  final Matrix4 transform,
  final Rect clip,
  final double alpha,
  final double blur, {

  /// Where a clip with no antialiased edge cuts a picture that others draw the
  /// rest of, and the clip around that.
  final ({Rect at, Rect clip})? cut,
});

/// What a repaint boundary drew as it was last painted, to draw again while its
/// layer still holds that: the frame shows it, whatever the boundary would draw
/// by now.
class _Kept({
  /// The layers the boundary's own holds where that was marked once the frame
  /// was over: no other boundary under it is in the frame, whatever it would
  /// draw by now. Null where it is as it was painted.
  final List<Layer>? _shown,
}) {
  final List<VoidCallback> draws = [];

  /// The boundaries under it, which are painted by themselves.
  final List<RenderObject> parts = [];
  List<Layer> _held = const [];

  static bool _isBoundary(Layer layer) {
    if (layer.debugCreator case DebugCreator(:final element)
        when element.mounted) {
      final box = element.renderObject;
      return box != null &&
          box.isRepaintBoundary &&
          identical(box.debugLayer, layer);
    }
    return false;
  }

  // The pictures [layer] holds, which each paint makes anew, and the layers of
  // the boundaries under it.
  static List<Layer> _heldBy(ContainerLayer layer) {
    final found = <Layer>[];
    void visit(ContainerLayer layer) {
      for (var at = layer.firstChild; at != null; at = at.nextSibling) {
        if (at is PictureLayer || _isBoundary(at)) {
          found.add(at);
        } else if (at is ContainerLayer) {
          visit(at);
        }
      }
    }

    visit(layer);
    return found;
  }

  /// Keeps it for as long as [boundary]'s layer holds what it does. One that
  /// drew another part than the frame did, by what has changed since, is not
  /// what the layer shows.
  void keep(RenderObject boundary) {
    final held = _heldBy(boundary.debugLayer!);
    if (held.any((layer) => layer is PictureLayer) &&
        setEquals(
          {
            for (final layer in held)
              if (layer is! PictureLayer) layer,
          },
          {for (final part in parts) part.debugLayer},
        )) {
      _held = held;
    }
  }

  /// Whether the frame shows [part], a boundary under this one.
  bool shows(RenderObject part) => _shown?.contains(part.debugLayer) ?? true;

  /// Whether the layer of [boundary] still shows it: one that waits to be
  /// painted too, if it was marked once the frame was over ([_isLate]).
  bool isIn(RenderObject boundary) =>
      _held.isNotEmpty &&
      (!boundary.debugNeedsPaint || _isLate(boundary)) &&
      listEquals(_heldBy(boundary.debugLayer!), _held);

  /// Whether [boundary] was painted in a frame and marked again once that was
  /// over, as by a source that a presentation hides, and holds no other: what
  /// it drew before may show in that frame though it draws no more.
  bool mayShowIn(RenderObject boundary) =>
      _held.isNotEmpty && parts.isEmpty && _isLate(boundary);

  // One that waits to be painted after the frame was marked late, or lies under
  // something no frame draws: then its layer is out of the scene.
  static bool _isLate(RenderObject boundary) =>
      boundary.debugNeedsPaint && boundary.debugLayer!.attached;
}

/// Paints a tree, frame by frame, into a list of what it draws.
class _Draws() extends ClipContext implements PaintingContext {
  Size window = Size.zero;
  List<_Item> _items = [];
  final List<RenderObject> _owners = [];
  final List<double> _scrolls = [0];
  final List<Object?> _scrollers = [null];
  final List<RenderObject> _zooms = [];
  final List<RenderObject> _bars = [];
  final List<RenderObject> _barItems = [];

  static final _zoomTypes = <Type, bool>{};
  static final _barTypes = <Type, bool>{};
  static final _barItemTypes = <Type, bool>{};

  // Whether [object] draws a page or a sheet that zooms out of its source, all
  // of it.
  static bool _isZoom(RenderObject object) =>
      _zoomTypes[object.runtimeType] ??= const {
        '_RenderZoom',
        '_RenderShown',
      }.contains('${object.runtimeType}');

  // Whether [object] draws the items of a bar.
  static bool _isBar(RenderObject object) => _barTypes[object.runtimeType] ??=
      '${object.runtimeType}' == '_RenderBarItems';

  // Whether [object] draws what an item of a bar shows, of whichever page.
  static bool _isBarItem(RenderObject object) =>
      _barItemTypes[object.runtimeType] ??=
          '${object.runtimeType}' == '_RenderContentBox';

  /// How far each viewport scrolled in the last frame, in points.
  Map<Object, double> scrolled = {};
  late final _canvas = _DrawCanvas(this);
  late _State _now;

  static final _seen = Expando<(double, Size)>();

  final _kept = Expando<_Kept>();

  // The boundary that is being painted, or null while what one drew is drawn
  // again.
  _Kept? _keeping;

  void _do(VoidCallback draw) {
    _keeping?.draws.add(draw);
    draw();
  }

  /// What [root] draws in a [window], the bottom of which lies under a
  /// [keyboard] of that height.
  ///
  /// Flat bodies that run together are read one by one: what they form comes
  /// and goes with them, and jumps as little as they do.
  List<_Item> frame(
    RenderObject? root, {
    required Size window,
    required double keyboard,
  }) {
    this.window = window;
    _items = [];
    _drawnBy.clear();
    scrolled = {};
    _now = _State(
      Matrix4.identity(),
      Offset.zero & Size(window.width, math.max(0, window.height - keyboard)),
      1,
      0,
    );
    if (root != null) {
      debugPaintFlatGlassApart = true;
      try {
        paintChild(root, Offset.zero);
      } finally {
        debugPaintFlatGlassApart = false;
      }
    }
    _items.removeWhere((item) => item.lifted);
    // What a solid draw lies over does not show.
    for (var i = 0; i < _items.length; i++) {
      final over = _items[i]..order = i;
      if (!over.veils || over.shown.isEmpty) continue;
      for (var j = 0; j < i; j++) {
        final under = _items[j];
        if (under.covered) continue;
        final shown = under.shown;
        if (over.shown.left <= shown.left + 0.5 &&
            over.shown.top <= shown.top + 0.5 &&
            over.shown.right >= shown.right - 0.5 &&
            over.shown.bottom >= shown.bottom - 0.5) {
          if (over.solid) under.covered = true;
          under.through *= 1 - over.alpha;
        }
      }
    }
    return _items;
  }

  final List<(_State, int)> _outside = [];

  void _within(_State Function() state, VoidCallback paint) {
    _do(() {
      _outside.add((_now, _canvas._stack.length));
      _now = state();
    });
    paint();
    _do(() {
      final (now, stack) = _outside.removeLast();
      _canvas._stack.length = stack;
      _now = now;
    });
  }

  Matrix4 _moved(Matrix4 by) => _now.transform.multiplied(by);

  static double _blurOf(ui.ImageFilter? filter) {
    final match = RegExp(r'blur\(([0-9.]+)').firstMatch('$filter');
    return match == null ? 0 : double.parse(match.group(1)!);
  }

  // The state [layer] draws its children in.
  _State _under(Layer layer) {
    final by = Matrix4.identity();
    var (clip, alpha, blur) = (_now.clip, _now.alpha, _now.blur);
    switch (layer) {
      case MotionTransitionLayer():
        by.multiply(layer.total);
        alpha *= (layer.alpha ?? 255) / 255;
        blur += layer.blur;
        if (layer.clip case final rounded?) {
          clip = clip.intersect(
            MatrixUtils.transformRect(_moved(by), rounded.outerRect),
          );
        }
      case OpacityLayer():
        by.translateByDouble(layer.offset.dx, layer.offset.dy, 0, 1);
        alpha *= (layer.alpha ?? 255) / 255;
      case ImageFilterLayer():
        by.translateByDouble(layer.offset.dx, layer.offset.dy, 0, 1);
        blur += _blurOf(layer.imageFilter);
      case TransformLayer():
        by
          ..translateByDouble(layer.offset.dx, layer.offset.dy, 0, 1)
          ..multiply(layer.transform ?? Matrix4.identity());
      case LeaderLayer():
        by.translateByDouble(layer.offset.dx, layer.offset.dy, 0, 1);
      case FollowerLayer(:final unlinkedOffset):
        // Without the layer it follows it shows nothing, or all in a place of
        // its own (`FollowerLayer.addToScene`).
        if (layer.link.leader == null && !(layer.showWhenUnlinked ?? true)) {
          alpha = 0;
        }
        by.multiply(
          layer.getLastTransform() ??
              Matrix4.translationValues(
                unlinkedOffset?.dx ?? 0,
                unlinkedOffset?.dy ?? 0,
                0,
              ),
        );
      case OffsetLayer():
        by.translateByDouble(layer.offset.dx, layer.offset.dy, 0, 1);
    }
    return _State(_moved(by), clip, alpha, blur);
  }

  // Where the draws of each boundary lie among those of the frame.
  final _drawnBy = <RenderObject, (int, int)>{};

  // Paints [boundary] in the layer it has, or draws again what that holds. One
  // painted twice in a frame has one layer, which goes where it was last: a
  // host lifts a child so above those it painted it among.
  void _paintBoundary(RenderObject boundary) {
    final layer = boundary.debugLayer!;
    final keeping = _keeping;
    _keeping = null;
    if (_drawnBy[boundary] case (final from, final to)) {
      for (final item in _items.getRange(from, to)) {
        item.lifted = true;
      }
    }
    final from = _items.length;
    _enter(boundary);
    _within(() => _under(layer), () {
      if (_kept[boundary] case final kept? when kept.isIn(boundary)) {
        // What a layer hides altogether need not be painted either.
        if (_now.alpha == 0) return;
        for (final draw in kept.draws) {
          draw();
        }
        return;
      }
      final before = _kept[boundary];
      final kept = _keeping = _kept[boundary] = _Kept(
        shown: _Kept._isLate(boundary)
            ? _Kept._heldBy(boundary.debugLayer!)
            : null,
      );
      // ignore: invalid_use_of_protected_member, as a repaint boundary paints
      boundary.paint(this, Offset.zero);
      _keeping = null;
      kept.keep(boundary);
      if (before != null && before.mayShowIn(boundary)) {
        final now = _items.length;
        final drawing = {
          for (final item in _items.getRange(from, now)) item.owner,
        };
        for (final draw in before.draws) {
          draw();
        }
        final gone = [
          for (final item in _items.getRange(now, _items.length))
            if (!drawing.contains(item.owner)) item,
        ];
        _items.replaceRange(now, _items.length, gone);
      }
    });
    _leave(boundary);
    _drawnBy[boundary] = (from, _items.length);
    _keeping = keeping;
  }

  void _enter(RenderObject child) {
    _owners.add(child);
    if (_isZoom(child)) _zooms.add(child);
    if (_isBar(child)) _bars.add(child);
    if (_isBarItem(child)) _barItems.add(child);
    if (child is! RenderViewportBase) return;
    final (pixels, room) = (child.offset.pixels, child.size);
    final (lastPixels, lastRoom) = _seen[child] ?? (pixels, room);
    _scrolls.add(
      (pixels - lastPixels).abs() +
          (room.height - lastRoom.height).abs() +
          (room.width - lastRoom.width).abs(),
    );
    _seen[child] = (pixels, room);
    _scrollers.add(child);
    scrolled[child] = (pixels - lastPixels).abs();
  }

  void _leave(RenderObject child) {
    if (child is RenderViewportBase) {
      _scrolls.removeLast();
      _scrollers.removeLast();
    }
    if (_isZoom(child)) _zooms.removeLast();
    if (_isBar(child)) _bars.removeLast();
    if (_isBarItem(child)) _barItems.removeLast();
    _owners.removeLast();
  }

  @override
  void paintChild(RenderObject child, Offset offset) {
    if (child.isRepaintBoundary && !(_keeping?.shows(child) ?? true)) return;
    if (child.isRepaintBoundary && child.debugLayer != null) {
      _keeping?.parts.add(child);
      _do(() => _paintBoundary(child));
      return;
    }
    _do(() => _enter(child));
    final (now, stack) = (_now, _canvas._stack.length);
    child.paint(this, offset);
    assert(
      identical(_now, now) && _canvas._stack.length == stack,
      '$child restores the canvas it saved.',
    );
    _do(() => _leave(child));
  }

  void add(
    String kind,
    Rect bounds, {
    Paint? paint,
    double radius = 0,
    String? text,
    bool solid = false,
    Rect? held,
    Object? picture,
    bool inPieces = false,
  }) {
    // A painter may go on with the paint it hands in.
    final look = paint == null ? null : Paint.from(paint);
    _do(
      () => _add(
        kind,
        bounds,
        paint: look,
        radius: radius,
        text: text,
        solid: solid,
        held: held,
        picture: picture,
        inPieces: inPieces,
      ),
    );
  }

  void _add(
    String kind,
    Rect bounds, {
    required Paint? paint,
    required double radius,
    required String? text,
    required bool solid,
    required Rect? held,
    required Object? picture,
    required bool inPieces,
  }) {
    // What a shader blends into the draws under it, a glint on glass or one
    // pass of a bent picture, is a part of how those look.
    if (paint case Paint(shader: _?, :final blendMode)
        when blendMode != BlendMode.srcOver) {
      return;
    }
    final transform = _now.transform;
    final cut = inPieces ? _now.cut : null;
    final clip = cut?.clip ?? _now.clip;
    final whole = MatrixUtils.transformRect(transform, bounds);
    final at = cut == null ? whole : whole.intersect(cut.at);
    final shown = at.intersect(clip);
    final plain = paint == null || paint.shader != null;
    final color = plain ? null : _shownOf(paint);
    final alpha = _now.alpha * (color?.a ?? 1);
    final scale = MatrixUtils.transformRect(
      transform,
      const Rect.fromLTWH(0, 0, 1, 1),
    ).width;
    final place = held == null
        ? at
        : MatrixUtils.transformRect(transform, held);
    _Item.see(_owners.last);
    _items.add(
      _Item(
        owner: _owners.last,
        kind: kind,
        text: text,
        bounds: at,
        shown: shown,
        clip: clip,
        alpha: alpha,
        scrolls: _scrolls.last,
        scroller: _scrollers.last,
        zooms: _zooms.isEmpty ? const [] : [..._zooms],
        bar: _bars.lastOrNull,
        barItem: _barItems.lastOrNull,
        picture: picture,
        solid: solid && alpha > 0.99 && _now.blur == 0,
        veils: solid && _now.blur == 0,
        shaded: paint?.shader is ui.FragmentShader,
        values: [
          place.left,
          place.top,
          place.right,
          place.bottom,
          math.max(0, math.min(shown.width, shown.height)),
          alpha,
          _now.blur,
          math.min(radius * scale, math.min(at.width, at.height) / 2),
          color?.r ?? 0,
          color?.g ?? 0,
          color?.b ?? 0,
        ],
      ),
    );
  }

  // The color [paint] shows and how much of it: a light that adds to what is
  // under it, as the wash of a touch on fake glass, shows as much as it is
  // bright.
  static Color _shownOf(Paint paint) {
    final color = paint.color;
    if (paint.blendMode != BlendMode.plus) return color;
    final bright = math.max(color.r, math.max(color.g, color.b));
    if (bright == 0) return const Color(0x00FFFFFF);
    return Color.from(
      alpha: color.a * bright,
      red: color.r / bright,
      green: color.g / bright,
      blue: color.b / bright,
    );
  }

  String? get _text => switch (_owners.last) {
    RenderParagraph(:final text) => text.toPlainText(),
    RenderEditable(:final text) => text?.toPlainText(),
    _ => null,
  };

  @override
  Canvas get canvas => _canvas;

  @override
  Rect get estimatedBounds => Rect.largest;

  @override
  VoidCallback addCompositionCallback(CompositionCallback callback) => () {};

  @override
  dynamic noSuchMethod(Invocation invocation) => null;

  @override
  void appendLayer(Layer layer) {}

  @override
  void addLayer(Layer layer) {
    if (layer case LiquidGlassGroundLayer(:final rect, :final color)) {
      add('fill', rect, paint: Paint()..color = color, solid: true);
    } else if (layer is OffsetLayer) {
      // The last layer of what has left the tree, as of a row that flies into a
      // tab: a picture of what it showed.
      add('image', _owners.last.paintBounds, picture: layer);
    }
  }

  @override
  void setIsComplexHint() {}

  @override
  void setWillChangeHint() {}

  @override
  void stopRecordingIfNeeded() {}

  @override
  void pushLayer(
    ContainerLayer childLayer,
    PaintingContextCallback painter,
    Offset offset, {
    Rect? childPaintBounds,
  }) => _within(() => _under(childLayer), () => painter(this, offset));

  @override
  PaintingContext createChildContext(ContainerLayer childLayer, Rect bounds) =>
      this;

  T? _clipped<T>(Rect rect, VoidCallback paint, T? layer) {
    _within(() {
      final at = MatrixUtils.transformRect(_now.transform, rect);
      return _State(
        _now.transform,
        _now.clip.intersect(at),
        _now.alpha,
        _now.blur,
      );
    }, paint);
    return layer;
  }

  @override
  ClipRectLayer? pushClipRect(
    bool needsCompositing,
    Offset offset,
    Rect clipRect,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.hardEdge,
    ClipRectLayer? oldLayer,
  }) => clipBehavior == Clip.none
      ? _unclipped(offset, painter, oldLayer)
      : _clipped(
          clipRect.shift(offset),
          () => painter(this, offset),
          oldLayer,
        );

  T? _unclipped<T>(Offset offset, PaintingContextCallback painter, T? layer) {
    painter(this, offset);
    return layer;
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
  }) => _clipped(
    clipRRect.outerRect.shift(offset),
    () => painter(this, offset),
    oldLayer,
  );

  @override
  ClipRSuperellipseLayer? pushClipRSuperellipse(
    bool needsCompositing,
    Offset offset,
    Rect bounds,
    RSuperellipse clipRSuperellipse,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.antiAlias,
    ClipRSuperellipseLayer? oldLayer,
  }) => _clipped(
    clipRSuperellipse.outerRect.shift(offset),
    () => painter(this, offset),
    oldLayer,
  );

  @override
  ClipPathLayer? pushClipPath(
    bool needsCompositing,
    Offset offset,
    Rect bounds,
    Path clipPath,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.antiAlias,
    ClipPathLayer? oldLayer,
  }) => _clipped(
    _around(clipPath).shift(offset),
    () => painter(this, offset),
    oldLayer,
  );

  @override
  ColorFilterLayer pushColorFilter(
    Offset offset,
    ColorFilter colorFilter,
    PaintingContextCallback painter, {
    ColorFilterLayer? oldLayer,
  }) {
    painter(this, offset);
    return oldLayer ?? ColorFilterLayer();
  }

  @override
  TransformLayer? pushTransform(
    bool needsCompositing,
    Offset offset,
    Matrix4 transform,
    PaintingContextCallback painter, {
    TransformLayer? oldLayer,
  }) {
    final by = Matrix4.translationValues(offset.dx, offset.dy, 0)
      ..multiply(transform)
      ..translateByDouble(-offset.dx, -offset.dy, 0, 1);
    _within(
      () => _State(_moved(by), _now.clip, _now.alpha, _now.blur),
      () => painter(this, offset),
    );
    return oldLayer;
  }

  @override
  OpacityLayer pushOpacity(
    Offset offset,
    int alpha,
    PaintingContextCallback painter, {
    OpacityLayer? oldLayer,
  }) {
    // The layer's own offset carries the painter, as in the real context.
    _within(
      () => _State(
        _moved(Matrix4.translationValues(offset.dx, offset.dy, 0)),
        _now.clip,
        _now.alpha * alpha / 255,
        _now.blur,
      ),
      () => painter(this, Offset.zero),
    );
    return oldLayer ?? OpacityLayer();
  }
}

class _DrawCanvas(final _Draws _draws) implements Canvas {
  final List<_State> _stack = [];

  _State get _now => _draws._now;
  set _now(_State state) => _draws._now = state;

  @override
  int getSaveCount() => _stack.length + 1;

  @override
  void save() => _draws._do(() => _stack.add(_now));

  @override
  void saveLayer(Rect? bounds, Paint paint) {
    final (alpha, blur) = (paint.color.a, _Draws._blurOf(paint.imageFilter));
    _draws._do(() {
      _stack.add(_now);
      _now = _State(
        _now.transform,
        _now.clip,
        _now.alpha * alpha,
        _now.blur + blur,
      );
    });
  }

  @override
  void restore() => _draws._do(() => _now = _stack.removeLast());

  @override
  void restoreToCount(int count) {
    while (_stack.length >= count && _stack.isNotEmpty) {
      restore();
    }
  }

  void _by(Matrix4 by) => _draws._do(
    () => _now = _State(_draws._moved(by), _now.clip, _now.alpha, _now.blur),
  );

  @override
  void translate(double dx, double dy) =>
      _by(Matrix4.translationValues(dx, dy, 0));

  @override
  void scale(double sx, [double? sy]) =>
      _by(Matrix4.diagonal3Values(sx, sy ?? sx, 1));

  @override
  void rotate(double radians) => _by(Matrix4.rotationZ(radians));

  @override
  void skew(double sx, double sy) => _by(
    Matrix4.identity()
      ..setEntry(0, 1, sx)
      ..setEntry(1, 0, sy),
  );

  @override
  void transform(Float64List matrix4) => _by(Matrix4.fromList(matrix4));

  @override
  Float64List getTransform() => _now.transform.storage;

  void _clip(Rect rect) => _draws._do(
    () => _now = _State(
      _now.transform,
      _now.clip.intersect(MatrixUtils.transformRect(_now.transform, rect)),
      _now.alpha,
      _now.blur,
    ),
  );

  // What the last draw was cut around with no antialiased edge.
  Rect? _cutOut;

  @override
  void clipRect(
    Rect rect, {
    ui.ClipOp clipOp = ui.ClipOp.intersect,
    bool doAntiAlias = true,
  }) {
    if (clipOp != ui.ClipOp.intersect) {
      if (!doAntiAlias) {
        _cutOut = MatrixUtils.transformRect(_now.transform, rect);
      }
      return;
    }
    if (doAntiAlias) return _clip(rect);
    _draws._do(() {
      final _State(:transform, :clip, :alpha, :blur) = _now;
      final at = MatrixUtils.transformRect(transform, rect);
      _now = _State(
        transform,
        clip.intersect(at),
        alpha,
        blur,
        cut: (at: at, clip: clip),
      );
    });
  }

  @override
  void clipRRect(RRect rrect, {bool doAntiAlias = true}) =>
      _clip(rrect.outerRect);

  @override
  void clipRSuperellipse(
    RSuperellipse rsuperellipse, {
    bool doAntiAlias = true,
  }) => _clip(rsuperellipse.outerRect);

  // An inverse clip, as a shadow's, bounds nothing.
  @override
  void clipPath(Path path, {bool doAntiAlias = true}) {
    if (path.fillType == PathFillType.nonZero) _clip(_around(path));
  }

  @override
  Rect getLocalClipBounds() => Rect.largest;

  @override
  Rect getDestinationClipBounds() => Rect.largest;

  bool _fills(Paint paint) =>
      paint.style == PaintingStyle.fill &&
      paint.shader == null &&
      paint.maskFilter == null &&
      paint.blendMode == BlendMode.srcOver;

  @override
  void drawColor(Color color, BlendMode blendMode) => _draws.add(
    'color',
    Rect.largest,
    paint: Paint()..color = color,
    solid: true,
  );

  // By what a paint does and not by the call: a body whose corners reach an
  // end draws another shape there.
  static String _kind(Paint paint) => paint.maskFilter != null
      ? 'shadow'
      : paint.style == PaintingStyle.stroke
      ? 'stroke'
      : 'fill';

  @override
  void drawPaint(Paint paint) =>
      _draws.add('paint', Offset.zero & _draws.window, paint: paint);

  // Whether a shader draws its picture in several pieces with [paint], none
  // antialiased: where one ends the next goes on, and no edge shows.
  static bool _inPieces(Paint paint) =>
      !paint.isAntiAlias && paint.shader is ui.FragmentShader;

  // Whether [paint] fills with one color what the draw before was cut around,
  // as the middle of a body whose shader draws its edges.
  bool _fillsCut(Rect rect, Paint paint) =>
      !paint.isAntiAlias &&
      _fills(paint) &&
      _cutOut == MatrixUtils.transformRect(_now.transform, rect);

  @override
  void drawRect(Rect rect, Paint paint) {
    // The piece between two bodies is no body, nor is the middle of one.
    if (_inPieces(paint) || _fillsCut(rect, paint)) return;
    _draws.add(_kind(paint), rect, paint: paint, solid: _fills(paint));
  }

  @override
  void drawRRect(RRect rrect, Paint paint) => _draws.add(
    _kind(paint),
    rrect.outerRect,
    paint: paint,
    radius: rrect.tlRadiusX,
    solid: _fills(paint) && rrect.tlRadiusX < 60,
  );

  @override
  void drawRSuperellipse(RSuperellipse rsuperellipse, Paint paint) =>
      _draws.add(
        _kind(paint),
        rsuperellipse.outerRect,
        paint: paint,
        radius: rsuperellipse.tlRadiusX,
        solid: _fills(paint) && rsuperellipse.tlRadiusX < 60,
      );

  @override
  void drawDRRect(RRect outer, RRect inner, Paint paint) =>
      _draws.add(_kind(paint), outer.outerRect, paint: paint);

  @override
  void drawOval(Rect rect, Paint paint) =>
      _draws.add(_kind(paint), rect, paint: paint);

  @override
  void drawCircle(Offset c, double radius, Paint paint) => _draws.add(
    _kind(paint),
    Rect.fromCircle(center: c, radius: radius),
    paint: paint,
  );

  @override
  void drawArc(
    Rect rect,
    double startAngle,
    double sweepAngle,
    bool useCenter,
    Paint paint,
  ) => _draws.add(_kind(paint), rect, paint: paint);

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) => _draws.add(
    _kind(paint),
    Rect.fromPoints(p1, p2).inflate(paint.strokeWidth / 2),
    paint: paint,
  );

  // A body that others draw a piece of stands where it would whole: the path
  // goes around their piece too.
  @override
  void drawPath(Path path, Paint paint) => _draws.add(
    _kind(paint),
    _around(path),
    paint: paint,
    inPieces: _inPieces(paint),
  );

  @override
  void drawShadow(
    Path path,
    Color color,
    double elevation,
    bool transparentOccluder,
  ) => _draws.add('shadow', _around(path), paint: Paint()..color = color);

  @override
  void drawImage(ui.Image image, Offset offset, Paint paint) => _draws.add(
    'image',
    offset & Size(image.width.toDouble(), image.height.toDouble()),
    paint: paint,
    picture: image,
  );

  @override
  void drawImageRect(ui.Image image, Rect src, Rect dst, Paint paint) {
    // The spot of a touch on glass, in an image made anew each frame
    // (glass_glow.dart), is a part of how the glass looks.
    if (paint.blendMode == BlendMode.colorDodge) return;
    _draws.add('image', dst, paint: paint, picture: image);
  }

  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) {
    if (paragraph.numberOfLines == 0) return;
    final line = paragraph.getLineMetricsAt(0);
    final baseline = offset.dy + (line?.baseline ?? paragraph.height);
    final left = offset.dx + (line?.left ?? 0);
    final width = line?.width ?? 0;
    // A line's width leaves out the ellipsis it is cut with, which stands at
    // the end of the words: before them where they are read from the right.
    final endsLeft =
        paragraph.numberOfLines == 1 &&
        switch (_draws._owners.last) {
          RenderParagraph(:final textDirection) =>
            textDirection == TextDirection.rtl,
          _ => false,
        };
    final words = endsLeft ? left + paragraph.longestLine - width : left;
    _draws.add(
      'text of ${paragraph.numberOfLines} lines',
      Rect.fromLTWH(
        left,
        offset.dy,
        paragraph.longestLine,
        paragraph.height,
      ),
      text: _draws._text,
      // The first line's start on its baseline, and its height: a text that
      // breaks into other lines has not moved.
      held: Rect.fromLTRB(
        words,
        baseline - (line?.ascent ?? 0),
        words + width,
        baseline,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

// The box around what [path] draws. Path.getBounds counts the points that pull
// its curves too, which may lie far outside of it, so the same outline made of
// other curves, as a shape on its way into another is, would seem to jump.
Rect _around(Path path) {
  final bounds = path.getBounds();
  if (!bounds.isFinite || bounds.isEmpty) return bounds;
  var (left, top) = (double.infinity, double.infinity);
  var (right, bottom) = (double.negativeInfinity, double.negativeInfinity);
  for (final contour in path.computeMetrics()) {
    const points = 128;
    for (var i = 0; i <= points; i++) {
      final at = contour
          .getTangentForOffset(contour.length * i / points)
          ?.position;
      if (at == null) break;
      left = math.min(left, at.dx);
      top = math.min(top, at.dy);
      right = math.max(right, at.dx);
      bottom = math.max(bottom, at.dy);
    }
  }
  if (left > right) return bounds;
  // A corner between two of the points is at most this far past them.
  const near = 4.0;
  return Rect.fromLTRB(
    left - bounds.left < near ? bounds.left : left,
    top - bounds.top < near ? bounds.top : top,
    bounds.right - right < near ? bounds.right : right,
    bounds.bottom - bottom < near ? bounds.bottom : bottom,
  );
}
