// A union of glass islands comes into its container and leaves it as one
// body, and its members' content, which has no glass of its own, comes and
// goes with it (islands passport, per-change resolution: a union is one
// element; timing: what a match holds is its appearance).

import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/surfaces/island.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart'
    show LiquidGlassLayer;
import 'package:liquid_glass_renderer/src/rendering/liquid_glass.dart'
    show RenderLiquidGlass;
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_blend_group.dart'
    show RenderLiquidGlassBlendGroup;

import 'motion_laws/support/onset.dart' show pumpedSeconds, springProgress;
import 'scenarios/scenario_support.dart';

const double _item = 44;
const double _height = 48;

/// Capsules in a row, each a union named by its first string of 44 x 48
/// items, 12 apart, or [gap] apart, in a container with a spacing of 12; in
/// a MotionLayout when [slides]. Each item's glass is regular, in its tint
/// in [tints].
class const _Bar({
  required final List<(String, List<String>)> capsules,
  final bool slides = false,
  final double gap = 12,
  final bool reduceMotion = false,
  final Map<String, Color> tints = const {},
  final GlassRenderer? renderer,
  final GlassIslandTransition transition = GlassIslandTransition.matched,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Bar> createState() => _BarState();
}

class _BarState() extends State<_Bar> {
  late List<(String, List<String>)> capsules = widget.capsules;
  late Map<String, Color> tints = widget.tints;
  bool clear = false;
  // The union of each item it names, in place of its capsule's.
  Map<String, String?> unions = const {};

  void showUnions(Map<String, String?> next) => setState(() => unions = next);

  void show(List<(String, List<String>)> next) =>
      setState(() => capsules = next);

  void restyle(Map<String, Color> next, {bool clear = false}) => setState(() {
    tints = next;
    this.clear = clear;
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      for (final (index, (name, ids)) in capsules.indexed) ...[
        if (index > 0) SizedBox(key: ValueKey('gap-$name'), width: widget.gap),
        for (final id in ids)
          GlassIsland(
            key: ValueKey(id),
            id: id,
            union: unions.containsKey(id) ? unions[id] : name,
            glass: clear
                ? Glass.clear(tint: tints[id])
                : Glass.regular(tint: tints[id]),
            transition: widget.transition,
            child: SizedBox(
              key: ValueKey('content-$id'),
              width: _item,
              height: _height,
            ),
          ),
      ],
    ];
    return scenarioApp(
      GlassContainer(
        spacing: 12,
        child: widget.slides
            ? MotionLayout(
                layoutBuilder: (context, children) =>
                    Row(mainAxisSize: MainAxisSize.min, children: children),
                children: items,
              )
            : Row(mainAxisSize: MainAxisSize.min, children: items),
      ),
      reduceMotion: widget.reduceMotion,
      prefersCrossFade: false,
      renderer: widget.renderer,
    );
  }
}

/// An island a letter of [letters] in a row, in a MotionLayout when [slides].
class const _Letters(
  final String letters, {
  required final bool slides,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Letters> createState() => _LettersState();
}

class _LettersState() extends State<_Letters> {
  late String letters = widget.letters;
  Map<String, String> unions = const {};

  void show(String next, {Map<String, String> unions = const {}}) =>
      withGlassContainerAnimation(
        () => setState(() {
          letters = next;
          this.unions = unions;
        }),
      );

  @override
  Widget build(BuildContext context) {
    final islands = [
      for (final letter in letters.split(''))
        Padding(
          key: ValueKey(letter),
          padding: const EdgeInsets.all(4),
          child: GlassIsland(
            id: letter,
            union: unions[letter],
            child: SizedBox(
              width: 60,
              height: _height,
              child: Center(child: Text(letter)),
            ),
          ),
        ),
    ];
    Widget row(List<Widget> children) =>
        Row(mainAxisSize: MainAxisSize.min, children: children);
    return GlassPageScaffold(
      child: Center(
        child: GlassContainer(
          spacing: 16,
          child: widget.slides
              ? MotionLayout(
                  layoutBuilder: (context, children) => row(children),
                  children: islands,
                )
              : row(islands),
        ),
      ),
    );
  }
}

_BarState _bar(WidgetTester tester) =>
    tester.state<_BarState>(find.byType(_Bar));

/// The union bodies the container builds, whether they show or not, left
/// to right as their bodies stand, in the container's coordinates.
List<GlassFrame> _unions(WidgetTester tester) => [
  for (final body in tester.probeGlassContainer().unions)
    if (body.frame.rect != Rect.zero) body.frame,
]..sort((a, b) => a.rect!.left.compareTo(b.rect!.left));

/// The bodies the container draws for islands leaving on their own glass.
List<GlassFrame> _ghosts(WidgetTester tester) => [
  for (final body in tester.probeGlassContainer().leaving)
    if (body.isShown) body.frame,
];

/// The island's own body as it draws now, while it draws one.
GlassFrame? _own(WidgetTester tester, String id) =>
    tester.probeGlassContainer().island(find.byKey(ValueKey(id)))?.frame;

/// The liquid glass shape of the union body [body] of [_unions].
RenderLiquidGlass _unionShape(WidgetTester tester, GlassFrame body) {
  final surface = tester
      .widgetList<GlassSurface>(find.byType(GlassSurface))
      .firstWhere((surface) => identical(surface.frame!.value, body));
  RenderLiquidGlass? found;
  void visit(RenderObject node) {
    if (found != null) return;
    if (node is RenderLiquidGlass) {
      found = node;
      return;
    }
    node.visitChildren(visit);
  }

  visit(tester.renderObject(find.byWidget(surface)));
  return found!;
}

Rect _content(WidgetTester tester, String id) =>
    tester.getRect(find.byKey(ValueKey('content-$id')));

/// The opacity at which the container paints each content of a union
/// member that left with no presence owner, read from its paint.
List<double> _memberContents(WidgetTester tester) {
  final canvas = TestRecordingCanvas();
  for (final leaves in tester.allRenderObjects.where(
    (object) => object.runtimeType.toString() == '_RenderMemberLeaves',
  )) {
    leaves.paint(TestRecordingPaintingContext(canvas), Offset.zero);
  }
  return [
    for (final call in canvas.invocations)
      if (call.invocation.memberName == #saveLayer)
        (call.invocation.positionalArguments[1] as Paint).color.a,
  ];
}

Offset _origin(WidgetTester tester) =>
    tester.getTopLeft(find.byType(GlassContainer));

/// The opacity and blur a member's content is drawn with, from the layers
/// right above its own: 1 and 0 where none is pushed, and no opacity where
/// it is not painted.
(double, double) _drawnContent(WidgetTester tester, String id) {
  var child = tester.renderObject(find.byKey(ValueKey('content-$id')));
  Layer? layer;
  for (var parent = child.parent; parent != null; parent = parent.parent) {
    if (!parent.paintsChild(child)) return (0, 0);
    layer ??= child.debugLayer;
    child = parent;
  }
  var opacity = 1.0;
  var blur = 0.0;
  for (var above = layer?.parent; above != null; above = above.parent) {
    switch (above) {
      case OpacityLayer(:final alpha):
        opacity = (alpha ?? 255) / 255;
      case ImageFilterLayer(:final imageFilter?):
        final description = imageFilter.toString();
        expect(description, endsWith(', decal)'), reason: 'a decal blur');
        blur = double.parse(
          RegExp(r'blur\(([0-9.]+),').firstMatch(description)!.group(1)!,
        );
      case TransformLayer():
        break;
      default:
        return (opacity, blur);
    }
  }
  return (opacity, blur);
}

/// The surface the container builds for the one union body.
GlassSurface _unionSurface(WidgetTester tester) => tester.widget<GlassSurface>(
  find.descendant(
    of: find.byType(GlassContainer),
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is GlassSurface &&
          widget.frame is! MotionSelection<GlassFrame> &&
          widget.child is SizedBox,
    ),
  ),
);

const _blue = Color(0xFF0A84FF);
const _red = Color(0xFFFF453A);

void main() {
  for (final (name, turn) in [
    ('turned about its upright', Matrix4.rotationY(0.9)),
    ('turned in the screen', Matrix4.rotationZ(0.3)),
  ]) {
    testWidgets("a union in a container $name has its body over its members' "
        'content', (tester) async {
      await tester.pumpWidget(
        Transform(
          alignment: Alignment.center,
          transform: turn,
          child: const _Bar(
            capsules: [
              ('one', ['a', 'b']),
            ],
            renderer: LiquidGlassRenderer(),
          ),
        ),
      );
      await tester.settleMotion();
      final host = tester.renderObject<RenderBox>(find.byType(GlassContainer));
      final body = tester.allRenderObjects.whereType<RenderLiquidGlass>().first;
      expect(
        MatrixUtils.transformRect(
          body.getTransformTo(host),
          Offset.zero & body.size,
        ),
        within(
          distance: 1e-6,
          from: Offset.zero & const Size(2 * _item, _height),
        ),
      );
    });
  }

  testWidgets("a union born in a cut, under Reduce Motion or in its "
      "container's first frame draws one body in that frame: the "
      'container builds one surface at its bounds, and its members none of '
      'their own', (tester) async {
    // The glass the container's subtree builds where it shows, in the
    // container's coordinates.
    List<Rect> built() => [
      for (final surface in tester.widgetList<GlassSurface>(
        find.descendant(
          of: find.byType(GlassContainer),
          matching: find.byType(GlassSurface),
        ),
      ))
        if (surface.frame!.value
            case GlassFrame(
              :final rect?,
              :final opacity,
            )
            when opacity > 0)
          rect,
    ];
    // The liquid glass shapes the container draws, by the size of each.
    List<Size> shapes() => [
      for (final shape in {
        ...tester.allRenderObjects.whereType<RenderLiquidGlass>(),
      })
        if (shape.visibility > 0) shape.size,
    ];
    const union = Rect.fromLTWH(0, 0, 2 * _item, _height);
    for (final (name, change, reduceMotion, first) in [
      ('first frame', (VoidCallback run) => run(), false, true),
      ('cut', withoutAnimation, false, false),
      ('Reduce Motion', (VoidCallback run) => run(), true, false),
    ]) {
      for (final renderer in const [
        FlatGlassRenderer(),
        LiquidGlassRenderer(),
      ]) {
        final reason = '$name, $renderer';
        await tester.pumpWidget(const SizedBox());
        if (first) {
          await tester.pumpWidget(
            _Bar(
              capsules: const [
                ('a', ['x', 'y']),
              ],
              renderer: renderer,
            ),
          );
        } else {
          await tester.pumpWidget(
            _Bar(
              capsules: const [
                ('a', ['w']),
              ],
              gap: 100,
              reduceMotion: reduceMotion,
              renderer: renderer,
            ),
          );
          await tester.pumpAndSettle();
          change(
            () => _bar(tester).show(const [
              ('b', ['x', 'y']),
            ]),
          );
          await tester.pump();
        }
        expect(_own(tester, 'x'), isNull, reason: reason);
        expect(_own(tester, 'y'), isNull, reason: reason);
        final drawn = GlassContainer.debugDrawn(
          tester.element(find.byType(GlassContainer)),
        );
        expect(drawn.islands, isEmpty, reason: reason);
        if (reduceMotion) continue;
        expect(built(), [union], reason: reason);
        expect(
          [
            for (final frame in drawn.unions)
              if (frame.opacity > 0) frame.rect,
          ],
          [union],
          reason: reason,
        );
        if (renderer is LiquidGlassRenderer) {
          expect(shapes(), [union.size], reason: reason);
        }
      }
    }
  });

  testWidgets('a union materializing out draws apart from the first frame '
      "of its leave: a blend group of its own gathers its body on the group's "
      'layer to its last frame, and its content blurs', (
    tester,
  ) async {
    int layers() => find.byType(LiquidGlassLayer).evaluate().length;
    await tester.pumpWidget(
      const _Bar(
        capsules: [
          ('a', ['x', 'y']),
          ('b', ['z']),
        ],
        gap: 100,
        renderer: LiquidGlassRenderer(),
        transition: GlassIslandTransition.materialize,
      ),
    );
    await tester.pumpAndSettle();
    final kept = _unionShape(tester, _unions(tester).last);
    _bar(tester).show(const [
      ('b', ['z']),
    ]);
    await tester.pump();
    final leaving = _unions(tester).first;
    expect(leaving.apart, isTrue);
    expect(layers(), 1);
    final shape = _unionShape(tester, leaving);
    final gathering = {
      for (final blend
          in tester.allRenderObjects.whereType<RenderLiquidGlassBlendGroup>())
        if (blend.gatheredShapes.contains(shape)) blend,
    };
    expect(gathering, hasLength(1));
    expect(gathering.single.gatheredShapes, isNot(contains(kept)));
    for (var i = 0; i < 8; i++) {
      await tester.pump(glassPumpStep);
      expect(layers(), 1);
      expect(gathering.single.gatheredShapes, contains(shape));
      expect(gathering.single.gatheredShapes, isNot(contains(kept)));
    }
  });

  testWidgets("under its container's Reduce Motion a union born whole and "
      'one leaving whole take the reduced appearance from their first frame: '
      'no blur, whatever the platform says', (tester) async {
    addTearDown(() => MotionTraits.debugPlatformOverride = null);
    MotionTraits.debugPlatformOverride = const MotionTraits();
    await tester.pumpWidget(
      const _Bar(
        capsules: [
          ('a', ['w']),
        ],
        gap: 100,
        reduceMotion: true,
        transition: GlassIslandTransition.materialize,
      ),
    );
    await tester.pumpAndSettle();
    _bar(tester).show(const [
      ('a', ['w']),
      ('b', ['x', 'y']),
    ]);
    await tester.pump();
    for (var frame = 0; frame < 12; frame++) {
      expect(_unions(tester), hasLength(2), reason: 'frame $frame');
      expect(_unions(tester).last.blur, 0, reason: 'frame $frame');
      await tester.pump(glassPumpStep);
    }
    await tester.pumpAndSettle();
    _bar(tester).show(const [
      ('a', ['w']),
    ]);
    await tester.pump();
    for (var frame = 0; frame < 12; frame++) {
      for (final union in _unions(tester)) {
        expect(union.blur, 0, reason: 'frame $frame');
      }
      await tester.pump(glassPumpStep);
    }
  });

  testWidgets('a container that moves in the tree the frame after a cut took a '
      'union out of it draws the unions it has', (tester) async {
    final container = GlobalKey();
    late StateSetter setState;
    var names = ['a', 'b'];
    var moved = false;
    await tester.pumpWidget(
      scenarioApp(
        StatefulBuilder(
          builder: (context, set) {
            setState = set;
            final glass = GlassContainer(
              key: container,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final name in names)
                    GlassIsland(
                      key: ValueKey(name),
                      id: name,
                      union: name,
                      child: const SizedBox(width: _item, height: _height),
                    ),
                ],
              ),
            );
            return moved ? RepaintBoundary(child: glass) : glass;
          },
        ),
      ),
    );
    await tester.settleMotion();
    withoutAnimation(() => setState(() => names = ['a']));
    await tester.pump(glassPumpStep);
    setState(() => moved = true);
    await tester.pump(glassPumpStep);
    expect(tester.takeException(), isNull);
    await tester.settleMotion();
    expect(_unions(tester), hasLength(1));
  });

  testWidgets('members joining a union inside the layout of a lazy list or '
      'a layout builder draw one body', (tester) async {
    for (final lazy in [true, false]) {
      final members = [
        for (final id in ['x', 'y'])
          GlassIsland(
            key: ValueKey(id),
            union: 'u',
            child: const SizedBox(width: _item, height: _height),
          ),
      ];
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: GlassTestScope(
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 2 * _item,
                height: 200,
                child: GlassContainer(
                  child: lazy
                      ? ListView.builder(
                          itemCount: 1,
                          itemBuilder: (context, _) => Row(children: members),
                        )
                      : LayoutBuilder(
                          builder: (context, _) => Row(children: members),
                        ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'lazy: $lazy');
      expect(_own(tester, 'x'), isNull, reason: 'lazy: $lazy');
      expect(_unions(tester), hasLength(1), reason: 'lazy: $lazy');
    }
  });

  testWidgets('a union whose members all come in together grows out of the '
      'neighbour beside it as one body, from a fifth of the smaller size at '
      "that neighbour's center, held for the stagger, while the neighbour "
      "swells and is pushed toward it; the members' own glass never shows, "
      'and their content grows from a fifth of its size at its own center, '
      'blurred 10, held with the body', (tester) async {
    await tester.pumpWidget(
      const _Bar(
        capsules: [
          ('a', ['x']),
        ],
      ),
    );
    await tester.pump();
    final x = _content(tester, 'x');
    _bar(tester).show(const [
      ('a', ['x']),
      ('b', ['y', 'z']),
    ]);
    await tester.pump();
    for (final id in ['y', 'z']) {
      expect(_own(tester, id)?.opacity ?? 0, lessThan(0.01), reason: id);
    }
    await tester.pump(glassPumpStep);
    final y = _content(tester, 'y');
    expect(y.width, moreOrLessEquals(_item / 5));
    expect(y.height, moreOrLessEquals(_height / 5));
    expect(y.center.dx, moreOrLessEquals(x.right + 12 + _item / 2));
    expect(y.center.dy, moreOrLessEquals(x.center.dy));
    final unions = _unions(tester);
    expect(unions, hasLength(2));
    final born = unions.last;
    expect(born.opacity, 1);
    expect(born.rect!.width, lessThan(_item / 2));
    expect(born.rect!.center.dx, lessThan(x.right - _origin(tester).dx + 12));
    expect(_drawnContent(tester, 'y').$1, 0);
    final hold = GlassContainerVariant.standard.stagger(
      const Offset(_item + 12 + _item - _item / 2, 0),
      const Size(_item + 12 + 2 * _item, _height),
    );
    expect(hold, moreOrLessEquals(0.3));
    var widest = 1.0;
    var pushed = 0.0;
    var shownAt = double.nan;
    var blurred = 0.0;
    final heldAt = born.rect!.width;
    for (var i = 2; i < 50; i++) {
      await tester.pump(glassPumpStep);
      final [a, b] = _unions(tester);
      if (a.scaleX > widest) widest = a.scaleX;
      final left = a.rect!.center.dx - a.rect!.width * a.scaleX / 2;
      if (left > pushed) pushed = left;
      expect(b.opacity, 1, reason: 'frame $i');
      final (shown, blur) = _drawnContent(tester, 'y');
      if (shownAt.isNaN && shown > 0.01) {
        shownAt = pumpedSeconds(i);
        blurred = blur;
      }
      if (shownAt.isNaN) {
        // As much as its neighbour swells.
        expect(b.rect!.width, lessThan(heldAt * 1.4), reason: 'frame $i');
      }
    }
    expect(shownAt, inInclusiveRange(hold, hold + 0.05));
    expect(blurred, inInclusiveRange(8, 10));
    expect(widest, greaterThan(1.05));
    expect(pushed, greaterThan(1));
    await tester.pumpAndSettle();
    expect(_content(tester, 'y').size, const Size(_item, _height));
    expect(_drawnContent(tester, 'y'), (1.0, 0.0));
    expect(
      _unions(tester).last.rect!.shift(_origin(tester)),
      _content(tester, 'y').expandToInclude(_content(tester, 'z')),
    );
  });

  testWidgets('a union whose members all come in beyond the spacing '
      'materializes as one body: from nothing, 16 points larger on each side '
      'and blurred 10, apart from its neighbours, its content fading in with '
      'it; a change that cuts unmatched islands shows it at once, as does one '
      'without animation', (tester) async {
    for (final (index, change) in <void Function(VoidCallback)>[
      (changes) => changes(),
      (changes) => withGlassContainerAnimation(
        changes,
        change: const GlassContainerChange(cutsUnmatchedInserts: true),
      ),
      withoutAnimation,
    ].indexed) {
      MotionClock.debugReset();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        const _Bar(
          gap: 40,
          capsules: [
            ('a', ['x']),
          ],
        ),
      );
      await tester.pump();
      change(
        () => _bar(tester).show(const [
          ('a', ['x']),
          ('b', ['y', 'z']),
        ]),
      );
      await tester.pump();
      await tester.pump(glassPumpStep);
      final born = _unions(tester).last;
      if (index > 0) {
        expect(born.opacity, 1, reason: '$index');
        expect(born.scaleX, 1, reason: '$index');
        expect(_content(tester, 'y').width, _item, reason: '$index');
        continue;
      }
      expect(born.opacity, lessThan(0.2));
      expect(born.apart, isTrue);
      expect(born.scaleX, greaterThan(1 + 14 / (2 * _item)));
      expect(born.scaleX, lessThan(1 + 16 / (2 * _item) + 1e-9));
      expect(born.blur, greaterThan(8));
      final (opacity, blur) = _drawnContent(tester, 'y');
      expect(opacity, lessThan(0.2));
      expect(blur, greaterThan(8));
      expect(_content(tester, 'y').width, greaterThan(_item));
      await tester.pumpAndSettle();
      final rest = _unions(tester).last;
      expect(rest.opacity, 1);
      expect(rest.apart, isFalse);
      expect(_content(tester, 'y').width, _item);
    }
  });

  testWidgets('the last members of a union leave as one body: it shrinks '
      'into the neighbour beside it, which swells; with no presence owner '
      'their content leaves as images the container draws, with no glass of '
      'their own, and the union goes once its body has gone', (tester) async {
    await tester.pumpWidget(
      const _Bar(
        capsules: [
          ('a', ['x']),
          ('b', ['y', 'z']),
        ],
      ),
    );
    await tester.pump();
    final before = _unions(tester).last;
    final snapshots = debugGlassIslandSnapshots;
    _bar(tester).show(const [
      ('a', ['x']),
    ]);
    await tester.pump();
    expect(debugGlassIslandSnapshots, snapshots + 2);
    var widest = 1.0;
    for (var i = 0; i < 12; i++) {
      await tester.pump(glassPumpStep);
      expect(_ghosts(tester), isEmpty);
      final unions = _unions(tester);
      expect(unions, hasLength(2));
      if (unions.first.scaleX > widest) widest = unions.first.scaleX;
    }
    final leaving = _unions(tester).last;
    expect(leaving.rect!.width, lessThan(before.rect!.width / 2));
    expect(leaving.rect!.center.dx, lessThan(before.rect!.center.dx));
    expect(leaving.opacity, lessThan(0.5));
    expect(widest, greaterThan(1.05));
    await tester.pumpAndSettle();
    expect(_unions(tester), hasLength(1));
  });

  // Read off iOS 27.2 as a page with more groups is popped: a capsule whose own
  // items change swells no more where the group beside it goes into it too.
  testWidgets('a union whose items change as another shrinks into it swells '
      'once, as far as by either alone', (tester) async {
    Future<double> widest(
      List<String> before,
      List<String> after, {
      required bool alone,
    }) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _Bar(
          capsules: [
            ('a', before),
            ('b', const ['z']),
          ],
        ),
      );
      await tester.pump();
      _bar(tester).show([
        ('a', after),
        if (!alone) ('b', const ['z']),
      ]);
      var widest = 1.0;
      for (var i = 0; i < 30; i++) {
        await tester.pump(glassPumpStep);
        widest = math.max(widest, _unions(tester).first.scaleX);
      }
      await tester.pumpAndSettle();
      return widest;
    }

    final beside = await widest(['x'], ['x'], alone: true);
    final own = await widest(['x'], ['y'], alone: false);
    final both = await widest(['x'], ['y'], alone: true);
    expect(beside, greaterThan(1.05));
    expect(own, moreOrLessEquals(beside, epsilon: 0.001));
    expect(both, moreOrLessEquals(beside, epsilon: 0.001));
  });

  testWidgets("the content of a union's last members leaving with no "
      "presence owner fades on the container's traits, whatever the "
      "platform's setting", (tester) async {
    addTearDown(() => MotionTraits.debugPlatformOverride = null);
    Future<List<double>> fades({
      required bool reduceMotion,
      required bool platformReduces,
    }) async {
      MotionTraits.debugPlatformOverride = MotionTraits(
        reduceMotion: platformReduces,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _Bar(
          capsules: const [
            ('a', ['x']),
            ('b', ['y', 'z']),
          ],
          reduceMotion: reduceMotion,
        ),
      );
      await tester.pump();
      _bar(tester).show(const [
        ('a', ['x']),
      ]);
      await tester.pump();
      final opacities = <double>[];
      for (var i = 0; i < 12; i++) {
        await tester.pump(glassPumpStep);
        opacities.addAll(_memberContents(tester));
      }
      return opacities;
    }

    final reduced = await fades(reduceMotion: true, platformReduces: false);
    expect(reduced, isNotEmpty);
    expect(
      await fades(reduceMotion: true, platformReduces: true),
      reduced,
    );
    final full = await fades(reduceMotion: false, platformReduces: false);
    expect(full, isNot(reduced));
    expect(await fades(reduceMotion: false, platformReduces: true), full);
  });

  testWidgets('the last members of a union in a MotionLayout leave as one '
      'body with their content live, shrinking with it, and the layout keeps '
      'them built until the body has gone', (tester) async {
    await tester.pumpWidget(
      const _Bar(
        slides: true,
        capsules: [
          ('a', ['x']),
          ('b', ['y', 'z']),
        ],
      ),
    );
    await tester.pump();
    final y = _content(tester, 'y');
    final snapshots = debugGlassIslandSnapshots;
    withGlassContainerAnimation(
      () => _bar(tester).show(const [
        ('a', ['x']),
      ]),
    );
    await tester.pump();
    await tester.pumpMotionFrames(6);
    final shrinking = _content(tester, 'y');
    expect(shrinking.width, inExclusiveRange(_item / 5, _item));
    expect(shrinking.center.dx, lessThan(y.center.dx));
    expect(_drawnContent(tester, 'y').$1, inExclusiveRange(0, 1));
    await tester.pumpMotionFrames(30);
    expect(find.byKey(const ValueKey('y')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('y')), findsNothing);
    expect(_unions(tester), hasLength(1));
    expect(debugGlassIslandSnapshots, snapshots);
  });

  testWidgets("a container's only union leaving whole from a MotionLayout "
      'lets its members go once their content has gone, also under Reduce '
      'Motion', (tester) async {
    for (final reduceMotion in [false, true]) {
      MotionClock.debugReset();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _Bar(
          slides: true,
          reduceMotion: reduceMotion,
          capsules: const [
            ('b', ['y', 'z']),
          ],
        ),
      );
      await tester.pump();
      withGlassContainerAnimation(() => _bar(tester).show(const []));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('y')),
        findsNothing,
        reason: 'reduceMotion: $reduceMotion',
      );
      expect(_unions(tester), isEmpty, reason: 'reduceMotion: $reduceMotion');
    }
  });

  testWidgets('a union that leaves whole and one born whole in its place in '
      'the same change cross-morph as two islands do: the new body grows out '
      'of the leaving one, from its own center with no hold, and swells as '
      'the leaving body shrinks into it; the union beside them does not '
      'react, with a presence owner and without', (tester) async {
    for (final slides in [false, true]) {
      MotionClock.debugReset();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _Bar(
          slides: slides,
          capsules: const [
            ('a', ['x']),
            ('b', ['y', 'z']),
          ],
        ),
      );
      await tester.pump();
      final before = _unions(tester).last.rect!;
      withGlassContainerAnimation(
        () => _bar(tester).show(const [
          ('a', ['x']),
          ('c', ['p', 'q']),
        ]),
      );
      await tester.pump();
      await tester.pump(glassPumpStep);
      final bodies = _unions(tester);
      expect(bodies, hasLength(3), reason: 'slides: $slides');
      final born = bodies.firstWhere(
        (body) => body.rect!.width < before.width / 2 - 1,
      );
      expect(
        born.rect!.center.dx,
        moreOrLessEquals(before.center.dx, epsilon: 1),
        reason: 'slides: $slides',
      );
      var swell = 1.0;
      var neighbour = 1.0;
      var shown = false;
      for (var i = 0; i < 30; i++) {
        await tester.pump(glassPumpStep);
        final frames = _unions(tester);
        if (frames.first.scaleX > neighbour) neighbour = frames.first.scaleX;
        final last = frames.where((body) => body.opacity > 0.9).lastOrNull;
        if (last != null && last.rect!.left > frames.first.rect!.right) {
          shown = true;
          if (last.scaleX > swell) swell = last.scaleX;
        }
        if (i == 5) {
          expect(
            _drawnContent(tester, 'p').$1,
            greaterThan(0.2),
            reason: 'no hold, slides: $slides',
          );
        }
      }
      expect(shown, isTrue, reason: 'slides: $slides');
      expect(swell, greaterThan(1.01), reason: 'slides: $slides');
      expect(neighbour, 1, reason: 'slides: $slides');
      await tester.pumpAndSettle();
      expect(_unions(tester), hasLength(2), reason: 'slides: $slides');
    }
  });

  testWidgets('a member that joins in a change that matches nothing '
      'materializes its content in place, larger and blurred, with no hold; '
      'one that also cuts unmatched islands shows it at once', (tester) async {
    for (final cuts in [false, true]) {
      MotionClock.debugReset();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        const _Bar(
          capsules: [
            ('b', ['y']),
          ],
        ),
      );
      await tester.pump();
      final y = _content(tester, 'y');
      withGlassContainerAnimation(
        () => _bar(tester).show(const [
          ('b', ['y', 'z']),
        ]),
        change: GlassContainerChange(
          matches: false,
          cutsUnmatchedInserts: cuts,
        ),
      );
      await tester.pump();
      await tester.pump(glassPumpStep);
      final z = _content(tester, 'z');
      final (opacity, blur) = _drawnContent(tester, 'z');
      if (cuts) {
        expect(z.size, const Size(_item, _height));
        expect((opacity, blur), (1.0, 0.0));
        continue;
      }
      expect(z.width, greaterThan(_item));
      expect(z.center.dx, moreOrLessEquals(y.right + _item / 2, epsilon: 1));
      expect(opacity, inExclusiveRange(0, 0.5));
      expect(blur, greaterThan(5));
      await tester.pumpAndSettle();
      expect(_content(tester, 'z').size, const Size(_item, _height));
    }
  });

  testWidgets('a member back while its union leaves whole turns the body '
      'around from where it stands, and its content grows again', (
    tester,
  ) async {
    await tester.pumpWidget(
      const _Bar(
        slides: true,
        capsules: [
          ('a', ['x']),
          ('b', ['y']),
        ],
      ),
    );
    await tester.pump();
    final rest = _unions(tester).last.rect!;
    withGlassContainerAnimation(
      () => _bar(tester).show(const [
        ('a', ['x']),
      ]),
    );
    await tester.pump();
    await tester.pumpMotionFrames(6);
    final leaving = _unions(tester).last;
    expect(leaving.rect!.width, lessThan(rest.width - 2));
    final shrunk = _content(tester, 'y').width;
    withGlassContainerAnimation(
      () => _bar(tester).show(const [
        ('a', ['x']),
        ('b', ['y']),
      ]),
    );
    await tester.pump();
    final back = _unions(tester).last;
    expect(back.rect!.width, moreOrLessEquals(leaving.rect!.width, epsilon: 4));
    expect(_content(tester, 'y').width, moreOrLessEquals(shrunk, epsilon: 4));
    await tester.pumpAndSettle();
    expect(_unions(tester).last.rect, rest);
    expect(_unions(tester).last.opacity, 1);
    expect(_content(tester, 'y').width, _item);
  });

  testWidgets('members back in any frame after their union left whole draw one '
      'body again, their glass changed or not', (tester) async {
    const both = [
      ('a', ['x']),
      ('b', ['y', 'z']),
    ];
    for (final tint in [null, _red]) {
      for (var frames = 1; frames < 80; frames++) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(const _Bar(slides: true, capsules: both));
        await tester.pump();
        withGlassContainerAnimation(
          () => _bar(tester).show(const [
            ('a', ['x']),
          ]),
        );
        await tester.pumpMotionFrames(frames);
        withGlassContainerAnimation(
          () => _bar(tester)
            ..show(both)
            ..restyle({'y': ?tint, 'z': ?tint}),
        );
        await tester.pumpAndSettle();
        expect(
          (_own(tester, 'y'), _own(tester, 'z'), _unions(tester).length),
          (null, null, 2),
          reason: 'back after $frames frames, tint $tint',
        );
      }
    }
  });

  testWidgets('a member back while its content shrinks into its union grows '
      'again from where it is, with no jump', (tester) async {
    await tester.pumpWidget(
      const _Bar(
        slides: true,
        capsules: [
          ('b', ['y', 'z']),
        ],
      ),
    );
    await tester.pump();
    final z = _content(tester, 'z');
    withGlassContainerAnimation(
      () => _bar(tester).show(const [
        ('b', ['y']),
      ]),
    );
    await tester.pump();
    await tester.pumpMotionFrames(8);
    final shrinking = _content(tester, 'z');
    expect(shrinking.width, lessThan(_item - 2));
    withGlassContainerAnimation(
      () => _bar(tester).show(const [
        ('b', ['y', 'z']),
      ]),
    );
    await tester.pump();
    final back = _content(tester, 'z');
    expect(back.width, moreOrLessEquals(shrinking.width, epsilon: 2));
    await tester.pumpAndSettle();
    expect(_content(tester, 'z'), z);
    expect(_drawnContent(tester, 'z'), (1.0, 0.0));
  });

  testWidgets('under Reduce Motion a member that joins shows its content at '
      "its full size, opaque and sharp, sliding in from the union's end with "
      'no hold', (tester) async {
    await tester.pumpWidget(
      const _Bar(
        reduceMotion: true,
        capsules: [
          ('b', ['y']),
        ],
      ),
    );
    await tester.pump();
    final y = _content(tester, 'y');
    _bar(tester).show(const [
      ('b', ['y', 'z']),
    ]);
    await tester.pump();
    final start = _content(tester, 'z');
    expect(start.size, const Size(_item, _height));
    expect(start.left, lessThan(y.right));
    expect(_drawnContent(tester, 'z'), (1.0, 0.0));
    await tester.pumpAndSettle();
    expect(_content(tester, 'z').left, moreOrLessEquals(y.right));
  });

  testWidgets("a tint that changes alone on a union's first member mixes the "
      "union's body to it frame by frame on the container's spring, with no "
      'new body; without animation, or with the glass turning clear, it '
      'snaps in the frame of the change', (tester) async {
    const capsules = [
      ('a', ['a', 'b']),
    ];
    await tester.pumpWidget(
      const _Bar(capsules: capsules, tints: {'a': _blue}),
    );
    await tester.pump();
    expect(_unions(tester).single.tint, _blue);
    final body = _unionSurface(tester);

    _bar(tester).restyle(const {'a': _red});
    await tester.pump();
    expect(_unions(tester).single.tint, _blue);
    final spring = GlassContainerVariant.standard.spring;
    for (var i = 1; i <= 12; i++) {
      await tester.pump(glassPumpStep);
      final p = springProgress(spring, pumpedSeconds(i)).clamp(0.0, 1.0);
      final expected = Color.lerp(_blue, _red, p)!;
      final tint = _unions(tester).single.tint!;
      expect(tint.r, moreOrLessEquals(expected.r, epsilon: 1e-6), reason: '$i');
      expect(tint.b, moreOrLessEquals(expected.b, epsilon: 1e-6), reason: '$i');
      expect(identical(_unionSurface(tester), body), isTrue, reason: '$i');
    }
    await tester.pumpAndSettle();
    expect(_unions(tester).single.tint, _red);

    withoutAnimation(() => _bar(tester).restyle(const {'a': _blue}));
    await tester.pump();
    expect(_unions(tester).single.tint, _blue);

    _bar(tester).restyle(const {'a': _red}, clear: true);
    await tester.pump();
    expect(_unions(tester).single.tint, _red);
    expect(_unionSurface(tester).glass.isClear, isTrue);
  });

  testWidgets("islands freed of a tinted union turn from the union's tint into "
      'their own', (tester) async {
    await tester.pumpWidget(
      const _Bar(
        capsules: [
          ('one', ['a', 'b', 'c']),
        ],
        tints: {'a': _blue},
      ),
    );
    await tester.settleMotion();
    withGlassContainerAnimation(
      () => _bar(tester).showUnions(const {'a': null, 'b': null, 'c': null}),
    );
    await tester.pump(glassPumpStep);
    var alpha = _own(tester, 'b')!.tint?.a ?? 0;
    expect(alpha, moreOrLessEquals(_blue.a, epsilon: 0.02));
    for (var i = 0; i < 60; i++) {
      await tester.pump(glassPumpStep);
      final next = _own(tester, 'b')!.tint?.a ?? 0;
      expect(next, moreOrLessEquals(alpha, epsilon: 0.15), reason: 'frame $i');
      alpha = next;
    }
    expect(alpha, moreOrLessEquals(0, epsilon: 0.01));
  });

  testWidgets('a container may move in the frame after its last union was cut '
      'out of it', (tester) async {
    final container = GlobalKey();
    final controller = GlassContainerController();
    Widget app({required bool shown, required bool moved}) {
      final bar = GlassContainer(
        key: container,
        controller: controller,
        spacing: 12,
        child: Center(
          child: shown
              ? const GlassIsland(
                  union: 'bar',
                  child: SizedBox(width: _item, height: _height),
                )
              : null,
        ),
      );
      return scenarioApp(
        moved ? Padding(padding: EdgeInsets.zero, child: bar) : bar,
      );
    }

    await tester.pumpWidget(app(shown: true, moved: false));
    await tester.settleMotion();
    controller.cut();
    await tester.pumpWidget(app(shown: false, moved: false));
    await tester.pumpWidget(app(shown: false, moved: true));
    expect(tester.takeException(), isNull);
    await tester.settleMotion();
    expect(
      [
        for (final body
            in tester.probeGlassContainer(find.byKey(container)).unions)
          if (body.isShown) body.rect,
      ],
      isEmpty,
    );
  });

  testWidgets('a union whose members leave the container as others leave it '
      'goes on as the islands it is left to: no glass of its own fades under '
      'theirs', (tester) async {
    final row = ValueNotifier<Map<String, String?>>(const {});
    addTearDown(row.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassContainer(
            spacing: 16,
            child: ValueListenableBuilder(
              valueListenable: row,
              builder: (_, row, _) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final MapEntry(key: id, value: union) in row.entries)
                    GlassIsland(
                      key: ValueKey(id),
                      id: id,
                      union: union,
                      child: const SizedBox(width: 60, height: 48),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    // Where the glass of each body shows, from the left on screen, with the
    // island whose own it is, or null for a body of the container.
    List<(Object?, double, double)> bodies() => [
      for (final element in find.byType(GlassSurface).evaluate())
        if ((element.widget as GlassSurface).frame?.value
            case GlassFrame(
              rect: final rect?,
              :final opacity,
            )
            when opacity > 0)
          () {
            final box = element.renderObject! as RenderBox;
            final island = element
                .findAncestorWidgetOfExactType<GlassIsland>()
                ?.id;
            final left = box.localToGlobal(Offset(rect.left, 0)).dx;
            return (island, left, rect.width);
          }(),
    ];

    for (final freed in [
      ['a'],
      ['b'],
      ['c'],
      ['b', 'c'],
    ]) {
      withoutAnimation(
        () => row.value = const {'a': 'one', 'b': 'one', 'c': 'one'},
      );
      await tester.settleMotion();
      final left = tester.getTopLeft(find.byKey(const ValueKey('a'))).dx;
      row.value = {for (final id in freed) id: null};
      await tester.pump();
      final first = bodies();
      expect(first.map((body) => body.$1), freed);
      expect(first.first.$2, moreOrLessEquals(left), reason: '$freed');
      expect(
        first.fold<double>(0, (sum, body) => sum + body.$3),
        moreOrLessEquals(180),
        reason: '$freed',
      );
      for (var i = 0; i < 20; i++) {
        await tester.pump(glassPumpStep);
        expect(bodies().map((body) => body.$1), everyElement(isNotNull));
      }
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('islands freed of a union whose body goes on as another split '
      'off it as off one that keeps a member', (tester) async {
    Future<List<List<GlassFrame?>>> freed(String kept) async {
      await tester.pumpWidget(
        _Bar(
          key: UniqueKey(),
          capsules: const [
            ('one', ['a', 'b', 'c']),
          ],
        ),
      );
      await tester.settleMotion();
      withGlassContainerAnimation(
        () => _bar(tester).showUnions({'a': kept, 'b': null, 'c': null}),
      );
      final frames = <List<GlassFrame?>>[];
      for (var i = 0; i < 40; i++) {
        await tester.pump(glassPumpStep);
        frames.add([_own(tester, 'b'), _own(tester, 'c')]);
      }
      return frames;
    }

    final split = await freed('one');
    // Each comes in dense, small inside the body it leaves.
    for (final body in split.first) {
      expect(body!.opacity, 1);
      expect(body.rect!.width, lessThan(_item / 2));
    }
    for (final body in split.last) {
      expect(body!.opacity, 1);
      expect(body.rect?.width ?? _item, moreOrLessEquals(_item, epsilon: 1));
    }
    for (final (i, frame) in (await freed('another')).indexed) {
      for (final (j, body) in frame.indexed) {
        final as = split[i][j]!;
        expect(body!.rect, rectMoreOrLessEquals(as.rect!, epsilon: 1e-6));
        expect(body.opacity, moreOrLessEquals(as.opacity, epsilon: 1e-6));
      }
    }
  });

  testWidgets('a union that forms as one of its islands still grows out of its '
      'neighbour draws from the first of them', (tester) async {
    await tester.pumpWidget(
      const _Bar(
        capsules: [
          ('one', ['a', 'b']),
        ],
      ),
    );
    final bar = _bar(tester)
      ..showUnions(const {'a': null, 'b': null, 'c': null});
    await tester.settleMotion();
    withGlassContainerAnimation(
      () => bar.show(const [
        ('one', ['a', 'b', 'c']),
      ]),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(glassPumpStep);
    }
    final stood = tester
        .probeGlassContainer()
        .island(find.byKey(const ValueKey('a')))!
        .rect;
    withGlassContainerAnimation(() => bar.showUnions(const {}));
    await tester.pump(glassPumpStep);
    final union = tester.probeGlassContainer().unions.single;
    expect(union.opacity, 1);
    expect(union.rect, rectMoreOrLessEquals(stood, epsilon: 1));
    await tester.settleMotion();
    expect(
      tester.probeGlassContainer().unions.single.rect.width,
      moreOrLessEquals(3 * _item),
    );
  });

  testWidgets('content that comes in with its union in a still page is read '
      'once the page moves again', (tester) async {
    final semantics = tester.ensureSemantics();
    final page = ValueNotifier((shown: false, still: false, labels: 1));
    addTearDown(page.dispose);
    await tester.pumpWidget(
      scenarioApp(
        ValueListenableBuilder(
          valueListenable: page,
          builder: (context, page, _) => TickerMode(
            enabled: !page.still,
            child: GlassContainer(
              spacing: 12,
              child: page.shown
                  ? GlassIsland(
                      union: 'u',
                      child: Text('in ${page.labels}'),
                    )
                  : const SizedBox(width: _item, height: _height),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    page.value = (shown: false, still: true, labels: 1);
    await tester.pump();
    page.value = (shown: true, still: true, labels: 1);
    for (var i = 0; i < 12; i++) {
      await tester.pump(glassPumpStep);
      expect(tester.takeException(), isNull, reason: 'frame $i');
      page.value = (shown: true, still: true, labels: 2 + i);
    }
    page.value = (shown: true, still: false, labels: 1);
    await tester.settleMotion();
    expect(find.semantics.byLabel('in 1'), findsOne);
    semantics.dispose();
  });

  testWidgets('a member that joins a union while the row still takes it in '
      'keeps its content where it was drawn', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    // In the frames named, the item still flies to its place, which the
    // change that joins it to a union moves once more.
    for (final slides in [false, true]) {
      for (final frames in [4, 17, 22]) {
        final row = GlobalKey<_LettersState>();
        await tester.pumpWidget(
          GlassTestApp(
            home: _Letters('abc', slides: slides, key: row),
          ),
        );
        await tester.settleMotion();
        final probe = GlassContinuityProbe(tester);
        await probe.pump(3);
        row.currentState!.show('bcd');
        await probe.pump(frames);
        row.currentState!.show('abcd', unions: {'c': 'two', 'd': 'two'});
        await probe.pump(60);
        expect(
          probe.takeJumps(),
          isEmpty,
          reason: 'slides $slides, joined after $frames frames',
        );
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  group('nothing drawn jumps as', () {
    const one = {'a': 'one', 'b': 'one', 'c': 'one', 'd': 'one'};
    const pairs = {'a': 'one', 'b': 'one', 'c': 'two', 'd': 'two'};
    const front = {'a': 'one', 'b': 'one'};
    const none = <String, String>{};
    // Each step, its letters and unions, and the frames it runs.
    for (final (name, slides, start, steps) in [
      (
        'an island that split off its union leaves with its glass',
        true,
        ('abcd', front),
        [('abcd', none, 14), ('acd', none, 60)],
      ),
      (
        'an island leaves while its content is on its way into a union',
        true,
        ('abcd', none),
        [('bcd', one, 5), ('bd', one, 60)],
      ),
      (
        'an island that still materializes alone joins a union',
        false,
        ('', none),
        [('a', none, 9), ('a', front, 60)],
      ),
      (
        'an island nearly at rest joins a union as its row moves',
        true,
        ('ac', front),
        [('cd', front, 41), ('bcd', front, 23), ('abcd', one, 60)],
      ),
      (
        'an island leaves a union while its identity flies',
        true,
        ('ac', none),
        [('acd', front, 9), ('acd', one, 13), ('ac', one, 60)],
      ),
      (
        'layout moves an island whose content had nearly come in',
        true,
        ('abcd', one),
        [('abc', one, 6), ('abcd', one, 19), ('abd', none, 60)],
      ),
      (
        'a union that still fades in is left to its one island',
        false,
        ('ab', one),
        [('abc', pairs, 15), ('abc', front, 60)],
      ),
      (
        'an island that swelled before it joined a union has its glass',
        false,
        ('bd', none),
        [('abd', none, 6), ('ab', one, 7), ('b', none, 60)],
      ),
      (
        'an island joins a union again while its glass still goes into one',
        true,
        ('abcd', front),
        [('bcd', pairs, 6), ('bd', one, 60)],
      ),
      (
        'a union ends before its body reached a member',
        true,
        ('abd', none),
        [('ab', one, 2), ('ab', none, 60)],
      ),
    ]) {
      testWidgets(name, (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final row = GlobalKey<_LettersState>();
        await tester.pumpWidget(
          GlassTestApp(
            home: _Letters(start.$1, slides: slides, key: row),
          ),
        );
        row.currentState!.show(start.$1, unions: start.$2);
        await tester.settleMotion();
        final probe = GlassContinuityProbe(tester);
        await probe.pump(3);
        for (final (letters, unions, frames) in steps) {
          row.currentState!.show(letters, unions: unions);
          await probe.pump(1);
          for (final surface in tester.widgetList<GlassSurface>(
            find.byType(GlassSurface),
          )) {
            final width = surface.frame?.value.rect?.width ?? 0;
            expect(width, isNonNegative);
          }
          await probe.pump(frames - 1);
        }
        expect(probe.takeJumps(), isEmpty);
      });
    }
  });

  testWidgets('an island that comes back as another widget while the image of '
      'its content still leaves goes on from there, and shows once', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    const one = {'a': 'one', 'b': 'one', 'c': 'one'};
    const none = <String, String>{};
    // Whether the unions it left and came back to stand, and whether it had
    // just split off its union as it left.
    for (final (name, before, left, back) in [
      ('in its union', one, one, one),
      ('out of its union', one, none, none),
      ('split off, back in a union', one, none, one),
    ]) {
      final row = GlobalKey<_LettersState>();
      await tester.pumpWidget(
        GlassTestApp(home: _Letters('abc', slides: false, key: row)),
      );
      row.currentState!.show('abc', unions: before);
      await tester.settleMotion();
      final probe = GlassContinuityProbe(tester);
      await probe.pump(3);
      if (left != before) {
        row.currentState!.show('abc', unions: left);
        await probe.pump(4);
      }
      row.currentState!.show('bc', unions: left);
      await probe.pump(6);
      row.currentState!.show('abc', unions: back);
      for (var i = 0; i < 60; i++) {
        await probe.pump(1);
        expect(
          probe.drawn.where(
            (draw) =>
                draw.startsWith('image (_RenderMemberLeaves') &&
                !draw.contains('opacity 0.0'),
          ),
          isEmpty,
          reason: '$name, frame $i',
        );
      }
      if (back == one && left == one) {
        expect(probe.takeJumps(), isEmpty, reason: name);
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  // A centred row of islands closes up as one leaves it, so its box moves by
  // half the island's place in one frame.
  for (final (:name, :first, :last, :back) in [
    (name: 'freed of its union', first: 'one', last: null, back: false),
    (name: 'back in its union', first: 'one', last: 'one', back: true),
  ]) {
    testWidgets('content of an island $name leaves a row that closes up from '
        'where it stands', (tester) async {
      late StateSetter set;
      String? union = first;
      var ids = back ? ['b', 'c', 'd'] : ['a', 'b', 'c', 'd'];
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(
            child: StatefulBuilder(
              builder: (_, setState) {
                set = setState;
                return GlassContainer(
                  spacing: 16,
                  child: MotionLayout(
                    layoutBuilder: (_, children) =>
                        Row(mainAxisSize: .min, children: children),
                    children: [
                      for (final id in ids)
                        Padding(
                          key: ValueKey(id),
                          padding: const .all(4),
                          child: GlassIsland(
                            id: id,
                            union: 'ab'.contains(id) ? union : null,
                            child: SizedBox(
                              width: 60,
                              height: 48,
                              child: Center(child: Text(id)),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.settleMotion();
      void change(VoidCallback values) =>
          withGlassContainerAnimation(() => set(values));
      if (back) {
        change(() => union = null);
        await tester.pumpMotionFrames(24);
        change(() => ids = ['a', 'b', 'c', 'd']);
        await tester.pumpMotionFrames(3);
      }
      change(() => union = first);
      await tester.pumpMotionFrames(24);
      change(() => union = last);
      await tester.pumpMotionFrames(5);

      final was = tester.getCenter(find.text('a')).dx;
      change(() => ids = ['b', 'c', 'd']);
      await tester.pump(glassPumpStep);
      expect(
        tester.getCenter(find.text('a')).dx,
        moreOrLessEquals(was, epsilon: 5),
      );
      await tester.settleMotion();
      expect(find.text('a'), findsNothing);
    });
  }
}
