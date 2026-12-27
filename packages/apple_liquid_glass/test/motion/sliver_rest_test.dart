// Lists of a scroll view that lie past what it keeps: they hold no row, and
// what shows never tells.

import 'dart:math' as math;
import 'dart:ui' show clampDouble;

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/frames.dart';

const _header = 30.0;

/// The lists of a page: how many rows each has, and what makes their heights.
class const _Lists({
  required final ScrollController controller,
  required final List<int> counts,
  required final double Function(int list, int row, double width, double text)
  heightOf,
  final bool identified = false,
  final bool reverse = false,
  final Axis axis = Axis.vertical,
  final TextDirection direction = TextDirection.ltr,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Lists> createState() => _ListsState();
}

class _ListsState() extends State<_Lists> {
  late List<List<int>> rows = [
    for (final count in widget.counts) [for (var i = 0; i < count; i++) i],
  ];
  Size size = const Size(400, 600);
  double text = 1;
  int salt = 0;

  /// Every row built, as its list and its id.
  final List<(int, int)> built = [];

  void change(VoidCallback change) => setState(change);

  Widget _row(int list, int id) {
    built.add((list, id));
    final height = widget.heightOf(
      list,
      id * 31 + salt,
      widget.axis == Axis.vertical ? size.width : size.height,
      text,
    );
    return SizedBox(
      key: ValueKey((list, id)),
      width: widget.axis == Axis.vertical ? null : height,
      height: widget.axis == Axis.vertical ? height : null,
    );
  }

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(text)),
    child: Directionality(
      textDirection: widget.direction,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox.fromSize(
          size: size,
          child: CustomScrollView(
            controller: widget.controller,
            reverse: widget.reverse,
            scrollDirection: widget.axis,
            physics: const ClampingScrollPhysics(),
            scrollCacheExtent: const ScrollCacheExtent.pixels(250),
            slivers: [
              for (final (list, ids) in rows.indexed)
                SliverMainAxisGroup(
                  slivers: [
                    SliverToBoxAdapter(
                      child: SizedBox.square(
                        key: ValueKey(list),
                        dimension: _header,
                      ),
                    ),
                    if (widget.identified)
                      SliverMotionList(
                        ids: List.of(ids),
                        itemBuilder: (context, id) => _row(list, id),
                      )
                    else
                      SliverJumpList.builder(
                        itemCount: ids.length,
                        itemBuilder: (context, i) => _row(list, ids[i]),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The lists that hold a row.
Set<int> _holding(WidgetTester tester) => {
  for (final MapEntry(:key) in _rows(tester, all: true).entries)
    if (key case (final int list, _)) list,
};

/// Where the headers and the rows start and end from the start of the view, in
/// the direction it scrolls in: those that show, or [all] that are laid out.
Map<Object, (double, double)> _rows(WidgetTester tester, {bool all = false}) {
  final viewport = tester.renderObject<RenderViewportBase>(
    find.byType(Viewport),
  );
  final view = viewport.size;
  final places = <Object, (double, double)>{};
  void visit(Element element) {
    if (element.widget.key case ValueKey(:final Object value)
        when element.widget is SizedBox) {
      final box = element.renderObject! as RenderBox;
      final rect = MatrixUtils.transformRect(
        box.getTransformTo(viewport),
        Offset.zero & box.size,
      );
      final (start, end) = switch (viewport.axisDirection) {
        AxisDirection.down => (rect.top, rect.bottom),
        AxisDirection.up => (view.height - rect.bottom, view.height - rect.top),
        AxisDirection.right => (rect.left, rect.right),
        AxisDirection.left => (view.width - rect.right, view.width - rect.left),
      };
      final extent =
          axisDirectionToAxis(viewport.axisDirection) == Axis.vertical
          ? view.height
          : view.width;
      if (all || end > 0.01 && start < extent - 0.01) {
        places[value] = (start, end);
      }
    }
    element.visitChildren(visit);
  }

  tester.element(find.byType(Viewport)).visitChildren(visit);
  return places;
}

double _any(int list, int row, double width, double text) =>
    10 + math.Random(list * 7919 + row).nextDouble() * 90;

void main() {
  for (final identified in [false, true]) {
    final which = identified ? 'with ids' : 'without ids';

    group('lists $which past what the scroll view keeps', () {
      Future<_ListsState> show(
        WidgetTester tester,
        ScrollController scroll, {
        List<int>? counts,
        double Function(int, int, double, double) heightOf = _any,
        bool reverse = false,
        Axis axis = Axis.vertical,
        TextDirection direction = TextDirection.ltr,
      }) async {
        addTearDown(scroll.dispose);
        final key = GlobalKey<_ListsState>();
        await tester.pumpWidget(
          _Lists(
            key: key,
            controller: scroll,
            counts: counts ?? [for (var i = 0; i < 60; i++) 40],
            heightOf: heightOf,
            identified: identified,
            reverse: reverse,
            axis: axis,
            direction: direction,
          ),
        );
        return key.currentState!;
      }

      testWidgets('hold no row, before it and after it, and build none with '
          'the page', (tester) async {
        final scroll = ScrollController();
        final page = await show(tester, scroll, heightOf: (_, _, _, _) => 50);
        scroll.jumpTo(30 * (_header + 2000) + 500);
        await tester.pump();
        expect(_holding(tester), {30});
        page.built.clear();
        page.change(() {});
        await tester.pump();
        expect(page.built.map((row) => row.$1).toSet(), {30});
        expect(page.built, hasLength(lessThanOrEqualTo(24)));
      });

      testWidgets('give way to the start of the page without a row of them '
          'built', (tester) async {
        final scroll = ScrollController();
        final page = await show(tester, scroll, heightOf: (_, _, _, _) => 50);
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.pump();
        page.built.clear();
        scroll.jumpTo(0);
        await tester.pump();
        expect(page.built.map((row) => row.$1).toSet(), {0});
        expect(page.built, hasLength(lessThanOrEqualTo(24)));
      });

      // The last scrolls to where rounding would put a first row 4e-14 before
      // the start of its list.
      for (final seed in [for (var i = 0; i < 24; i++) i, 260]) {
        testWidgets('move nothing that shows, whatever became of them '
            '($seed)', (tester) async {
          final random = math.Random(seed);
          final scroll = ScrollController();
          double heightOf(int list, int row, double width, double text) =>
              _any(list, row, width, text) * text * 400 / width;
          final page = await show(
            tester,
            scroll,
            counts: [
              for (var i = 0; i < 30; i++)
                random.nextInt(random.nextInt(4) == 0 ? 60 : 5),
            ],
            heightOf: heightOf,
            reverse: seed % 4 == 1,
            axis: seed % 5 == 2 ? Axis.horizontal : Axis.vertical,
            direction: seed.isEven ? TextDirection.ltr : TextDirection.rtl,
          );
          final log = <String>[];
          for (var step = 0; step < 120; step++) {
            // The rows wrap anew, at a width or a text size of their own.
            if (random.nextInt(25) == 0) {
              log.add('sized anew');
              page.change(() {
                page.text = 1 + random.nextInt(3) / 2;
                page.size = Size(
                  300 + 100.0 * random.nextInt(3),
                  500 + 100.0 * random.nextInt(2),
                );
              });
              await tester.pump();
            }
            await tester.pumpAndSettle();
            // Something becomes of rows that show nothing.
            if (random.nextInt(8) == 0) {
              final shown = _holding(tester);
              final far = [
                for (var i = 0; i < page.rows.length; i++)
                  if (page.rows[i].isNotEmpty && !shown.contains(i)) i,
              ];
              if (far.isNotEmpty) {
                final list = far[random.nextInt(far.length)];
                final ids = List.of(page.rows[list]);
                if (ids.length > 1 && random.nextBool()) {
                  ids.removeAt(random.nextInt(ids.length));
                } else {
                  ids.insert(random.nextInt(ids.length + 1), 1000 + step);
                }
                log.add(
                  'list $list: ${page.rows[list].length} to '
                  '${ids.length}',
                );
                final before = _rows(tester);
                withSpring(Spring.smooth, () {
                  page.change(() => page.rows[list] = ids);
                });
                await tester.pump();
                await tester.pump(frame);
                // One without ids does not know what came or went.
                if (identified && before.isNotEmpty) {
                  final after = _rows(tester);
                  for (final MapEntry(:key, :value) in before.entries) {
                    expect(
                      after[key]?.$1,
                      closeTo(value.$1, 0.01),
                      reason: '$seed, $log: $key',
                    );
                  }
                }
              }
            }
            // Past an end that was reckoned further on, it scrolls back to it.
            await tester.pumpAndSettle();
            final rows = _rows(tester);
            final max = scroll.position.maxScrollExtent;
            final from = scroll.offset;
            final far = random.nextInt(12) == 0;
            // Less than the list keeps laid out around the view.
            final by = far
                ? random.nextDouble() * max - from
                : (random.nextDouble() * 1.4 -
                          ((step ~/ 30).isEven ? 0.4 : 1)) *
                      240;
            final to = clampDouble(from + by, 0, max);
            log.add('$from to $to');
            scroll.jumpTo(to);
            await tester.pump();
            final now = _rows(tester);
            final places = now.values.toList()
              ..sort((a, b) => a.$1.compareTo(b.$1));
            for (var i = 1; i < places.length; i++) {
              final gap = places[i].$1 - places[i - 1].$2;
              expect(
                gap,
                closeTo(0, 0.01),
                reason: '$seed, $log: edge to edge',
              );
            }
            if (far || to == 0) continue;
            for (final MapEntry(:key, :value) in rows.entries) {
              final at = now[key];
              if (at == null) continue;
              expect(
                at.$1,
                closeTo(value.$1 - (to - from), 0.01),
                reason: '$seed, $log: $key',
              );
            }
          }
          // The way back leads to the first header.
          for (var i = 0; i < 400 && scroll.offset > 0; i++) {
            scroll.jumpTo(math.max(0, scroll.offset - 240));
            await tester.pump();
          }
          expect(_rows(tester)[0]!.$1, 0, reason: '$seed, $log');
        });
      }
    });
  }
}
