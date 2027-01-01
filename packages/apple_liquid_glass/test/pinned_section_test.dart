import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/surfaces/scroll_edge.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/pinned_headers.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'motion/fixtures/work_meter.dart';
import 'support/scroll_cache.dart';
import 'support/windows.dart';

const _header = 30.0;
const _row = 50.0;
const _rows = 20;

Widget _app(Widget child) => MediaQuery(
  data: const MediaQueryData(
    size: Size(402, 874),
    devicePixelRatio: 3,
    padding: EdgeInsets.only(top: 62, bottom: 34),
  ),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: GlassTestScope(child: child),
  ),
);

Widget _section() => GlassPinnedSection(
  header: const SizedBox(height: _header, child: Text('Header')),
  slivers: [
    SliverList.builder(
      itemCount: _rows,
      itemBuilder: (context, i) => SizedBox(height: _row, child: Text('$i')),
    ),
  ],
);

void main() {
  Future<void> phone(WidgetTester tester) async {
    iPhoneWithoutSafeArea.apply(tester);
  }

  testWidgets("an app's pinned section grows the bar's edge effect by its "
      'header while the header is pinned, and lets it go once the section '
      'has scrolled past the bar', (tester) async {
    await phone(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          navigationBar: const PreferredSize(
            preferredSize: Size.fromHeight(54),
            child: SizedBox(height: 54),
          ),
          child: GlassContentScroll(
            child: Builder(
              builder: (context) => CustomScrollView(
                controller: controller,
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.only(
                      top: MediaQuery.paddingOf(context).top,
                    ),
                  ),
                  _section(),
                  const SliverToBoxAdapter(child: SizedBox(height: 2000)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    const line = 62.0 + 54;
    const end = _header + _rows * _row;
    double header() => tester.getTopLeft(find.text('Header')).dy;
    double reach() => tester
        .widgetList<GlassScrollEdgeBand>(find.byType(GlassScrollEdgeBand))
        .map((band) => band.details)
        .firstWhere((edge) => edge.edge == AxisDirection.up)
        .reach!
        .value;
    expect(header(), line);
    expect(reach(), 0, reason: 'a header at rest on the bar is not pinned');

    controller.jumpTo(100);
    await tester.pump();
    expect(header(), line);
    expect(reach(), _header);
    expect(
      find.byType(FlatScrollEdge).first,
      paints..rect(rect: const Rect.fromLTWH(0, 0, 402, line + 40 + _header)),
      reason: 'the soft band, 40 past the bar, grows by the header',
    );

    controller.jumpTo(end - _header + 10);
    await tester.pump();
    expect(header(), moreOrLessEquals(line - 10), reason: 'pushed up');
    expect(reach(), _header);

    controller.jumpTo(end - 1);
    await tester.pump();
    expect(reach(), _header, reason: "the section's end is past the bar");

    controller.jumpTo(end);
    await tester.pump();
    expect(reach(), 0, reason: "the section's end is at the bar");

    controller.jumpTo(end + 200);
    await tester.pump();
    expect(reach(), 0);

    controller.jumpTo(100);
    await tester.pump();
    expect(reach(), _header);
  });

  for (final (kind, section) in <(String, Widget Function(List<Widget> rows))>[
    (
      'an app',
      (rows) => GlassPinnedSection(
        header: const SizedBox(height: _header, child: Text('Header')),
        slivers: [SliverList.list(children: rows)],
      ),
    ),
    (
      'a plain list',
      (rows) => GlassSliverListSection(
        layout: GlassListLayout.plain,
        header: const Text('Header'),
        itemCount: rows.length,
        itemBuilder: (context, i) => rows[i],
      ),
    ),
  ]) {
    for (final reverse in [false, true]) {
      testWidgets("the rows of $kind's section go with the scroll while its "
          'end pushes the header out${reverse ? ', reversed' : ''}', (
        tester,
      ) async {
        await phone(tester);
        // What rounding leaves of a sum of heights differs from sum to sum.
        for (var seed = 0; seed < 24; seed++) {
          final random = math.Random(seed);
          final heights = [
            for (var i = 0; i < 8; i++)
              44 + random.nextInt(50) + random.nextInt(3) / 10,
          ];
          final controller = ScrollController();
          addTearDown(controller.dispose);
          await tester.pumpWidget(
            _app(
              CustomScrollView(
                key: ValueKey(seed),
                controller: controller,
                reverse: reverse,
                slivers: [
                  section([
                    for (final (i, height) in heights.indexed)
                      SizedBox(height: height, child: Text('$i')),
                  ]),
                  const SliverToBoxAdapter(child: SizedBox(height: 2000)),
                ],
              ),
            ),
          );
          final last = find.text('7');
          double stands() =>
              tester.getTopLeft(last).dy +
              (reverse ? -1 : 1) * controller.offset;
          final at = stands();
          final length = heights.reduce((a, b) => a + b) + _header;
          for (var left = 60; left > 6; left--) {
            controller.jumpTo(((length - left) * 3).round() / 3);
            await tester.pump();
            expect(
              stands(),
              moreOrLessEquals(at, epsilon: 0.01),
              reason: 'heights $seed, $left left',
            );
          }
        }
      });
    }
  }

  testWidgets('outside a content scroll the header pins at the scroll '
      "view's top and grows no edge effect", (tester) async {
    await phone(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        CustomScrollView(
          controller: controller,
          slivers: [
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
            _section(),
            const SliverToBoxAdapter(child: SizedBox(height: 2000)),
          ],
        ),
      ),
    );
    expect(tester.getTopLeft(find.text('Header')).dy, 100);
    expect(
      find.ancestor(
        of: find.byType(GlassPinnedSection),
        matching: find.byType(PinnedHeaderScope),
      ),
      findsNothing,
    );

    controller.jumpTo(300);
    await tester.pump();
    expect(tester.getTopLeft(find.text('Header')).dy, 0);
    expect(find.byType(GlassScrollEdgeBand), findsNothing);

    controller.jumpTo(100 + _rows * _row + 10);
    await tester.pump();
    expect(tester.getTopLeft(find.text('Header')).dy, moreOrLessEquals(-10));
    expect(tester.takeException(), isNull);
  });

  testWidgets('sections past the view are left as they are, but for one whose '
      'sliver follows the scroll', (tester) async {
    await phone(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final heard = <double>[];
    await tester.pumpWidget(
      _app(
        CustomScrollView(
          controller: controller,
          slivers: [
            GlassPinnedSection(
              header: const SizedBox(height: _header),
              slivers: [
                SliverLayoutBuilder(
                  builder: (context, constraints) {
                    heard.add(constraints.scrollOffset);
                    return const SliverToBoxAdapter(
                      child: SizedBox(height: 200),
                    );
                  },
                ),
              ],
            ),
            for (var section = 0; section < 60; section++)
              GlassPinnedSection(
                header: SizedBox(height: _header, child: Text('$section')),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.all(8),
                    sliver: SliverMotionList<int>(
                      ids: [for (var row = 0; row < _rows; row++) row],
                      itemBuilder: (context, row) =>
                          const SizedBox(height: _row),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
    controller.jumpTo(30000);
    await tester.settleMotion();
    heard.clear();
    final meter = await WorkMeter.watch(() async {
      for (var i = 0; i < 10; i++) {
        controller.jumpTo(controller.offset + 4);
        await tester.pump();
      }
    });
    expect(
      meter.laidOut.where((type) => type == 'RenderSliverPadding').length / 10,
      lessThan(5),
    );
    expect(heard, [for (var i = 1; i <= 10; i++) 30000.0 - _header + 4 * i]);
  });

  for (final reverse in [false, true]) {
    testWidgets('sections before the view tell where they stand, '
        '${reverse ? 'in a list from the bottom up' : 'as it scrolls on'}', (
      tester,
    ) async {
      await phone(tester);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      const foot = 20.0;
      const length = _header + _rows * _row + foot;
      await tester.pumpWidget(
        _app(
          CustomScrollView(
            controller: controller,
            reverse: reverse,
            slivers: [
              for (var section = 0; section < 60; section++)
                GlassPinnedSection(
                  header: SizedBox(
                    key: ValueKey('header $section'),
                    height: _header,
                  ),
                  slivers: [
                    SliverMotionList<int>(
                      ids: [for (var row = 0; row < _rows; row++) row],
                      itemBuilder: (context, row) =>
                          const SizedBox(height: _row),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(key: ValueKey(section), height: foot),
                    ),
                  ],
                ),
            ],
          ),
        ),
      );
      final view = tester.getRect(find.byType(CustomScrollView));
      for (final offset in [12000.0, 12400.0, 25000.0, 3000.0]) {
        controller.jumpTo(offset);
        await tester.pump();
        await tester.pump();
        for (var section = 0; (section + 1) * length < offset; section++) {
          // The header that pinned went with the end of its section.
          for (final key in [
            ValueKey(section),
            ValueKey('header $section'),
          ]) {
            final at = tester.getRect(find.byKey(key, skipOffstage: false));
            expect(
              reverse ? view.bottom - at.top : at.bottom - view.top,
              moreOrLessEquals((section + 1) * length - offset, epsilon: 1e-6),
              reason: '$key at $offset',
            );
          }
        }
      }
    });
  }

  testWidgets('a bar taller than what is left of the page, as over a keyboard '
      'in a phone held sideways, lays the headers under it out', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(874, 120);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final scrolled in [0.0, 60.0]) {
      final controller = ScrollController(initialScrollOffset: scrolled);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          key: UniqueKey(),
          home: GlassPageScaffold(
            navigationBar: const GlassNavigationBar(title: Text('Search')),
            child: GlassSafeAreaBar(
              edge: AxisDirection.up,
              bar: const SizedBox(height: 90, width: double.infinity),
              child: CustomScrollView(
                controller: controller,
                slivers: [
                  SliverSafeArea(
                    sliver: GlassSliverListSection(
                      layout: GlassListLayout.plain,
                      header: const Text('Today'),
                      itemCount: 20,
                      itemBuilder: (context, i) =>
                          GlassListRow(title: Text('Letter $i')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: 'at $scrolled');
    }
  });

  for (final (name, spring) in const [
    ('smooth', Spring.smooth),
    ('snappy', Spring.snappy),
    ('bouncy', Spring.bouncy),
  ]) {
    for (final cache in [0.0, 250.0]) {
      testWidgets('the last section loses all its rows on a $name spring, and '
          'the scroll comes to rest at the end, cache $cache', (tester) async {
        for (final rows in [1, 2, 4, 9]) {
          final controller = ScrollController();
          addTearDown(controller.dispose);
          var left = rows;
          late StateSetter set;
          Widget section(String day, int rows) => GlassPinnedSection(
            header: Text(day),
            slivers: [
              SliverMotionList<String>(
                ids: [for (var i = 0; i < rows; i++) '$day $i'],
                itemBuilder: (_, id) => SizedBox(height: _row, child: Text(id)),
              ),
            ],
          );
          await tester.pumpWidget(
            GlassTestApp(
              key: UniqueKey(),
              home: StatefulBuilder(
                builder: (context, setState) {
                  set = setState;
                  return CustomScrollView(
                    controller: controller,
                    scrollCacheExtent: scrollCache(cache),
                    slivers: [section('Today', 30), section('Monday', left)],
                  );
                },
              ),
            ),
          );
          final position = controller.position;
          controller.jumpTo(position.maxScrollExtent);
          await tester.settleMotion();

          withSpring(spring, () => set(() => left = 0));
          for (var i = 0; i < 250; i++) {
            await tester.pump(const Duration(milliseconds: 16));
            expect(tester.takeException(), isNull, reason: '$rows in frame $i');
          }
          expect(
            position.pixels,
            closeTo(position.maxScrollExtent, 0.01),
            reason: '$rows rows',
          );
        }
      });
    }
  }
}
