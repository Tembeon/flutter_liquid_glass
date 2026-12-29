import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _wide = Size(1376, 1032);

Widget _glyph(String name) =>
    SizedBox.square(key: ValueKey(name), dimension: 22, child: Text(name));

/// A page titled [title] with a button at the end of its bar and one at the
/// start of its toolbar.
Widget _page(String title) {
  final name = title.toLowerCase();
  GlassBarItem item(String name) => GlassBarItem(
    key: ValueKey('item $name'),
    icon: _glyph(name),
    semanticLabel: name,
    onPressed: () {},
  );
  return GlassPageScaffold(
    key: ValueKey(title),
    navigationBar: GlassNavigationBar(
      title: Text(title),
      trailing: [item(name)],
    ),
    toolbar: GlassToolbar(items: [item('low $name'), const GlassBarSpacer()]),
    child: const SizedBox.expand(),
  );
}

/// [first] beside [second], each half a page wide.
Widget _beside(BuildContext context, Widget first, Widget second) {
  final ltr = Directionality.of(context) == TextDirection.ltr;
  return Row(
    children: [
      Expanded(
        child: GlassPane(left: ltr, right: !ltr, child: first),
      ),
      Expanded(
        child: GlassPane(left: !ltr, right: ltr, child: second),
      ),
    ],
  );
}

