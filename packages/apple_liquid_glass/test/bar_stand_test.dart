// Where the navigation bar stands while something has it out of its place: a
// search over it, or a page that has no bar. Whatever changes on the way, it
// goes on from where it is drawn.
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/device_time.dart';

GlassBarItem _icon(String name) => GlassBarItem(
  key: ValueKey(name),
  icon: SizedBox.square(key: ValueKey('icon $name'), dimension: 20),
  semanticLabel: name,
  onPressed: () {},
);

Widget _page(
  String name, {
  bool bar = true,
  Key? key,
  GlassSearchController? search,
}) => GlassPageScaffold(
  navigationBar: bar
      ? GlassNavigationBar(
          key: key,
          title: Text(name),
          trailing: [_icon(name)],
        )
      : null,
  toolbar: search == null
      ? null
      : GlassToolbar(items: [GlassBarSearchItem(controller: search)]),
  child: const SizedBox.expand(),
);

// The opacity [name]'s item is drawn at, its bar's included.
double _shown(WidgetTester tester, String name) {
  var opacity = 1.0;
  tester.element(find.byKey(ValueKey('icon $name'))).visitAncestorElements((
    ancestor,
  ) {
    if (ancestor.widget case MotionTransition(opacity: final fade?)) {
      opacity *= fade.value;
    }
    return true;
  });
  return opacity;
}

