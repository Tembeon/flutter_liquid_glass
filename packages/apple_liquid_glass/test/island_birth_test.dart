import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'scenarios/scenario_support.dart';
import 'support/capturing_view.dart';
import 'support/islands.dart' show contentOpacityOf;

typedef _Item = ({String id, double width, Glass glass, Object? union});

_Item _item(
  String id, {
  double width = 90,
  Glass glass = const Glass.regular(),
  Object? union,
}) => (id: id, width: width, glass: glass, union: union);

const _renderers = <GlassRenderer>[
  LiquidGlassRenderer(),
  FakeGlassRenderer(),
  FlatGlassRenderer(),
];

const double _height = 60;
const double _gap = 12;

/// What the neighbour goes on in the captures, a frame before the time they
/// name.
const _wayOfAMove = Spring.response(0.5);

/// A row of islands [gap] apart, [lead] from its start, in a container of
/// spacing 40, which is [width] wide with the row at [align] in it, or as wide
/// as the row and at [align] on the screen itself.
class const _Row({
  required final List<_Item> items,
  final double? width = 500,
  final double gap = _gap,
  final double lead = 0,
  final Alignment align = Alignment.topLeft,
  final TextDirection direction = TextDirection.ltr,
  final GlassRenderer? renderer,
  final bool slides = false,
  final bool reduceMotion = false,

  /// The color of a square amid each island's content.
  final Color? mark,
}) extends StatefulWidget {
  @override
  State<_Row> createState() => _RowState();
}

class _RowState() extends State<_Row> {
  late List<_Item> _items = widget.items;
  late double _lead = widget.lead;

  void show(List<_Item> items) => setState(() => _items = items);

  void lead(double lead) => setState(() => _lead = lead);

