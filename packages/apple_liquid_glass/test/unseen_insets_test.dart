import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The bottom inset and padding each page's content last built with.
final _seen = <String, (double, double)>{};

class const _PageKey(super.value) extends ValueKey<String>;

Widget _page(String name) => KeyedSubtree(
  key: _PageKey(name),
  child: GlassPageScaffold(
    navigationBar: GlassNavigationBar(largeTitle: Text('Page $name')),
    resizeToAvoidBottomInset: false,
    child: GlassContentScroll(
      child: ListView(
        children: [
          Builder(
            builder: (context) {
              final media = MediaQuery.of(context);
              _seen[name] = (media.viewInsets.bottom, media.padding.bottom);
              return Text('In $name');
            },
          ),
          GlassListSection(
            children: [
              for (var i = 0; i < 6; i++)
                GlassListRow(title: Text('$name $i'), onPressed: () {}),
            ],
          ),
        ],
      ),
    ),
  ),
);

void _keyboard(WidgetTester tester, double height) {
  final view = tester.view;
  view.viewInsets = FakeViewPadding(bottom: height * view.devicePixelRatio);
  view.padding = FakeViewPadding(
    top: view.viewPadding.top,
    bottom: height > 0 ? 0 : view.viewPadding.bottom,
  );
}

void main() {
  tearDown(_seen.clear);

  final navigator = GlobalKey<NavigatorState>();
  final tabs = GlassTabController(initialTab: 'one');

  Widget tabbed() => GlassTabScaffold(
    controller: tabs,
    tabs: [
      for (final id in const ['one', 'two'])
        GlassTab(
          id: id,
          icon: const SizedBox.square(dimension: 24),
          label: Text(id),
          builder: (context) => _page(id),
        ),
    ],
  );

  BuildContext at(WidgetTester tester, String name) =>
      tester.element(find.text('In $name', skipOffstage: false));

  // What hides page one behind page two, and shows it again.
  final covers =
      <String, (Widget Function(), void Function(WidgetTester), VoidCallback)>{
        'a page over it': (
          () => _page('one'),
          (tester) => unawaited(
            navigator.currentState!.push(
              GlassPageRoute<void>(builder: (context) => _page('two')),
            ),
          ),
          () => navigator.currentState!.pop(),
        ),
        'a full screen over it': (
          () => _page('one'),
          (tester) => unawaited(
            showGlassFullScreen<void>(
              context: at(tester, 'one'),
              builder: (context) => _page('two'),
            ),
          ),
          () => navigator.currentState!.pop(),
        ),
        'another tab': (
          tabbed,
          (tester) => tabs.selectedTab = 'two',
          () => tabs.selectedTab = 'one',
        ),
      };

  for (final MapEntry(key: name, value: (home, hide, show)) in covers.entries) {
    testWidgets('a page behind $name does not follow the keyboard, '
        'and has its height in the frame that shows it', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      tabs.selectedTab = 'one';
      await tester.pumpWidget(
        GlassTestApp(navigatorKey: navigator, home: home()),
      );
      await tester.settleMotion();
      hide(tester);
      await tester.settleMotion();
      expect(_seen['two']!.$1, 0);
      final rest = _seen['one'];

      // The frames in which something of a page built.
      final built = {'one': <int>{}, 'two': <int>{}};
      var frame = 0;
      debugOnRebuildDirtyWidget = (element, _) {
        element.visitAncestorElements((above) {
          if (above.widget.key case _PageKey(:final value)) {
            built[value]!.add(frame);
            return false;
          }
          return true;
        });
      };
      for (frame = 1; frame <= 10; frame++) {
        _keyboard(tester, 30.0 * frame);
        await tester.pump(glassPumpStep);
      }
      debugOnRebuildDirtyWidget = null;
      expect(built['two'], hasLength(10));
      // A tab hears once that the tab bar makes room for the keyboard.
      expect(built['one'], hasLength(lessThanOrEqualTo(1)));
      expect(_seen, {'one': rest, 'two': (300.0, 0.0)});

      show();
      await tester.pump(glassPumpStep);
      expect(_seen['one'], (300.0, 0.0));
      await tester.settleMotion();
    });

    testWidgets('a page behind $name hears at once of a window that changes', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      tabs.selectedTab = 'one';
      await tester.pumpWidget(
        GlassTestApp(navigatorKey: navigator, home: home()),
      );
      await tester.settleMotion();
      hide(tester);
      await tester.settleMotion();
      _keyboard(tester, 300);
      await tester.pump(glassPumpStep);
      GlassTestWindows.iPhoneLandscape.apply(tester);
      await tester.pump(glassPumpStep);
      expect(
        MediaQuery.sizeOf(at(tester, 'one')),
        GlassTestWindows.iPhoneLandscape.size,
      );
      await tester.settleMotion();
    });
  }

  testWidgets('a sheet behind a full screen builds nothing as the keyboard '
      'slides', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(navigatorKey: navigator, home: const SizedBox.expand()),
    );
    unawaited(
      showGlassSheet<void>(
        context: navigator.currentState!.overlay!.context,
        builder: (context) => _page('one'),
      ),
    );
    await tester.settleMotion();
    unawaited(
      showGlassFullScreen<void>(
        context: at(tester, 'one'),
        builder: (context) => _page('two'),
      ),
    );
    await tester.settleMotion();
    final rest = _seen['one'];
    for (var i = 1; i <= 10; i++) {
      _keyboard(tester, 30.0 * i);
      await tester.pump(glassPumpStep);
    }
    expect(_seen, {'one': rest, 'two': (300.0, 0.0)});
    navigator.currentState!.pop();
    await tester.settleMotion();
    expect(_seen['one'], isNot(rest));
  });
}
