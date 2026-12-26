import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A sheet as a page of a navigator's list, as a router's sheet page is.
class const _SheetPage({super.key}) extends Page<void> {
  @override
  Route<void> createRoute(BuildContext context) => glassSheetRoute(
    context: context,
    routeSettings: this,
    builder: (context) => const Text('Sheet'),
  );
}

/// A page of an app's own transition, as a Material page is.
class const _PlainPage({super.key}) extends Page<void> {
  @override
  Route<void> createRoute(BuildContext context) => PageRouteBuilder(
    settings: this,
    pageBuilder: (context, _, _) => const Center(child: Text('Plain')),
  );
}

/// A navigator over the pages [names] lists, 'sheet' a sheet and
/// 'plain' a page of another library, as a router
/// keeps one over its matches.
class const _Pages(final ValueNotifier<List<String>> names)
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery.fromView(
      view: View.of(context),
      child: GlassTestScope(
        child: ValueListenableBuilder(
          valueListenable: names,
          builder: (context, value, _) => Navigator(
            pages: [
              for (final name in value)
                if (name.startsWith('sheet'))
                  _SheetPage(key: ValueKey(name))
                else if (name == 'plain')
                  const _PlainPage(key: ValueKey('plain'))
                else
                  GlassPage<void>(
                    key: ValueKey(name),
                    child: GlassPageScaffold(
                      navigationBar: GlassNavigationBar(
                        title: Text(name),
                        trailing: [
                          GlassBarItem(
                            label: Text('Edit $name'),
                            onPressed: () {},
                          ),
                        ],
                      ),
                      child: Center(child: Text('Page $name')),
                    ),
                  ),
            ],
            onDidRemovePage: (page) => names.value = [
              for (final name in names.value)
                if (ValueKey(name) != page.key) name,
            ],
          ),
        ),
      ),
    ),
  );
}

NavigatorState _navigator(WidgetTester tester) =>
    tester.state(find.byType(Navigator));

/// The page on top stands in its place under its own title, with a back
/// button where a page lies below, and that button pops to the next, down to
/// the first page.
Future<void> _expectWalksBack(
  WidgetTester tester,
  ValueNotifier<List<String>> names,
) async {
  while (true) {
    await tester.settleMotion();
    final pages = names.value;
    expect(_navigator(tester).userGestureInProgress, isFalse);
    expect(find.text('Page ${pages.last}').hitTestable(), findsOneWidget);
    expect(tester.getCenter(find.text('Page ${pages.last}')).dx, 201);
    expect(find.text(pages.last), findsOneWidget, reason: 'its title: $pages');
    expect(
      find.text('Edit ${pages.last}').hitTestable(),
      findsOneWidget,
      reason: 'its bar: $pages',
    );
    final back = find.backButton();
    if (pages.length == 1) {
      expect(back, findsNothing);
      return;
    }
    expect(back, findsOneWidget, reason: '$pages');
    await tester.popGlassPage();
    expect(names.value, pages.sublist(0, pages.length - 1));
  }
}

Iterable<List<String>> _orders(List<String> names) sync* {
  if (names.isEmpty) yield const [];
  for (final first in names) {
    for (final rest in _orders([...names]..remove(first))) {
      yield [first, ...rest];
    }
  }
}

void main() {
  const start = ['A', 'B', 'C'];

  Future<ValueNotifier<List<String>>> pump(
    WidgetTester tester,
    List<String> pages,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final names = ValueNotifier(pages);
    addTearDown(names.dispose);
    await tester.pumpWidget(_Pages(names));
    await tester.settleMotion();
    return names;
  }

  for (final to in const [
    ['A', 'C', 'B'],
    ['C', 'A', 'B'],
    ['B', 'A', 'C'],
    ['C', 'B', 'A'],
    ['B', 'A'],
    ['B', 'C'],
    ['A', 'C'],
    ['A', 'D', 'C'],
    ['D', 'A', 'B'],
    ['C', 'D'],
    ['X', 'Y', 'Z'],
    ['A', 'B', 'C', 'D', 'E'],
  ]) {
    testWidgets('pages $start become $to: the page on top has the bar and '
        'every back button leads down the list', (tester) async {
      final names = await pump(tester, start);
      names.value = to;
      await _expectWalksBack(tester, names);
    });

    testWidgets('pages $start become $to under a finger that swipes back: '
        'the swipe ends with the page it held', (tester) async {
      final names = await pump(tester, start);
      final finger = await tester.startGlassPageBackSwipe(0.3);
      names.value = to;
      await tester.pumpMotionFrames(4);
      await finger.cancel();
      await _expectWalksBack(tester, names);
    });
  }

  testWidgets('a page that comes over the one a finger swipes back leaves it '
      'in its place, with its state', (tester) async {
    final names = await pump(tester, start);
    final page = tester.element(find.text('Page C'));
    final finger = await tester.startGlassPageBackSwipe(0.6);
    names.value = [...start, 'D'];
    await tester.pumpMotionFrames(2);
    await finger.up();
    await tester.settleMotion();
    expect(find.text('Page C', skipOffstage: false), findsOneWidget);
    expect(
      tester.element(find.text('Page C', skipOffstage: false)),
      same(page),
    );
    await _expectWalksBack(tester, names);
  });

  testWidgets('two pages that come at once under a sheet with a page on it '
      'leave that page its bar', (tester) async {
    final names = await pump(tester, ['A', 'sheet', 'B']);
    names.value = ['A', 'C', 'D', 'sheet', 'B', 'E'];
    await tester.settleMotion();
    _navigator(tester).pop();
    await tester.settleMotion();
    expect(find.text('Edit B').hitTestable(), findsOneWidget);
    _navigator(tester).pop();
    await tester.settleMotion();
    _navigator(tester).pop();
    await _expectWalksBack(tester, names);
  });

  // Two pages of the list move as one in some of these: the navigator tells
  // nothing of the page that stays on its neighbour.
  testWidgets('four pages in any other order: the page on top has the bar and '
      'every back button leads down the list', (tester) async {
    const start = ['A', 'B', 'C', 'D'];
    for (final to in _orders(start).skip(1)) {
      final names = await pump(tester, start);
      names.value = to;
      await _expectWalksBack(tester, names);
      await tester.pumpWidget(const SizedBox());
    }
  });

  for (final pages in const [
    ['A', 'B', 'sheet'],
    ['A', 'B', 'sheet 1', 'sheet 2'],
  ]) {
    testWidgets('a link that opens $pages at once leaves the page under the '
        'sheet its bar', (tester) async {
      final names = await pump(tester, pages);
      expect(find.text('Sheet'), findsWidgets);
      expect(find.backButton(), findsOneWidget);
      while (names.value.length > 2) {
        _navigator(tester).pop();
        await tester.settleMotion();
      }
      await _expectWalksBack(tester, names);
    });
  }

  testWidgets('pages reordered under a sheet: the page the sheet leaves has '
      'the bar', (tester) async {
    final names = await pump(tester, ['A', 'B', 'C', 'sheet']);
    names.value = ['C', 'A', 'B', 'sheet'];
    await tester.settleMotion();
    _navigator(tester).pop();
    await _expectWalksBack(tester, names);
  });

  testWidgets('two glass pages popped in one frame off a page of another '
      'library go, and the next ones have their bar', (tester) async {
    final names = await pump(tester, ['plain', 'A', 'B']);
    _navigator(tester).popUntil((route) => route.isFirst);
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
    expect(find.text('Plain').hitTestable(), findsOneWidget);
    names.value = ['plain', 'D', 'E'];
    await tester.settleMotion();
    expect(find.backButton(), findsOneWidget);
  });
}
