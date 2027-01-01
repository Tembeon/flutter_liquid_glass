part of 'flat.dart';

/// Which bodies of its group a flat body runs together with.
enum _FlatJoins() {
  /// None: a track lies under what slides on it, a lens over what it lifts
  /// from, and a body no group draws is of none.
  none,

  /// Those of regular glass.
  regular,

  /// Those of clear glass.
  clear;

  factory of(GlassRole role, Glass glass) => switch (role) {
    GlassRole.lens || GlassRole.track => none,
    GlassRole.control ||
    GlassRole.panel ||
    GlassRole.bar => glass.isClear ? clear : regular,
  };
}

class const _FlatGroup({
  required final double? spacing,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderFlatGroup createRenderObject(BuildContext context) =>
      _RenderFlatGroup(spacing);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderFlatGroup renderObject,
  ) => renderObject.spacing = spacing;
}

/// Tells a body whether the group above it is one it is drawn in.
class const _FlatGroupScope({required super.child}) extends InheritedWidget {
  static bool holds(BuildContext context) =>
      dependOnInPlace<_FlatGroupScope>(context) != null;

  @override
  bool updateShouldNotify(_FlatGroupScope oldWidget) => false;
}

/// Finds in each frame which flat bodies below it come closer to each other
/// than its spacing, and has them drawn as one ([_SharedBody]), as liquid
/// glass draws them.
///
/// It draws the shared bodies itself, under all it holds, as a layer of liquid
/// glass does, and so it draws those that lie over each other and do not run
/// together ([_LaidBody]). Shared ones in a clip, a scroll view or a fade below
/// it the first of their members draws, under its content: only there does the
/// clip cut them and the fade fade them, and a scroll moves them with no paint.
class _RenderFlatGroup(var double? _spacing)
    extends RenderProxyBox
    with MotionResolveHost, _FlatLayer {
  static _RenderFlatGroup? around(RenderFlatGlass member) {
    for (var at = member.parent; at != null; at = at.parent) {
      if (at is _RenderFlatGroup) return at;
      if (at is RenderFlatGlass) return null;
    }
    return null;
  }

  double? get spacing => _spacing;
  set spacing(double? value) {
    if (value == _spacing) return;
    _spacing = value;
    markNeedsPaint();
  }

  // In the order they came.
  final members = <RenderFlatGlass>{};

  // The bodies the group draws itself, in the order it paints them.
  List<_GroupedBody> _shared = const [];

  @override
  bool get _wantsLayer => _shared.any((body) => body.moves);

  // The members that may run together or lie over each other, as they stood in
  // the frame before, and the spacing they did so by.
  List<List<_Standing>> _stood = const [];
  double? _stoodWithin;

  // What moves the members, a scroll or a transform, tells nobody. A frame that
  // moves none of them asks nothing of the other hosts of the view.
  @override
  bool get resolvesEveryFrame => !_stand(_standings());

  @override
  void resolve() {}

  // A deeper host may have moved them since.
  @override
  void didResolve() {
    final standings = _standings();
    if (_stand(standings)) return;
    _stood = standings;
    _stoodWithin = _spacing;
    final found = <RenderFlatGlass, _GroupedBody>{};
    for (final body in _bodiesOf(standings)) {
      for (final member in body.members) {
        found[member] = body;
      }
    }
    final own = _ownOf(standings, found);
    for (final member in members) {
      member._share(found[member]);
    }
    if (listEquals(own, _shared)) return;
    _shared = own;
    _takeLayer();
    markNeedsPaint();
  }

  // Whether the members still stand as they did.
  bool _stand(List<List<_Standing>> now) {
    if (_spacing != _stoodWithin || now.length != _stood.length) return false;
    for (final (i, standings) in now.indexed) {
      final last = _stood[i];
      if (standings.length != last.length) return false;
      for (final (j, standing) in standings.indexed) {
        if (!standing.isStill(last[j])) return false;
      }
    }
    return true;
  }

  // Those of one stage and one kind of glass together, in the order they are
  // painted.
  List<List<_Standing>> _standings() {
    final spacing = _spacing;
    if (spacing == null || members.length < 2) return const [];
    final near = <(RenderObject?, _FlatJoins), List<_Standing>>{};
    for (final member in members) {
      final standing = _Standing.of(member, this);
      if (standing == null) continue;
      if (!standing.shows(within: spacing + _SharedBody._shadowReach)) continue;
      (near[(standing.stage, member._joins)] ??= []).add(standing);
    }
    final kinds = near.keys.where((key) => key.$1 == null).length;
    return [
      for (final MapEntry(key: (stage, _), value: standings) in near.entries)
        if (standings.length > 1 || stage == null && kinds > 1)
          standings..sort(_Standing.inPaintOrder),
    ];
  }

  Iterable<_SharedBody> _bodiesOf(List<List<_Standing>> near) sync* {
    for (final standings in near) {
      final fusions = LiquidGlassFusion.of(
        [for (final standing in standings) standing.placed],
        blend: _spacing!,
      );
      for (final fusion in fusions) {
        yield _SharedBody.of(fusion, [
          for (final place in fusion.members) standings[place],
        ]);
      }
    }
  }

  // The bodies the group draws itself, in the order they are painted: those of
  // [found], and those of members in none that lie over another, which join it.
  static List<_GroupedBody> _ownOf(
    List<List<_Standing>> near,
    Map<RenderFlatGlass, _GroupedBody> found,
  ) {
    final kinds = [
      for (final standings in near)
        if (standings.first.stage == null) standings,
    ];
    final standings = [for (final kind in kinds) ...kind];
    if (kinds.length > 1) standings.sort(_Standing.inPaintOrder);
    final boxes = [for (final standing in standings) standing.placed.bounds];
    final own = <_GroupedBody>{};
    for (final (i, standing) in standings.indexed) {
      final body = found[standing.member];
      if (body != null) {
        own.add(body);
      } else if (boxes.indexed.any(
        (at) => at.$1 != i && at.$2.overlaps(boxes[i]),
      )) {
        own.add(found[standing.member] = _LaidBody.of(standing));
      }
    }
    return [...own];
  }

  @override
  void detach() {
    _stood = const [];
    _shared = const [];
    _takeLayer();
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!debugPaintFlatGlassApart) {
      for (final body in _shared) {
        body.paint(context.canvas, offset);
      }
    }
    super.paint(context, offset);
  }
}