  @override
  Widget build(BuildContext context) {
    final children = [
      SizedBox(key: const ValueKey('lead'), width: _lead),
      for (final (i, (:id, :width, :glass, :union)) in _items.indexed) ...[
        if (i > 0) SizedBox(key: ValueKey('gap-$id'), width: widget.gap),
        GlassIsland(
          key: ValueKey(id),
          id: id,
          union: union,
          glass: glass,
          child: SizedBox(
            key: ValueKey('content-$id'),
            width: width,
            height: _height,
            child: switch (widget.mark) {
              final mark? => Center(
                child: ColoredBox(
                  color: mark,
                  child: const SizedBox.square(dimension: 40),
                ),
              ),
              null => null,
            },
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
      reduceMotion: widget.reduceMotion,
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

  for (final renderer in _renderers) {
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
      return await _heldFrames(tester, 'b');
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

  for (final renderer in _renderers) {
    testWidgets('the glass of $renderer that comes out of glass of the other '
        'kind never covers what its neighbour holds', (tester) async {
      const black = Color(0xFF000000);
      const whole = Size(300, 200);
      final view = CapturingView(tester, logicalSize: whole, pixelRatio: 1);
      for (final (from, to) in const [
        (Glass.regular(), Glass.clear()),
        (Glass.clear(), Glass.regular()),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          View(
            view: view,
            child: _Row(
              items: [_item('a', glass: from)],
              width: 300,
              mark: black,
              renderer: renderer,
            ),
          ),
          wrapWithView: false,
        );
        await tester.settleMotion();
        withGlassContainerAnimation(
          () => _row(tester).show([
            _item('a', glass: from),
            _item('b', glass: to),
          ]),
        );
        await tester.pump();
        for (var i = 0; i < 5; i++) {
          final center = _drawn(tester, 'a').center;
          final (:r, :g, :b, a: _) = (await view.pixels()).at(center);
          expect((r, g, b), (0, 0, 0), reason: '$to out of $from, frame $i');
          await tester.pump(glassPumpStep);
        }
      }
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

  group('beside a neighbour that an earlier change still moves', () {
    // [_Row.lead] goes from [from] to [to], and b comes in [frames] later.
    Future<double> addOnTheWay(
      WidgetTester tester, {
      required double from,
      required double to,
      required int frames,
      List<_Item>? items,
      List<_Item>? born,
      TextDirection direction = TextDirection.ltr,
      GlassRenderer? renderer,
      bool reduceMotion = false,
    }) async {
      final row = items ?? [a];
      await _pump(
        tester,
        _Row(
          items: row,
          lead: from,
          direction: direction,
          align: direction == TextDirection.ltr
              ? Alignment.topLeft
              : Alignment.topRight,
          renderer: renderer,
          reduceMotion: reduceMotion,
        ),
      );
      withSpring(_wayOfAMove, () => _row(tester).lead(to));
      await tester.pump();
      await tester.pumpMotionFrames(frames);
      withGlassContainerAnimation(
        () => _row(tester).show([
          ...row,
          ...born ?? [_item('b')],
        ]),
      );
      await tester.pump();
      if (items != null) return 0;
      final place = tester.getRect(find.byKey(const ValueKey('b')));
      final neighbour = _drawn(tester, 'a');
      return direction == TextDirection.ltr
          ? place.left - neighbour.right
          : neighbour.left - place.right;
    }

    for (final (way, frames, gap) in const [
      (8.0, 3, 19),
      (20.0, 3, 29),
      (26.0, 3, 34),
      (28.0, 3, 36),
      (30.0, 3, 38),
      (20.0, 0, 32),
      (20.0, 12, 18),
      (130.0, 18, 29),
      (130.0, 24, 18),
    ]) {
      testWidgets('it comes out of it and rides along where that is drawn '
          'closer than the spacing: $gap points, $frames frames into a way of '
          '$way (iOS 27.3 simulator)', (tester) async {
        final drawn = await addOnTheWay(
          tester,
          from: 0,
          to: way,
          frames: frames,
        );
        expect(drawn, moreOrLessEquals(gap.toDouble(), epsilon: 1));
        final start = _drawn(tester, 'b');
        expect(start.width, moreOrLessEquals(18, epsilon: 0.1));
        expect(start.height, moreOrLessEquals(12, epsilon: 0.1));
        expect(_bodyOf(tester, 'b').opacity, 1);
        var held = 0;
        var widest = 0.0;
        while (_contentOf(tester, 'b') == 0) {
          final neighbour = _drawn(tester, 'a');
          expect(
            (_drawn(tester, 'b').center - neighbour.center).distance,
            lessThan(0.5),
            reason: 'frame $held',
          );
          widest = math.max(widest, neighbour.width);
          held++;
          await tester.pump(glassPumpStep);
        }
        expect(held, greaterThan(8));
        expect(widest, greaterThan(104));
        await tester.settleMotion();
        expect(_bodyOf(tester, 'a').frame.rect, isNull);
        expect(_bodyOf(tester, 'b').frame.rect, isNull);
        expect(_contentOf(tester, 'b'), 1);
      });
    }

    testWidgets('it materializes in its place where that is drawn further off, '
        'and that goes on as it went (iOS 27.3 simulator)', (tester) async {
      Future<List<Rect>> run(
        double way,
        int frames, {
        required bool born,
      }) async {
        if (born) {
          await addOnTheWay(tester, from: 0, to: way, frames: frames);
        } else {
          await _pump(tester, _Row(items: [a]));
          withSpring(_wayOfAMove, () => _row(tester).lead(way));
          await tester.pump();
          await tester.pumpMotionFrames(frames);
          await tester.pump();
        }
        final neighbour = <Rect>[];
        for (var i = 0; i < 40; i++) {
          neighbour.add(_drawn(tester, 'a'));
          if (born) {
            final place = tester.getRect(find.byKey(const ValueKey('b')));
            final body = _drawn(tester, 'b');
            expect(place.left, way + 90 + _gap);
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

      for (final (way, frames) in const [
        (34.0, 3),
        (60.0, 3),
        (130.0, 0),
        (130.0, 3),
        (130.0, 12),
      ]) {
        final alone = await run(way, frames, born: false);
        final beside = await run(way, frames, born: true);
        for (final (i, rect) in alone.indexed) {
          expect(
            beside[i],
            rectMoreOrLessEquals(rect, epsilon: 0.01),
            reason: '$way, $frames frames in, frame $i',
          );
        }
      }
    });

    testWidgets('it sets off at once and does not push that where its glass '
        'still reaches the place (iOS 27.3 simulator)', (tester) async {
      final gap = await addOnTheWay(tester, from: 20, to: 0, frames: 4);
      expect(gap, moreOrLessEquals(-5, epsilon: 3));
      expect(await _heldFrames(tester, 'b'), lessThan(3));
    });

    testWidgets('it rides along as in a neighbour at rest, a union born whole '
        'and one out of a union too, on every glass', (tester) async {
      Rect bodyOf(String id) =>
          tester.probeGlassContainer().unions.firstOrNull?.scaledRect ??
          _drawn(tester, id);

      Future<List<Rect>> besideIt(
        double way, {
        required GlassRenderer renderer,
        required bool ofUnion,
        required bool bornUnion,
      }) async {
        await addOnTheWay(
          tester,
          from: 0,
          to: way,
          frames: 3,
          renderer: renderer,
          items: [
            _item('a', union: ofUnion ? #one : null),
            if (ofUnion) _item('c', union: #one),
          ],
          born: [
            _item('b', union: bornUnion ? #one : null),
            if (bornUnion) _item('d', union: #one),
          ],
        );
        return [
          for (var i = 0; i < 9; i++)
            await tester.pump(i == 0 ? Duration.zero : glassPumpStep).then((_) {
              final neighbour = ofUnion ? bodyOf('a') : _drawn(tester, 'a');
              final born = bornUnion ? bodyOf('b') : _drawn(tester, 'b');
              return born.shift(-neighbour.topLeft);
            }),
        ];
      }

      for (final renderer in _renderers) {
        for (final (ofUnion, bornUnion) in const [
          (false, false),
          (true, false),
          (false, true),
        ]) {
          Future<List<Rect>> run(double way) => besideIt(
            way,
            renderer: renderer,
            ofUnion: ofUnion,
            bornUnion: bornUnion,
          );
          final atRest = await run(0);
          final onItsWay = await run(20);
          for (final (i, rect) in atRest.indexed) {
            expect(
              onItsWay[i],
              rectMoreOrLessEquals(rect, epsilon: 0.5),
              reason: '$renderer, of a union: $ofUnion, one: $bornUnion, $i',
            );
          }
        }
      }
    });

    testWidgets('under Reduce Motion it fades in its place, and that goes on '
        'with no swell', (tester) async {
      await addOnTheWay(tester, from: 0, to: 20, frames: 3, reduceMotion: true);
      final place = tester.getRect(find.byKey(const ValueKey('b')));
      for (var i = 0; i < 40; i++) {
        final neighbour = _drawn(tester, 'a');
        expect(neighbour.width, moreOrLessEquals(90, epsilon: 0.01));
        expect(neighbour.left, inInclusiveRange(2, 20));
        expect(_drawn(tester, 'b'), rectMoreOrLessEquals(place, epsilon: 0.01));
        expect(
          _bodyOf(tester, 'b').opacity,
          moreOrLessEquals(_contentOf(tester, 'b'), epsilon: 0.01),
        );
        await tester.pump(glassPumpStep);
      }
      expect(_contentOf(tester, 'b'), greaterThan(0.9));
    });

    testWidgets('right to left it comes out mirrored', (tester) async {
      Future<List<Rect>> run(TextDirection direction) async {
        await addOnTheWay(
          tester,
          from: 0,
          to: 20,
          frames: 4,
          direction: direction,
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

    testWidgets('it keeps its place and its speed as that turns to another '
        'while it waits', (tester) async {
      for (final change in <void Function()>[
        () => _row(tester).lead(60),
        () => _row(tester).lead(0),
        () => _row(tester).show([_item('b')]),
        () => _row(tester).show([_item('a', width: 70), _item('b')]),
      ]) {
        await addOnTheWay(tester, from: 0, to: 26, frames: 3);
        await tester.pumpMotionFrames(3);
        expect(_contentOf(tester, 'b'), 0);
        final before = _drawn(tester, 'b');
        await tester.pump(glassPumpStep);
        final last = _drawn(tester, 'b');
        final step = last.center - before.center;
        withGlassContainerAnimation(change);
        await tester.pump(glassPumpStep);
        final after = _drawn(tester, 'b');
        expect(
          (after.center - last.center - step).distance,
          lessThan(1.5),
          reason: 'no jump: $before, $last, $after',
        );
        expect(_bodyOf(tester, 'b').opacity, 1);
        expect(await _heldFrames(tester, 'b'), lessThan(3));
        await tester.settleMotion();
        expect(_bodyOf(tester, 'b').frame.rect, isNull);
        expect(_contentOf(tester, 'b'), 1);
      }
    });
  });

  testWidgets('out of a neighbour that itself still comes out of a third it '
      'starts where that has its glass, and moves none of the two at once', (
    tester,
  ) async {
    for (final frames in [4, 12, 24]) {
      await _add(tester, _Row(items: [a]));
      await tester.pumpMotionFrames(frames);
      final before = [_drawn(tester, 'a'), _drawn(tester, 'b')];
      withGlassContainerAnimation(
        () => _row(tester).show([a, _item('b'), _item('c')]),
      );
      await tester.pump();
      final [first, second] = before;
      expect(_drawn(tester, 'a'), rectMoreOrLessEquals(first, epsilon: 0.01));
      expect(_drawn(tester, 'b'), rectMoreOrLessEquals(second, epsilon: 0.01));
      expect(
        (_drawn(tester, 'c').center - second.center).distance,
        lessThan(1),
        reason: '$frames',
      );
      await tester.settleMotion();
      expect(_contentOf(tester, 'c'), 1);
    }
  });

  testWidgets('it waits in a neighbour and pushes it only where the two lie '
      'apart: 4 points, not 0 (iOS 27.3 simulator)', (tester) async {
    Future<(int, double)> run(double gap) async {
      await _add(tester, _Row(items: [a], gap: gap));
      final held = await _heldFrames(tester, 'b');
      await _add(tester, _Row(items: [a], gap: gap));
      var pushed = 0.0;
      for (var i = 0; i < 40; i++) {
        pushed = math.max(pushed, _drawn(tester, 'a').left);
        await tester.pump(glassPumpStep);
      }
      return (held, pushed);
    }

    final (apart, push) = await run(4);
    expect(apart, greaterThan(6));
    expect(push, greaterThan(5));
    final (touching, none) = await run(0);
    expect(touching, 1);
    expect(none, lessThan(1));
  });

  testWidgets('in a MotionLayout that moves its neighbour it starts inside '
      "that neighbour's glass and comes out as in a layout that moves it at "
      'once', (tester) async {
    Future<List<(Rect, Rect)>> run({
      required bool first,
      required bool slides,
    }) async {
      await _add(
        tester,
        _Row(items: [a], slides: slides, align: Alignment.topCenter),
        first: first,
      );
      return [
        for (var i = 0; i < 40; i++)
          await tester
              .pump(i == 0 ? Duration.zero : glassPumpStep)
              .then((_) => (_drawn(tester, 'a'), _drawn(tester, 'b'))),
      ];
    }

    for (final first in [false, true]) {
      final slid = await run(first: first, slides: true);
      final moved = await run(first: first, slides: false);
      final (neighbour, body) = slid.first;
      expect(neighbour.expandToInclude(body), neighbour, reason: '$first');
      for (final (i, (neighbour, body)) in slid.indexed) {
        expect(neighbour, rectMoreOrLessEquals(moved[i].$1, epsilon: 0.01));
        expect(body, rectMoreOrLessEquals(moved[i].$2, epsilon: 0.01));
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
