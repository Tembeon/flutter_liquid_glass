import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/rendering.dart'
    show LiquidGlassGroundLayer;

/// Holds what a test's view draws to motion: no frame puts, sizes, fades,
/// blurs or colors anything far from where the frame before had it, unless
/// the frames around it move it as fast.
///
/// Each [sample] paints the render tree once more into a canvas that writes
/// down every draw with the transforms, clips, opacities and blurs over it,
/// so it reads what the frame shows and not the state behind it. A draw is
/// the same one in two frames when the same render object made it, or when
/// one that takes over from another draws the same in its place.
///
/// Speed alone is no jump: a step counts against the two steps before it and
/// the two after it, by the time each frame took.
class ContinuityProbe(final WidgetTester tester) {
  final List<_Frame> _frames = [];
  final List<Jump> _jumps = [];

  /// How far a draw moves in one frame before the step is looked at, in
  /// points.
  static const double _still = 6;

  /// How many times faster than the frames around it a step is a jump.
  static const double _faster = 2.5;

  /// Whether a jump is one a test knows to be meant, which [take] leaves out.
  bool Function(Jump jump)? ignores;

  /// Reads what the last pumped frame drew, [step] after the one before.
  ///
  /// [cut] says that what the test itself did in this frame may move
  /// anything at once, as a turned window does: the steps into it are not
  /// held, the steps after it are. [driven] is how far a finger went in it, in
  /// points, and with it what it holds.
  void sample(Duration step, {bool cut = false, double driven = 0}) {
    final draws = _Draws(
      tester.view.physicalSize / tester.view.devicePixelRatio,
    );
    final root = tester.binding.renderViews.firstWhere(
      (view) => view.flutterView == tester.view,
    );
    if (root.child case final child?) draws.paintChild(child, Offset.zero);
    final frame = _Frame(
      _frames.isEmpty ? 0 : _frames.last.index + 1,
      step.inMicroseconds / 16000,
      draws.close(),
      draws.scrolled,
      cut: cut,
      driven: driven,
    );
    if (_frames.isNotEmpty) frame.follow(_frames.last);
    _frames.add(frame);
    if (_frames.length >= 4) _judge(_frames.length - 3);
    if (_frames.length > 6) _frames.removeAt(0);
  }

  /// What the last frame sampled drew, a line a draw, to look into a jump.
  Iterable<String> get drawn => _frames.isEmpty
      ? const []
      : _frames.last.items.map((item) {
          final color = item.values.skip(8).map((v) => v.toStringAsFixed(2));
          return '${item.name}: ${item.look} color ${color.join(' ')}';
        });

  /// The number of the last frame sampled.
  int get frame => _frames.isEmpty ? -1 : _frames.last.index;

  /// Judges the frames that waited for those after them, and returns every
  /// jump so far, forgetting them.
  List<Jump> take() {
    for (final back in [2, 1]) {
      final at = _frames.length - back;
      if (at > 0) _judge(at);
    }
    final jumps = [..._jumps];
    _jumps.clear();
    if (_frames.length > 1) _frames.removeRange(0, _frames.length - 1);
    return jumps;
  }

  bool _cutAfter(int at) => at + 1 < _frames.length && _frames[at + 1].cut;

