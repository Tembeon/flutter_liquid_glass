import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/tab_bar.dart';

final _content = GlobalKey();

Widget _rows([String of = 'Row', int count = 40]) => ListView(
  children: [
    for (var i = 0; i < count; i++) SizedBox(height: 50, child: Text('$of $i')),
  ],
);

/// A scroll configuration that shows neither a scrollbar nor an overscroll
/// indicator, as an app writes one.
class const _Bare({required final Widget child}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ScrollConfiguration(
    behavior: ScrollConfiguration.of(
      context,
    ).copyWith(scrollbars: false, overscroll: false),
    child: child,
  );
}

Widget _beside(List<Widget> lists) =>
    Row(children: [for (final list in lists) Expanded(child: list)]);

// Two tabs, each a stack of pages whose first one holds what [first] gives, a
// link to a second page of rows among it.
Widget _tabs(Widget Function(int tab, Widget link) first) => GlassTestApp(
  home: GlassTabScaffold(
    minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
    tabs: [
      for (final (i, name) in ['One', 'Two'].indexed)
        GlassTab(
          id: name,
          icon: const SizedBox.square(dimension: 24),
          label: Text(name),
          builder: (_) => Navigator(
            onGenerateRoute: (_) => GlassPageRoute<void>(
              builder: (context) => GlassPageScaffold(
                navigationBar: const GlassNavigationBar(title: Text('First')),
                child: first(
                  i,
                  GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      GlassPageRoute<void>(
                        builder: (_) => GlassPageScaffold(
                          navigationBar: const GlassNavigationBar(
                            title: Text('Second'),
                          ),
                          child: _marked(_rows('Second')),
                        ),
                      ),
                    ),
                    child: const SizedBox(height: 60, child: Text('Open')),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  ),
);

// Whether the pages of [_tabs] mark their scroll views themselves.
var _marks = false;
Widget _marked(Widget child) =>
    _marks ? GlassContentScroll(child: child) : child;

Future<void> _expectBarFollows(WidgetTester tester, String reason) async {
  await dragContentUp(tester, 200);
  expect(tabBarBody(tester).width, lessThan(100), reason: reason);
}

Widget _page(
  Widget child, {
  Widget? largeTitle = const Text('Trips'),
  Widget? title,
}) => GlassTestApp(
  home: GlassPageScaffold(
    navigationBar: GlassNavigationBar(title: title, largeTitle: largeTitle),
    child: KeyedSubtree(key: _content, child: child),
  ),
);

MotionScroll? _followed() =>
    GlassContentScroll.maybeFollowedOf(_content.currentContext!)!.value;

// The room the page's bar takes: under it, the content's first row starts.
double _barEnd(WidgetTester tester) =>
    MediaQuery.paddingOf(tester.element(find.byKey(_content))).top;

void main() {
  testWidgets('the bars of a page follow its scroll view without being told, '
      'as they follow one in a GlassContentScroll', (tester) async {
    Future<List<Object?>> scrolled(Widget child) async {
      await tester.pumpWidget(_page(child));
      await tester.settleMotion();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await tester.settleMotion();
      final seen = [
        _followed()?.metrics?.pixels,
        tester.getTopLeft(find.text('Trips').first),
        find.byType(GlassScrollIndicator).evaluate().length,
        find.byType(GlassScrollEdgeBand).evaluate().length,
      ];
      await tester.pumpWidget(const SizedBox());
      return seen;
    }

    final marked = await scrolled(GlassContentScroll(child: _rows()));
    expect(marked.first, greaterThan(200));
    expect(await scrolled(_rows()), marked);
  });

  testWidgets('a page follows any vertical scroll view under its bar', (
    tester,
  ) async {
    for (final child in [
      const SingleChildScrollView(child: SizedBox(height: 3000)),
      const CustomScrollView(
        slivers: [SliverToBoxAdapter(child: SizedBox(height: 3000))],
      ),
      Column(children: [Expanded(child: _rows())]),
    ]) {
      await tester.pumpWidget(_page(child));
      await tester.settleMotion();
      expect(_followed(), isNotNull, reason: '$child');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a page opens with a scroll view that starts past its content, '
      'and follows it back', (tester) async {
    for (final past in [true, false]) {
      for (final bare in [false, true]) {
        final scroll = ScrollController(
          initialScrollOffset: past ? 5000 : -170,
        );
        final list = ListView.builder(
          controller: scroll,
          padding: EdgeInsets.zero,
          itemCount: 40,
          itemBuilder: (_, i) => SizedBox(height: 50, child: Text('Row $i')),
        );
        final reason = 'past its end $past, bare $bare';
        await tester.pumpWidget(_page(bare ? _Bare(child: list) : list));
        expect(tester.takeException(), isNull, reason: reason);
        await tester.settleMotion();
        final ScrollPosition(:minScrollExtent, :maxScrollExtent) =
            scroll.position;
        expect(
          scroll.offset,
          past ? maxScrollExtent : minScrollExtent,
          reason: reason,
        );
        expect(_followed()?.metrics?.pixels, scroll.offset, reason: reason);
        await tester.pumpWidget(const SizedBox());
        scroll.dispose();
      }
    }
  });

  testWidgets('a page leaves alone what does not pass under its bars', (
    tester,
  ) async {
    for (final child in [
      const Center(child: Text('Empty')),
      ListView(scrollDirection: Axis.horizontal),
      Builder(
        builder: (context) => Padding(
          padding: MediaQuery.paddingOf(context),
          child: _rows(),
        ),
      ),
      const Center(
        child: SizedBox(height: 100, child: GlassTextView(autofocus: true)),
      ),
      const Center(
        child: SizedBox(
          height: 200,
          child: GlassPicker(
            columns: [
              GlassPickerColumn(titles: ['One', 'Two', 'Three'], value: 0),
            ],
          ),
        ),
      ),
    ]) {
      await tester.pumpWidget(_page(child));
      await tester.settleMotion();
      expect(_followed(), isNull, reason: '$child');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the large title settles the list the bars follow, and one they '
      'do not stays where the finger left it', (tester) async {
    Future<double> let(Widget child) async {
      await tester.pumpWidget(_page(child));
      await tester.settleMotion();
      await tester.timedDrag(
        find.byType(Scrollable).first,
        const Offset(0, -15),
        const Duration(seconds: 1),
      );
      await tester.settleMotion();
      final scrollable = find.byType(Scrollable).first;
      final at = tester.state<ScrollableState>(scrollable).position.pixels;
      await tester.pumpWidget(const SizedBox());
      return at;
    }

    expect(await let(_rows()), 0);
    expect(await let(SafeArea(child: _rows())), 15);
  });

  testWidgets('a GlassContentScroll in the page keeps its scroll view and is '
      'the only one that draws', (tester) async {
    Future<int> layersOf(Widget child) async {
      await tester.pumpWidget(_page(child));
      await tester.settleMotion();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await tester.settleMotion();
      expect(_followed()?.metrics?.pixels, greaterThan(200));
      final bands = find.byType(GlassScrollIndicator).evaluate().length;
      await tester.pumpWidget(const SizedBox());
      return bands;
    }

    expect(await layersOf(GlassContentScroll(child: _rows())), 1);
    expect(
      await layersOf(
        GlassContentScroll(showsIndicators: false, child: _rows()),
      ),
      0,
    );
  });

  for (final bare in [false, true]) {
    testWidgets(
      'a list that makes room for an empty page gives the large title '
      'back, and the next one is followed'
      '${bare ? ', with neither scrollbar nor overscroll' : ''}',
      (
        tester,
      ) async {
        final trips = ValueNotifier(true);
        addTearDown(trips.dispose);
        await tester.pumpWidget(
          _page(
            ValueListenableBuilder(
              valueListenable: trips,
              builder: (context, some, _) => some
                  ? (bare ? _Bare(child: _rows()) : _rows())
                  : const Center(child: Text('No trips')),
            ),
          ),
        );
        await tester.settleMotion();
        final title = find.text('Trips').first;
        final rest = tester.getTopLeft(title);
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
        await tester.settleMotion();
        expect(tester.getTopLeft(title), isNot(rest));

        trips.value = false;
        await tester.settleMotion();
        expect(_followed(), isNull);
        expect(tester.getTopLeft(title), rest);

        trips.value = true;
        await tester.settleMotion();
        expect(_followed()?.metrics?.pixels, 0);
      },
    );
  }

  testWidgets('of lists that take turns the bars follow the one shown', (
    tester,
  ) async {
    final shown = ValueNotifier(0);
    addTearDown(shown.dispose);
    await tester.pumpWidget(
      _page(
        ValueListenableBuilder(
          valueListenable: shown,
          builder: (context, index, _) => IndexedStack(
            index: index,
            children: [
              for (final (i, name) in ['A', 'B'].indexed)
                TickerMode(enabled: i == index, child: _rows(name)),
            ],
          ),
        ),
      ),
    );
    await tester.settleMotion();
    shown.value = 1;
    await tester.settleMotion();
    await tester.drag(find.text('B 3'), const Offset(0, -300));
    await tester.settleMotion();
    final far = _followed()!.metrics!.pixels;
    expect(far, greaterThan(200));
    shown.value = 0;
    await tester.settleMotion();
    expect(_followed()!.metrics!.pixels, 0);
    shown.value = 1;
    await tester.settleMotion();
    expect(_followed()!.metrics!.pixels, far);
  });

  testWidgets('a page without a bar at its top follows what passes under the '
      'one at its bottom', (tester) async {
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          toolbar: const GlassToolbar(
            items: [GlassBarButton(label: Text('Done'))],
          ),
          child: Padding(
            padding: const EdgeInsets.only(top: 200),
            child: KeyedSubtree(key: _content, child: _rows()),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    expect(_followed(), isNotNull);
    expect(_barEnd(tester), lessThan(200));
  });

  testWidgets('a page without a bar at its top leaves alone a list that ends '
      'over the one at its bottom', (tester) async {
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          toolbar: const GlassToolbar(
            items: [GlassBarButton(label: Text('Done'))],
          ),
          child: Builder(
            builder: (context) => Padding(
              padding: MediaQuery.paddingOf(context),
              child: KeyedSubtree(key: _content, child: _rows()),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    expect(_followed(), isNull);
  });

  testWidgets('a bar of the app over the content leaves the page following it, '
      'and one band is drawn at each edge', (tester) async {
    for (final (name, barred) in [
      (
        'a safe area bar',
        (Widget list) => GlassSafeAreaBar(
          edge: AxisDirection.up,
          bar: const SizedBox(height: 40),
          child: list,
        ),
      ),
      (
        'a keyboard bar',
        (Widget list) =>
            GlassKeyboardBar(bar: const SizedBox(height: 50), child: list),
      ),
    ]) {
      Future<(double?, int)> scrolled(Widget list) async {
        await tester.pumpWidget(_page(barred(list)));
        await tester.settleMotion();
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
        await tester.settleMotion();
        final seen = (
          _followed()?.metrics?.pixels,
          find.byType(GlassScrollEdgeBand).evaluate().length,
        );
        await tester.pumpWidget(const SizedBox());
        return seen;
      }

      final marked = await scrolled(GlassContentScroll(child: _rows()));
      expect(marked.$1, greaterThan(200), reason: name);
      expect(marked.$2, isPositive, reason: name);
      expect(await scrolled(_rows()), marked, reason: name);
    }
  });

  testWidgets('a list out of sight in an IndexedStack leads no bar, marked by '
      'the app or not', (tester) async {
    final shown = ValueNotifier(0);
    addTearDown(shown.dispose);
    addTearDown(() => _marks = false);
    for (_marks in [false, true]) {
      shown.value = 0;
      await tester.pumpWidget(
        _page(
          ValueListenableBuilder(
            valueListenable: shown,
            builder: (context, index, _) => IndexedStack(
              index: index,
              children: [
                _marked(_rows('A')),
                _marked(_rows('B')),
                const Center(child: Text('Empty')),
              ],
            ),
          ),
        ),
      );
      await tester.settleMotion();
      await tester.drag(find.text('A 3'), const Offset(0, -300));
      await tester.settleMotion();
      final far = _followed()!.metrics!.pixels;
      expect(far, greaterThan(200));
      shown.value = 1;
      await tester.settleMotion();
      expect(_followed()!.metrics!.pixels, 0);
      shown.value = 0;
      await tester.settleMotion();
      expect(_followed()!.metrics!.pixels, far);
      await tester.pumpWidget(const SizedBox());
    }

    await tester.pumpWidget(
      _page(
        IndexedStack(
          index: 1,
          children: [
            _rows(),
            const Center(child: Text('Empty')),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    expect(_followed(), isNull);
  });

  testWidgets('of two lists side by side the bars follow the one scrolled, '
      'whatever is laid out in the other, and the other once it goes', (
    tester,
  ) async {
    final rows = ValueNotifier<int?>(10);
    addTearDown(rows.dispose);
    await tester.pumpWidget(
      _page(
        ValueListenableBuilder(
          valueListenable: rows,
          builder: (context, count, _) => _beside([
            _rows('A'),
            if (count != null) _rows('B', count),
          ]),
        ),
      ),
    );
    await tester.settleMotion();
    await tester.drag(find.text('A 3'), const Offset(0, -300));
    await tester.settleMotion();
    final far = _followed()!.metrics!.pixels;
    expect(far, greaterThan(200));
    rows.value = 60;
    await tester.settleMotion();
    expect(_followed()!.metrics!.pixels, far);

    await tester.drag(find.text('B 5'), const Offset(0, -100));
    await tester.settleMotion();
    expect(_followed()!.metrics!.pixels, 100);
    rows.value = null;
    await tester.settleMotion();
    expect(_followed()!.metrics!.pixels, far);
  });

  testWidgets('lists that go together, with their page or before it, leave '
      'the bars none to follow', (tester) async {
    for (final after in [
      const SizedBox(),
      _page(const Center(child: Text('Empty'))),
    ]) {
      await tester.pumpWidget(_page(_beside([_rows('A'), _rows('B')])));
      await tester.settleMotion();
      await tester.drag(find.text('A 3'), const Offset(0, -100));
      await tester.settleMotion();
      await tester.pumpWidget(after);
      await tester.settleMotion();
      if (_content.currentContext != null) expect(_followed(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets(
    'a list without scrollbars that goes gives the large title back',
    (
      tester,
    ) async {
      final trips = ValueNotifier(true);
      addTearDown(trips.dispose);
      await tester.pumpWidget(
        _page(
          Builder(
            builder: (context) => ScrollConfiguration(
              behavior: ScrollConfiguration.of(
                context,
              ).copyWith(scrollbars: false),
              child: ValueListenableBuilder(
                valueListenable: trips,
                builder: (context, some, _) =>
                    some ? _rows() : const Center(child: Text('No trips')),
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      await tester.drag(find.text('Row 3'), const Offset(0, -300));
      await tester.settleMotion();
      trips.value = false;
      await tester.settleMotion();
      expect(_followed(), isNull);
    },
  );

  testWidgets('a tab bar follows the page in front again after a back, a back '
      'called off and a change of tab', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    addTearDown(() => _marks = false);
    for (_marks in [false, true]) {
      Future<void> open() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _tabs(
            (_, link) => _marked(
              ListView(
                children: [
                  link,
                  for (var i = 0; i < 40; i++) const SizedBox(height: 50),
                ],
              ),
            ),
          ),
        );
        await tester.settleMotion();
      }

      await open();
      await tester.tap(find.text('Open').hitTestable());
      await tester.settleMotion();
      Navigator.of(tester.element(find.text('Second 3'))).pop();
      await tester.settleMotion();
      await _expectBarFollows(tester, 'a back, marked: $_marks');

      await open();
      await tester.tap(find.text('Open').hitTestable());
      await tester.settleMotion();
      final finger = await tester.startGesture(const Offset(5, 500));
      for (final step in [8.0, -8.0]) {
        for (var i = 0; i < 8; i++) {
          await finger.moveBy(Offset(step, 0));
          await tester.pump(glassPumpStep);
        }
        await tester.pump(const Duration(milliseconds: 200));
      }
      await finger.up();
      await tester.settleMotion();
      expect(find.text('Second 3').hitTestable(), findsOneWidget);
      await _expectBarFollows(tester, 'called off, marked: $_marks');

      await open();
      await tester.tap(find.text('Two').hitTestable().first);
      await tester.settleMotion();
      await tester.tap(find.text('One').hitTestable().first);
      await tester.settleMotion();
      await _expectBarFollows(tester, 'a change of tab, marked: $_marks');
    }
  });

  testWidgets('a list that comes late into a page out of sight takes no tab '
      'bar from the page in front', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    for (final covered in [false, true]) {
      final loaded = ValueNotifier(false);
      addTearDown(loaded.dispose);
      await tester.pumpWidget(
        _tabs(
          (tab, link) => tab == 0 && !covered
              ? _rows()
              : ValueListenableBuilder(
                  valueListenable: loaded,
                  builder: (context, done, _) =>
                      done ? _rows('Late') : Center(child: link),
                ),
        ),
      );
      await tester.settleMotion();
      if (covered) {
        await tester.tap(find.text('Open').hitTestable());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
      } else {
        await tester.tap(find.text('Two').hitTestable().first);
        await tester.settleMotion();
        await tester.tap(find.text('One').hitTestable().first);
        await tester.settleMotion();
      }
      loaded.value = true;
      await tester.settleMotion();
      await _expectBarFollows(tester, covered ? 'under a page' : 'in a tab');
      await tester.pumpWidget(const SizedBox());
    }
  });
}
