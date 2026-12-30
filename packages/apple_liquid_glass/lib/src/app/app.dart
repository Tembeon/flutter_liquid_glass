import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/liquid.dart';
import 'package:apple_liquid_glass/src/app/first_frame_hold.dart';
import 'package:apple_liquid_glass/src/foundation/platform.dart';
import 'package:apple_liquid_glass/src/foundation/steady_reading_order.dart';
import 'package:apple_liquid_glass/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/foundation.dart'
    show GlassBarColumnBehavior, GlassThemeData, GlassTraitsOverrideData;
export 'package:apple_liquid_glass/liquid.dart' show Spring;
export 'package:apple_liquid_glass/surfaces.dart' show GlassRenderer;

/// An app of glass pages: a [WidgetsApp] with a [GlassScope] and a
/// [GlassToaster] above its navigator, whose pages are [GlassPageRoute]s.
///
/// UIKit: a `UIWindow` with its root view controller. SwiftUI: `App` with a
/// `WindowGroup`. Flutter: `CupertinoApp`, `MaterialApp`.
///
/// ```dart
/// void main() => runApp(
///   const GlassApp(
///     title: 'Garden',
///     theme: GlassThemeData(primaryColor: GlassColors.systemGreen),
///     home: GlassPageScaffold(
///       navigationBar: GlassNavigationBar(largeTitle: Text('Beds')),
///       child: Center(child: Text('Nothing planted yet')),
///     ),
///   ),
/// );
/// ```
///
/// It is these lines, and an app that needs another order of them writes
/// them itself:
///
/// ```dart
/// WidgetsApp(
///   color: const Color(0xFF34C759),
///   pageRouteBuilder: <T>(settings, builder) =>
///       GlassPageRoute<T>(settings: settings, builder: builder),
///   builder: (context, child) => GlassScope(
///     theme: const GlassThemeData(primaryColor: GlassColors.systemGreen),
///     child: GlassToaster(child: child!),
///   ),
///   home: const HomePage(),
/// )
/// ```
///
/// It also has a [HeroController], as a `CupertinoApp` has: a page of
/// Flutter's or of another package, such as a photo viewer, takes heroes out
/// of a glass page. A glass page flies none itself ([GlassZoomSource] does
/// what they are for).
///
/// It also calls [precacheGlass] and keeps the launch screen up until the
/// glass is ready, as an app does that awaits it before `runApp`: the first
/// frame already draws the device's glass. An app that wants each kind of
/// glass drawn ahead awaits `precacheGlass(warmUp: true)` in `main` itself.
/// In `flutter test` it waits for nothing.
///
/// The parameters it shares with [WidgetsApp] are passed on. [theme],
/// [themeSpring], [traits], [renderer], [barColumnBehavior] and
/// [maxMotionFrameRate] are the scope's, and can change while the app runs:
/// [traits] with a brightness make the app light or dark whatever the system
/// says.
///
/// An app that stays a `MaterialApp` or a `CupertinoApp` puts a [GlassScope]
/// in its `builder` instead. In a widget test of one page, `GlassTestApp` of
/// `apple_liquid_glass_test` takes its place.
///
/// See also:
///
///  * [GlassScope], what gives the widgets below their glass.
///  * [GlassTabScaffold], the usual [home] of an app with tabs.
///  * [GlassPage], a page for the router of [GlassApp.router].
class GlassApp extends StatefulWidget {
  /// Creates an app with a navigator, whose first page is usually [home].
  const GlassApp({
    this.home,
    this.theme = const GlassThemeData(),
    this.themeSpring = Spring.smooth,
    this.traits = const GlassTraitsOverrideData(),
    this.renderer = const AdaptiveGlassRenderer(),
    this.barColumnBehavior,
    this.maxMotionFrameRate,
    this.navigatorKey,
    this.navigatorObservers = const [],
    this.routes = const {},
    this.initialRoute,
    this.onGenerateRoute,
    this.onGenerateInitialRoutes,
    this.onUnknownRoute,
    this.onNavigationNotification,
    this.builder,
    this.title,
    this.onGenerateTitle,
    this.color,
    this.locale,
    this.localizationsDelegates,
    this.localeListResolutionCallback,
    this.localeResolutionCallback,
    this.supportedLocales = const [Locale('en', 'US')],
    this.scrollBehavior,
    this.shortcuts,
    this.actions,
    this.restorationScopeId,
    this.showPerformanceOverlay = false,
    this.showSemanticsDebugger = false,
    this.debugShowCheckedModeBanner = true,
    super.key,
  }) : routerConfig = null,
       routerDelegate = null,
       routeInformationParser = null,
       routeInformationProvider = null,
       backButtonDispatcher = null,
       _hasRouter = false;

