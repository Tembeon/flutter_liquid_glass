import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/sidebar_glyph.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wide enough for a split view in a half of another container.
const _wide = Size(2000, 1024);
const _narrow = Size(402, 874);

Widget _page(String title) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(title: Text(title)),
  child: const SizedBox.expand(),
);

final _a = _page('A');
final _b = _page('B');
final _c = _page('C');
const Widget _bare = SizedBox.expand();

Widget _split(Widget primary, Widget secondary) =>
    GlassSplitView(primary: primary, secondary: secondary);

Widget _beside(Widget primary, Widget secondary) =>
    GlassArrangement(primary: primary, secondary: secondary);

Widget _navigator(Widget first) => Navigator(
  onGenerateRoute: (_) => GlassPageRoute<void>(builder: (_) => first),
);

Widget _tabs(Widget first) => GlassTabScaffold(
  tabs: [
    for (final (id, child) in [('one', first), ('two', _bare)])
      GlassTab(
        id: id,
        icon: const SizedBox.square(dimension: 24),
        label: Text(id),
        builder: (_) => child,
      ),
  ],
);

void main() {
  void window(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  group('bars beside each other have one back button between them', () {
    for (final (what, page, bars) in [
      ('a page | tabs', _split(_a, _tabs(_b)), 'A'),
      ('a page | tabs of navigators', _split(_a, _tabs(_navigator(_b))), 'A'),
      ('tabs | a page', _split(_tabs(_a), _b), 'A'),
      ('no bar | a page', _split(_bare, _b), 'B'),
      ('no bar | tabs', _split(_bare, _tabs(_b)), 'B'),
      ('a page | a split view', _split(_a, _split(_b, _c)), 'A'),
      ('a split view + a page', _beside(_split(_a, _b), _c), 'A'),
      ('no bar | a split view', _split(_bare, _split(_b, _c)), 'B'),
      ('a page | an arrangement', _split(_a, _beside(_b, _c)), 'A'),
      ('a page + tabs', _beside(_a, _tabs(_b)), 'A'),
      ('tabs + a page', _beside(_tabs(_a), _b), 'A'),
      ('no bar + a page', _beside(_bare, _b), 'B'),
      ('a page + an arrangement', _beside(_a, _beside(_b, _c)), 'A'),
      ('an arrangement + a page', _beside(_beside(_a, _b), _c), 'A'),
      (
        'an arrangement with no bar + a page',
        _beside(_beside(_bare, _bare), _c),
        'C',
      ),
      (
        'a page + a navigator of an arrangement',
        _beside(_a, _navigator(_beside(_b, _c))),
        'A',
      ),
      ('a page + a split view', _beside(_a, _split(_b, _c)), 'A'),
      ('tabs of an arrangement', _tabs(_beside(_a, _b)), 'A'),
    ]) {
      testWidgets(what, (tester) async {
        window(tester, _wide);
        final app = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          GlassApp(navigatorKey: app, home: _page('Home')),
        );
        unawaited(
          app.currentState!.push(GlassPageRoute<void>(builder: (_) => page)),
        );
        for (var i = 0; i < 20; i++) {
          await tester.pump(glassPumpStep);
          expect(find.backButton().evaluate().length, lessThan(2));
        }
        await tester.settleMotion();
        final back = find.backButton().hitTestable();
        expect(back, findsOneWidget);
        expect(
          tester.getCenter(back).dx,
          lessThan(tester.getCenter(find.text(bars)).dx),
        );
        for (final other in ['A', 'B', 'C'].where((it) => it != bars)) {
          final title = find.text(other);
          if (title.evaluate().isEmpty) continue;
          final at = tester.getCenter(title).dx;
          expect(
            at,
            isNot(
              inInclusiveRange(
                tester.getCenter(back).dx,
                tester.getCenter(find.text(bars)).dx,
              ),
            ),
          );
        }
        await tester.tap(back);
        await tester.settleMotion();
        expect(app.currentState!.canPop(), isFalse);
        expect(find.backButton(), findsNothing);
      });
    }
  });

  testWidgets('a page of tabs in a navigator beside another page has the back '
      'button of its own', (tester) async {
    window(tester, _wide);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassApp(
        home: _beside(
          _a,
          Navigator(
            key: navigator,
            onGenerateRoute: (_) => GlassPageRoute<void>(builder: (_) => _b),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    expect(find.backButton().hitTestable(), findsNothing);
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(builder: (_) => _tabs(_navigator(_c))),
      ),
    );
    await tester.settleMotion();
    await tester.tap(find.backButton().hitTestable());
    await tester.settleMotion();
    expect(navigator.currentState!.canPop(), isFalse);
  });

  testWidgets('a navigator in an arrangement that shows one child has the back '
      'button of the page', (tester) async {
    window(tester, _narrow);
    final app = GlobalKey<NavigatorState>();
    await tester.pumpWidget(GlassApp(navigatorKey: app, home: _page('Home')));
    unawaited(
      app.currentState!.push(
        GlassPageRoute<void>(builder: (_) => _beside(_navigator(_a), _b)),
      ),
    );
    await tester.settleMotion();
    await tester.tap(find.backButton().hitTestable());
    await tester.settleMotion();
    expect(app.currentState!.canPop(), isFalse);
  });

  testWidgets('the back button goes to the other column as the first one loses '
      'its bar and gets it again', (tester) async {
    window(tester, _wide);
    final app = GlobalKey<NavigatorState>();
    final first = ValueNotifier<Widget>(_a);
    addTearDown(first.dispose);
    await tester.pumpWidget(GlassApp(navigatorKey: app, home: _page('Home')));
    unawaited(
      app.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => _split(
            ValueListenableBuilder(
              valueListenable: first,
              builder: (_, child, _) => child,
            ),
            _b,
          ),
        ),
      ),
    );
    await tester.settleMotion();
    double back() => tester.getCenter(find.backButton().hitTestable()).dx;
    final title = tester.getCenter(find.text('B')).dx;
    final atA = back();
    first.value = _bare;
    await tester.settleMotion();
    expect(back(), inExclusiveRange(atA, title));
    first.value = _a;
    await tester.settleMotion();
    expect(back(), atA);
  });

  group('the sidebar button of a split view', () {
    final sidebar = find.byType(GlassSidebarGlyph).hitTestable();

    for (final (what, build) in <(String, Widget Function(Widget))>[
      ('beside a page', (split) => _beside(_a, split)),
      ('in the secondary column of another', (split) => _split(_a, split)),
    ]) {
      testWidgets('stays in its bar $what', (tester) async {
        window(tester, _wide);
        final controller = GlassSplitViewController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          GlassApp(
            home: build(
              GlassSplitView(
                controller: controller,
                primary: _b,
                secondary: _c,
              ),
            ),
          ),
        );
        await tester.settleMotion();
        final count = sidebar.evaluate().length;
        controller.hide(GlassSplitViewColumn.primary);
        await tester.settleMotion();
        expect(sidebar, findsNWidgets(count));
        final rects = [
          for (var at = 0; at < count; at++) tester.getCenter(sidebar.at(at)),
        ]..sort((a, b) => a.dx.compareTo(b.dx));
        await tester.tapAt(rects.last);
        await tester.settleMotion();
        expect(controller.isShowing(GlassSplitViewColumn.primary), isTrue);
      });
    }

    testWidgets('shows its hidden column again from the bars of a split view '
        'in the other', (tester) async {
      window(tester, _wide);
      final controller = GlassSplitViewController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        GlassApp(
          home: GlassSplitView(
            controller: controller,
            primary: _a,
            secondary: _split(_b, _c),
          ),
        ),
      );
      await tester.settleMotion();
      controller.hide(GlassSplitViewColumn.primary);
      await tester.settleMotion();
      expect(sidebar, findsNWidgets(2));
      expect(
        tester.getCenter(sidebar.first).dx,
        lessThan(tester.getCenter(find.text('B')).dx),
      );
      await tester.tap(sidebar.first);
      await tester.settleMotion();
      expect(controller.isShowing(GlassSplitViewColumn.primary), isTrue);
    });
  });
}
