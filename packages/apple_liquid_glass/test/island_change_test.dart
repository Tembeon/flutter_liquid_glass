import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);

/// Islands in a row, each [_width] points per letter of its id and 44 tall,
/// [gap] apart, in a container of [variant] with a spacing of 12; in a
/// MotionLayout when [slides], all in one union when [united], under Reduce
/// Motion when [reduceMotion].
class const _Row({
  required final List<String> ids,
  final double gap = 8,
  final GlassContainerVariant variant = GlassContainerVariant.standard,
  final bool slides = false,
  final bool united = false,
  final bool reduceMotion = false,
  final GlassContainerController? controller,
}) extends StatefulWidget {
  @override
  State<_Row> createState() => _RowState();
}

const double _width = 20;

class _RowState() extends State<_Row> {
  late List<String> ids = widget.ids;

  void change(List<String> next) => setState(() => ids = next);

  @override
  Widget build(BuildContext context) {
    final children = [
      for (final id in ids) ...[
        if (id != ids.first)
          SizedBox(key: ValueKey('gap-$id'), width: widget.gap),
        GlassIsland(
          key: ValueKey(id),
          id: id,
          union: widget.united ? 'capsule' : null,
          child: SizedBox(
            key: ValueKey('content-$id'),
            width: id.length * _width,
            height: 44,
          ),
        ),
      ],
    ];
    return Directionality(
      textDirection: TextDirection.ltr,
      child: MotionTraitsOverride(
        reduceMotion: widget.reduceMotion,
        prefersCrossFade: false,
        child: GlassScope(
          renderer: const FlatGlassRenderer(),
          child: Align(
            alignment: Alignment.topLeft,
            child: GlassContainer(
              spacing: 12,
              variant: widget.variant,
              controller: widget.controller,
              child: widget.slides
                  ? MotionLayout(
                      layoutBuilder: (context, children) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: children,
                      ),
                      children: children,
                    )
                  : Row(mainAxisSize: MainAxisSize.min, children: children),
            ),
          ),
        ),
      ),
    );
  }
}

_RowState _row(WidgetTester tester) =>
    tester.state<_RowState>(find.byType(_Row));

GlassFrame _frameOf(WidgetTester tester, String id) => tester
    .widget<GlassSurface>(
      find.descendant(
        of: find.byKey(ValueKey(id)),
        matching: find.byType(GlassSurface),
      ),
    )
    .frame!
    .value;

Rect _boxOf(WidgetTester tester, String id) =>
    tester.getRect(find.byKey(ValueKey(id)));

/// Where island [id]'s body is drawn now, globally.
Rect _drawnOf(WidgetTester tester, String id) {
  final box = _boxOf(tester, id);
  return _frameOf(tester, id).rect?.shift(box.topLeft) ?? box;
}

// The bodies the container draws itself now: unions and islands leaving.
List<GlassFrame> _bodies(WidgetTester tester) => [
  for (final element
      in find
          .descendant(
            of: find.byType(GlassContainer),
            matching: find.byType(GlassSurface),
          )
          .evaluate())
    if (element.findAncestorWidgetOfExactType<GlassIsland>() == null)
      if ((element.widget as GlassSurface).frame?.value case final frame?
          when frame.opacity > 0)
        frame,
];

/// How far a step on [spring] has come after [t] seconds.
double _progress(Spring spring, double t) =>
    (MotionValue<double>(0)..retarget(0, 1, spring: spring)).valueAt(t);

Future<void> _frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(_frame);
  }
}

/// Pumps [row], then makes [change] change its ids to [next], 'ab' and
/// 'cdef' by default.
Future<void> _add(
  WidgetTester tester,
  void Function(VoidCallback change) change, {
  _Row row = const _Row(ids: ['ab']),
  List<String> next = const ['ab', 'cdef'],
}) async {
  MotionClock.debugReset();
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(row);
  await tester.pump();
  change(() => _row(tester).change(next));
  await tester.pump();
}

/// The pill of two chips, 'a' and 'b': the island of the selected one holds
/// the id 'pill', the other none.
class const _Pill() extends StatefulWidget {
  @override
  State<_Pill> createState() => _PillState();
}

class _PillState() extends State<_Pill> {
  String selected = 'a';

