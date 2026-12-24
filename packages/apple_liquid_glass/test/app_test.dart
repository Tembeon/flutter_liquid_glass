import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/app/first_frame_hold.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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
              toast: const GlassToast(title: Text('Saved')),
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

  for (final routed in [false, true]) {
    testWidgets('it hands the app under it what it is given, '
        '${routed ? 'with' : 'without'} a router', (tester) async {
      Locale? first(List<Locale>? _, Iterable<Locale> all) => all.first;
      Locale? asked(Locale? locale, Iterable<Locale> _) => locale;
      String title(BuildContext _) => 'Beds';
      bool heard(NavigationNotification _) => true;
      final pages = _Pages();
      addTearDown(pages.dispose);
      final back = RootBackButtonDispatcher();
      final provider = PlatformRouteInformationProvider(
        initialRouteInformation: RouteInformation(uri: Uri.parse('/')),
      );
      addTearDown(provider.dispose);
      const parser = _Parser();
      const shortcuts = {
        SingleActivator(LogicalKeyboardKey.keyB): DoNothingIntent(),
      };
      final actions = {DoNothingIntent: DoNothingAction()};
      const strings = [DefaultGlassLocalizations.delegate];
      const locales = [Locale('en'), Locale('de')];
      const flat = FlatGlassRenderer();
      await tester.pumpWidget(
        routed
            ? GlassApp.router(
                renderer: flat,
                routerDelegate: pages,
                routeInformationParser: parser,
                routeInformationProvider: provider,
                backButtonDispatcher: back,
                onNavigationNotification: heard,
                title: 'Garden',
                onGenerateTitle: title,
                locale: const Locale('de'),
                localizationsDelegates: strings,
                localeListResolutionCallback: first,
                localeResolutionCallback: asked,
                supportedLocales: locales,
                shortcuts: shortcuts,
                actions: actions,
                restorationScopeId: 'app',
                debugShowCheckedModeBanner: false,
              )
            : GlassApp(
                renderer: flat,
                home: const Text('Beds'),
                onNavigationNotification: heard,
                title: 'Garden',
                onGenerateTitle: title,
                locale: const Locale('de'),
                localizationsDelegates: strings,
                localeListResolutionCallback: first,
                localeResolutionCallback: asked,
                supportedLocales: locales,
                shortcuts: shortcuts,
                actions: actions,
                restorationScopeId: 'app',
                debugShowCheckedModeBanner: false,
              ),
      );
      final app = tester.widget<WidgetsApp>(find.byType(WidgetsApp));
      if (routed) {
        expect(app.routeInformationParser, parser);
        expect(app.routeInformationProvider, provider);
        expect(app.backButtonDispatcher, back);
      }
      expect(app.onNavigationNotification, same(heard));
      expect(app.title, 'Garden');
      expect(app.onGenerateTitle, same(title));
      expect(app.locale, const Locale('de'));
      expect(app.localizationsDelegates, strings);
      expect(app.localeListResolutionCallback, same(first));
      expect(app.localeResolutionCallback, same(asked));
      expect(app.supportedLocales, locales);
      expect(app.shortcuts, shortcuts);
      expect(app.actions, actions);
      expect(app.restorationScopeId, 'app');
      expect(app.showPerformanceOverlay, isFalse);
      expect(app.showSemanticsDebugger, isFalse);
      expect(app.debugShowCheckedModeBanner, isFalse);
    });
  }

  for (final routed in [false, true]) {
    testWidgets('a new theme moves in on the spring it is given, '
        '${routed ? 'with' : 'without'} a router', (tester) async {
      late double red;
      final page = Builder(
        builder: (context) {
          red = GlassTheme.tintOf(context).r;
          return const SizedBox();
        },
      );
      final config = RouterConfig(routerDelegate: _Pages(page));
      addTearDown((config.routerDelegate as _Pages).dispose);
      Widget app(Color accent) => routed
          ? GlassApp.router(
              renderer: const FlatGlassRenderer(),
              theme: GlassThemeData(primaryColor: accent),
              themeSpring: const Spring(duration: 3),
              routerConfig: config,
            )
          : GlassApp(
              renderer: const FlatGlassRenderer(),
              theme: GlassThemeData(primaryColor: accent),
              themeSpring: const Spring(duration: 3),
              home: page,
            );
      await tester.pumpWidget(app(const Color(0xFF000000)));
      await tester.pump();
      await tester.pumpWidget(app(const Color(0xFFFF0000)));
      await tester.pump(const Duration(milliseconds: 700));
      // Spring.smooth would be there within a hundredth.
      expect(red, inExclusiveRange(0.2, 0.7));
      await tester.settleMotion();
      expect(red, 1);
    });
  }

  testWidgets("a router's config gives its pages", (tester) async {
    final pages = _Pages();
    addTearDown(pages.dispose);
    await tester.pumpWidget(
      GlassApp.router(
        renderer: const FlatGlassRenderer(),
        routerConfig: RouterConfig(routerDelegate: pages),
      ),
    );
    await tester.settleMotion();
    expect(find.text('Beds'), findsOneWidget);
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

class _Pages([final Widget page = const Text('Beds')])
    extends RouterDelegate<Object>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<Object> {
  @override
  final navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) => Navigator(
    key: navigatorKey,
    pages: [GlassPage<void>(child: page)],
    onDidRemovePage: (_) {},
  );

  @override
  Future<void> setNewRoutePath(Object configuration) async {}
}

class const _Parser() extends RouteInformationParser<Object> {
  @override
  Future<Object> parseRouteInformation(RouteInformation information) =>
      SynchronousFuture(information.uri);
}