/// Where a member of a [_RenderFlatGroup] stands in it, in one frame.
class _Standing._(
  final RenderFlatGlass member, {
  required final LiquidGlassPlacedShape placed,

  // The member's box in the group.
  required final Matrix4 toGroup,

  // What the member can only be drawn in, or null where the group can draw it:
  // the nearest render object between the two that clips it, or the child that
  // one draws through a fade or a blur.
  required final RenderObject? stage,

  // The [stage] that clips the member, or null.
  required final RenderObject? clip,

  // From the member up to the group.
  required final List<RenderObject> path,
}) {
  this : isShown = _shows(member, clip, path);

  /// Whether some of its box shows in [clip].
  final bool isShown;

  /// Whether nothing of it changed since [last].
  bool isStill(_Standing last) =>
      identical(last.member, member) &&
      identical(last.stage, stage) &&
      last.placed == placed &&
      last.toGroup == toGroup &&
      last.isShown == isShown;

  /// Where [member] stands in [group], or null where it draws a body of its
  /// own: one that is not drawn, or comes or goes on its own.
  static _Standing? of(RenderFlatGlass member, _RenderFlatGroup group) {
    if (!member._canShare) return null;
    RenderObject? stage;
    RenderObject? clip;
    final path = <RenderObject>[member];
    for (RenderObject child = member; !identical(child, group);) {
      final parent = child.parent!;
      if (!parent.paintsChild(child)) return null;
      if (stage == null) {
        if (_veils(parent, child)) {
          stage = child;
        } else if (parent.describeApproximatePaintClip(child) != null) {
          stage = clip = parent;
        }
      }
      path.add(parent);
      child = parent;
    }
    final toGroup = _along(path);
    final body = GlassBody.of(member.bodyFrame, member.size);
    final placed = LiquidGlassPlacedShape(
      body.shape,
      size: body.bounds.size,
      transform: switch (body.toBox) {
        null => toGroup,
        final toBox => toGroup.multiplied(toBox),
      },
    );
    return _Standing._(
      member,
      placed: placed,
      toGroup: toGroup,
      stage: stage,
      clip: clip,
      path: path,
    );
  }

  static bool _veils(RenderObject box, RenderObject child) =>
      Color.getAlphaFromOpacity(MotionVeil.fadeBy(box, child)) != 255 ||
      switch (box) {
        final MotionVeil veil => veil.blursOrClips(child),
        RenderShaderMask() || RenderBackdropFilter() => true,
        _ => false,
      };

  // From the first of [path] to the last.
  static Matrix4 _along(List<RenderObject> path) {
    final transform = Matrix4.identity();
    for (var i = path.length - 1; i > 0; i--) {
      path[i].applyPaintTransform(path[i - 1], transform);
    }
    return transform;
  }

  /// Whether its box lies closer to what [clip] shows than [within]. A scroll
  /// view paints nothing of what it has scrolled away, and what lies far from
  /// its edge has no part in what shows inside.
  bool shows({required double within}) => _shows(member, clip, path, within);

  static bool _shows(
    RenderFlatGlass member,
    RenderObject? clip,
    List<RenderObject> path, [
    double within = 0,
  ]) {
    if (clip == null) return true;
    final at = path.indexOf(clip);
    final shown = clip.describeApproximatePaintClip(path[at - 1]);
    if (shown == null) return true;
    return MatrixUtils.transformRect(
      _along(path.sublist(0, at + 1)),
      Offset.zero & member.size,
    ).overlaps(shown.inflate(within));
  }

  static int inPaintOrder(_Standing a, _Standing b) {
    var i = a.path.length - 1;
    var j = b.path.length - 1;
    while (identical(a.path[i - 1], b.path[j - 1])) {
      i--;
      j--;
    }
    final above = a.path[i];
    var order = 0;
    void visit(RenderObject child) {
      if (order != 0) return;
      if (identical(child, a.path[i - 1])) order = -1;
      if (identical(child, b.path[j - 1])) order = 1;
    }

    // A viewport draws its first sliver over the others.
    if (above is RenderViewportBase) {
      above.visitChildrenForSemantics(visit);
    } else {
      above.visitChildren(visit);
    }
    return order;
  }
}

