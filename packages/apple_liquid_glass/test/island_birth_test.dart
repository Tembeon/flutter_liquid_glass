import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'scenarios/scenario_support.dart';
import 'support/islands.dart' show contentOpacityOf;

typedef _Item = ({String id, double width, Glass glass, Object? union});

_Item _item(
  String id, {
  double width = 90,
  Glass glass = const Glass.regular(),
  Object? union,
}) => (id: id, width: width, glass: glass, union: union);

const double _height = 60;
const double _gap = 12;

/// A row of islands [_gap] apart in a container of spacing 40, which is
/// [width] wide with the row at [align] in it, or as wide as the row and at
/// [align] on the screen itself.
class const _Row({
  required final List<_Item> items,
  final double? width = 500,
  final Alignment align = Alignment.topLeft,
  final TextDirection direction = TextDirection.ltr,
  final GlassRenderer? renderer,
  final bool slides = false,
}) extends StatefulWidget {
  @override
  State<_Row> createState() => _RowState();
}

class _RowState() extends State<_Row> {
  late List<_Item> _items = widget.items;
  double _lead = 0;

  void show(List<_Item> items) => setState(() => _items = items);

  void lead(double lead) => setState(() => _lead = lead);

  @override
  Widget build(BuildContext context) {
    final children = [
      SizedBox(key: const ValueKey('lead'), width: _lead),
      for (final (i, (:id, :width, :glass, :union)) in _items.indexed) ...[
        if (i > 0) SizedBox(key: ValueKey('gap-$id'), width: _gap),
        GlassIsland(
          key: ValueKey(id),
          id: id,
          union: union,
          glass: glass,
          child: SizedBox(
            key: ValueKey('content-$id'),
            width: width,
            height: _height,
          ),
        ),
      ],
    ];
    final row = widget.slides
        ? MotionLayout(
            layoutBuilder: (context, children) =>
                Row(mainAxisSize: MainAxisSize.min, children: children),
            children: children,
          )
        : Row(mainAxisSize: MainAxisSize.min, children: children);
    final container = GlassContainer(
      spacing: 40,
      child: switch (widget.width) {
        final width? => SizedBox(
          width: width,
          child: Align(alignment: widget.align, heightFactor: 1, child: row),
        ),
        null => row,
      },
    );
    return scenarioApp(
      Directionality(
        textDirection: widget.direction,
        child: widget.width == null
            ? Align(alignment: widget.align, child: container)
            : container,
      ),
      renderer: widget.renderer,
    );
  }
}

_RowState _row(WidgetTester tester) => tester.state(find.byType(_Row));

GlassContainerBody _bodyOf(WidgetTester tester, String id) =>
    tester.probeGlassContainer().island(find.byKey(ValueKey(id)))!;

Rect _drawn(WidgetTester tester, String id) => _bodyOf(tester, id).scaledRect;

double _contentOf(WidgetTester tester, String id) =>
    contentOpacityOf(tester, find.byKey(ValueKey('content-$id')));

Future<void> _pump(WidgetTester tester, _Row row) async {
  MotionClock.debugReset();
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(row);
  await tester.settleMotion();
}

Future<void> _add(
  WidgetTester tester,
  _Row row, {
  _Item? born,
  bool first = false,
}) async {
  await _pump(tester, row);
  final item = born ?? _item('b');
  withGlassContainerAnimation(
    () => _row(tester).show([
      if (first) item,
      ...row.items,
      if (!first) item,
    ]),
  );
  await tester.pump();
}

/// How many frames the content of [id] stays unseen, from this one on.
Future<int> _heldFrames(WidgetTester tester, String id) async {
  for (var i = 0; i < 40; i++) {
    if (_contentOf(tester, id) > 0) return i;
    await tester.pump(glassPumpStep);
  }
  fail('the content of $id never showed');
}