  /// Creates an app whose pages a router keeps: a [routerConfig], such as a
  /// `GoRouter`, or a [routerDelegate] with its parts.
  ///
  /// Give the router [GlassPage]s, which slide, zoom and share their bars as
  /// the pages of [GlassApp.new] do. A `GoRoute` takes one in its
  /// `pageBuilder`, with the `pageKey` of its state as [GlassPage.key].
  const GlassApp.router({
    this.routerConfig,
    this.routerDelegate,
    this.routeInformationParser,
    this.routeInformationProvider,
    this.backButtonDispatcher,
    this.theme = const GlassThemeData(),
    this.themeSpring = Spring.smooth,
    this.traits = const GlassTraitsOverrideData(),
    this.renderer = const AdaptiveGlassRenderer(),
    this.barColumnBehavior,
    this.maxMotionFrameRate,
    this.onNavigationNotification,
    this.builder,
    this.title,
    this.onGenerateTitle,
    this.color,
    this.locale,
    this.localizationsDelegates,
    this.localeListResolutionCallback,
    this.localeResolutionCallback,
    this.supportedLocales = const [Locale('en', 'US')],
    this.scrollBehavior,
    this.shortcuts,
    this.actions,
    this.restorationScopeId,
    this.showPerformanceOverlay = false,
    this.showSemanticsDebugger = false,
    this.debugShowCheckedModeBanner = true,
    super.key,
  }) : assert(
         routerConfig != null || routerDelegate != null,
         'GlassApp.router needs a routerConfig, such as a GoRouter, or a '
         'routerDelegate.',
       ),
       home = null,
       navigatorKey = null,
       navigatorObservers = const [],
       routes = const {},
       initialRoute = null,
       onGenerateRoute = null,
       onGenerateInitialRoutes = null,
       onUnknownRoute = null,
       _hasRouter = true;

  /// The first page, or null for an app that starts from [routes],
  /// [onGenerateRoute] or [builder].
  final Widget? home;

  /// The accent, the text and the look of the widgets ([GlassScope.theme]).
  final GlassThemeData theme;

  /// The spring everything moves on when [theme] changes
  /// ([GlassScope.themeSpring]).
  final Spring themeSpring;

  /// The system's settings the app overrides, such as a dark appearance
  /// ([GlassScope.traits]).
  final GlassTraitsOverrideData traits;

  /// Who draws the glass ([GlassScope.renderer]).
  final GlassRenderer renderer;

  /// Whether an iPhone Duo shows its side column
  /// ([GlassScope.barColumnBehavior]).
  final GlassBarColumnBehavior? barColumnBehavior;

  /// The most times a second the widgets' own motion moves, or null to move it
  /// in every frame the app draws ([GlassScope.maxMotionFrameRate]).
  final double? maxMotionFrameRate;

  /// The key of the navigator, to push pages with no context at hand.
  final GlobalKey<NavigatorState>? navigatorKey;

  /// What hears of the pages the navigator pushes and pops.
  final List<NavigatorObserver> navigatorObservers;

  /// The pages by name, each a [GlassPageRoute].
  final Map<String, WidgetBuilder> routes;

  /// The name of the first page, or null for what the platform opened the app
  /// with.
  final String? initialRoute;