  void _judge(int at) {
    final frame = _frames[at];
    final last = _frames[at - 1];
    if (frame.cut) return;

    void jump(_Item item, String what, String how, double from, double to) {
      final found = Jump._(frame.index, item.name, what, how, from, to);
      if (!(ignores?.call(found) ?? false)) _jumps.add(found);
    }

    for (final item in frame.items) {
      final was = item.was;
      if (was == null) {
        // The first frame of a fade is no longer than those after it.
        final next = item.next;
        if (item.cutIn(frame.items, last.items, (item) => item.was) &&
            (next == null ||
                item.weight > (next.weight - item.weight).abs() * _faster)) {
          jump(item, 'appears', 'at ${item.look}', 0, item.alpha);
        }
        continue;
      }
      if (!item.shows && !was.shows) continue;
      // The start of a spring looks like a jump until its next frames are read.
      if (_cutAfter(at)) continue;
      for (final (i, (name, still)) in _Item.channels.indexed) {
        final (from, to) = (was.values[i], item.values[i]);
        // A path does not say its corners.
        if (name == 'radius' && (from == 0 || to == 0)) continue;
        var step = (to - from).abs();
        // What moves past the edge of its clip shows more of itself.
        // So does what lies in a scroll view that is resized.
        if (name == 'reveal') step -= item.moved + item.scrolls;
        if (i < 4) step -= frame.driven;
        if (!(step > still)) continue;
        // Where nearly nothing shows on one side, its fade says it all.
        if (i < 4 && !(item.shows && was.shows)) continue;
        final speed = step / math.max(frame.time, 1);
        var (around, known) = (0.0, false);
        void near(_Item? a, _Item? b, double time) {
          if (a == null || b == null) return;
          final d = (b.values[i] - a.values[i]).abs() / math.max(time, 1);
          known = true;
          if (d > around) around = d;
        }

        // A row that has just come in went as its scroll view did.
        if (last.scrolled[item.scroller] case final by? when i < 4) {
          around = by / math.max(last.time, 1);
        }
        if (at >= 2) near(was.was, was, last.time);
        if (at >= 3) near(was.was?.was, was.was, _frames[at - 2].time);
        final next = item.next;
        if (at + 1 < _frames.length) {
          near(item, next, _frames[at + 1].time);
          if (at + 2 < _frames.length && !_frames[at + 2].cut) {
            near(next, next?.next, _frames[at + 2].time);
          }
        }
        // Of what has just come or goes only half of the course is known.
        final faster = was.was == null || next == null ? 2 * _faster : _faster;
        if (known && speed > still && speed > around * faster) {
          final course = [
            was.was?.values[i],
            from,
            to,
            next?.values[i],
          ].map((value) => value?.toStringAsFixed(2) ?? '-').join(' ');
          jump(item, name, '$course at ${item.look}', from, to);
        }
      }
    }
    for (final item in last.items) {
      final before = item.was;
      if (item.next == null &&
          item.cutIn(last.items, frame.items, (item) => item.next) &&
          (before == null ||
              item.weight > (before.weight - item.weight).abs() * _faster)) {
        jump(item, 'vanishes', 'at ${item.look}', item.alpha, 0);
      }
    }
  }
}

/// One step a [ContinuityProbe] found no motion for.
class const Jump._(
  /// The number of the frame that drew it first.
  final int frame,

  /// What jumped: the text or the kind of the draw, and the widgets it is in.
  final String item,

  /// What of it jumped.
  final String what,

  /// The values around the jump.
  final String how,

  /// What it was in the frame before, in points or as a share.
  final double from,

  /// What it is in the frame that jumps.
  final double to,
) {
  @override
  String toString() => 'frame $frame: $what: $item: $how';
}

class _Frame(
  final int index,
  final double time,
  final List<_Item> items,

  /// How far each viewport scrolled in it, in points.
  final Map<Object, double> scrolled, {
  required final bool cut,
  required final double driven,
}) {
  /// Finds each draw of this frame in [last].
  void follow(_Frame last) {
    final before = <(Object, String), List<_Item>>{};
    for (final item in last.items) {
      (before[(item.owner, item.kind)] ??= []).add(item);
    }
    final now = <(Object, String), List<_Item>>{};
    for (final item in items) {
      (now[(item.owner, item.kind)] ??= []).add(item);
    }
    for (final MapEntry(:key, value: made) in now.entries) {
      final had = before[key];
      if (had == null) continue;
      if (had.length == made.length) {
        for (var i = 0; i < made.length; i++) {
          // Other words are no motion of the ones that stood there.
          if (made[i].text != had[i].text) {
            made[i].reworded = had[i].reworded = true;
            continue;
          }
          // Another object may go on from where this one was: a body of glass
          // that leaves in a slot of its own as one comes in its place.
          if (made[i].apart(had[i]) < 8 || !_takenOver(had[i], made[i])) {
            made[i].follow(had[i]);
          }
        }
      } else {
        _pair(made, had, 1000000);
      }
    }
    // One object takes over what another drew.
    _pair(
      [
        for (final item in items)
          if (item.was == null) item,
      ],
      [
        for (final item in last.items)
          if (item.next == null) item,
      ],
      8,
    );
    // One body parts into several beside each other, or several into one.
    for (final (wholes, parts) in [
      (last.items.where((item) => item.next == null), items),
      (items.where((item) => item.was == null), last.items),
    ]) {
      for (final whole in wholes) {
        final into = [
          for (final part in parts)
            if ((identical(parts, items) ? part.was : part.next) == null &&
                part.kind == whole.kind &&
                part.text == whole.text &&
                (part.alpha - whole.alpha).abs() < 0.05 &&
                whole.bounds.inflate(4).expandToInclude(part.bounds) ==
                    whole.bounds.inflate(4))
              part,
        ];
        if (into.length < 2) continue;
        final all = into
            .map((part) => part.bounds)
            .reduce((all, part) => all.expandToInclude(part));
        final area = into.fold<double>(
          0,
          (sum, part) => sum + part.bounds.width * part.bounds.height,
        );
        if ((all.width - whole.bounds.width).abs() > 12 ||
            (all.height - whole.bounds.height).abs() > 12 ||
            area < 0.9 * whole.bounds.width * whole.bounds.height) {
          continue;
        }
        whole.handed = true;
        for (final part in into) {
          part.handed = true;
        }
      }
    }
    // Content that leaves goes on as an image of itself, and comes back so.
    for (final (images, content) in [
      (items, last.items),
      (last.items, items),
    ]) {
      for (final image in images) {
        if (image.kind != 'image') continue;
        for (final item in content) {
          if (image.bounds.inflate(8).contains(item.bounds.center) &&
              (image.alpha - item.alpha).abs() < 0.2) {
            item.handed = image.handed = true;
          }
        }
      }
    }
    // A text the same words of which stand elsewhere has jumped there.
    for (final item in items) {
      if (item.was != null || item.text == null || !item.shows) continue;
      final had = [
        for (final old in last.items)
          if (old.next == null && old.shows && old.text == item.text) old,
      ];
      if (had.length == 1) item.follow(had.single);
    }
  }

  bool _takenOver(_Item old, _Item made) => items.any(
    (item) =>
        item.owner != made.owner &&
        item.kind == old.kind &&
        item.text == old.text &&
        item.kind == 'fill' &&
        item.apart(old) < 8,
  );

  static void _pair(List<_Item> made, List<_Item> had, double within) {
    final pairs = [
      for (final item in made)
        for (final old in had)
          if (old.kind == item.kind && old.text == item.text)
            if (item.apart(old) case final apart
                when apart <
                    within + 8 * old.moved + 0.03 * old.bounds.longestSide)
              (apart, item, old),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, item, old) in pairs) {
      if (item.was == null && old.next == null) item.follow(old);
    }
  }
}