void main() {
  final a = _item('a');

  testWidgets('an island comes out of its neighbour as the one body they are '
      'goes on iOS 27.3 (simulator, two of 90 x 60, 12 apart: its right edge '
      'each 0.033 s once it sets off)', (tester) async {
    const measured = [87.0, 117.0, 140.0, 159.0, 173.0, 184.0, 189.0, 192.0];
    await _add(tester, _Row(items: [a]));
    final edges = <double>[];
    for (var ms = 0; ms < 600; ms++) {
      edges.add(
        [
          for (final id in ['a', 'b'])
            if (_bodyOf(tester, id).opacity > 0.9) _drawn(tester, id).right,
        ].reduce((a, b) => a > b ? a : b),
      );
      await tester.pump(const Duration(milliseconds: 1));
    }
    double error(int start) => [
      for (final (i, edge) in measured.indexed.skip(1))
        (edges[start + (i * 1000 / 30).round()] - edge).abs(),
    ].reduce((a, b) => a > b ? a : b);
    // The recording's frames lie anywhere against the moment it sets off.
    final best = [
      for (var start = 0; start < 300; start++) error(start),
    ].reduce((a, b) => a < b ? a : b);
    expect(best, lessThan(4));
  });

  for (final renderer in <GlassRenderer>[
    const LiquidGlassRenderer(),
    const FakeGlassRenderer(),
    const FlatGlassRenderer(),
  ]) {
    testWidgets('the glass of $renderer is whole in every frame of the birth, '
        'starts inside its neighbour and stays there, carried by it, until '
        'the hold is over', (tester) async {
      await _add(tester, _Row(items: [a], renderer: renderer));
      final hold = GlassContainerVariant.standard.stagger(
        GlassIslandLaw.matchOffset(
          tester.getRect(find.byKey(const ValueKey('b'))),
          tester.getRect(find.byKey(const ValueKey('a'))),
        ),
        const Size(500, _height),
      );
      final start = _drawn(tester, 'b');
      expect(start.width, moreOrLessEquals(18));
      expect(start.height, moreOrLessEquals(12));
      var moved = false;
      for (var i = 0; i < 40; i++) {
        final neighbour = _drawn(tester, 'a');
        final body = _drawn(tester, 'b');
        expect(_bodyOf(tester, 'b').opacity, 1, reason: 'frame $i');
        if (i * 0.016 < hold) {
          expect(_contentOf(tester, 'b'), 0, reason: 'frame $i');
          expect(body.width, moreOrLessEquals(neighbour.width / 5));
          expect(body.height, moreOrLessEquals(neighbour.height / 5));
          expect(neighbour.expandToInclude(body), neighbour);
          if ((body.center - start.center).distance > 1) moved = true;
        }
        await tester.pump(glassPumpStep);
      }
      expect(moved, isTrue, reason: 'its neighbour carries it');
      await tester.settleMotion();
      expect(_contentOf(tester, 'b'), 1);
      expect(_bodyOf(tester, 'b').frame.rect, isNull);
    });
  }

  testWidgets('right to left it comes out mirrored', (tester) async {
    Future<List<Rect>> run(TextDirection direction) async {
      await _add(
        tester,
        _Row(
          items: [a],
          direction: direction,
          align: direction == TextDirection.ltr
              ? Alignment.topLeft
              : Alignment.topRight,
        ),
      );
      return [
        for (var i = 0; i < 40; i++) ...[
          _drawn(tester, 'b'),
          await tester.pump(glassPumpStep).then((_) => _drawn(tester, 'a')),
        ],
      ];
    }

    final ltr = await run(TextDirection.ltr);
    final rtl = await run(TextDirection.rtl);
    for (final (i, Rect(:left, :top, :right, :bottom)) in ltr.indexed) {
      expect(
        rtl[i],
        rectMoreOrLessEquals(
          Rect.fromLTRB(500 - right, top, 500 - left, bottom),
          epsilon: 1e-6,
        ),
        reason: '$i',
      );
    }
  });

  testWidgets('it waits beside a neighbour that stays where it is, and not '
      'beside one that the change moves or resizes too', (tester) async {
    Future<int> held(_Row row, {_Item? born, bool first = false}) async {
      await _add(tester, row, born: born, first: first);
      return _heldFrames(tester, 'b');
    }

    expect(await held(_Row(items: [a])), greaterThan(8));
    expect(await held(_Row(items: [a], width: null)), greaterThan(8));
    expect(await held(_Row(items: [a], align: Alignment.topCenter)), 1);
    expect(
      await held(_Row(items: [a], width: null, align: Alignment.topCenter)),
      1,
    );
    expect(await held(_Row(items: [a]), first: true), 1);
    await _pump(tester, _Row(items: [a]));
    withGlassContainerAnimation(
      () => _row(tester).show([_item('a', width: 80), _item('b')]),
    );
    await tester.pump();
    expect(await _heldFrames(tester, 'b'), 1, reason: 'resized');
  });

  testWidgets('it sets off at once from a neighbour that goes or moves while '
      'it waits, from where that carried it', (tester) async {
    for (final change in <void Function()>[
      () => _row(tester).show([_item('b')]),
      () => _row(tester).lead(30),
    ]) {
      await _add(tester, _Row(items: [a]));
      await tester.pumpMotionFrames(3);
      expect(_contentOf(tester, 'b'), 0);
      final before = _drawn(tester, 'b');
      withGlassContainerAnimation(change);
      await tester.pump();
      final after = _drawn(tester, 'b');
      expect(
        (after.center - before.center).distance,
        lessThan(1),
        reason: 'no jump: $before, $after',
      );
      expect(_bodyOf(tester, 'b').opacity, 1);
      expect(await _heldFrames(tester, 'b'), lessThan(3));
      await tester.settleMotion();
      expect(_bodyOf(tester, 'b').frame.rect, isNull);
      expect(_contentOf(tester, 'b'), 1);
    }
  });

  for (final (name, from, to) in const [
    ('clear glass out of regular', Glass.regular(), Glass.clear()),
    ('regular glass out of clear', Glass.clear(), Glass.regular()),
  ]) {
    testWidgets('$name comes whole as well, though the two never run '
        'together, and its content alone fades in', (tester) async {
      await _add(
        tester,
        _Row(items: [_item('a', glass: from)]),
        born: _item('b', glass: to),
      );
      final start = _drawn(tester, 'b');
      expect(start.width, moreOrLessEquals(18));
      expect(start.height, moreOrLessEquals(12));
      expect(
        (start.center - _drawn(tester, 'a').center).distance,
        lessThan(1),
      );
      expect(await _heldFrames(tester, 'b'), greaterThan(8));
      for (var i = 0; i < 40; i++) {
        expect(_bodyOf(tester, 'b').opacity, 1, reason: 'frame $i');
        await tester.pump(glassPumpStep);
      }
      expect(_contentOf(tester, 'b'), greaterThan(0.95));
    });
  }

  testWidgets('a union born whole starts inside the glass of its neighbour, '
      'moved by the change or not', (tester) async {
    for (final first in [false, true]) {
      await _pump(tester, _Row(items: [a]));
      final before = _drawn(tester, 'a');
      final born = [_item('b', union: #one), _item('c', union: #one)];
      withGlassContainerAnimation(
        () => _row(tester).show([if (first) ...born, a, if (!first) ...born]),
      );
      await tester.pump();
      final neighbour = _drawn(tester, 'a');
      final union = tester.probeGlassContainer().unions.single;
      expect(neighbour, rectMoreOrLessEquals(before), reason: '$first');
      expect(neighbour.expandToInclude(union.scaledRect), neighbour);
      expect(union.opacity, 1, reason: '$first');
    }
  });

  testWidgets('beside a neighbour that an earlier change still moves it '
      'materializes in its place, and that goes on as it went (iOS 27.3 '
      'simulator, 130 points on its way for 0.07 s and for 0.2 s)', (
    tester,
  ) async {
    Future<List<Rect>> run(int frames, {required bool born}) async {
      await _pump(tester, _Row(items: [a]));
      withGlassContainerAnimation(() => _row(tester).lead(130));
      await tester.pump();
      await tester.pumpMotionFrames(frames);
      if (born) {
        withGlassContainerAnimation(() => _row(tester).show([a, _item('b')]));
      }
      await tester.pump();
      final neighbour = <Rect>[];
      for (var i = 0; i < 40; i++) {
        neighbour.add(_drawn(tester, 'a'));
        if (born) {
          final place = tester.getRect(find.byKey(const ValueKey('b')));
          final body = _drawn(tester, 'b');
          expect(place.left, 130 + 90 + _gap);
          expect((body.center - place.center).distance, lessThan(0.01));
          expect(body.width, inInclusiveRange(88, 106));
          if (i == 0) expect(body.width, 106);
          if (i == 0) expect(_bodyOf(tester, 'b').opacity, 0);
          if (i == 2) expect(_contentOf(tester, 'b'), greaterThan(0));
        }
        await tester.pump(glassPumpStep);
      }
      return neighbour;
    }

    for (final frames in [4, 12]) {
      final alone = await run(frames, born: false);
      final beside = await run(frames, born: true);
      for (final (i, rect) in alone.indexed) {
        expect(
          beside[i],
          rectMoreOrLessEquals(rect, epsilon: 0.01),
          reason: '$frames frames in, frame $i',
        );
      }
    }
  });

  testWidgets('in a MotionLayout that moves its neighbour it starts inside '
      "that neighbour's glass and never comes apart from it", (tester) async {
    for (final first in [false, true]) {
      await _add(
        tester,
        _Row(items: [a], slides: true, align: Alignment.topCenter),
        first: first,
      );
      for (var i = 0; i < 40; i++) {
        final neighbour = _drawn(tester, 'a');
        final body = _drawn(tester, 'b');
        if (i == 0) {
          expect(neighbour.expandToInclude(body), neighbour, reason: '$first');
        }
        final apart = first
            ? neighbour.left - body.right
            : body.left - neighbour.right;
        expect(apart, lessThan(_gap + 6), reason: '$first, frame $i');
        await tester.pump(glassPumpStep);
      }
    }
  });

  testWidgets('an island that takes the identity of one on its way out of a '
      'neighbour goes on from where that has its glass', (tester) async {
    await _add(tester, _Row(items: [a]));
    await tester.pumpMotionFrames(16);
    final body = _drawn(tester, 'b');
    expect(body.width, inExclusiveRange(20, 85));
    withGlassContainerAnimation(
      () => _row(tester).show([a, _item('gap', width: 30), _item('b')]),
    );
    await tester.pump();
    final after = _drawn(tester, 'b');
    expect((after.center - body.center).distance, lessThan(3));
    expect((after.width - body.width).abs(), lessThan(3));
  });

  testWidgets('it comes in beside a neighbour as faint as its glass while an '
      'island that still leaves is taken out with what held it', (
    tester,
  ) async {
    Widget island(
      String id, {
      GlassIslandTransition transition = GlassIslandTransition.matched,
    }) => GlassIsland(
      key: ValueKey(id),
      id: id,
      transition: transition,
      child: SizedBox(key: ValueKey('content-$id'), width: 90, height: _height),
    );
    late StateSetter update;
    var held = <String>['x', 'y'];
    var others = 0;
    await tester.pumpWidget(
      scenarioApp(
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return GlassContainer(
              spacing: 40,
              child: SizedBox(
                width: 500,
                height: _height,
                child: Stack(
                  children: [
                    if (held.isNotEmpty)
                      Positioned(
                        key: const ValueKey('at-held'),
                        left: 0,
                        child: MotionLayout(
                          layoutBuilder: (context, children) =>
                              Row(spacing: _gap, children: children),
                          children: [for (final id in held) island(id)],
                        ),
                      ),
                    if (others > 0)
                      Positioned(
                        key: const ValueKey('at-a'),
                        left: 300,
                        child: island(
                          'a',
                          transition: GlassIslandTransition.materialize,
                        ),
                      ),
                    if (others > 1) Positioned(left: 402, child: island('b')),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.settleMotion();
    withGlassContainerAnimation(
      () => update(() {
        held = ['x'];
        others = 1;
      }),
    );
    await tester.pump();
    await tester.pumpMotionFrames(4);
    expect(find.byKey(const ValueKey('y')), findsOneWidget);
    expect(_bodyOf(tester, 'a').opacity, inExclusiveRange(0, 1));
    withGlassContainerAnimation(
      () => update(() {
        held = [];
        others = 2;
      }),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('y')), findsNothing);
    expect(_drawn(tester, 'b').width, moreOrLessEquals(18));
    expect(_bodyOf(tester, 'b').opacity, 0);
    await tester.settleMotion();
    expect(_drawn(tester, 'b'), const Rect.fromLTWH(402, 0, 90, _height));
    expect(_bodyOf(tester, 'b').opacity, 1);
  });
}
