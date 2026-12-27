// What stands at the edges of a page's content reads its scroll view's layout
// in the frame of it: a scroll view tells of its extents once that frame is
// over.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';

const _page = Key('page');

Widget _rows(int count, {double scrolled = 0}) => ListView(
  controller: scrolled == 0
      ? null
      : ScrollController(initialScrollOffset: scrolled),
  children: [
    for (var i = 0; i < count; i++)
      SizedBox(
        height: 44,
        child: ColoredBox(
          color: i.isEven ? const Color(0xFF3366CC) : const Color(0xFFCC9933),
        ),
      ),
  ],
);

/// Where the content of a list lies past an edge of it.
final _places = <String, Widget Function(Widget list)>{
  'a page': (list) => GlassPageScaffold(child: list),
  'a list with a bar of the app': (list) => GlassPageScaffold(
    child: GlassSafeAreaBar(
      edge: AxisDirection.down,
      bar: const SizedBox(height: 60),
      child: list,
    ),
  ),
  'glass over a page': (list) => GlassPageScaffold(
    child: Center(
      child: FractionallySizedBox(
        heightFactor: 0.7,
        child: GlassSurface(child: GlassContentScroll(child: list)),
      ),
    ),
  ),
};

GlassPageScaffold _titled(Widget child) => GlassPageScaffold(
  navigationBar: const GlassNavigationBar(title: Text('Inbox')),
  child: child,
);

/// A bar of an app's own, which shows how much of the list has gone by.
class const _ReadBar() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 122,
    child: ValueListenableBuilder(
      valueListenable: GlassContentScroll.maybeFollowedOf(context)!,
      builder: (context, scroll, _) => scroll == null
          ? const SizedBox()
          : ValueListenableBuilder(
              valueListenable: scroll.select(
                (scroll) => scroll.metrics?.pixels ?? 0,
              ),
              builder: (context, gone, _) => Align(
                alignment: Alignment.bottomLeft,
                child: SizedBox(
                  width: gone,
                  height: 8,
                  child: const ColoredBox(color: Color(0xFF00AA00)),
                ),
              ),
            ),
    ),
  );
}

/// What comes to show a list that lies past its edges already.
final _arrivals = <String, Widget Function({required bool come})>{
  'a page': ({required come}) =>
      come ? _titled(_rows(40)) : const SizedBox.expand(),
  'a page that opens scrolled': ({required come}) =>
      come ? _titled(_rows(40, scrolled: 300)) : const SizedBox.expand(),
  'a list in place of a spinner': ({required come}) =>
      _titled(come ? _rows(40) : const Center(child: Text('Loading'))),
  'a list of an indexed stack': ({required come}) => _titled(
    IndexedStack(
      index: come ? 1 : 0,
      children: [_rows(4), _rows(40, scrolled: 300)],
    ),
  ),
  "a list under an app's own bar": ({required come}) => GlassPageScaffold(
    navigationBar: const PreferredSize(
      preferredSize: Size.fromHeight(60),
      child: _ReadBar(),
    ),
    child: come ? _rows(40, scrolled: 300) : const SizedBox.expand(),
  ),
  'a list the app marks': ({required come}) => _titled(
    come
        ? GlassContentScroll(
            edgeEffects: const GlassScrollEdgeEffects(
              top: GlassScrollEdgeEffect.hard,
            ),
            child: _rows(40, scrolled: 300),
          )
        : const SizedBox.expand(),
  ),
};

Future<RgbaPixels> _drawn(WidgetTester tester) =>
    boundaryPixels(tester, find.byKey(_page), pixelRatio: 1);

int _apart(RgbaPixels a, RgbaPixels b) {
  var apart = 0;
  for (var i = 0; i < a.bytes.length; i++) {
    if ((a.bytes[i] - b.bytes[i]).abs() > 12) apart++;
  }
  return apart;
}

void main() {
  for (final MapEntry(key: name, value: place) in _places.entries) {
    Widget app(int rows) => RepaintBoundary(
      key: _page,
      child: GlassTestApp(home: place(_rows(rows))),
    );

    testWidgets('$name shows its edges as they are in the frame the window '
        'turns and its list starts to scroll or ends to', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(app(10));
      await tester.settleMotion();
      for (final window in [
        GlassTestWindows.iPhoneLandscape,
        GlassTestWindows.iPhone,
      ]) {
        window.apply(tester);
        await tester.pumpMotionFrames(1);
        final first = await _drawn(tester);
        await tester.settleMotion();
        expect(_apart(first, await _drawn(tester)), 0);
      }
    });

    testWidgets('$name shows its edges as they are in the frame its list '
        'grows past them or no longer reaches them', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(app(4));
      await tester.settleMotion();
      for (final rows in [30, 4]) {
        await tester.pumpWidget(app(rows));
        final first = await _drawn(tester);
        await tester.settleMotion();
        expect(_apart(first, await _drawn(tester)), 0);
      }
    });
  }

  for (final MapEntry(key: name, value: scene) in _arrivals.entries) {
    testWidgets('$name shows its edges and its bar as they are in its first '
        'frame', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      Widget app({required bool come}) => RepaintBoundary(
        key: _page,
        child: GlassTestApp(home: scene(come: come)),
      );
      await tester.pumpWidget(app(come: false));
      await tester.settleMotion();
      await tester.pumpWidget(app(come: true));
      final first = await _drawn(tester);
      await tester.settleMotion();
      expect(_apart(first, await _drawn(tester)), 0);
    });
  }

  testWidgets('a tab shows the edges of its list and the bars around it as '
      'they are in its first frame', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final tabs = GlassTabController();
    addTearDown(tabs.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(
          controller: tabs,
          tabs: [
            GlassTab(
              id: 'mail',
              label: const Text('Mail'),
              icon: const SizedBox.square(dimension: 20),
              builder: (_) => const SizedBox.expand(),
            ),
            GlassTab(
              id: 'inbox',
              label: const Text('Inbox'),
              icon: const SizedBox.square(dimension: 20),
              builder: (_) => RepaintBoundary(
                key: _page,
                child: _titled(_rows(40, scrolled: 300)),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    tabs.selectedTab = 'inbox';
    await tester.pump();
    final first = await _drawn(tester);
    await tester.settleMotion();
    expect(_apart(first, await _drawn(tester)), 0);
  });

  testWidgets('a column a window comes to have room for shows its edges as '
      'they are in its first frame', (tester) async {
    GlassTestWindows.iPadWindowSmallest.apply(tester);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _page,
        child: GlassTestApp(
          home: GlassSplitView(
            primary: _titled(_rows(40)),
            secondary: _titled(_rows(40, scrolled: 300)),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    GlassTestWindows.iPadFull.apply(tester);
    await tester.pump();
    final first = await _drawn(tester);
    await tester.settleMotion();
    expect(_apart(first, await _drawn(tester)), 0);
  });
}
