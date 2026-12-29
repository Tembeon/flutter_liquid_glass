import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'presentations/support.dart' show motionOnTestClock;

const _metrics = GlassToastMetrics();
const _saved = 'Saved to your library, tap to open it';

final _navigator = GlobalKey<NavigatorState>();

Widget _app(
  Widget home, {
  AlignmentGeometry alignment = Alignment.topCenter,
  TextDirection textDirection = TextDirection.ltr,
}) => WidgetsApp(
  navigatorKey: _navigator,
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => Directionality(
    textDirection: textDirection,
    child: GlassTestScope(
      child: GlassToaster(alignment: alignment, child: child!),
    ),
  ),
  home: home,
);

Widget _page(
  String title, {
  bool bar = true,
  bool large = false,
  bool hidesTabBar = false,
  PreferredSizeWidget? toolbar,
  List<String>? log,
}) => GlassPageScaffold(
  hidesTabBar: hidesTabBar,
  navigationBar: bar
      ? GlassNavigationBar(
          title: large ? null : Text(title),
          largeTitle: large ? Text(title) : null,
          trailing: [
            GlassBarButton(
              icon: const SizedBox.square(dimension: 20),
              semanticLabel: 'Search $title',
              onPressed: () => log?.add('search $title'),
            ),
          ],
        )
      : null,
  toolbar: toolbar,
  child: ListView(
    children: [
      for (var i = 0; i < 40; i++)
        SizedBox(height: 50, child: Text('$title row $i')),
    ],
  ),
);

Future<void> _push(WidgetTester tester, Widget page) async {
  unawaited(
    _navigator.currentState!.push(GlassPageRoute<void>(builder: (_) => page)),
  );
  await tester.settleMotion();
}

Future<void> _toast(WidgetTester tester, {String title = _saved}) async {
  showGlassToast(
    context: _navigator.currentContext!,
    duration: null,
    toast: GlassToast(title: Text(title)),
  );
  await tester.pumpMotionFrames(90);
}

Rect get _rect => _rectOf(_saved);

Rect _rectOf(String title) => find
    .ancestor(of: find.text(title), matching: find.byType(GlassToast))
    .evaluate()
    .map((element) {
      final box = element.renderObject! as RenderBox;
      return box.localToGlobal(Offset.zero) & box.size;
    })
    .single;

double _rowOf(WidgetTester tester) =>
    GlassNavigationBar.heightOf(tester.element(find.byType(GlassToaster)));

