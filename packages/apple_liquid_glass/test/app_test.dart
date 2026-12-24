import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/app/first_frame_hold.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(MotionClock.debugReset);

  const accent = Color(0xFF00FF00);
  const theme = GlassThemeData(primaryColor: accent);

  void expectApp(BuildContext context) {
    expect(GlassTheme.of(context).primaryColor, accent);
    expect(GlassTraits.of(context).brightness, Brightness.dark);
    expect(GlassRendererScope.of(context), const FlatGlassRenderer());
  }

  testWidgets('its pages and what they present stand under the scope', (
    tester,
  ) async {
    await tester.pumpWidget(
      GlassApp(
        theme: theme,
        traits: const GlassTraitsOverrideData(brightness: Brightness.dark),
        renderer: const FlatGlassRenderer(),
        home: Builder(
          builder: (context) => GlassButton(
            onPressed: () => showGlassSheet<void>(
              context: context,
              builder: (context) => const Text('Sheet'),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    expectApp(tester.element(find.text('Open')));
    expect(
      ModalRoute.of(tester.element(find.text('Open'))),
      isA<GlassPageRoute<Object?>>(),
    );

    await tester.tap(find.text('Open'));
    await tester.settleMotion();
    expectApp(tester.element(find.text('Sheet')));
  });

  testWidgets('a page shows a toast with nothing else set up', (tester) async {
    await tester.pumpWidget(
      GlassApp(
        renderer: const FlatGlassRenderer(),
        home: Builder(
          builder: (context) => GlassButton(
            onPressed: () => showGlassToast(
              context: context,
              builder: (context, toast) =>
                  const GlassToast(title: Text('Saved')),
            ),
            child: const Text('Save'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Save'));
    await tester.settleMotion();
    expect(find.text('Saved'), findsOneWidget);
  });

  testWidgets('named pages are glass pages', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassApp(
        renderer: const FlatGlassRenderer(),
        navigatorKey: navigator,
        home: const Text('Beds'),
        routes: {'/bed': (context) => const Text('Basil')},
      ),
    );
    unawaited(navigator.currentState!.pushNamed('/bed'));
    await tester.settleMotion();
    expect(
      ModalRoute.of(tester.element(find.text('Basil'))),
      isA<GlassPageRoute<Object?>>(),
    );
  });

  testWidgets('the builder wraps the navigator under the scope', (
    tester,
  ) async {
    late BuildContext wrapping;
    await tester.pumpWidget(
      GlassApp(
        theme: theme,
        traits: const GlassTraitsOverrideData(brightness: Brightness.dark),
        renderer: const FlatGlassRenderer(),
        scrollBehavior: const _Bounces(),
        home: const Text('Beds'),
        builder: (context, navigator) {
          wrapping = context;
          return navigator!;
        },
      ),
    );
    expectApp(wrapping);
    expect(Navigator.maybeOf(wrapping), isNull);
    expect(ScrollConfiguration.of(wrapping), const _Bounces());
  });

  testWidgets('a router gives its pages', (tester) async {
    await tester.pumpWidget(
      GlassApp.router(
        theme: theme,
        traits: const GlassTraitsOverrideData(brightness: Brightness.dark),
        renderer: const FlatGlassRenderer(),
        routerDelegate: _Pages(),
      ),
    );
    await tester.settleMotion();
    expectApp(tester.element(find.text('Beds')));
  });

  testWidgets("the system's color is the accent in light, or the app's", (
    tester,
  ) async {
    Future<Color> colorOf(GlassApp app) async {
      await tester.pumpWidget(app);
      return tester.widget<Title>(find.byType(Title)).color;
    }

    const flat = FlatGlassRenderer();
    const home = SizedBox();
    expect(
      await colorOf(const GlassApp(renderer: flat, home: home)),
      GlassColors.systemBlue.color,
    );
    expect(
      await colorOf(const GlassApp(renderer: flat, theme: theme, home: home)),
      accent,
    );
    expect(
      await colorOf(
        const GlassApp(renderer: flat, color: Color(0xFF112233), home: home),
      ),
      const Color(0xFF112233),
    );
  });

  testWidgets('a page of another package takes heroes out of a glass page', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    Widget photo(double side) => Center(
      child: Hero(
        tag: 'photo',
        child: SizedBox.square(key: const ValueKey('photo'), dimension: side),
      ),
    );
    await tester.pumpWidget(
      GlassApp(
        renderer: const FlatGlassRenderer(),
        navigatorKey: navigator,
        home: photo(50),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 300),
          pageBuilder: (context, _, _) => photo(300),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final flying = tester.getSize(find.byKey(const ValueKey('photo')).last);
    expect(flying.width, inExclusiveRange(50, 300));
    await tester.settleMotion();
  });

  group('the first frame', () {
    testWidgets('waits until the glass is ready', (tester) async {
      final binding = tester.binding;
      binding.resetFirstFrameSent();
      final ready = Completer<void>();
      final hold = FirstFrameHold(ready.future);
      expect(binding.sendFramesToEngine, isFalse);
      ready.complete();
      await tester.pump();
      expect(binding.sendFramesToEngine, isTrue);
      hold.release();
      expect(binding.sendFramesToEngine, isTrue);
    });

    testWidgets('does not wait for an app that went', (tester) async {
      final binding = tester.binding;
      binding.resetFirstFrameSent();
      final ready = Completer<void>();
      FirstFrameHold(ready.future).release();
      expect(binding.sendFramesToEngine, isTrue);
      ready.complete();
      await tester.pump();
      expect(binding.sendFramesToEngine, isTrue);
    });
  });
}

final class const _Bounces() extends ScrollBehavior {
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics();
}

class _Pages()
    extends RouterDelegate<Object>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<Object> {
  @override
  final navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) => Navigator(
    key: navigatorKey,
    pages: const [GlassPage<void>(child: Text('Beds'))],
    onDidRemovePage: (_) {},
  );

  @override
  Future<void> setNewRoutePath(Object configuration) async {}
}
