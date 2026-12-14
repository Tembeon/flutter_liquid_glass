import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(402, 874) * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  addTearDown(tester.view.reset);
}

GlassTabBar _tabBar() => GlassTabBar(
  destinations: const [
    GlassTabDestination(
      icon: SizedBox.square(dimension: 24),
      label: Text('One'),
    ),
    GlassTabDestination(
      icon: SizedBox.square(dimension: 24),
      label: Text('Two'),
    ),
  ],
  selectedIndex: 0,
  onDestinationSelected: (_) {},
);

// Reads the padding under its page and counts its builds.
class const _Reader(final String name, final Map<String, List<double>> seen)
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    (seen[name] ??= []).add(MediaQuery.paddingOf(context).bottom);
    return Center(child: Text(name));
  }
}

Future<void> _frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  testWidgets('a page that hides the tab bar is laid out without it from '
      'its first frame, and the page under it keeps the bar inset: no '
      'padding reader rebuilds while the bar fades', (tester) async {
    _phone(tester);
    final seen = <String, List<double>>{};
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFFFFFFFF),
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, child) => GlassScope(
          renderer: const FlatGlassRenderer(),
          child: child!,
        ),
        home: GlassFloatingTabBar(
          tabBar: _tabBar(),
          child: Navigator(
            key: navigator,
            onGenerateRoute: (settings) => GlassPageRoute<void>(
              builder: (context) => GlassPageScaffold(
                navigationBar: const GlassNavigationBar(title: Text('A')),
                child: _Reader('A', seen),
              ),
            ),
          ),
        ),
      ),
    );
    await _frames(tester, 60);
    seen.clear();
    navigator.currentState!
        .push(
          GlassPageRoute<void>(
            builder: (context) => GlassPageScaffold(
              hidesTabBar: true,
              navigationBar: const GlassNavigationBar(title: Text('B')),
              child: _Reader('B', seen),
            ),
          ),
        )
        .ignore();
    await _frames(tester, 60);
    expect(seen['A'] ?? const <double>[], isEmpty);
    expect(seen['B']!.toSet(), {34});
    seen.clear();
    navigator.currentState!.pop();
    await _frames(tester, 60);
    expect(seen['A'] ?? const <double>[], isEmpty);
    expect((seen['B'] ?? const <double>[]).toSet(), anyOf(isEmpty, {34}));
  });

  testWidgets('a page that hides the tab bar inside another that hides it '
      'gives back nothing more: its content keeps the home indicator inset, '
      'and a page in a page that keeps the bar gives it back once', (
    tester,
  ) async {
    _phone(tester);
    final seen = <String, List<double>>{};
    Widget page({required bool hides, required Widget child}) =>
        GlassPageScaffold(hidesTabBar: hides, child: child);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFFFFFFFF),
        builder: (context, child) => GlassScope(
          renderer: const FlatGlassRenderer(),
          child: GlassFloatingTabBar(
            tabBar: _tabBar(),
            child: Row(
              children: [
                Expanded(
                  child: page(
                    hides: true,
                    child: page(hides: true, child: _Reader('both', seen)),
                  ),
                ),
                Expanded(
                  child: page(
                    hides: false,
                    child: page(hides: true, child: _Reader('inner', seen)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await _frames(tester, 30);
    expect(seen['both']!.last, 34);
    expect(seen['inner']!.last, 34);
  });
}