void main() {
  for (final (window, direction) in [
    (GlassTestWindows.iPhone, TextDirection.ltr),
    (GlassTestWindows.iPhone, TextDirection.rtl),
    (GlassTestWindows.iPhoneLandscape, TextDirection.ltr),
    (GlassTestWindows.iPadPro11, TextDirection.ltr),
  ]) {
    testWidgets('the buttons of a page and its back button take touches '
        'under a toast, $window ${direction.name}', (tester) async {
      window.apply(tester);
      motionOnTestClock(tester);
      final semantics = tester.ensureSemantics();
      final log = <String>[];
      await tester.pumpWidget(_app(_page('Home'), textDirection: direction));
      await _push(tester, _page('Next', log: log));
      await _toast(tester);
      final row = tester.getRect(find.byType(GlassNavigationBar)).top;
      expect(_rect.top, row + _rowOf(tester) + _metrics.margin);
      await tester.tap(find.bySemanticsLabel('Search Next'));
      await tester.pumpMotionFrames(30);
      expect(log, ['search Next']);
      await tester.tap(find.bySemanticsLabel('Home'));
      await tester.pumpMotionFrames(90);
      expect(find.text('Next'), findsNothing);
      expect(find.text(_saved), findsOneWidget);
      semantics.dispose();
    });
  }

  testWidgets('a toast stands under the row of a large title and stays there '
      'as the title scrolls away', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app(_page('Home', large: true)));
    await _toast(tester);
    final rest = _rect;
    expect(rest.top, 62 + _rowOf(tester) + _metrics.margin);
    await tester.drag(find.text('Home row 8'), const Offset(0, -300));
    await tester.pumpMotionFrames(90);
    expect(_rect, rest);
  });

  testWidgets('a toast moves under the bar of a page that comes in, on its '
      'spring, and back as the page goes', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app(_page('Home', bar: false)));
    await _toast(tester);
    final alone = 62 + _metrics.margin;
    final under = alone + _rowOf(tester);
    expect(_rect.top, alone);

    Future<void> follow({required double from, required double to}) async {
      var last = from;
      for (var frame = 0; frame < 120; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        final top = _rect.top;
        expect((top - last).abs(), lessThan(12), reason: 'frame $frame');
        last = top;
      }
      expect(last, moreOrLessEquals(to, epsilon: 0.01));
    }

    unawaited(
      _navigator.currentState!.push(
        GlassPageRoute<void>(builder: (_) => _page('Next')),
      ),
    );
    await follow(from: alone, to: under);
    _navigator.currentState!.pop();
    await follow(from: under, to: alone);
  });

  testWidgets('a toast keeps clear of the bar of a sheet it stands over', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    motionOnTestClock(tester);
    final semantics = tester.ensureSemantics();
    final log = <String>[];
    await tester.pumpWidget(_app(_page('Home', bar: false)));
    unawaited(
      showGlassSheet<void>(
        context: _navigator.currentContext!,
        detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
        initialDetent: GlassSheetDetent.large,
        builder: (_) => _page('Card', log: log),
      ),
    );
    await tester.settleMotion();
    await _toast(tester);
    final search = find.bySemanticsLabel('Search Card');
    expect(_rect.top, greaterThan(tester.getRect(search).bottom));
    await tester.tap(search);
    await tester.pumpMotionFrames(30);
    expect(log, ['search Card']);
    semantics.dispose();
  });

  testWidgets('a sheet whose bar stands lower leaves a toast at the top', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app(_page('Home', bar: false)));
    unawaited(
      showGlassSheet<void>(
        context: _navigator.currentContext!,
        detents: const [GlassSheetDetent.medium],
        builder: (_) => _page('Card'),
      ),
    );
    await tester.settleMotion();
    await _toast(tester);
    expect(_rect.top, 62 + _metrics.margin);
  });

  testWidgets('only the tab in sight places a toast', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    motionOnTestClock(tester);
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        GlassTabScaffold(
          controller: controller,
          tabs: [
            for (final (name, bar) in [('One', true), ('Two', false)])
              GlassTab(
                id: name,
                icon: const SizedBox.square(dimension: 24),
                label: Text(name),
                builder: (_) => _page(name, bar: bar),
              ),
          ],
        ),
      ),
    );
    await _toast(tester);
    final under = 62 + _rowOf(tester) + _metrics.margin;
    expect(_rect.top, under);
    controller.selectedTab = 'Two';
    await tester.pumpMotionFrames(90);
    expect(_rect.top, 62 + _metrics.margin);
    controller.selectedTab = 'One';
    await tester.pumpMotionFrames(90);
    expect(_rect.top, under);
  });

  testWidgets("an app's own tabs out of sight place no toast", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    motionOnTestClock(tester);
    Widget tabs(int index) => _app(
      IndexedStack(
        index: index,
        children: [_page('One'), _page('Two', bar: false)],
      ),
    );
    await tester.pumpWidget(tabs(1));
    await _toast(tester);
    expect(_rect.top, 62 + _metrics.margin);
    await tester.pumpWidget(tabs(0));
    await tester.pumpMotionFrames(90);
    expect(_rect.top, 62 + _rowOf(tester) + _metrics.margin);
  });

  testWidgets('a toast stands under a bar of the app added to the page', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    motionOnTestClock(tester);
    const filters = Key('filters');
    await tester.pumpWidget(
      _app(
        const GlassPageScaffold(
          navigationBar: GlassNavigationBar(title: Text('Home')),
          child: GlassSafeAreaBar(
            edge: AxisDirection.up,
            bar: SizedBox(key: filters, height: 40),
            child: SizedBox.expand(),
          ),
        ),
      ),
    );
    await _toast(tester);
    expect(
      _rect.top,
      tester.getRect(find.byKey(filters)).bottom + _metrics.margin,
    );
  });

  testWidgets(
    'a toast leaves the room of a bar that goes as the window turns',
    (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      motionOnTestClock(tester);
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => _page(
              'Home',
              bar: MediaQuery.orientationOf(context) == Orientation.portrait,
            ),
          ),
        ),
      );
      await _toast(tester);
      final row = _rowOf(tester);
      expect(_rect.top, greaterThanOrEqualTo(row));
      GlassTestWindows.iPhoneLandscape.apply(tester);
      await tester.pumpMotionFrames(1);
      expect(tester.takeException(), isNull);
      expect(
        _rect.top,
        GlassTestWindows.iPhoneLandscape.padding.top + _metrics.margin,
      );
      GlassTestWindows.iPhone.apply(tester);
      await tester.settleMotion();
      expect(_rect.top, greaterThanOrEqualTo(row));
    },
  );

  testWidgets('the bar of a column a toast does not stand over leaves it '
      'alone', (tester) async {
    GlassTestWindows.iPadFull.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(
      _app(
        Row(
          children: [
            SizedBox(width: 300, child: _page('Side')),
            Expanded(child: _page('Main', bar: false)),
          ],
        ),
      ),
    );
    await _toast(tester);
    expect(
      _rect.top,
      GlassTestWindows.iPadFull.padding.top + _metrics.margin,
    );
  });

  testWidgets('toasts at the bottom stand over the tab bar, a toolbar and '
      'where a page hides them at the bottom', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(
      _app(
        alignment: Alignment.bottomCenter,
        GlassTabScaffold(
          tabs: [
            for (final name in ['One', 'Two'])
              GlassTab(
                id: name,
                icon: const SizedBox.square(dimension: 24),
                label: Text(name),
                builder: (_) => _page(name),
              ),
          ],
        ),
      ),
    );
    await _toast(tester);
    final tabBar = tester.getRect(find.byType(GlassTabBar));
    expect(_rect.bottom, lessThanOrEqualTo(tabBar.top));
    expect(_rect.bottom, greaterThan(tabBar.top - 30));

    final inner = tester.state<NavigatorState>(find.byType(Navigator).last);
    unawaited(
      inner.push(
        GlassPageRoute<void>(builder: (_) => _page('Deep', hidesTabBar: true)),
      ),
    );
    await tester.pumpMotionFrames(120);
    expect(_rect.bottom, greaterThan(tabBar.top + 10));

    unawaited(
      _navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => _page(
            'Tools',
            toolbar: GlassToolbar(
              items: [
                GlassBarItem(
                  icon: const SizedBox.square(dimension: 20),
                  semanticLabel: 'Share',
                  onPressed: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpMotionFrames(120);
    final toolbar = tester.getRect(find.byType(GlassToolbar));
    expect(_rect.bottom, lessThanOrEqualTo(toolbar.top));
  });

  testWidgets('a toast that comes in while another stands enters under the '
      'bar', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app(_page('Home')));
    await _toast(tester, title: 'One');
    await _toast(tester, title: 'Two');
    final top = 62 + _rowOf(tester) + _metrics.margin;
    expect(_rectOf('Two').top, top);
    expect(_rectOf('One').top, _rectOf('Two').bottom + _metrics.gap);
  });

  testWidgets('a toast at rest under a bar asks for no frame', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app(_page('Home')));
    await _toast(tester);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
