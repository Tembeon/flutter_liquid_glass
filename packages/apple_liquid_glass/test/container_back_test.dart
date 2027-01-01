import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _wide = Size(1180, 820);
const _narrow = Size(402, 820);

Widget _page(String title) => GlassPageScaffold(
  key: ValueKey(title),
  navigationBar: GlassNavigationBar(title: Text(title)),
  child: const SizedBox.expand(),
);

/// What gives the pages in it bars of their own.
final _containers = <String, WidgetBuilder>{
  'panes': (context) {
    final ltr = Directionality.of(context) == TextDirection.ltr;
    return Row(
      children: [
        Expanded(
          child: GlassPane(left: ltr, right: !ltr, child: _page('One')),
        ),
        Expanded(
          child: GlassPane(left: !ltr, right: ltr, child: _page('Two')),
        ),
      ],
    );
  },
  'an arrangement': (_) =>
      GlassArrangement(primary: _page('One'), secondary: _page('Two')),
  'a split view': (_) =>
      GlassSplitView(primary: _page('One'), secondary: _page('Two')),
  'a tab scaffold': (_) => GlassTabScaffold(
    tabs: [
      for (final title in ['One', 'Two'])
        GlassTab(
          id: title,
          label: Text(title),
          icon: const SizedBox.square(dimension: 20),
          builder: (_) => _page(title),
        ),
    ],
  ),
};

void main() {
  final navigator = GlobalKey<NavigatorState>();

  Future<void> show(
    WidgetTester tester, {
    Size size = _wide,
    TextDirection direction = TextDirection.ltr,
    Widget? home,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: direction,
        child: GlassApp(
          navigatorKey: navigator,
          builder: (_, child) =>
              Directionality(textDirection: direction, child: child!),
          home: home ?? _page('Home'),
        ),
      ),
    );
    await tester.settleMotion();
  }

  Finder back() => find.backButton().hitTestable();

  for (final MapEntry(key: name, value: container) in _containers.entries) {
    for (final direction in TextDirection.values) {
      testWidgets('a page with a bar of its own over $name has the one back '
          'button, and hands it over as it gives its bar up '
          '(${direction.name})', (tester) async {
        await show(tester, direction: direction);
        late StateSetter change;
        var barred = true;
        navigator.currentState!.push<void>(
          GlassPageRoute(
            builder: (_) => StatefulBuilder(
              builder: (context, setState) {
                change = setState;
                return GlassPageScaffold(
                  navigationBar: barred
                      ? const GlassNavigationBar(title: Text('Out'))
                      : null,
                  child: Builder(builder: container),
                );
              },
            ),
          ),
        );
        await tester.pump();
        for (var frame = 0; frame < 40; frame++) {
          await tester.pump(glassPumpStep);
          expect(find.backButton(), findsOneWidget, reason: 'frame $frame');
        }
        await tester.settleMotion();
        final edge = direction == TextDirection.ltr ? 0.0 : _wide.width;
        expect((tester.getCenter(back()).dx - edge).abs(), lessThan(70));
        expect(tester.getCenter(back()).dy, lessThan(54));

        change(() => barred = false);
        await tester.settleMotion();
        expect(back(), findsOneWidget);
        change(() => barred = true);
        await tester.settleMotion();
        expect(back(), findsOneWidget);
        await tester.tap(back());
        await tester.settleMotion();
        expect(navigator.currentState!.canPop(), isFalse);
      });
    }

    testWidgets("a page with a bar of its own over $name has the split view's "
        'sidebar button around it, once', (tester) async {
      final semantics = tester.ensureSemantics();
      final sidebar = GlassSplitViewController();
      addTearDown(sidebar.dispose);
      await show(
        tester,
        home: GlassSplitView(
          controller: sidebar,
          primary: _page('List'),
          secondary: GlassPageScaffold(
            navigationBar: const GlassNavigationBar(title: Text('Out')),
            child: Builder(
              builder: name == 'a split view'
                  ? (_) => GlassSplitView(
                      showsSidebarButton: false,
                      primary: _page('One'),
                      secondary: _page('Two'),
                    )
                  : container,
            ),
          ),
        ),
      );
      sidebar.hide(GlassSplitViewColumn.primary);
      await tester.settleMotion();
      final button = find
          .bySemanticsLabel(RegExp('sidebar', caseSensitive: false))
          .hitTestable();
      final shown = [
        for (final each in button.evaluate())
          tester.getCenter(find.byElementPredicate((it) => it == each)),
      ];
      expect(shown.where((at) => at.dx < 70), hasLength(1), reason: '$shown');
      semantics.dispose();
    });

    for (final size in [_wide, _narrow]) {
      // In one column the secondary has the way back to the primary.
      if (name == 'a split view' && size == _narrow) continue;
      for (final (way, present) in <(String, void Function(WidgetBuilder))>[
        (
          'a sheet',
          (builder) => showGlassSheet<void>(
            context: navigator.currentContext!,
            builder: builder,
          ),
        ),
        (
          'a page over the whole screen',
          (builder) => showGlassFullScreen<void>(
            context: navigator.currentContext!,
            builder: builder,
          ),
        ),
      ]) {
        testWidgets('the first page of $name in $way has no way back to the '
            'page below, ${size.width}', (tester) async {
          await show(tester, size: size);
          present(container);
          await tester.settleMotion();
          expect(find.byKey(const ValueKey('One')), findsOneWidget);
          expect(back(), findsNothing);
        });
      }
    }
  }
}