  /// Makes the route of a name that [routes] does not have.
  final RouteFactory? onGenerateRoute;

  /// Makes the pages of [initialRoute], for a name with several.
  final InitialRouteListFactory? onGenerateInitialRoutes;

  /// Makes the route of a name nothing else knows.
  final RouteFactory? onUnknownRoute;

  /// Called when a navigator below can or cannot take the system's back
  /// ([WidgetsApp.onNavigationNotification]).
  final NotificationListenerCallback<NavigationNotification>?
  onNavigationNotification;

  /// The router and its parts in one, such as a `GoRouter`.
  final RouterConfig<Object>? routerConfig;

  /// Builds the pages of a router given in parts.
  final RouterDelegate<Object>? routerDelegate;

  /// Reads the addresses for [routerDelegate].
  final RouteInformationParser<Object>? routeInformationParser;

  /// Gives the addresses for [routeInformationParser], or null for the
  /// platform's.
  final RouteInformationProvider? routeInformationProvider;

  /// Hears the system's back for [routerDelegate], or null for its own.
  final BackButtonDispatcher? backButtonDispatcher;

  /// Wraps the navigator, under the scope and the toaster: its context has the
  /// app's theme and traits, and what it builds is above every page, sheet and
  /// alert.
  ///
  /// The toasts are above it: a [GlassTraitsOverride] or a [MediaQuery] it
  /// builds does not reach them, while [theme] and [traits] do.
  final TransitionBuilder? builder;

  /// What the system calls the app, as in Android's recent apps.
  final String? title;

  /// Makes the [title] in the app's language.
  final GenerateAppTitle? onGenerateTitle;

  /// The color the system shows the app with, as in Android's recent apps, or
  /// null for the theme's accent in light.
  final Color? color;

  /// The app's language, or null for the system's.
  final Locale? locale;

  /// The words of the app's packages in each language, such as a delegate of
  /// [GlassLocalizations], whose words are English without one.
  final Iterable<LocalizationsDelegate<Object?>>? localizationsDelegates;

  /// Picks the app's language from the system's list.
  final LocaleListResolutionCallback? localeListResolutionCallback;

  /// Picks the app's language from the system's first.
  final LocaleResolutionCallback? localeResolutionCallback;

  /// The languages the app has.
  final Iterable<Locale> supportedLocales;

  /// How scroll views in the app move, or null for Flutter's, which scrolls as
  /// each platform does.
  final ScrollBehavior? scrollBehavior;

  /// The app's keys, in place of [WidgetsApp.defaultShortcuts].
  final Map<ShortcutActivator, Intent>? shortcuts;

  /// What the app's intents do, in place of [WidgetsApp.defaultActions].
  final Map<Type, Action<Intent>>? actions;

  /// The id the app's state is restored under, or null to restore none.
  final String? restorationScopeId;

  /// Whether the frame times show over the app.
  final bool showPerformanceOverlay;

  /// Whether the app shows what assistive technologies read in place of its
  /// pages.
  final bool showSemanticsDebugger;

  /// Whether a debug build says so in a corner.
  final bool debugShowCheckedModeBanner;

  final bool _hasRouter;

