import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/scroll_cache.dart';
import 'fixtures/frames.dart';

const _view = 400.0;

/// How a page shows one of its parts, a title over rows.
enum _Part() {
  /// A box and a `SliverMotionList`, each a sliver of the scroll view.
  motion,

  /// A box and a [SliverJumpList], each a sliver of the scroll view.
  jump,

  /// The same in a padding around a group.
  padded,

  /// A `SliverMotionList` alone.
  bare;

  List<Widget> sliversOf(int id, int rows) {
    Widget row(BuildContext context, int row) => SizedBox(
      key: ValueKey('$id.$row'),
      height: heightOf(id * 100 + row),
      width: heightOf(id * 100 + row),
    );
    final ids = [for (var i = 0; i < rows; i++) i];
    final title = SliverToBoxAdapter(
      key: ValueKey('title $id'),
      child: SizedBox(key: ValueKey('$id.title'), height: 50, width: 50),
    );
    return switch (this) {
      motion => [
        title,
        SliverMotionList(key: ValueKey(id), ids: ids, itemBuilder: row),
      ],
      jump => [
        title,
        SliverJumpList.builder(
          key: ValueKey(id),
          itemCount: rows,
          itemBuilder: row,
        ),
      ],
      padded => [
        SliverPadding(
          key: ValueKey(id),
          padding: const EdgeInsets.all(20),
          sliver: SliverMainAxisGroup(
            slivers: [
              title,
              SliverMotionList(ids: ids, itemBuilder: row),
            ],
          ),
        ),
      ],
      bare => [
        SliverMotionList(key: ValueKey(id), ids: ids, itemBuilder: row),
      ],
    };
  }

  static double heightOf(int row) => 30 + row * 7 % 31;

  /// How long the part [id] is with [rows] rows.
  double lengthOf(int id, int rows) =>
      switch (this) {
        motion || jump => 50,
        padded => 90,
        bare => 0,
      } +
      [
        for (var row = 0; row < rows; row++) heightOf(id * 100 + row),
      ].fold<double>(0, (sum, height) => sum + height);
}

class const _Page({
  required final ScrollController controller,
  required final _Part part,
  final double cache = 250,
  final bool reverse = false,
  final Axis axis = Axis.vertical,
  final bool grouped = false,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState() extends State<_Page> {
  /// The parts of the page with how many rows each has.
  Map<int, int> parts = {for (var id = 1; id < 9; id++) id: 6};

  void change(Map<int, int> next) => setState(() => parts = next);

  @override
  Widget build(BuildContext context) {
    final slivers = [
      for (final MapEntry(key: id, value: rows) in parts.entries)
        ...widget.part.sliversOf(id, rows),
    ];
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: _view,
          height: _view,
          child: CustomScrollView(
            controller: widget.controller,
            reverse: widget.reverse,
            scrollDirection: widget.axis,
            scrollCacheExtent: scrollCache(widget.cache),
            slivers: [
              if (widget.grouped)
                SliverMainAxisGroup(slivers: slivers)
              else
                ...slivers,
            ],
          ),
        ),
      ),
    );
  }
}