/// One draw of a frame.
class _Item({
  required final RenderObject owner,
  required final String kind,
  required final String? text,
  required final List<double> values,
  required final Rect bounds,
  required final Rect shown,
  required final double alpha,
  required final bool solid,
  required final double scrolls,
  required final Object? scroller,
}) {
  /// What is held of a draw, and how much of it a frame may change without
  /// being looked at.
  static const List<(String, double)> channels = [
    ('left', ContinuityProbe._still),
    ('top', ContinuityProbe._still),
    ('right', ContinuityProbe._still),
    ('bottom', ContinuityProbe._still),
    ('reveal', 24),
    ('opacity', 0.16),
    ('blur', 6),
    ('radius', ContinuityProbe._still),
    ('red', 0.2),
    ('green', 0.2),
    ('blue', 0.2),
  ];

  _Item? was;
  _Item? next;
  bool covered = false;

  /// Whether what draws it draws other words in the frame beside.
  bool reworded = false;

  /// Whether others of another make take over from it, or it from them.
  bool handed = false;

  void follow(_Item old) {
    was = old;
    old.next = this;
  }

  /// How much of it an eye would miss: a blur wider than a draw leaves
  /// little of it, whatever its opacity.
  double get weight {
    final side = math.min(shown.width, shown.height);
    final height = math.min(bounds.width, bounds.height);
    if (covered || side < 1) return 0;
    return alpha * height / (height + 3 * values[_blur]);
  }

  static const int _blur = 6;

  /// How far it went from the frame before.
  double get moved => was == null
      ? 0
      : [for (var i = 0; i < 4; i++) (values[i] - was!.values[i]).abs()].reduce(
          math.max,
        );

  bool get shows => weight > 0.3;

  /// Whether something came to it or left it at once: not the edge of a
  /// scroll view, others that draw it in its place, one that draws the same
  /// there beside it, or a cover that takes most of it in its [frame] or took
  /// it in the [other] one.
  bool cutIn(
    List<_Item> frame,
    List<_Item> other,
    _Item? Function(_Item) linked,
  ) =>
      shows &&
      scrolls == 0 &&
      !handed &&
      !reworded &&
      !other.any((cover) => cover.solid && _part(cover.shown) > 0.6) &&
      // Glass that comes out of glass, or goes into it, is one body with it.
      !(kind == 'fill' &&
          frame.any(
            (other) =>
                other.owner != owner &&
                other.kind == kind &&
                linked(other) != null &&
                (other.alpha - alpha).abs() < 0.05 &&
                other.sameColor(this) &&
                _part(other.shown.inflate(1)) > 0.99,
          )) &&
      !frame.any(
        (other) =>
            !identical(other, this) &&
            (other.solid && other.order > order
                ? _part(other.shown) > 0.6
                : linked(other) != null &&
                      other.shows &&
                      other.text == text &&
                      other.kind == kind &&
                      other._beside(this) < 8),
      );

  bool sameColor(_Item other) => [
    for (var i = values.length - 3; i < values.length; i++)
      (values[i] - other.values[i]).abs(),
  ].every((apart) => apart < 0.02);

  double _beside(_Item other) =>
      (bounds.topLeft - other.bounds.topLeft).distance +
      (bounds.bottomRight - other.bounds.bottomRight).distance;

  double _part(Rect cover) {
    final both = cover.intersect(shown);
    if (both.isEmpty) return 0;
    return both.width * both.height / (shown.width * shown.height);
  }

  late final int order;

  /// How far it draws from where [old], a frame before it, was going.
  double apart(_Item old) {
    final last = old.was?.bounds ?? old.bounds;
    double off(double at, double was, double before) =>
        (at - (2 * was - before)).abs();
    return off(bounds.left, old.bounds.left, last.left) +
        off(bounds.top, old.bounds.top, last.top) +
        off(bounds.right, old.bounds.right, last.right) +
        off(bounds.bottom, old.bounds.bottom, last.bottom) +
        (alpha - old.alpha).abs() * 20;
  }

  String get look =>
      '${bounds.left.toStringAsFixed(1)}, ${bounds.top.toStringAsFixed(1)}, '
      '${bounds.width.toStringAsFixed(1)} x ${bounds.height.toStringAsFixed(1)}'
      ' opacity ${alpha.toStringAsFixed(2)}'
      ' blur ${values[_blur].toStringAsFixed(1)}';

  String get name => '${text == null ? kind : '"$text"'} (${_ownerOf[owner]})';

  // By render object, read while it is in the tree: a jump is judged after.
  static final _ownerOf = Expando<String>();

  static void see(RenderObject owner) {
    if (_ownerOf[owner] != null) return;
    final names = <String>['${owner.runtimeType}'];
    if (owner.debugCreator case DebugCreator(:final element)) {
      void add(Element element) {
        final widget = element.widget;
        final name = '${widget.runtimeType}'.replaceFirst(RegExp('<.*'), '');
        final key = widget.key is ValueKey ? '${widget.key}' : '';
        if (key.isNotEmpty ||
            name.contains('Glass') ||
            name.startsWith('_') ||
            names.length == 1) {
          names.add('$name$key');
        }
      }

      add(element);
      element.visitAncestorElements((ancestor) {
        add(ancestor);
        return names.length < 10;
      });
    }
    _ownerOf[owner] = names.join(' < ');
  }
}