void main() {
  late GlobalKey<NavigatorState> navigator;
  late GlassSearchController search;
  setUp(() {
    navigator = GlobalKey();
    search = GlassSearchController();
  });
  tearDown(() => search.dispose());

  // Where [name]'s item stands.
  Offset at(WidgetTester tester, String name) =>
      tester.getTopLeft(find.byKey(ValueKey('icon $name')));

  Future<void> show(WidgetTester tester, Widget home) => tester.pumpWidget(
    GlassTestApp(navigatorKey: navigator, home: home),
  );

  void push(Widget page) => unawaited(
    navigator.currentState!.push(GlassPageRoute<void>(builder: (_) => page)),
  );

  testWidgets("a bar put in another's place rises out of the way of the "
      "toolbar's search as that did", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await show(tester, _page('Mail', key: const Key('one'), search: search));
    await tester.settleMotion();
    final rest = at(tester, 'Mail').dy;
    await show(tester, _page('Mail', key: const Key('two'), search: search));
    await tester.settleMotion();
    search.openView();
    await tester.settleMotion();
    expect(at(tester, 'Mail').dy, lessThan(rest - 50));
    expect(_shown(tester, 'Mail'), 0);
  });

  testWidgets("a bar put in another's place fades in on from it", (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await show(tester, _page('Mail', key: const Key('one'), search: search));
    await tester.settleMotion();
    search.openView();
    await tester.settleMotion();
    search.closeView();
    // The fade in starts late.
    while (_shown(tester, 'Mail') < 0.1) {
      await tester.pump(glassPumpStep);
    }
    var was = _shown(tester, 'Mail');
    await show(tester, _page('Mail', key: const Key('two'), search: search));
    for (var i = 0; i < 60; i++) {
      final now = _shown(tester, 'Mail');
      expect(now - was, inInclusiveRange(-0.05, 0.3));
      was = now;
      await tester.pump(glassPumpStep);
    }
    expect(was, 1);
  });

  testWidgets('its items fade in from where a search let go of on its way had '
      'them', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await show(tester, _page('Mail', search: search));
    await tester.settleMotion();
    search.openView();
    await tester.pumpMotionFrames(6);
    final before = _shown(tester, 'Mail');
    expect(before, inExclusiveRange(0.05, 0.95));
    search.closeView();
    for (var i = 0; i < 30; i++) {
      await tester.pump(glassPumpStep);
      expect(_shown(tester, 'Mail'), greaterThanOrEqualTo(before - 0.02));
    }
    await tester.settleMotion();
    expect(_shown(tester, 'Mail'), 1);
  });

  testWidgets('it goes out of the way of a search opened under a page as that '
      'page pops', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await show(tester, _page('Mail', search: search));
    push(_page('Letter'));
    await tester.settleMotion();
    search.openView();
    await tester.settleMotion();
    final rest = at(tester, 'Letter').dy;
    navigator.currentState!.pop();
    await tester.pumpMotionFrames(4);
    expect(at(tester, 'Mail').dy, moreOrLessEquals(rest, epsilon: 12));
    expect(_shown(tester, 'Mail'), greaterThan(0.5));
    await tester.settleMotion();
    expect(_shown(tester, 'Mail'), 0);
  });

  // Where the bar's first item stands in each frame of pages that come and go
  // before the ones under them have come to rest: every page has the same item.
  for (final (what, pages, pops) in [
    ('a page over one whose bar slides in', [false, true, true], 0),
    ('a pop to a page without one as it came over one with', [true, true], 2),
  ]) {
    testWidgets('it slides on from where it is as $what', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      Widget page({required bool bar}) => GlassPageScaffold(
        navigationBar: bar ? GlassNavigationBar(leading: [_icon('Add')]) : null,
        child: const SizedBox.expand(),
      );
      await show(tester, page(bar: pops == 0 && pages.first));
      if (pops > 0) {
        push(page(bar: true));
        await tester.settleMotion();
      }
      var was = double.nan;
      final steps = <double>[];
      Future<void> frames(int count) async {
        for (var i = 0; i < count; i++) {
          await tester.pump(glassPumpStep);
          final icon = find.byKey(const ValueKey('icon Add'));
          final now = icon.evaluate().isEmpty
              ? double.nan
              : at(tester, 'Add').dx;
          if (!(now - was).isNaN && was < 402) steps.add((now - was).abs());
          was = now;
        }
      }

      for (final bar in pages.skip(1)) {
        push(page(bar: bar));
        await frames(6);
      }
      if (pops > 0) {
        navigator.currentState!.popUntil((route) => route.isFirst);
      }
      await frames(60);
      expect(steps, isNotEmpty);
      expect(steps.reduce((a, b) => a > b ? a : b), lessThan(60));
    });
  }

  testWidgets('it slides on from where it is as the page under the finger, or '
      'the one it uncovers, gives its bar up', (tester) async {
    final now = pinDeviceTime(tester);
    GlassTestWindows.iPhone.apply(tester);
    final bars = ValueNotifier((home: true, top: true));
    addTearDown(bars.dispose);
    Widget page(bool Function(({bool home, bool top})) has) =>
        ValueListenableBuilder(
          valueListenable: bars,
          builder: (_, bars, _) => GlassPageScaffold(
            navigationBar: has(bars)
                ? GlassNavigationBar(
                    automaticallyImplyLeading: false,
                    leading: [_icon('Add')],
                  )
                : null,
            child: const SizedBox.expand(),
          ),
        );
    await show(tester, page((bars) => bars.home));
    push(page((bars) => bars.top));
    await tester.settleMotion();
    for (final without in [
      (home: false, top: true),
      (home: true, top: false),
    ]) {
      final finger = await tester.startGesture(const Offset(2, 400));
      var was = at(tester, 'Add').dx;
      Future<void> move(double by) async {
        await finger.moveBy(Offset(by, 0), timeStamp: now());
        await tester.pump(glassPumpStep);
        final to = at(tester, 'Add').dx;
        expect((to - was).abs(), lessThan(40), reason: '$without');
        was = to;
      }

      for (var i = 0; i < 12; i++) {
        await move(14);
      }
      bars.value = without;
      for (var i = 0; i < 30; i++) {
        await move(1);
      }
      await finger.cancel(timeStamp: now());
      await tester.settleMotion();
      bars.value = (home: true, top: true);
      await tester.settleMotion();
    }
  });

  for (final (what, home, other, page) in [
    ('over a page without one', false, false, true),
    ('over a page of another kind', true, true, true),
    ('under a page without one', true, false, false),
  ]) {
    testWidgets('it fades in its place with a page that cross-fades $what, and '
        'rides with it under a finger', (tester) async {
      final now = pinDeviceTime(tester);
      GlassTestWindows.iPhone.apply(tester);
      Widget named(String name, {required bool bar}) => GlassPageScaffold(
        navigationBar: bar ? GlassNavigationBar(leading: [_icon('Add')]) : null,
        child: Center(child: Text(name)),
      );
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: navigator,
          traits: const GlassTraitsOverrideData(
            reduceMotion: true,
            prefersCrossFade: true,
          ),
          home: named('below', bar: home),
        ),
      );
      if (other) {
        unawaited(
          navigator.currentState!.push(
            PageRouteBuilder<void>(
              pageBuilder: (_, _, _) =>
                  const ColoredBox(color: Color(0xFFFFFFFF)),
            ),
          ),
        );
      }
      await tester.settleMotion();
      final probe = GlassContinuityProbe(tester);
      final icon = find.byKey(const ValueKey('icon Add'));
      Future<Set<double>> places() async {
        final places = <double>{};
        for (var i = 0; i < 40; i++) {
          await probe.pump(1);
          if (icon.evaluate().isNotEmpty) places.add(at(tester, 'Add').dx);
        }
        return places;
      }

      await probe.pump(3);
      push(named('above', bar: page));
      final pushed = await places();
      expect(pushed, hasLength(1));
      navigator.currentState!.pop();
      expect(await places(), pushed);
      expect(probe.takeJumps(), isEmpty);

      push(named('above', bar: page));
      await tester.settleMotion();
      final finger = await tester.startGesture(const Offset(2, 400));
      for (var i = 0; i < 15; i++) {
        await finger.moveBy(const Offset(14, 0), timeStamp: now());
        await tester.pump(glassPumpStep);
      }
      final aside = tester.getCenter(find.text('above')).dx - 201;
      expect(aside, greaterThan(150));
      expect(
        at(tester, 'Add').dx - pushed.single,
        moreOrLessEquals(page ? aside : aside - 402, epsilon: 1),
      );
      await finger.cancel(timeStamp: now());
      await tester.settleMotion();
    });
  }

  testWidgets(
    'a bar a search has out of the way stays so as a page without one '
    'comes over it, and goes back under a finger',
    (tester) async {
      final now = pinDeviceTime(tester);
      GlassTestWindows.iPhone.apply(tester);
      await show(tester, _page('Mail', search: search));
      await tester.settleMotion();
      search.openView();
      await tester.settleMotion();
      void unseen() {
        if (find.byKey(const ValueKey('icon Mail')).evaluate().isNotEmpty) {
          expect(_shown(tester, 'Mail'), 0);
        }
      }

      push(_page('Bare', bar: false));
      for (var i = 0; i < 40; i++) {
        await tester.pump(glassPumpStep);
        unseen();
      }
      await tester.settleMotion();
      final finger = await tester.startGesture(const Offset(2, 400));
      for (var i = 0; i < 20; i++) {
        await finger.moveBy(const Offset(14, 0), timeStamp: now());
        await tester.pump(glassPumpStep);
        unseen();
      }
      await finger.up(timeStamp: now());
      for (var i = 0; i < 40; i++) {
        await tester.pump(glassPumpStep);
        unseen();
      }
    },
  );

  testWidgets('a bar its page gives up during a search leaves unseen', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await show(tester, _page('Mail', search: search));
    await tester.settleMotion();
    search.openView();
    await tester.settleMotion();
    await show(tester, _page('Mail', bar: false, search: search));
    for (var i = 0; i < 20; i++) {
      final icon = find.byKey(const ValueKey('icon Mail'));
      if (icon.evaluate().isEmpty) break;
      expect(_shown(tester, 'Mail'), 0);
      await tester.pump(glassPumpStep);
    }
  });

  testWidgets(
    "a tab's bar stands at once, though the bar of the tab before the "
    'last still leaves',
    (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final tabs = GlassTabController(initialTab: 'Mail');
      addTearDown(tabs.dispose);
      await show(
        tester,
        GlassTabScaffold(
          controller: tabs,
          tabs: [
            for (final name in ['Mail', 'Bare', 'Notes'])
              GlassTab(
                id: name,
                icon: const SizedBox.square(dimension: 24),
                label: Text(name),
                builder: (_) => _page(name, bar: name != 'Bare'),
              ),
          ],
        ),
      );
      await tester.settleMotion();
      tabs.selectedTab = 'Notes';
      await tester.settleMotion();
      Rect notes() => tester.getRect(find.byKey(const ValueKey('icon Notes')));
      final rest = notes();
      tabs.selectedTab = 'Mail';
      await tester.settleMotion();
      tabs.selectedTab = 'Bare';
      await tester.pumpMotionFrames(4);
      tabs.selectedTab = 'Notes';
      await tester.pumpMotionFrames(2);
      expect(notes(), rest);
    },
  );
}
