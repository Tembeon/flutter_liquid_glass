import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/tab_bar.dart';

// What scrolls in glass that floats over a page, such as an app's panel or a
// popover, is not the page's content: the page's bars neither follow it nor
// cover it.

const _panel = Rect.fromLTWH(20, 300, 300, 300);

Widget _rows(String name, [ScrollController? controller]) => ListView(
  controller: controller,
  children: [
    for (var i = 0; i < 40; i++) SizedBox(height: 50, child: Text('$name $i')),
  ],
);

Widget _surface(Widget child) => GlassSurface(
  shape: const LiquidRoundedSuperellipse(radius: 24),
  child: child,
);

Widget _island(Widget child) => GlassContainer(
  child: GlassIsland(
    id: #panel,
    shape: const LiquidRoundedSuperellipse(radius: 24),
    child: child,
  ),
);

class _Page(final WidgetTester _tester) {
  final page = ScrollController();
  final inner = ScrollController();
  final _content = GlobalKey();

  /// Opens the page, then a panel over it with the list in [holding].
  Future<void> open(
    Widget Function(Widget list) holding, {
    Widget Function(Widget child) glass = _surface,
  }) async {
    GlassTestWindows.iPhone.apply(_tester);
    addTearDown(page.dispose);
    addTearDown(inner.dispose);
    await _show(null);
    await _show(
      glass(
        Builder(
          builder: (context) => MediaQuery.removePadding(
            context: context,
            removeTop: true,
            removeBottom: true,
            child: holding(_rows('In', inner)),
          ),
        ),
      ),
    );
  }

  Future<void> _show(Widget? panel) async {
    await _tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          navigationBar: const GlassNavigationBar(largeTitle: Text('Trips')),
          child: Stack(
            key: _content,
            children: [
              _rows('Row', page),
              if (panel != null)
                Positioned.fromRect(rect: _panel, child: panel),
            ],
          ),
        ),
      ),
    );
    await _tester.settleMotion();
  }

  ScrollPosition? get followed => GlassContentScroll.maybeFollowedOf(
    _content.currentContext!,
  )!.value?.position;
}

Widget _bar() => const SizedBox(height: 40, child: Text('Bar'));