class _State(
  final Matrix4 transform,
  final Rect clip,
  final double alpha,
  final double blur,
);

/// Paints a tree into a list of what it draws.
class _Draws(final Size window) extends ClipContext implements PaintingContext {
  final List<_Item> _items = [];
  final List<RenderObject> _owners = [];
  final List<double> _scrolls = [0];
  final List<Object?> _scrollers = [null];
  final Map<Object, double> scrolled = {};
  late final _canvas = _DrawCanvas(this);
  late _State _now = _State(Matrix4.identity(), Offset.zero & window, 1, 0);

  static final _seen = Expando<(double, Size)>();

  List<_Item> close() {
    // What a solid draw lies over does not show.
    for (var i = 0; i < _items.length; i++) {
      final over = _items[i]..order = i;
      if (!over.solid || over.shown.isEmpty) continue;
      for (var j = 0; j < i; j++) {
        final under = _items[j];
        if (under.covered) continue;
        final shown = under.shown;
        if (over.shown.left <= shown.left + 0.5 &&
            over.shown.top <= shown.top + 0.5 &&
            over.shown.right >= shown.right - 0.5 &&
            over.shown.bottom >= shown.bottom - 0.5) {
          under.covered = true;
        }
      }
    }
    return _items;
  }

  void _within(_State state, VoidCallback paint) {
    final (now, stack) = (_now, _canvas._stack.length);
    _now = state;
    paint();
    _canvas._stack.length = stack;
    _now = now;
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
      case OffsetLayer():
        by.translateByDouble(layer.offset.dx, layer.offset.dy, 0, 1);
    }
    return _State(_moved(by), clip, alpha, blur);
  }

  @override
  void paintChild(RenderObject child, Offset offset) {
    _owners.add(child);
    if (child is RenderViewportBase) {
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
    // ignore: invalid_use_of_protected_member, as a repaint boundary paints
    if (child.isRepaintBoundary && child.debugLayer != null) {
      _within(
        _under(child.debugLayer!),
        () => child.paint(this, Offset.zero),
      );
    } else {
      final (now, stack) = (_now, _canvas._stack.length);
      child.paint(this, offset);
      assert(
        identical(_now, now) && _canvas._stack.length == stack,
        '$child restores the canvas it saved.',
      );
    }
    if (child is RenderViewportBase) {
      _scrolls.removeLast();
      _scrollers.removeLast();
    }
    _owners.removeLast();
  }

  void add(
    String kind,
    Rect bounds, {
    Paint? paint,
    double radius = 0,
    String? text,
    bool solid = false,
    Rect? held,
  }) {
    final transform = _now.transform;
    final at = MatrixUtils.transformRect(transform, bounds);
    final shown = at.intersect(_now.clip);
    final plain = paint == null || paint.shader != null;
    final color = plain ? null : paint.color;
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
        alpha: alpha,
        scrolls: _scrolls.last,
        scroller: _scrollers.last,
        solid: solid && alpha > 0.99 && _now.blur == 0,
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
  }) => _within(_under(childLayer), () => painter(this, offset));

  @override
  PaintingContext createChildContext(ContainerLayer childLayer, Rect bounds) =>
      this;

  T? _clipped<T>(Rect rect, VoidCallback paint, T? layer) {
    final at = MatrixUtils.transformRect(_now.transform, rect);
    _within(
      _State(_now.transform, _now.clip.intersect(at), _now.alpha, _now.blur),
      paint,
    );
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
    clipPath.getBounds().shift(offset),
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
      _State(_moved(by), _now.clip, _now.alpha, _now.blur),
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
      _State(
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
  void save() => _stack.add(_now);

  @override
  void saveLayer(Rect? bounds, Paint paint) {
    _stack.add(_now);
    _now = _State(
      _now.transform,
      _now.clip,
      _now.alpha * paint.color.a,
      _now.blur + _Draws._blurOf(paint.imageFilter),
    );
  }

  @override
  void restore() => _now = _stack.removeLast();

  @override
  void restoreToCount(int count) {
    while (_stack.length >= count && _stack.isNotEmpty) {
      restore();
    }
  }

  void _by(Matrix4 by) =>
      _now = _State(_draws._moved(by), _now.clip, _now.alpha, _now.blur);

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
  void transform(Float64List matrix4) => _by(Matrix4.fromFloat64List(matrix4));

  @override
  Float64List getTransform() => _now.transform.storage;

  void _clip(Rect rect) => _now = _State(
    _now.transform,
    _now.clip.intersect(MatrixUtils.transformRect(_now.transform, rect)),
    _now.alpha,
    _now.blur,
  );

  @override
  void clipRect(
    Rect rect, {
    ui.ClipOp clipOp = ui.ClipOp.intersect,
    bool doAntiAlias = true,
  }) {
    if (clipOp == ui.ClipOp.intersect) _clip(rect);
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
    if (path.fillType == PathFillType.nonZero) _clip(path.getBounds());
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

  @override
  void drawRect(Rect rect, Paint paint) =>
      _draws.add(_kind(paint), rect, paint: paint, solid: _fills(paint));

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

  @override
  void drawPath(Path path, Paint paint) =>
      _draws.add(_kind(paint), path.getBounds(), paint: paint);

  @override
  void drawShadow(
    Path path,
    Color color,
    double elevation,
    bool transparentOccluder,
  ) => _draws.add('shadow', path.getBounds(), paint: Paint()..color = color);

  @override
  void drawImage(ui.Image image, Offset offset, Paint paint) => _draws.add(
    'image',
    offset & Size(image.width.toDouble(), image.height.toDouble()),
    paint: paint,
  );

  @override
  void drawImageRect(ui.Image image, Rect src, Rect dst, Paint paint) =>
      _draws.add('image', dst, paint: paint);

  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) {
    if (paragraph.numberOfLines == 0) return;
    final line = paragraph.getLineMetricsAt(0);
    final baseline = offset.dy + (line?.baseline ?? paragraph.height);
    final left = offset.dx + (line?.left ?? 0);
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
        left,
        baseline - (line?.ascent ?? 0),
        left + (line?.width ?? 0),
        baseline,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