  void select(String chip) => setState(() => selected = chip);

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: GlassScope(
      renderer: const FlatGlassRenderer(),
      child: Align(
        alignment: Alignment.topLeft,
        child: GlassContainer(
          spacing: 12,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final chip in ['a', 'b']) ...[
                if (chip == 'b') const SizedBox(width: 100),
                GlassIsland(
                  key: ValueKey(chip),
                  id: chip == selected ? 'pill' : null,
                  child: const SizedBox(width: 60, height: 32),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// Runs a change from [row] to [next] twice, at once and with a delay of
/// 0.05 s, and checks that what [read] reads of the delayed one stands as
/// the change found it until then and follows the undelayed one from there.
Future<void> _delays(
  WidgetTester tester, {
  required _Row row,
  required List<String> next,
  required List<double> Function() read,
}) async {
  void expectNear(List<double> actual, List<double> expected, String why) {
    expect(actual, hasLength(expected.length), reason: why);
    for (final (i, value) in actual.indexed) {
      expect(value, moreOrLessEquals(expected[i], epsilon: 1e-6), reason: why);
    }
  }

  final undelayed = <List<double>>[];
  await _add(tester, withGlassContainerAnimation, row: row, next: next);
  for (var i = 0; i < 8; i++) {
    undelayed.add(read());
    await tester.pump(_frame);
  }
  await _add(
    tester,
    (change) => withGlassContainerAnimation(
      change,
      change: const GlassContainerChange(delay: 0.05),
    ),
    row: row,
    next: next,
  );
  final found = read();
  await tester.pump(const Duration(milliseconds: 32));
  expectNear(read(), found, 'inside the delay');
  await tester.pump(const Duration(milliseconds: 18));
  for (var i = 0; i < 8; i++) {
    expectNear(read(), undelayed[i], 'frame $i');
    await tester.pump(_frame);
  }
}

List<double> _numbers(Rect? rect) =>
    rect == null ? const [] : [rect.left, rect.top, rect.width, rect.height];

/// Pumps a MotionLayout row of 'ab' and 'cdef' in a container of
/// [variant], makes [change] put 'gh' before them, and checks over 40
/// frames that 'gh' grows out of 'ab' holding for the stagger, that 'ab'
/// swells, and that 'cdef', which layout moved, slides its body on [slide]:
/// the island draws its MotionLayout item itself.
Future<void> _slideIn(
  WidgetTester tester,
  void Function(VoidCallback change) change, {
  required Spring slide,
  GlassContainerVariant variant = GlassContainerVariant.standard,
}) async {
  MotionClock.debugReset();
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    _Row(ids: const ['ab', 'cdef'], variant: variant, slides: true),
  );
  await tester.pump();
  final before = _boxOf(tester, 'cdef');
  change(() => _row(tester).change(['gh', 'ab', 'cdef']));
  await tester.pump();
  final after = before.shift(const Offset(2 * _width + 8, 0));
  expect(_frameOf(tester, 'gh').rect!.width, lessThan(_width));
  var swell = 1.0;
  for (var i = 1; i <= 40; i++) {
    await tester.pump(_frame);
    if (i == 3) expect(_frameOf(tester, 'gh').opacity, lessThan(0.01));
    final frame = _frameOf(tester, 'ab');
    if (frame.scaleX > swell) swell = frame.scaleX;
    if (i == 6) {
      final p = _progress(slide, i * 0.016);
      expect(
        _drawnOf(tester, 'cdef').left,
        moreOrLessEquals(
          before.left + (after.left - before.left) * p,
          epsilon: 0.5,
        ),
      );
    }
  }
  expect(swell, greaterThan(1.05));
  await tester.pumpAndSettle();
  expect(_drawnOf(tester, 'cdef'), after);
}

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('inside withGlassContainerAnimation an island grows out of its '
      'neighbour and holds for the stagger, the neighbour swells, and an '
      'island a MotionLayout moved slides on the same spring', (
    tester,
  ) async {
    await _slideIn(
      tester,
      withGlassContainerAnimation,
      slide: GlassContainerVariant.standard.spring,
    );
  });

  testWidgets("a toolbar container runs the toolbar's animation: its spring "
      'of response 0.416 and damping 0.75, a hold of 0.083 + min(0.166, '
      "0.33 r), and its partner's swell", (tester) async {
    const toolbar = GlassContainerVariant.toolbar;
    expect(toolbar.spring.response, 0.416);
    expect(toolbar.spring.dampingRatio, 0.75);
    for (final change in <void Function(VoidCallback)>[
      (change) => change(),
      withGlassContainerAnimation,
    ]) {
      await _add(
        tester,
        change,
        row: const _Row(ids: ['ab'], variant: toolbar),
      );
      final start = _frameOf(tester, 'cdef').rect!;
      final box = _boxOf(tester, 'cdef');
      final container = tester.getSize(find.byType(GlassContainer));
      final hold =
          0.083 +
          math.min(
            0.166,
            0.33 *
                (box.center - start.shift(box.topLeft).center).distance /
                math.sqrt(
                  container.width * container.width +
                      container.height * container.height,
                ),
          );
      expect(toolbar.stagger(Offset.zero, container), 0.083);
      final partner =
          GlassIslandMotion(shape: LiquidRoundedSuperellipse.capsule)..react(
            0,
            box: _boxOf(tester, 'ab').size,
            anchor: Offset.zero,
            variant: toolbar,
          );
      final standard = GlassIslandMotion(
        shape: LiquidRoundedSuperellipse.capsule,
      )..react(0, box: _boxOf(tester, 'ab').size, anchor: Offset.zero);
      for (var i = 1; i <= 12; i++) {
        await tester.pump(_frame);
        final t = i * 0.016;
        final p = _progress(toolbar.spring, t);
        expect(
          _frameOf(tester, 'cdef').rect!.width,
          moreOrLessEquals(
            start.width + (box.width - start.width) * p,
            epsilon: 0.01,
          ),
        );
        partner.advance(t);
        standard.advance(t);
        expect(
          _frameOf(tester, 'ab').scaleX,
          moreOrLessEquals(partner.frame.scaleX, epsilon: 1e-6),
        );
        if (i == 4) {
          expect(partner.frame.scaleX, isNot(standard.frame.scaleX));
        }
        final opacity = _frameOf(tester, 'cdef').opacity;
        if (t < hold - 0.016) expect(opacity, lessThan(0.01), reason: '$t');
        if (t > hold + 0.05) expect(opacity, greaterThan(0.01), reason: '$t');
      }
    }
  });

  testWidgets('a change that names a variant runs it on a container of '
      'another, and gives layout its spring', (tester) async {
    const search = GlassContainerVariant.search;
    await _slideIn(
      tester,
      (change) => withGlassContainerAnimation(
        change,
        change: const GlassContainerChange(variant: search),
      ),
      slide: search.spring,
    );
    await _add(
      tester,
      (change) => withGlassContainerAnimation(
        change,
        change: const GlassContainerChange(variant: search),
      ),
    );
    final start = _frameOf(tester, 'cdef').rect!;
    final box = _boxOf(tester, 'cdef');
    await _frames(tester, 4);
    final p = _progress(search.spring, 4 * 0.016);
    expect(
      _frameOf(tester, 'cdef').rect!.width,
      moreOrLessEquals(
        start.width + (box.width - start.width) * p,
        epsilon: 0.01,
      ),
    );
  });

  testWidgets('a change that does not match materializes every island that '
      'comes or goes, and no neighbour swells', (tester) async {
    const crossFade = GlassContainerChange(matches: false);
    await _add(
      tester,
      (change) => withGlassContainerAnimation(change, change: crossFade),
    );
    final coming = _frameOf(tester, 'cdef');
    expect(coming.rect, isNull);
    expect(coming.apart, isTrue);
    expect(coming.scaleX, greaterThan(1));
    var swell = 1.0;
    for (var i = 0; i < 30; i++) {
      await tester.pump(_frame);
      final frame = _frameOf(tester, 'ab');
      if (frame.scaleX > swell) swell = frame.scaleX;
    }
    expect(swell, 1);
    await tester.pumpAndSettle();
    withGlassContainerAnimation(
      () => _row(tester).change(['ab']),
      change: crossFade,
    );
    await tester.pump();
    await _frames(tester, 3);
    final leaving = _bodies(tester).single;
    expect(leaving.apart, isTrue);
    expect(leaving.scaleX, greaterThan(1));
    expect(leaving.rect!.width, moreOrLessEquals(4 * _width));
  });

  testWidgets('a change that cuts unmatched inserts shows an island with no '
      'neighbour to grow out of at once, while one beside a neighbour still '
      'grows out of it', (tester) async {
    const pop = GlassContainerChange(cutsUnmatchedInserts: true);
    void popping(VoidCallback change) =>
        withGlassContainerAnimation(change, change: pop);
    await _add(tester, popping, row: const _Row(ids: ['ab'], gap: 40));
    final far = _frameOf(tester, 'cdef');
    expect(far.opacity, 1);
    expect(far.scaleX, 1);
    expect(far.rect, isNull);
    await _add(tester, popping);
    expect(
      _frameOf(tester, 'cdef').rect!.width,
      lessThan(_boxOf(tester, 'cdef').width / 2),
    );
  });

  testWidgets('a change with a delay starts that much later: an island '
      'growing out of its neighbour, a union taking an island in and an '
      'island leaving stand as the change found them until then, and move as '
      'an undelayed change does from there', (tester) async {
    await _delays(
      tester,
      row: const _Row(ids: ['ab']),
      next: const ['ab', 'cdef'],
      read: () => [
        ..._numbers(_frameOf(tester, 'cdef').rect),
        _frameOf(tester, 'ab').scaleX,
      ],
    );
    await _delays(
      tester,
      row: const _Row(ids: ['ab', 'cdef'], united: true),
      next: const ['ab', 'cdef', 'gh'],
      read: () => [
        for (final body in _bodies(tester)) ...[
          ..._numbers(body.rect),
          body.scaleX,
        ],
      ],
    );
    await _delays(
      tester,
      row: const _Row(ids: ['ab', 'cdef']),
      next: const ['ab'],
      read: () => [
        for (final body in _bodies(tester)) ...[
          ..._numbers(body.rect),
          body.opacity,
        ],
        _frameOf(tester, 'ab').scaleX,
      ],
    );
  });

  testWidgets('inside withoutAnimation the change cuts; inside withSpring the '
      'containers still run their own animation, while layout follows the '
      'enclosing spring', (tester) async {
    await _add(
      tester,
      (change) => withoutAnimation(() => withGlassContainerAnimation(change)),
    );
    expect(_frameOf(tester, 'cdef').rect, isNull);
    expect(_frameOf(tester, 'cdef').opacity, 1);
    await _slideIn(
      tester,
      (change) => withSpring(
        Spring.smooth,
        () => withGlassContainerAnimation(change),
      ),
      slide: Spring.smooth,
    );
  });

  testWidgets('a change that does not match still flies an identity one '
      'island hands another, and with unmatched inserts cut too every '
      'island that comes in appears at once', (tester) async {
    await tester.pumpWidget(const _Pill());
    await tester.pump();
    withGlassContainerAnimation(
      () => tester.state<_PillState>(find.byType(_Pill)).select('b'),
      change: const GlassContainerChange(matches: false),
    );
    await tester.pump();
    await _frames(tester, 3);
    final flying = _frameOf(tester, 'b').rect!;
    expect(flying.left, lessThan(0));
    await _add(
      tester,
      (change) => withGlassContainerAnimation(
        change,
        change: const GlassContainerChange(
          matches: false,
          cutsUnmatchedInserts: true,
        ),
      ),
    );
    final cut = _frameOf(tester, 'cdef');
    expect(cut.rect, isNull);
    expect(cut.opacity, 1);
    expect(cut.scaleX, 1);
  });

  testWidgets("a container's controller runs its changes apart from the "
      "frame's: a cut it asks cuts inside an app's withSpring, and a change it "
      "asks materializes an island inside an app's withoutAnimation", (
    tester,
  ) async {
    final controller = GlassContainerController();
    final row = _Row(ids: const ['ab'], controller: controller);
    await _add(
      tester,
      (change) => withSpring(Spring.smooth, () {
        controller.cut();
        change();
      }),
      row: row,
    );
    final cut = _frameOf(tester, 'cdef');
    expect((cut.rect, cut.opacity, cut.scaleX), (null, 1, 1));
    await _add(
      tester,
      (change) => withoutAnimation(() {
        controller.animate(change: const GlassContainerChange(matches: false));
        change();
      }),
      row: row,
    );
    final coming = _frameOf(tester, 'cdef');
    expect(coming.apart, isTrue);
    expect(coming.opacity, lessThan(1));
  });

  testWidgets("a controller's change on an animation of its own moves, "
      'brings and takes the islands on that animation with no swell: an '
      'island materializes on its progress, one grows out of a neighbour that '
      'stands still', (tester) async {
    final controller = GlassContainerController();
    const linear = TimingCurve.linear(duration: 0.5);
    final row = _Row(ids: const ['ab'], controller: controller);
    await _add(tester, (change) {
      controller.animate(
        change: const GlassContainerChange(matches: false),
        animation: linear,
      );
      change();
    }, row: row);
    for (var i = 1; i <= 34; i++) {
      await tester.pump(_frame);
      final p = math.min<double>(1, i * 0.016 / 0.5);
      final frame = _frameOf(tester, 'cdef');
      expect(frame.opacity, moreOrLessEquals(p, epsilon: 1e-6), reason: '$i');
      expect(frame.blur, moreOrLessEquals(10 * (1 - p), epsilon: 1e-6));
      expect(_frameOf(tester, 'ab').scaleX, 1);
    }
    await _add(tester, (change) {
      controller.animate(animation: linear);
      change();
    }, row: row);
    final start = _frameOf(tester, 'cdef').rect!;
    final box = _boxOf(tester, 'cdef');
    for (var i = 1; i <= 34; i++) {
      await tester.pump(_frame);
      final p = math.min<double>(1, i * 0.016 / 0.5);
      expect(
        _frameOf(tester, 'cdef').rect?.width ?? box.width,
        moreOrLessEquals(
          start.width + (box.width - start.width) * p,
          epsilon: 0.01,
        ),
        reason: '$i',
      );
      expect(_frameOf(tester, 'ab').scaleX, 1);
    }
  });

  testWidgets('an island that takes the controller of an island that leaves '
      'drives it, as an item of a page that cross-fades in does; one that '
      'takes it from an island that stays fails after its frame', (
    tester,
  ) async {
    final controller = GlassIslandController();
    final ids = ValueNotifier(const ['a']);
    addTearDown(ids.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: GlassScope(
          renderer: const FlatGlassRenderer(),
          child: Align(
            alignment: Alignment.topLeft,
            child: GlassContainer(
              child: ValueListenableBuilder(
                valueListenable: ids,
                builder: (context, ids, _) => MotionLayout(
                  layoutBuilder: (context, children) =>
                      Stack(children: children),
                  children: [
                    for (final id in ids)
                      GlassIsland(
                        key: ValueKey(id),
                        id: id,
                        controller: controller,
                        child: const SizedBox(width: 80, height: 44),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    withGlassContainerAnimation(
      () => ids.value = const ['b'],
      change: const GlassContainerChange(matches: false),
    );
    await _frames(tester, 3);
    expect(find.byKey(const ValueKey('a')), findsOneWidget);
    expect(controller.bodyRect(), isNotNull);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('a')), findsNothing);
    ids.value = const ['b', 'c'];
    await tester.pump();
    expect(
      tester.takeException(),
      isA<FlutterError>().having(
        (error) => error.message,
        'message',
        contains('one island at a time'),
      ),
    );
  });

  testWidgets('under Reduce Motion the container animation slides an island '
      'out of its neighbour at full size and opaque, critically damped, with '
      'no swell', (tester) async {
    await _add(
      tester,
      withGlassContainerAnimation,
      row: const _Row(ids: ['ab'], reduceMotion: true),
    );
    final start = _frameOf(tester, 'cdef').rect!;
    final box = _boxOf(tester, 'cdef');
    expect(start.size, box.size);
    expect(start.left, lessThan(0));
    for (var i = 1; i <= 12; i++) {
      await tester.pump(_frame);
      final p = _progress(const Spring.response(0.5), i * 0.016);
      final frame = _frameOf(tester, 'cdef');
      expect(frame.opacity, 1);
      expect(
        frame.rect!.left,
        moreOrLessEquals(start.left * (1 - p), epsilon: 0.01),
      );
      expect(_frameOf(tester, 'ab').scaleX, 1);
    }
  });
}