void main() {
  testWidgets("a content scroll on an island leaves the page's bars to the "
      'page', (tester) async {
    final rig = _Page(tester);
    await rig.open((list) => GlassContentScroll(child: list), glass: _island);
    rig.inner.jumpTo(200);
    await tester.settleMotion();
    expect(rig.followed, same(rig.page.position));
  });

  for (final (name, holding) in <(String, Widget Function(Widget))>[
    ('a content scroll', (list) => GlassContentScroll(child: list)),
    (
      'a bar over content',
      (list) => GlassSafeAreaBar(
        edge: AxisDirection.up,
        bar: _bar(),
        child: list,
      ),
    ),
    (
      'a keyboard bar',
      (list) => GlassKeyboardBar(bar: _bar(), child: list),
    ),
    (
      'a page',
      (list) => GlassPageScaffold(
        navigationBar: const GlassNavigationBar(title: Text('Inner')),
        child: list,
      ),
    ),
  ]) {
    testWidgets(
      "$name in a floating panel leaves the page's bars to the page",
      (
        tester,
      ) async {
        final rig = _Page(tester);
        await rig.open(holding);
        expect(rig.followed, same(rig.page.position));
        rig.inner.jumpTo(200);
        await tester.settleMotion();
        expect(rig.followed, same(rig.page.position));

        rig.page.jumpTo(300);
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.statusBar.name,
          SystemChannels.statusBar.codec.encodeMethodCall(
            const MethodCall('handleScrollToTop'),
          ),
          (_) {},
        );
        await tester.settleMotion();
        expect(rig.page.offset, 0);
        expect(rig.inner.offset, 200);
      },
    );
  }

  // Two tabs under a tab bar that minimizes, each a page that holds what
  // [content] gives; gives the context of the first.
  Future<BuildContext> openTabs(
    WidgetTester tester,
    Widget Function(String name) content,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    late BuildContext page;
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(
          minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
          tabs: [
            for (final name in ['One', 'Two'])
              GlassTab(
                id: name,
                icon: const SizedBox.square(dimension: 24),
                label: Text(name),
                builder: (_) => Navigator(
                  onGenerateRoute: (_) => GlassPageRoute<void>(
                    builder: (context) {
                      if (name == 'One') page = context;
                      return GlassPageScaffold(child: content(name));
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    return page;
  }

  // Scrolls the list [inner] drives, which leaves the tab bar whole; then,
  // with [close], the page's own, which minimizes it.
  Future<void> expectOnlyPageMinimizes(
    WidgetTester tester,
    ScrollController inner, {
    Future<void> Function()? close,
  }) async {
    final whole = tabBarBody(tester);
    await dragContentUp(
      tester,
      150,
      from: tester.getCenter(find.text('In 4')),
    );
    expect(inner.offset, greaterThan(100));
    expect(tabBarBody(tester), whole);
    await close?.call();
    expect(tabBarBody(tester), whole);
    await dragContentUp(
      tester,
      150,
      from: tester.getCenter(find.text('One 4')),
    );
    expect(tabBarBody(tester).width, lessThan(100));
  }

  for (final (name, level, holding) in [
    for (final level in PresentationLevel.values) ...[
      ('a list', level, (Widget list) => list),
      (
        'a content scroll',
        level,
        (Widget list) => GlassContentScroll(child: list),
      ),
      (
        'a content scroll under a bar',
        level,
        (Widget list) => GlassSafeAreaBar(
          edge: AxisDirection.up,
          bar: _bar(),
          child: GlassContentScroll(child: list),
        ),
      ),
      (
        'a page',
        level,
        (Widget list) => GlassPageScaffold(
          navigationBar: const GlassNavigationBar(title: Text('Inner')),
          child: list,
        ),
      ),
    ],
  ]) {
    testWidgets('$name in a sheet of the ${level.name} leaves the tab bar as '
        'the page has it', (tester) async {
      final inner = ScrollController();
      addTearDown(inner.dispose);
      final page = await openTabs(tester, _rows);
      unawaited(
        showGlassSheet<void>(
          context: page,
          level: level,
          detents: const [GlassSheetDetent.medium],
          builder: (_) => holding(_rows('In', inner)),
        ),
      );
      await tester.settleMotion();
      await expectOnlyPageMinimizes(
        tester,
        inner,
        close: () async {
          Navigator.of(tester.element(find.text('In 4'))).pop();
          await tester.settleMotion();
        },
      );
    });
  }

  testWidgets('a list in a full screen over a page leaves the tab bar as the '
      'page has it', (tester) async {
    final inner = ScrollController();
    addTearDown(inner.dispose);
    final page = await openTabs(tester, _rows);
    unawaited(
      showGlassFullScreen<void>(
        context: page,
        level: PresentationLevel.page,
        builder: (_) => GlassPageScaffold(child: _rows('In', inner)),
      ),
    );
    await tester.settleMotion();
    await expectOnlyPageMinimizes(
      tester,
      inner,
      close: () async {
        Navigator.of(tester.element(find.text('In 4'))).pop();
        await tester.settleMotion();
      },
    );
  });

  testWidgets('a list in the lower half of a page leaves the tab bar to the '
      'one that fills the page', (tester) async {
    for (final behind in [false, true]) {
      final inner = ScrollController();
      addTearDown(inner.dispose);
      await openTabs(tester, (name) {
        final panel = Positioned.fill(
          top: 437,
          child: ColoredBox(
            color: const Color(0xFFEEEEEE),
            child: _rows('In', name == 'One' ? inner : null),
          ),
        );
        return Stack(
          children: [
            if (behind) panel,
            _rows(name),
            if (!behind) panel,
          ],
        );
      });
      if (behind) {
        final whole = tabBarBody(tester);
        unawaited(
          inner.animateTo(150, duration: glassPumpStep * 9, curve: Curves.ease),
        );
        await tester.settleMotion();
        expect(inner.offset, 150);
        expect(tabBarBody(tester), whole);
      } else {
        await expectOnlyPageMinimizes(tester, inner);
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a list under a header of a page with no bar at its top '
      'minimizes the tab bar', (tester) async {
    await openTabs(
      tester,
      (name) => Padding(
        padding: const EdgeInsets.only(top: 200),
        child: _rows(name),
      ),
    );
    await dragContentUp(tester, 150);
    expect(tabBarBody(tester).width, lessThan(100));
  });

  testWidgets('a list scrolled in a popover of a page leaves the tab bar as '
      'the page has it', (tester) async {
    final inner = ScrollController();
    addTearDown(inner.dispose);
    final page = await openTabs(tester, _rows);
    final whole = tabBarBody(tester);
    unawaited(
      showGlassPopover<void>(
        context: page,
        level: PresentationLevel.page,
        anchor: const GlassAnchor.rect(Rect.fromLTWH(180, 200, 40, 40)),
        adaptation: GlassPopoverAdaptation.none,
        builder: (_) => SizedBox(
          width: 250,
          height: 300,
          child: GlassContentScroll(child: _rows('In', inner)),
        ),
      ),
    );
    await tester.settleMotion();
    await dragContentUp(
      tester,
      150,
      from: tester.getCenter(find.text('In 4')),
    );
    expect(inner.offset, greaterThan(100));
    expect(tabBarBody(tester), whole);
  });

  testWidgets('a bar in a floating panel stands at its edge while the page '
      'scrolls, with its own content clear of it', (tester) async {
    final rig = _Page(tester);
    await rig.open(
      (list) => GlassSafeAreaBar(
        edge: AxisDirection.up,
        bar: _bar(),
        child: GlassSafeAreaBar(
          edge: AxisDirection.down,
          bar: const SizedBox(height: 30, child: Text('Foot')),
          child: list,
        ),
      ),
    );
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Bar'), _panel.top);
    expect(top('Foot'), _panel.bottom - 30);
    expect(top('In 0'), _panel.top + 40);
    rig.page.jumpTo(100);
    await tester.settleMotion();
    expect(top('Bar'), _panel.top);

    rig.inner.jumpTo(rig.inner.position.maxScrollExtent);
    await tester.settleMotion();
    expect(tester.getBottomLeft(find.text('In 39')).dy, _panel.bottom - 30);
    final bands = [
      for (final band in tester.widgetList<GlassScrollEdgeBand>(
        find.descendant(
          of: find.byType(GlassSurface),
          matching: find.byType(GlassScrollEdgeBand),
        ),
      ))
        (band.details.edge, band.details.extent, band.details.hard),
    ];
    expect(bands, [
      (AxisDirection.up, 40, false),
      (AxisDirection.down, 30, false),
    ]);
  });

  group('the band behind a header at the rim', () {
    const header = 28.0;

    Future<void> show(
      WidgetTester tester, {
      double above = 60,
      double offset = 0,
    }) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        GlassTestApp(
          home: Stack(
            children: [
              Positioned.fromRect(
                rect: _panel,
                child: GlassSurface(
                  child: GlassContentScroll(
                    child: CustomScrollView(
                      key: ValueKey(offset),
                      controller: ScrollController(initialScrollOffset: offset),
                      slivers: [
                        SliverToBoxAdapter(child: SizedBox(height: above)),
                        const GlassPinnedSection(
                          header: SizedBox(height: header, child: Text('Head')),
                          slivers: [
                            SliverToBoxAdapter(child: SizedBox(height: 2000)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // How far the band is in, and how tall.
    (double, double) band(WidgetTester tester) {
      final details = tester
          .widget<GlassScrollEdgeBand>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is GlassScrollEdgeBand &&
                  widget.details.edge == AxisDirection.up,
            ),
          )
          .details;
      return (
        details.presence.value,
        details.extent + details.reach!.value,
      );
    }

    testWidgets('fades in as a finger takes the header there and out as it '
        'takes it away, as tall as the header all the way', (tester) async {
      await show(tester);
      await tester.settleMotion();
      expect(band(tester).$1, 0);
      final touch = await tester.startGesture(_panel.center);
      await touch.moveBy(const Offset(0, -30));
      await tester.pump(glassPumpStep);
      expect(band(tester).$1, 0);

      for (final (by, to) in [(-60.0, 1.0), (60.0, 0.0)]) {
        await touch.moveBy(Offset(0, by));
        var last = 1 - to;
        var steps = 0;
        while (band(tester).$1 != to) {
          await tester.pump(glassPumpStep);
          final (presence, tall) = band(tester);
          expect((presence - last).abs(), lessThan(0.2));
          expect(tall, header);
          last = presence;
          expect(steps += 1, lessThan(200));
        }
        expect(steps, greaterThan(8));
      }
      await touch.up();
      await tester.settleMotion();
    });

    testWidgets('is there at once where the header comes to the rim without a '
        'scroll', (tester) async {
      await show(tester, offset: 30);
      await tester.settleMotion();
      expect(band(tester).$1, 0);
      await show(tester, offset: 30, above: 20);
      expect(band(tester), (1.0, header));
      await show(tester, offset: 30);
      expect(band(tester).$1, 0);
    });

    testWidgets('is there in the first frame of a list that opens with the '
        'header at the rim', (tester) async {
      await show(tester, offset: 100);
      expect(band(tester), (1.0, header));
    });
  });

  testWidgets('the keys bring a row whole inside the rim', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: Stack(
          children: [
            Positioned.fromRect(
              rect: _panel,
              child: GlassSurface(
                child: GlassContentScroll(
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    itemCount: 30,
                    itemBuilder: (context, i) => GlassListRow(
                      title: Text('In $i'),
                      onPressed: () {},
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    for (final (key, times) in [
      (LogicalKeyboardKey.tab, 1),
      (LogicalKeyboardKey.arrowDown, 20),
      (LogicalKeyboardKey.arrowUp, 12),
    ]) {
      for (var i = 0; i < times; i++) {
        await tester.sendKeyEvent(key);
        await tester.pump();
        final row = FocusManager.instance.primaryFocus!.rect;
        expect(
          row.top - _panel.top,
          greaterThanOrEqualTo(0),
          reason: '$key $i',
        );
        expect(
          _panel.bottom - row.bottom,
          greaterThanOrEqualTo(0),
          reason: '$key $i',
        );
      }
    }
  });
}
