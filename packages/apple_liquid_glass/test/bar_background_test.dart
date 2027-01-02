// The background of a navigation bar and a toolbar: where it lies as the page
// scrolls, searches and goes, what its builder hears, and what the page leaves
// to it.
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bar_items.dart';
import 'support/duo_poses.dart';

const _orange = Color(0xFFFF8D28);

int _built = 0;

class const _Strip(final GlassBarBackgroundDetails details)
    extends StatelessWidget {
  this;

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

Widget _strip(BuildContext context, GlassBarBackgroundDetails details) {
  _built++;
  return _Strip(details);
}

Widget _app(
  Widget home, {
  TextDirection direction = TextDirection.ltr,
  DuoPose? pose,
  GlassThemeData? theme,
}) => WidgetsApp(
  color: const Color(0xFFFFFFFF),
  debugShowCheckedModeBanner: false,
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => Directionality(
    textDirection: direction,
    child: GlassTestScope(
      theme: theme ?? const GlassThemeData(),
      child: pose == null
          ? child!
          : GlassEnvironmentOverride(barColumn: pose.column, child: child!),
    ),
  ),
  home: home,
);

Widget _rows(ScrollController scroll, {VoidCallback? onTap}) => ListView(
  controller: scroll,
  physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
  children: [
    for (var i = 0; i < 40; i++)
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(height: 50, child: Text('Row $i')),
      ),
  ],
);

ScrollController _scroll() {
  final scroll = ScrollController();
  addTearDown(scroll.dispose);
  return scroll;
}

_Strip _stripAt(WidgetTester tester, AxisDirection edge) => tester
    .widgetList<_Strip>(find.byType(_Strip))
    .singleWhere((strip) => strip.details.edge == edge);

Rect _rectAt(WidgetTester tester, AxisDirection edge) => tester.getRect(
  find.byWidgetPredicate(
    (widget) => widget is _Strip && widget.details.edge == edge,
  ),
);

double _under(WidgetTester tester, AxisDirection edge) =>
    _stripAt(tester, edge).details.scrolledUnder.value;

List<GlassScrollEdgeDetails> _edges(WidgetTester tester) => [
  for (final band in tester.widgetList<GlassScrollEdgeBand>(
    find.byType(GlassScrollEdgeBand),
  ))
    band.details,
];

