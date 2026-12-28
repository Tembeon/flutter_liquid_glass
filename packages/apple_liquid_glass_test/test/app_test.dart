import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('GlassTestApp shows its home as a glass page under a test '
      'scope of its traits and keyboard, in its direction', (tester) async {
    final keyboard = GlassTestKeyboard();
    const dark = GlassTraitsOverrideData(brightness: Brightness.dark);
    await tester.pumpWidget(
      GlassTestApp(
        traits: dark,
        keyboardReader: keyboard,
        textDirection: TextDirection.rtl,
        home: const Text('Home'),
      ),
    );
    final home = tester.element(find.text('Home'));
    expect(ModalRoute.of(home), isA<GlassPageRoute<Object?>>());
    expect(Directionality.of(home), TextDirection.rtl);
    final scope = tester.widget<GlassTestScope>(find.byType(GlassTestScope));
    expect(scope.traits, dark);
    expect(scope.keyboardReader, same(keyboard));
  });

  testWidgets('its builder wraps every page under the scope, a pushed one '
      'too', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        builder: (context, page) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: page!,
        ),
        home: const Text('Home'),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(builder: (context) => const Text('Next')),
      ),
    );
    await tester.settleMotion();
    final next = find.text('Next');
    expect(
      MediaQuery.textScalerOf(tester.element(next)),
      const TextScaler.linear(2),
    );
    expect(
      find.ancestor(of: next, matching: find.byType(GlassTestScope)),
      findsOneWidget,
    );
  });

  testWidgets("its builder reads the scope's traits and direction around it, "
      "as a GlassApp's does", (tester) async {
    late BuildContext around;
    await tester.pumpWidget(
      GlassTestApp(
        traits: const GlassTraitsOverrideData(brightness: Brightness.dark),
        textDirection: TextDirection.rtl,
        builder: (context, page) {
          around = context;
          return MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: page!,
          );
        },
        home: const Text('Home'),
      ),
    );
    expect(Directionality.of(around), TextDirection.rtl);
    final home = tester.element(find.text('Home'));
    expect(MediaQuery.platformBrightnessOf(home), Brightness.dark);
    expect(
      GlassDynamicColor.resolve(GlassColors.systemBackground, home),
      GlassDynamicColor.resolve(GlassColors.systemBackground, around),
    );
  });

  test("GlassTestScope is a GlassScope with the root's own defaults that "
      'draws flat', () {
    const scope = GlassTestScope(
      themeSpring: Spring.snappy,
      barColumnBehavior: GlassBarColumnBehavior.disabled,
      child: SizedBox(),
    );
    const root = GlassScope(child: SizedBox());
    expect(scope.themeSpring, Spring.snappy);
    expect(scope.barColumnBehavior, GlassBarColumnBehavior.disabled);
    expect(scope.renderer, isA<FlatGlassRenderer>());
    const defaults = GlassTestScope(child: SizedBox());
    expect(defaults.themeSpring, root.themeSpring);
    expect(defaults.barColumnBehavior, root.barColumnBehavior);
    expect(defaults.theme, root.theme);
    expect(defaults.traits, root.traits);
  });
}