void main() {
  final navigator = GlobalKey<NavigatorState>();

  Future<void> show(
    WidgetTester tester, {
    WidgetBuilder? home,
    TextDirection direction = TextDirection.ltr,
  }) async {
    tester.view.physicalSize = _wide;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: direction,
        child: GlassApp(
          navigatorKey: navigator,
          builder: (_, child) =>
              Directionality(textDirection: direction, child: child!),
          home: home == null ? _page('Home') : Builder(builder: home),
        ),
      ),
    );
    await tester.settleMotion();
  }

  Future<void> push(WidgetTester tester, WidgetBuilder builder) async {
    navigator.currentState!.push<void>(GlassPageRoute(builder: builder));
    await tester.settleMotion();
  }

  Finder shown(String name) => find.byKey(ValueKey(name)).hitTestable();

  Rect at(WidgetTester tester, String name) => tester.getRect(shown(name));

  Finder back() => find.backButton().hitTestable();

  for (final direction in TextDirection.values) {
    testWidgets('each of two pages in panes of one glass page has its own '
        'buttons in its bars, as in a route of another kind '
        '(${direction.name})', (tester) async {
      const names = ['boxes', 'low boxes', 'inbox', 'low inbox'];
      Widget both(BuildContext context) =>
          _beside(context, _page('Boxes'), _page('Inbox'));
      await show(tester, direction: direction);
      navigator.currentState!.push<void>(
        PageRouteBuilder(pageBuilder: (context, _, _) => both(context)),
      );
      await tester.settleMotion();
      final other = {for (final name in names) name: at(tester, name)};
      navigator.currentState!.pop();
      await tester.settleMotion();

      await push(tester, both);
      expect({for (final name in names) name: at(tester, name)}, other);
      for (final title in ['Boxes', 'Inbox']) {
        final page = tester.getRect(find.byKey(ValueKey(title)));
        final name = title.toLowerCase();
        for (final mine in [name, 'low $name']) {
          expect(at(tester, mine).left, greaterThan(page.left), reason: mine);
          expect(at(tester, mine).right, lessThan(page.right), reason: mine);
        }
      }
    });

    testWidgets('of panes side by side the first has the back button of their '
        'page from its first frame on (${direction.name})', (tester) async {
      await show(tester, direction: direction);
      navigator.currentState!.push<void>(
        GlassPageRoute(
          builder: (context) =>
              _beside(context, _page('Boxes'), _page('Inbox')),
        ),
      );
      await tester.pump();
      for (var frame = 0; frame < 3; frame++) {
        await tester.pump(glassPumpStep);
        expect(find.backButton(), findsOneWidget, reason: 'frame $frame');
      }
      await tester.settleMotion();
      final page = tester.getRect(find.byKey(const ValueKey('Boxes')));
      final button = tester.getCenter(back()).dx;
      expect(
        direction == TextDirection.ltr
            ? button - page.left
            : page.right - button,
        inInclusiveRange(0, 70),
      );
      await tester.tap(back());
      await tester.settleMotion();
      expect(navigator.currentState!.canPop(), isFalse);
    });
  }

  testWidgets('the back button of panes goes to the first that has a bar', (
    tester,
  ) async {
    await show(tester);
    late StateSetter change;
    var barred = false;
    await push(
      tester,
      (_) => StatefulBuilder(
        builder: (context, setState) {
          change = setState;
          return Row(
            children: [
              const SizedBox(width: 300),
              for (final title in ['Tags', 'Boxes', 'Inbox'])
                Expanded(
                  child: GlassPane(
                    left: false,
                    right: title == 'Inbox',
                    child: title != 'Tags' || barred
                        ? _page(title)
                        : const SizedBox.expand(),
                  ),
                ),
            ],
          );
        },
      ),
    );
    double from(String title) =>
        tester.getCenter(back()).dx -
        tester.getRect(find.byKey(ValueKey(title))).left;

    expect(from('Boxes'), inInclusiveRange(0, 70));
    change(() => barred = true);
    await tester.settleMotion();
    expect(from('Tags'), inInclusiveRange(0, 70));
    change(() => barred = false);
    await tester.settleMotion();
    expect(from('Boxes'), inInclusiveRange(0, 70));
  });

  testWidgets('a page with a bar of its own keeps its back button from the '
      'panes in it', (tester) async {
    await show(tester);
    await push(
      tester,
      (_) => GlassPageScaffold(
        navigationBar: const GlassNavigationBar(title: Text('Out')),
        child: Builder(
          builder: (context) => Padding(
            padding: const EdgeInsets.only(top: 100),
            child: _beside(context, _page('Boxes'), _page('Inbox')),
          ),
        ),
      ),
    );
    expect(back(), findsOneWidget);
    expect(tester.getCenter(back()).dy, lessThan(100));
    expect(shown('boxes'), findsOneWidget);
    expect(shown('inbox'), findsOneWidget);
  });

  testWidgets('one of two panes in a sidebar has the button that hides it', (
    tester,
  ) async {
    final sidebar = GlassSplitViewController();
    addTearDown(sidebar.dispose);
    await show(
      tester,
      home: (_) => GlassSplitView(
        controller: sidebar,
        primary: Column(
          children: [
            Expanded(
              child: GlassPane(bottom: false, child: _page('Boxes')),
            ),
            Expanded(child: GlassPane(top: false, child: _page('Tags'))),
          ],
        ),
        secondary: _page('Mail'),
      ),
    );
    final semantics = tester.ensureSemantics();
    final button = find.bySemanticsLabel(
      RegExp('sidebar', caseSensitive: false),
    );
    expect(button, findsOneWidget);
    final boxes = tester.getRect(find.byKey(const ValueKey('Boxes')));
    expect(boxes.contains(tester.getCenter(button)), isTrue);
    expect(shown('boxes'), findsOneWidget);
    expect(shown('tags'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets(
    'a pane that comes to fill its page hands its bar over to it, and '
    'back, in one frame',
    (tester) async {
      final probe = GlassContinuityProbe(tester);
      late StateSetter change;
      var alone = false;
      await show(
        tester,
        home: (_) => StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return Stack(
              children: [
                if (!alone)
                  Positioned(
                    key: const ValueKey('side'),
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: 300,
                    child: GlassPane(right: false, child: _page('Boxes')),
                  ),
                Positioned(
                  key: const ValueKey('main'),
                  left: alone ? 0 : 300,
                  top: 0,
                  bottom: 0,
                  right: 0,
                  child: GlassPane(left: alone, child: _page('Inbox')),
                ),
              ],
            );
          },
        ),
      );
      final button = at(tester, 'inbox');
      for (final fills in [true, false]) {
        change(() => alone = fills);
        await tester.pump(glassPumpStep);
        expect(at(tester, 'inbox'), button, reason: 'fills: $fills');
        await probe.pump(1);
        probe.takeJumps();
        await probe.pump(40);
        expect(probe.takeJumps(), isEmpty, reason: 'fills: $fills');
        expect(at(tester, 'inbox'), button);
        expect(shown('boxes'), fills ? findsNothing : findsOneWidget);
      }
    },
  );
}