void main() {
  for (final direction in TextDirection.values) {
    testWidgets("a bar's background goes with its large title and its field as "
        'the content scrolls them away, and ends at the row, '
        '${direction.name}', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final scroll = _scroll();
      await tester.pumpWidget(
        _app(
          GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              largeTitle: const Text('Trips'),
              searchField: const GlassSearchField(),
              style: GlassNavigationBar.styleFrom(backgroundBuilder: _strip),
            ),
            child: _rows(scroll),
          ),
          direction: direction,
        ),
      );
      await tester.settleMotion();
      final whole = tester.getRect(find.byType(GlassNavigationBar));
      expect(whole.height, greaterThan(150));
      _built = 0;
      for (final offset in [0.0, 20.0, 70.0, whole.height - 54, 130.0, 900.0]) {
        scroll.jumpTo(offset);
        await tester.pump();
        expect(
          _rectAt(tester, AxisDirection.up),
          Rect.fromLTRB(
            0,
            0,
            402,
            (whole.bottom - offset).clamp(62 + 54, double.infinity),
          ),
          reason: 'at $offset',
        );
      }
      expect(_built, 0);
      scroll.jumpTo(0);
      await tester.pump();
      final finger = await tester.startGesture(const Offset(200, 500));
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(const Offset(0, 12));
        await tester.pump(glassPumpStep);
      }
      expect(scroll.offset, lessThan(-30));
      expect(
        _rectAt(tester, AxisDirection.up).bottom,
        moreOrLessEquals(whole.bottom - scroll.offset, epsilon: 0.01),
      );
      await finger.up();
      await tester.settleMotion();
      expect(_rectAt(tester, AxisDirection.up).bottom, whole.bottom);
    });
  }

  testWidgets("an inline bar's background stays as it is on a pull", (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final scroll = _scroll();
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Trips'),
            style: GlassNavigationBar.styleFrom(backgroundBuilder: _strip),
          ),
          child: _rows(scroll),
        ),
      ),
    );
    await tester.settleMotion();
    final finger = await tester.startGesture(const Offset(200, 500));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(0, 12));
      await tester.pump(glassPumpStep);
    }
    expect(scroll.offset, lessThan(-30));
    expect(
      _rectAt(tester, AxisDirection.up),
      const Rect.fromLTRB(0, 0, 402, 62 + 54),
    );
    await finger.up();
    await tester.settleMotion();
  });

  testWidgets("a toolbar's background reaches from the page's bottom to 10 "
      'points above the capsules, and the page keeps clear of it', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    Future<double> bottomPadding(GlassToolbarStyle? style) async {
      late double padding;
      await tester.pumpWidget(
        _app(
          GlassPageScaffold(
            toolbar: GlassToolbar(items: [barIcon('a')], style: style),
            child: Builder(
              builder: (context) {
                padding = MediaQuery.paddingOf(context).bottom;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      );
      await tester.settleMotion();
      return padding;
    }

    expect(await bottomPadding(null), 76);
    expect(find.byType(GlassBarBackground), findsNothing);
    final glyph = tester.getRect(find.byKey(const Key('a')));
    expect(
      await bottomPadding(GlassToolbar.styleFrom(backgroundColor: _orange)),
      86,
    );
    expect(
      tester.getRect(find.byType(GlassBarBackground)),
      const Rect.fromLTRB(0, 874 - 86, 402, 874),
    );
    expect(find.byType(GlassBarBackground), paints..rect(color: _orange));
    expect(
      await bottomPadding(GlassToolbar.styleFrom(backgroundBuilder: _strip)),
      86,
    );
    expect(
      _rectAt(tester, AxisDirection.down),
      const Rect.fromLTRB(0, 874 - 86, 402, 874),
    );
    expect(tester.getRect(find.byKey(const Key('a'))), glyph);
  });

  testWidgets('a background hears when the content passes under its bar', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final scroll = _scroll();
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            largeTitle: const Text('Trips'),
            style: GlassNavigationBar.styleFrom(backgroundBuilder: _strip),
          ),
          toolbar: GlassToolbar(
            items: [barIcon('a')],
            style: GlassToolbar.styleFrom(backgroundBuilder: _strip),
          ),
          child: _rows(scroll),
        ),
      ),
    );
    await tester.settleMotion();
    Future<(double, double)> at(double offset) async {
      scroll.jumpTo(offset);
      await tester.settleMotion();
      return (
        _under(tester, AxisDirection.up),
        _under(tester, AxisDirection.down),
      );
    }

    expect(await at(0), (0, 1));
    expect(await at(40), (0, 1));
    expect(await at(300), (1, 1));
    expect(await at(scroll.position.maxScrollExtent), (1, 0));
    expect(await at(0), (0, 1));
  });

  testWidgets('a background hears nothing where its page does not scroll', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Trips'),
            style: GlassNavigationBar.styleFrom(backgroundBuilder: _strip),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.settleMotion();
    expect(_under(tester, AxisDirection.up), 0);
  });

  testWidgets('a page draws no edge effect under a background its bar builds, '
      'the theme among those who give it, and one under a color', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    Future<List<GlassScrollEdgeDetails>> under({
      GlassNavigationBarStyle? style,
      GlassThemeData? theme,
      GlassScrollEdgeEffects effects = const GlassScrollEdgeEffects(),
    }) async {
      final scroll = _scroll();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(
          GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('Trips'),
              style: style,
            ),
            child: GlassContentScroll(
              edgeEffects: effects,
              child: _rows(scroll),
            ),
          ),
          theme: theme,
        ),
      );
      scroll.jumpTo(300);
      await tester.settleMotion();
      return [
        for (final edge in _edges(tester))
          if (edge.edge == AxisDirection.up && edge.presence.value > 0) edge,
      ];
    }

    final drawn = GlassNavigationBar.styleFrom(backgroundBuilder: _strip);
    expect(await under(), hasLength(1));
    expect(
      await under(
        style: GlassNavigationBar.styleFrom(backgroundColor: _orange),
      ),
      hasLength(1),
    );
    expect(await under(style: drawn), isEmpty);
    expect(await under(theme: GlassThemeData(styles: [drawn])), isEmpty);
    expect(
      await under(
        style: drawn,
        effects: const GlassScrollEdgeEffects(top: GlassScrollEdgeEffect.hard),
      ),
      hasLength(1),
    );
  });

  testWidgets('a section header pinned under a built background keeps the '
      'effect behind it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final scroll = _scroll();
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Trips'),
            style: GlassNavigationBar.styleFrom(backgroundBuilder: _strip),
          ),
          child: CustomScrollView(
            controller: scroll,
            slivers: [
              const SliverSafeArea(
                bottom: false,
                sliver: SliverToBoxAdapter(child: SizedBox(height: 200)),
              ),
              GlassPinnedSection(
                header: const SizedBox(height: 30, child: Text('Header')),
                slivers: [
                  SliverList.builder(
                    itemCount: 40,
                    itemBuilder: (_, i) =>
                        SizedBox(height: 50, child: Text('$i')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.settleMotion();
    double presence() => _edges(
      tester,
    ).singleWhere((edge) => edge.edge == AxisDirection.up).presence.value;
    scroll.jumpTo(100);
    await tester.settleMotion();
    expect(_under(tester, AxisDirection.up), 1);
    expect(presence(), 0);
    scroll.jumpTo(400);
    await tester.settleMotion();
    expect(tester.getTopLeft(find.text('Header')).dy, 62 + 54);
    expect(presence(), 1);
    scroll.jumpTo(100);
    await tester.settleMotion();
    expect(presence(), 0);
  });

  testWidgets('text on no glass asks for no film over a background', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    Future<int> films(GlassToolbarStyle? style) async {
      await tester.pumpWidget(
        _app(
          GlassPageScaffold(
            toolbar: GlassToolbar(
              style: style,
              items: const [
                GlassBarItem.custom(
                  sharesBackground: false,
                  child: Text('3 trips'),
                ),
              ],
            ),
            child: _rows(_scroll()),
          ),
        ),
      );
      await tester.settleMotion();
      return _edges(
        tester,
      ).where((edge) => edge.edge == AxisDirection.down).length;
    }

    expect(await films(null), 1);
    expect(await films(GlassToolbar.styleFrom(backgroundColor: _orange)), 0);
  });

  testWidgets('no touch goes through a background, and where the content has '
      'taken the large title away every one reaches it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final scroll = _scroll();
    var taps = 0;
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            largeTitle: const Text('Trips'),
            style: GlassNavigationBar.styleFrom(backgroundBuilder: _strip),
          ),
          toolbar: GlassToolbar(
            items: [barIcon('a')],
            style: GlassToolbar.styleFrom(backgroundBuilder: _strip),
          ),
          child: _rows(scroll, onTap: () => taps++),
        ),
      ),
    );
    scroll.jumpTo(300);
    await tester.settleMotion();
    await tester.tapAt(const Offset(200, 62 + 30));
    await tester.tapAt(const Offset(200, 874 - 80));
    expect(taps, 0);
    await tester.tapAt(const Offset(200, 62 + 54 + 20));
    await tester.tapAt(const Offset(200, 874 - 90));
    expect(taps, 2);
  });

  testWidgets("a toolbar's background goes up with its search field and the "
      "navigation bar's out of its way, each in the field's own frame", (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final search = GlassSearchController();
    addTearDown(search.dispose);
    final plates = <GlassBarCapsuleDetails>{};
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            largeTitle: const Text('Trips'),
            style: GlassNavigationBar.styleFrom(backgroundBuilder: _strip),
          ),
          toolbar: GlassToolbar(
            items: [
              GlassBarItem.search(controller: search),
              barIcon('a'),
            ],
            style: GlassToolbar.styleFrom(
              backgroundBuilder: _strip,
              capsuleBuilder: (context, details) {
                if (details.isSearchField) plates.add(details);
                return const SizedBox.expand();
              },
            ),
          ),
          child: _rows(_scroll()),
        ),
      ),
    );
    await tester.settleMotion();
    void holds(String when) {
      final field = plates.last.frame.value.rect!;
      final top = tester
          .getTopLeft(
            find.descendant(
              of: find.byType(GlassBarView),
              matching: find.byType(GlassSearchField),
            ),
          )
          .dy;
      expect(field.height, moreOrLessEquals(48, epsilon: 4));
      expect(
        _rectAt(tester, AxisDirection.down).top,
        moreOrLessEquals(
          (top - 10).clamp(0, 874 - 86),
          epsilon: 0.6,
        ),
        reason: when,
      );
      expect(_rectAt(tester, AxisDirection.down).bottom, 874);
    }

    holds('at rest');
    search.openView();
    for (var i = 1; i <= 30; i++) {
      tester.view.viewInsets = FakeViewPadding(
        bottom: (i * 21.0).clamp(0, 336) * 3,
      );
      await tester.pump(glassPumpStep);
      holds('opening, frame $i');
    }
    await tester.settleMotion();
    expect(_rectAt(tester, AxisDirection.down).top, lessThan(874 - 336 - 48));
    expect(
      _rectAt(tester, AxisDirection.up),
      const Rect.fromLTRB(0, 0, 402, 62),
    );
    search.closeView();
    for (var i = 1; i <= 30; i++) {
      tester.view.viewInsets = FakeViewPadding(
        bottom: (336 - i * 21.0).clamp(0, 336) * 3,
      );
      await tester.pump(glassPumpStep);
      holds('closing, frame $i');
    }
    await tester.settleMotion();
    holds('closed');
    expect(
      _rectAt(tester, AxisDirection.up),
      const Rect.fromLTRB(0, 0, 402, 62 + 106),
    );
  });

  testWidgets("a background stacked under the bar's own search goes up with "
      'the field', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final search = GlassSearchController();
    addTearDown(search.dispose);
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            largeTitle: const Text('Trips'),
            searchField: GlassSearchField(controller: search),
            style: GlassNavigationBar.styleFrom(backgroundBuilder: _strip),
          ),
          child: _rows(_scroll()),
        ),
      ),
    );
    await tester.settleMotion();
    double gap() =>
        _rectAt(tester, AxisDirection.up).bottom -
        tester.getRect(find.byType(GlassSearchField)).bottom;
    final whole = _rectAt(tester, AxisDirection.up).bottom;
    final atRest = gap();
    search.openView();
    for (var i = 0; i < 30; i++) {
      await tester.pump(glassPumpStep);
      expect(gap(), moreOrLessEquals(atRest, epsilon: 0.6), reason: '$i');
    }
    await tester.settleMotion();
    expect(_rectAt(tester, AxisDirection.up).bottom, lessThan(whole - 100));
    search.closeView();
    await tester.settleMotion();
    expect(_rectAt(tester, AxisDirection.up).bottom, whole);
  });

  testWidgets('each page takes its background along, and the capsules stay', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final theme = GlassThemeData(
      styles: [
        GlassNavigationBar.styleFrom(backgroundBuilder: _strip),
        GlassToolbar.styleFrom(backgroundBuilder: _strip),
      ],
    );
    Widget page(String title) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: Text(title),
        trailing: [barIcon('a', key: const ValueKey('a'))],
      ),
      toolbar: GlassToolbar(items: [barIcon('b', key: const ValueKey('b'))]),
      child: const SizedBox.expand(),
    );
    await tester.pumpWidget(_app(page('A'), theme: theme));
    await tester.settleMotion();
    final glyph = tester.getCenter(find.byKey(const Key('a')));
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(GlassPageRoute<void>(builder: (_) => page('B')))
        .ignore();
    await tester.settleMotion();
    expect(find.byType(_Strip), findsNWidgets(2));
    final finger = await tester.startGlassPageBackSwipe(0.5);
    await tester.pump(glassPumpStep);
    final strips = [
      for (final element in find.byType(_Strip).evaluate())
        tester.getRect(find.byElementPredicate((e) => identical(e, element))),
    ];
    expect(strips, hasLength(4));
    expect(strips.where((rect) => rect.left > 150), hasLength(2));
    expect(strips.where((rect) => rect.left <= 0), hasLength(2));
    expect(
      tester.getCenter(find.byKey(const Key('a'))).dx,
      moreOrLessEquals(glyph.dx, epsilon: 20),
    );
    await finger.up();
    await tester.settleMotion();
  });

  testWidgets(
    "beside iPhone Duo's column a bar's background goes with its row, "
    'and a toolbar with no items left has none',
    (tester) async {
      duoCover.window.apply(tester);
      final scroll = _scroll();
      await tester.pumpWidget(
        _app(
          GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('Trips'),
              style: GlassNavigationBar.styleFrom(backgroundBuilder: _strip),
            ),
            toolbar: GlassToolbar(
              items: [barIcon('a')],
              style: GlassToolbar.styleFrom(backgroundBuilder: _strip),
            ),
            child: _rows(scroll),
          ),
          pose: duoCover,
        ),
      );
      await tester.settleMotion();
      expect(find.byType(_Strip), findsOneWidget);
      final atRest = _rectAt(tester, AxisDirection.up);
      expect(atRest.top, 0);
      final title = tester.getCenter(find.text('Trips')).dy;
      await tester.scrollGlassContent(find.byType(ListView), 300);
      await tester.settleMotion();
      final away = title - tester.getCenter(find.text('Trips')).dy;
      expect(away, greaterThan(20));
      expect(
        _rectAt(tester, AxisDirection.up),
        rectMoreOrLessEquals(atRest.translate(0, -away), epsilon: 0.01),
      );
    },
  );

  testWidgets('a bar outside a page stands on its background', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _app(
        Align(
          alignment: Alignment.bottomCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GlassNavigationBar(
                title: const Text('Trips'),
                style: GlassNavigationBar.styleFrom(backgroundBuilder: _strip),
              ),
              GlassToolbar(
                items: [barIcon('a')],
                style: GlassToolbar.styleFrom(backgroundBuilder: _strip),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.settleMotion();
    expect(
      _rectAt(tester, AxisDirection.up),
      tester.getRect(find.byType(GlassNavigationBar)),
    );
    final toolbar = tester.getRect(find.byType(GlassToolbar));
    expect(toolbar.height, 86);
    expect(_rectAt(tester, AxisDirection.down), toolbar);
    final glyph = tester.getRect(find.byKey(const Key('a')));
    expect(glyph.center.dy, toolbar.top + 10 + 24);
  });
}