  @override
  State<GlassApp> createState() => _GlassAppState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(StringProperty('title', title, defaultValue: null))
      ..add(
        DiagnosticsProperty<GlassThemeData>(
          'theme',
          theme,
          defaultValue: const GlassThemeData(),
        ),
      )
      ..add(
        DiagnosticsProperty<Spring>(
          'themeSpring',
          themeSpring,
          defaultValue: Spring.smooth,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassTraitsOverrideData>(
          'traits',
          traits,
          defaultValue: const GlassTraitsOverrideData(),
        ),
      )
      ..add(
        DiagnosticsProperty<GlassRenderer>(
          'renderer',
          renderer,
          defaultValue: const AdaptiveGlassRenderer(),
        ),
      )
      ..add(
        EnumProperty<GlassBarColumnBehavior>(
          'barColumnBehavior',
          barColumnBehavior,
          defaultValue: null,
        ),
      )
      ..add(
        DoubleProperty(
          'maxMotionFrameRate',
          maxMotionFrameRate,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<GlobalKey<NavigatorState>>(
          'navigatorKey',
          navigatorKey,
          defaultValue: null,
        ),
      )
      ..add(
        IterableProperty<NavigatorObserver>(
          'navigatorObservers',
          navigatorObservers,
          defaultValue: const <NavigatorObserver>[],
        ),
      )
      ..add(
        DiagnosticsProperty<Map<String, WidgetBuilder>>(
          'routes',
          routes,
          defaultValue: const <String, WidgetBuilder>{},
        ),
      )
      ..add(StringProperty('initialRoute', initialRoute, defaultValue: null))
      ..add(
        DiagnosticsProperty<RouteFactory>(
          'onGenerateRoute',
          onGenerateRoute,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<InitialRouteListFactory>(
          'onGenerateInitialRoutes',
          onGenerateInitialRoutes,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<RouteFactory>(
          'onUnknownRoute',
          onUnknownRoute,
          defaultValue: null,
        ),
      )
      ..add(
        ObjectFlagProperty<
          NotificationListenerCallback<NavigationNotification>
        >.has('onNavigationNotification', onNavigationNotification),
      )
      ..add(
        DiagnosticsProperty<RouterConfig<Object>>(
          'routerConfig',
          routerConfig,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<RouterDelegate<Object>>(
          'routerDelegate',
          routerDelegate,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<RouteInformationParser<Object>>(
          'routeInformationParser',
          routeInformationParser,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<RouteInformationProvider>(
          'routeInformationProvider',
          routeInformationProvider,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<BackButtonDispatcher>(
          'backButtonDispatcher',
          backButtonDispatcher,
          defaultValue: null,
        ),
      )
      ..add(ObjectFlagProperty<TransitionBuilder>.has('builder', builder))
      ..add(
        DiagnosticsProperty<GenerateAppTitle>(
          'onGenerateTitle',
          onGenerateTitle,
          defaultValue: null,
        ),
      )
      ..add(ColorProperty('color', color, defaultValue: null))
      ..add(DiagnosticsProperty<Locale>('locale', locale, defaultValue: null))
      ..add(
        IterableProperty<LocalizationsDelegate<Object?>>(
          'localizationsDelegates',
          localizationsDelegates,
          defaultValue: null,
        ),
      )
      ..add(
        ObjectFlagProperty<LocaleListResolutionCallback>.has(
          'localeListResolutionCallback',
          localeListResolutionCallback,
        ),
      )
      ..add(
        ObjectFlagProperty<LocaleResolutionCallback>.has(
          'localeResolutionCallback',
          localeResolutionCallback,
        ),
      )
      ..add(
        IterableProperty<Locale>(
          'supportedLocales',
          supportedLocales,
          defaultValue: const [Locale('en', 'US')],
        ),
      )
      ..add(
        DiagnosticsProperty<ScrollBehavior>(
          'scrollBehavior',
          scrollBehavior,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<Map<ShortcutActivator, Intent>>(
          'shortcuts',
          shortcuts,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<Map<Type, Action<Intent>>>(
          'actions',
          actions,
          defaultValue: null,
        ),
      )
      ..add(
        StringProperty(
          'restorationScopeId',
          restorationScopeId,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'showPerformanceOverlay',
          showPerformanceOverlay,
          defaultValue: false,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'showSemanticsDebugger',
          showSemanticsDebugger,
          defaultValue: false,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'debugShowCheckedModeBanner',
          debugShowCheckedModeBanner,
          defaultValue: true,
        ),
      );
  }
}

class _GlassAppState() extends State<GlassApp> {
  // As a CupertinoApp has one: a page of Flutter's or of another package over
  // a glass page flies its heroes, which a glass page does not.
  final HeroController _heroes = HeroController();
  final FocusTraversalPolicy _tabOrder = SteadyReadingOrder();
  FirstFrameHold? _hold;

  @override
  void initState() {
    super.initState();
    if (!runsInFlutterTest) _hold = FirstFrameHold(precacheGlass());
  }

  @override
  void dispose() {
    _hold?.release();
    _heroes.dispose();
    super.dispose();
  }

  Widget _scoped(BuildContext context, Widget? navigator) {
    final builder = widget.builder;
    final page = navigator ?? const SizedBox.shrink();
    final scoped = FocusTraversalGroup(
      policy: _tabOrder,
      child: GlassScope(
        theme: widget.theme,
        themeSpring: widget.themeSpring,
        traits: widget.traits,
        renderer: widget.renderer,
        barColumnBehavior: widget.barColumnBehavior,
        maxMotionFrameRate: widget.maxMotionFrameRate,
        child: GlassToaster(
          child: builder == null
              ? page
              : Builder(builder: (context) => builder(context, navigator)),
        ),
      ),
    );
    return switch (widget.scrollBehavior) {
      null => scoped,
      final behavior => ScrollConfiguration(behavior: behavior, child: scoped),
    };
  }

  Color get _color => switch (widget.color ??
      widget.theme.primaryColor ??
      GlassColors.systemBlue) {
    GlassDynamicColor(:final color) => color,
    final color => color,
  };

  @override
  Widget build(BuildContext context) =>
      HeroControllerScope(controller: _heroes, child: _app());

  Widget _app() => widget._hasRouter
      ? WidgetsApp.router(
          routerConfig: widget.routerConfig,
          routerDelegate: widget.routerDelegate,
          routeInformationParser: widget.routeInformationParser,
          routeInformationProvider: widget.routeInformationProvider,
          backButtonDispatcher: widget.backButtonDispatcher,
          onNavigationNotification: widget.onNavigationNotification,
          builder: _scoped,
          title: widget.title,
          onGenerateTitle: widget.onGenerateTitle,
          color: _color,
          locale: widget.locale,
          localizationsDelegates: widget.localizationsDelegates,
          localeListResolutionCallback: widget.localeListResolutionCallback,
          localeResolutionCallback: widget.localeResolutionCallback,
          supportedLocales: widget.supportedLocales,
          shortcuts: widget.shortcuts,
          actions: widget.actions,
          restorationScopeId: widget.restorationScopeId,
          showPerformanceOverlay: widget.showPerformanceOverlay,
          showSemanticsDebugger: widget.showSemanticsDebugger,
          debugShowCheckedModeBanner: widget.debugShowCheckedModeBanner,
        )
      : WidgetsApp(
          home: widget.home,
          navigatorKey: widget.navigatorKey,
          navigatorObservers: widget.navigatorObservers,
          routes: widget.routes,
          initialRoute: widget.initialRoute,
          onGenerateRoute: widget.onGenerateRoute,
          onGenerateInitialRoutes: widget.onGenerateInitialRoutes,
          onUnknownRoute: widget.onUnknownRoute,
          onNavigationNotification: widget.onNavigationNotification,
          pageRouteBuilder: <T>(settings, builder) =>
              GlassPageRoute<T>(settings: settings, builder: builder),
          builder: _scoped,
          title: widget.title,
          onGenerateTitle: widget.onGenerateTitle,
          color: _color,
          locale: widget.locale,
          localizationsDelegates: widget.localizationsDelegates,
          localeListResolutionCallback: widget.localeListResolutionCallback,
          localeResolutionCallback: widget.localeResolutionCallback,
          supportedLocales: widget.supportedLocales,
          shortcuts: widget.shortcuts,
          actions: widget.actions,
          restorationScopeId: widget.restorationScopeId,
          showPerformanceOverlay: widget.showPerformanceOverlay,
          showSemanticsDebugger: widget.showSemanticsDebugger,
          debugShowCheckedModeBanner: widget.debugShowCheckedModeBanner,
        );
}