/// Whole lists of a scroll view that shows its fourth come and go: what shows
/// stays where it is, as it does where rows of a list come and go before the
/// view.
void main() {
  Future<(_PageState, ScrollController)> open(
    WidgetTester tester, {
    required _Part part,
    double cache = 250,
    bool reverse = false,
    Axis axis = Axis.vertical,
    bool grouped = false,
    double? at,
  }) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final page = GlobalKey<_PageState>();
    await tester.pumpWidget(
      _Page(
        key: page,
        controller: controller,
        part: part,
        cache: cache,
        reverse: reverse,
        axis: axis,
        grouped: grouped,
      ),
    );
    final three = [for (var id = 1; id < 4; id++) part.lengthOf(id, 6)];
    controller.jumpTo(at ?? three.fold(120, (sum, length) => sum + length));
    await tester.pump();
    return (page.currentState!, controller);
  }

  final pieces = find.byWidgetPredicate(
    (widget) => widget is SizedBox && widget.key is ValueKey<String>,
  );

  Map<String, double> shown(
    WidgetTester tester, {
    Axis axis = Axis.vertical,
  }) => {
    for (final piece in pieces.evaluate())
      if ((piece.widget.key! as ValueKey<String>).value case final id)
        if (tester.getRect(find.byWidget(piece.widget)) case final at)
          if (axis == Axis.vertical ? (at.top, at.bottom) : (at.left, at.right)
              case (final start, final end) when end > 0 && start < _view)
            id: start,
  };

  void expectSame(Map<String, double> now, Map<String, double> then) {
    expect(now.keys, unorderedEquals(then.keys));
    for (final MapEntry(key: id, value: start) in then.entries) {
      expect(now[id], moreOrLessEquals(start, epsilon: 0.01), reason: id);
    }
  }

  const changes = {
    'one comes before the first': {
      20: 7, 1: 6, 2: 6, 3: 6, 4: 6, 5: 6, 6: 6, 7: 6, 8: 6, //
    },
    'one comes right before the one that shows': {
      1: 6, 2: 6, 3: 6, 20: 7, 4: 6, 5: 6, 6: 6, 7: 6, 8: 6, //
    },
    'three come in two places': {
      20: 7, 21: 1, 1: 6, 2: 6, 22: 12, 3: 6, 4: 6, 5: 6, 6: 6, 7: 6, 8: 6, //
    },
    'the first goes': {2: 6, 3: 6, 4: 6, 5: 6, 6: 6, 7: 6, 8: 6},
    'all before it go': {4: 6, 5: 6, 6: 6, 7: 6, 8: 6},
    'another takes the place of the first': {
      20: 11, 2: 6, 3: 6, 4: 6, 5: 6, 6: 6, 7: 6, 8: 6, //
    },
    'one comes after the view': {
      1: 6, 2: 6, 3: 6, 4: 6, 5: 6, 6: 6, 20: 7, 7: 6, 8: 6, //
    },
  };

  for (final part in _Part.values) {
    for (final MapEntry(key: what, value: next) in changes.entries) {
      for (final cache in [0.0, 250.0, 2000.0]) {
        testWidgets('${part.name}: $what, $cache pt kept', (tester) async {
          final (page, controller) = await open(
            tester,
            part: part,
            cache: cache,
          );
          final before = shown(tester);
          page.change(next);
          for (var i = 0; i < 10; i++) {
            await tester.pump(frame);
            expectSame(shown(tester), before);
          }

          // Up to the first of them, and nothing leaps on the way.
          for (var i = 0; controller.offset > 0; i++) {
            expect(i, lessThan(300));
            final last = shown(tester);
            final offset = controller.offset;
            final by = offset < 37 ? offset : 37.0;
            controller.jumpTo(offset - by);
            await tester.pump(frame);
            final now = shown(tester);
            for (final id in now.keys.where(last.containsKey)) {
              expect(
                now[id],
                moreOrLessEquals(last[id]! + by, epsilon: 0.01),
                reason: '$id at $offset',
              );
            }
          }
          final first = part == _Part.bare ? '0' : 'title';
          expect(shown(tester), contains('${next.keys.first}.$first'));
        });
      }
    }
  }

  const first = {20: 7, 1: 6, 2: 6, 3: 6, 4: 6, 5: 6, 6: 6, 7: 6, 8: 6};
  const gone = {2: 6, 3: 6, 4: 6, 5: 6, 6: 6, 7: 6, 8: 6};

  for (final part in _Part.values) {
    for (final (where, reverse, axis, grouped) in const [
      ('in a reversed view', true, Axis.vertical, false),
      ('in a horizontal view', false, Axis.horizontal, false),
      ('in a group', false, Axis.vertical, true),
    ]) {
      testWidgets('${part.name}: $where', (tester) async {
        final (page, _) = await open(
          tester,
          part: part,
          reverse: reverse,
          axis: axis,
          grouped: grouped,
        );
        final before = shown(tester, axis: axis);
        for (final next in [first, gone]) {
          page.change(next);
          for (var i = 0; i < 5; i++) {
            await tester.pump(frame);
            expectSame(shown(tester, axis: axis), before);
          }
        }
      });
    }

    testWidgets('${part.name}: what comes first shows at the start', (
      tester,
    ) async {
      final (page, controller) = await open(tester, part: part, at: 0);
      page.change(first);
      await tester.pump();
      expect(controller.offset, 0);
      final top = part == _Part.bare ? '20.0' : '20.title';
      expect(shown(tester), containsPair(top, part == _Part.padded ? 20 : 0));
    });

    testWidgets('${part.name}: an app that scrolls to the start gets there', (
      tester,
    ) async {
      final (page, controller) = await open(tester, part: part);
      page.change(first);
      controller.jumpTo(0);
      await tester.pump();
      expect(controller.offset, 0);
      expect(
        shown(tester),
        contains(part == _Part.bare ? '20.0' : '20.title'),
      );
    });

    testWidgets('${part.name}: under a finger and in its throw', (
      tester,
    ) async {
      final (page, controller) = await open(tester, part: part);
      Future<double> frameOn(String id) async {
        final was = shown(tester)[id]!;
        await tester.pump(frame);
        return shown(tester)[id]! - was;
      }

      final finger = await tester.startGesture(const Offset(50, 100));
      var clock = Duration.zero;
      await finger.moveBy(const Offset(0, 30), timeStamp: clock += frame);
      await tester.pump(frame);
      for (final next in [null, first, null, gone, null, null]) {
        if (next != null) page.change(next);
        await finger.moveBy(const Offset(0, 9), timeStamp: clock += frame);
        expect(await frameOn('4.3'), moreOrLessEquals(9, epsilon: 0.01));
      }
      await finger.up(timeStamp: clock);
      await tester.pump(frame);
      var by = await frameOn('4.3');
      expect(by, greaterThan(5));
      for (final next in [null, first, null, gone, null]) {
        if (next != null) page.change(next);
        final last = by;
        by = await frameOn('4.3');
        expect(by, inInclusiveRange(last * 0.8, last));
      }
      await untilRest(tester);
      expect(controller.offset, greaterThan(0));
    });

    testWidgets('${part.name}: one that showed in part goes', (tester) async {
      final (page, _) = await open(tester, part: part);
      page.change(const {1: 6, 2: 6, 3: 6, 5: 6, 6: 6, 7: 6, 8: 6});
      await tester.pump();
      final top = part == _Part.bare ? '5.0' : '5.title';
      expect(shown(tester), containsPair(top, part == _Part.padded ? 20 : 0));
    });
  }

  testWidgets('a scroll on its way back from the end goes along', (
    tester,
  ) async {
    Future<List<double>> walk(Map<int, int>? next) async {
      final (page, controller) = await open(tester, part: _Part.motion, at: 0);
      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pump();
      withSpring(
        Spring.smooth,
        () => page.change({for (var id = 1; id < 9; id++) id: id < 8 ? 6 : 1}),
      );
      final places = <double>[];
      for (var i = 0; i < 40; i++) {
        if (i == 5 && next != null) page.change(next);
        await tester.pump(frame);
        places.add(shown(tester)['8.title']!);
      }
      await tester.pumpWidget(const SizedBox());
      return places;
    }

    final alone = await walk(null);
    expect(alone.last, greaterThan(alone.first + 50));
    for (final (next, what) in [
      ({20: 7, for (var id = 1; id < 9; id++) id: id < 8 ? 6 : 1}, 'comes'),
      ({for (var id = 2; id < 9; id++) id: id < 8 ? 6 : 1}, 'goes'),
    ]) {
      final places = await walk(next);
      for (final (i, place) in places.indexed) {
        expect(
          place,
          moreOrLessEquals(alone[i], epsilon: 0.01),
          reason: '$what, frame $i',
        );
      }
    }
  });
}