/// Draws in a layer of its own while [_wantsLayer], so what is around it stays
/// as it was painted.
///
/// It asks no earlier than as it is attached: a box made as a repaint boundary
/// has to be one in its first paint still.
mixin _FlatLayer on RenderObject {
  bool _layered = false;

  bool get _wantsLayer;

  void _takeLayer() {
    final layered = _wantsLayer;
    if (layered == _layered) return;
    _layered = layered;
    markNeedsCompositingBitsUpdate();
  }

  @override
  bool get isRepaintBoundary => _layered;
}

/// A body that lies lower than right under the content of the member it is of,
/// so not that member draws it but the group, or the first of its members.
sealed class const _GroupedBody(
  final List<RenderFlatGlass> members, {

  /// The member that draws the body, or null where the group does.
  required final RenderFlatGlass? painter,

  // From the coordinates the body is painted in to those of what draws it.
  required final Matrix4 _place,
}) {
  /// Whether the frame of a member moves, fades or blurs it.
  bool get moves => members.any((member) => member._moves);

  /// Draws the body in the coordinates of [painter], or the group's, their
  /// origin at [offset] of [canvas].
  void paint(Canvas canvas, Offset offset) {
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    canvas.transform(_place.storage);
    _paintPlaced(canvas);
    canvas.restore();
  }

  void _paintPlaced(Canvas canvas);

  static const double _exact = 1e-6;

  static bool _near(Matrix4 a, Matrix4 b) {
    for (var entry = 0; entry < 16; entry++) {
      if ((a.storage[entry] - b.storage[entry]).abs() > _exact) return false;
    }
    return true;
  }
}

/// The body of one member that lies over another it does not run together with,
/// or under one, so that neither covers the content of the other.
class _LaidBody._(RenderFlatGlass member, {required super.place})
    extends _GroupedBody {
  this : super([member], painter: null);

  /// The body of [standing]: the one it already has while it stays where it is.
  factory of(_Standing standing) => switch (standing.member._shared) {
    final _LaidBody last
        when _GroupedBody._near(last._place, standing.toGroup) =>
      last,
    _ => _LaidBody._(standing.member, place: standing.toGroup),
  };

  @override
  void _paintPlaced(Canvas canvas) {
    final member = members.single;
    final opacity = member.bodyFrame.drawnOpacity;
    if (opacity == 1) return member._paintBodyIn(canvas, Offset.zero);
    final fade = Paint();
    fade.color = _SharedBody._stencil.withValues(alpha: opacity);
    canvas.saveLayer(null, fade);
    member._paintBodyIn(canvas, Offset.zero);
    canvas.restore();
  }
}

