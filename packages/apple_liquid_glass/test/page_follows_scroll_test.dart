import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _content = GlobalKey();

Widget _rows([String of = 'Row']) => ListView(
  children: [
    for (var i = 0; i < 40; i++) SizedBox(height: 50, child: Text('$of $i')),
  ],
);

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
        find.byType(ScrollEdgeBand).evaluate().length,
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

  testWidgets('a list that makes room for an empty page gives the large title '
      'back, and the next one is followed', (tester) async {
    final trips = ValueNotifier(true);
    addTearDown(trips.dispose);
    await tester.pumpWidget(
      _page(
        ValueListenableBuilder(
          valueListenable: trips,
          builder: (context, some, _) =>
              some ? _rows() : const Center(child: Text('No trips')),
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
  });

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
          find.byType(ScrollEdgeBand).evaluate().length,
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
}
