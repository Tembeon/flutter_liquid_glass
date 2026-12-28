// The menu of one bar item opens while what another one's menu drew still
// comes back into the bar, as after a page that went with its menu open.
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

GlassBarItem _menu(String name, Color color) => GlassBarItem(
  key: ValueKey(name),
  icon: ColoredBox(
    key: ValueKey('$name icon'),
    color: color,
    child: const SizedBox.square(dimension: 20),
  ),
  semanticLabel: name,
  menuChildren: [GlassMenuItem(title: 'Row of $name', onPressed: () {})],
);

GlassPageRoute<void> _page() => GlassPageRoute<void>(
  builder: (_) => GlassPageScaffold(
    toolbar: GlassToolbar(
      items: [
        _menu('more', const Color(0xFFFF0000)),
        const GlassBarSpacer(),
        _menu('reply', const Color(0xFF0000FF)),
      ],
    ),
    child: const SizedBox(),
  ),
);

void main() {
  for (final (name, reduced, frames) in [
    for (final frames in [5, 10, 15, 20, 25]) ...[
      ('reply', false, frames),
      ('reply', true, frames),
      ('more', true, frames),
    ],
  ]) {
    testWidgets(
      'nothing jumps as $name opens its own $frames frames after a page went '
      'with the menu of more open${reduced ? ', under Reduce Motion' : ''}',
      (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          GlassTestApp(
            home: MotionTraitsOverride(
              reduceMotion: reduced,
              prefersCrossFade: reduced,
              child: Navigator(
                key: navigator,
                onGenerateRoute: (_) => _page(),
              ),
            ),
          ),
        );
        await tester.settleMotion();
        await tester.tap(find.byKey(const ValueKey('more icon')));
        await tester.settleMotion();
        expect(find.text('Row of more'), findsOneWidget);
        final probe = GlassContinuityProbe(tester);
        navigator.currentState!.push(_page());
        await probe.pump(frames);
        await tester.tap(
          find.byKey(ValueKey('$name icon')).last,
          warnIfMissed: false,
        );
        await probe.pump(60);
        expect(probe.takeJumps(), isEmpty);
        expect(find.text('Row of $name'), findsOneWidget);
      },
    );
  }
}