/// The one body several flat bodies run together into, each part of it in the
/// colors of the member it is of.
class _SharedBody._(
  super.members,
  final LiquidGlassFusion _fusion, {

  // Where the members stood in the group as [_fusion] was found.
  required final List<LiquidGlassPlacedShape> _found,
  required super.painter,
  required super.place,
}) extends _GroupedBody {
  /// The body of [standings], whose [fusion] was found in this frame: the one
  /// they already have where it still holds.
  ///
  /// Members that move as one keep their fusion, and those a scroll takes
  /// along with what draws it keep the body.
  factory of(LiquidGlassFusion fusion, List<_Standing> standings) {
    final members = [for (final standing in standings) standing.member];
    var found = [for (final standing in standings) standing.placed];
    final last = switch (members.first._shared) {
      final _SharedBody shared => shared,
      _ => null,
    };
    var kept = fusion;
    var moved = Offset.zero;
    if (last != null && listEquals(last.members, members)) {
      if (_moveOf(last._found, found) case final move?) {
        kept = last._fusion;
        found = last._found;
        moved = move;
      }
    }
    final first = standings.first.stage == null
        ? null
        : standings.firstWhere(
            (standing) => standing.isShown,
            orElse: () => standings.first,
          );
    final place = first == null
        ? Matrix4.identity()
        : Matrix4.inverted(first.toGroup);
    place.translateByDouble(moved.dx, moved.dy, 0, 1);
    if (last != null &&
        identical(last._fusion, kept) &&
        identical(last.painter, first?.member) &&
        _GroupedBody._near(last._place, place)) {
      return last;
    }
    return _SharedBody._(
      members,
      kept,
      found: found,
      painter: first?.member,
      place: place,
    );
  }

  // How far all of [from] moved to become [to], or null where they moved
  // against each other or changed.
  static Offset? _moveOf(
    List<LiquidGlassPlacedShape> from,
    List<LiquidGlassPlacedShape> to,
  ) {
    Offset? move;
    for (final (i, was) in from.indexed) {
      final now = to[i];
      if (now.shape != was.shape || now.size != was.size) return null;
      final a = was.transform.storage;
      final b = now.transform.storage;
      final moved = Offset(b[12] - a[12], b[13] - a[13]);
      if (((move ??= moved) - moved).distance > _still) return null;
      for (var entry = 0; entry < 12; entry++) {
        if ((a[entry] - b[entry]).abs() > _GroupedBody._exact) return null;
      }
    }
    return move;
  }

  // What layout and paint round differently by, in points: no one sees it.
  static const double _still = 1e-3;

  // How far a shadow reaches past the body.
  static final double _shadowReach =
      3 * RenderFlatGlass._shadowSigma + RenderFlatGlass._shadowOffset.distance;

  @override
  void _paintPlaced(Canvas canvas) {
    final outline = _fusion.outline;
    // A triangle of a fill that is cut where the canvas ends may count a sample
    // twice, which the even-odd rule takes for a hole.
    final body = Path.from(outline)..fillType = PathFillType.nonZero;
    final reach = outline.getBounds().inflate(_shadowReach);
    final shown = [for (final member in members) member.bodyFrame.drawnOpacity];
    final whole = shown.every((opacity) => opacity == 1);
    if (!whole) canvas.saveLayer(reach, Paint());
    _paintIn(
      canvas,
      reach,
      [for (final member in members) member._look.shadow ?? _none],
      (color) => RenderFlatGlass._drawShadow(
        canvas,
        LiquidGlassSilhouette.path(outline),
        color,
        sigma: RenderFlatGlass._shadowSigma,
        shift: RenderFlatGlass._shadowOffset,
      ),
    );
    _paintIn(
      canvas,
      reach,
      [for (final member in members) member._fillNow()],
      (color) {
        final fill = Paint();
        fill.color = color;
        canvas.drawPath(body, fill);
      },
    );
    _paintIn(
      canvas,
      reach,
      [for (final member in members) member._look.rim ?? _none],
      (color) {
        final stroke = Paint();
        stroke.style = PaintingStyle.stroke;
        stroke.strokeWidth = 2 * RenderFlatGlass._rimWidth;
        stroke.color = color;
        canvas.save();
        canvas.clipPath(body);
        canvas.drawPath(body, stroke);
        canvas.restore();
      },
    );
    for (final (place, member) in members.indexed) {
      final LiquidGlassPlacedShape(:shape, :size, :transform) = _found[place];
      canvas.save();
      canvas.transform(transform.storage);
      member._paintGlow(
        canvas,
        LiquidGlassSilhouette.shape(shape, Offset.zero & size),
        member._fillNow(),
      );
      canvas.restore();
    }
    if (!whole) {
      _fusion.paintColors(
        canvas,
        [for (final opacity in shown) _stencil.withValues(alpha: opacity)],
        blendMode: BlendMode.dstIn,
      );
      canvas.restore();
    }
  }

  static const _none = Color(0x00000000);
  static const _stencil = Color(0xFF000000);

  // Members of one color, as islands of one glass are, take no pass.
  void _paintIn(
    Canvas canvas,
    Rect reach,
    List<Color> colors,
    void Function(Color color) paint,
  ) {
    if (colors.every((color) => color.a == 0)) return;
    if (colors.every((color) => color == colors.first)) {
      paint(colors.first);
      return;
    }
    canvas.saveLayer(reach, Paint());
    paint(_stencil);
    _fusion.paintColors(canvas, colors, blendMode: BlendMode.srcIn);
    canvas.restore();
  }
}
