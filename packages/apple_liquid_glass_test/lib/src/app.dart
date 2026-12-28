import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass_test/src/test_scope.dart';
import 'package:apple_liquid_glass_test/src/windows.dart';
import 'package:flutter/widgets.dart';

/// The shell a test pumps a screen in: a [WidgetsApp] that pushes every
/// route as a [GlassPageRoute], under a [GlassTestScope].
///
/// ```dart
/// await tester.pumpWidget(const GlassTestApp(home: AlarmPage()));
/// ```
///
/// [builder] wraps every page under the scope and above the navigator, so
/// what a screen presents, a sheet or a menu, takes the wrap too: a
/// `MediaQuery` with other settings, a `MotionHapticScope`, or a
/// `GlassAccessibilitySetting.wrap`, whose direction then wins over
/// [textDirection].
///
/// It is not the app's shell: a test of the app's own routes, localizations
/// or `GlassScope` pumps the app. It lists no localization delegates, so
/// the glass widgets speak English. It lays out at the test view's size,
/// 800 x 600 unless a [GlassTestWindow] is applied, and draws glass flat
/// unless [renderer] says otherwise.
///
/// See also:
///
///  * [GlassTestScope], the scope it puts above the navigator.
///  * [GlassTestWindow], a device's window to lay the view out as.
class const GlassTestApp({
  /// The first page.
  required final Widget home,

  /// The key of the app's navigator, to push and pop pages from a test.
  final GlobalKey<NavigatorState>? navigatorKey,

  /// The theme of the controls, as an app gives it ([GlassScope.theme]).
  final GlassThemeData theme = const GlassThemeData(),

  /// The settings the pages see in place of the platform's, such as Reduce
  /// Motion or another place of the Liquid Glass slider
  /// ([GlassScope.traits]).
  final GlassTraitsOverrideData traits = const GlassTraitsOverrideData(),

  /// Whether the bars stand in iPhone Duo's column, as an app says it
  /// ([GlassScope.barColumnBehavior]). In a test the applied [GlassTestWindow]
  /// decides, which has the column or does not.
  final GlassBarColumnBehavior barColumnBehavior =
      GlassBarColumnBehavior.automatic,

  /// What reads the software keyboard in place of the platform, such as a
  /// `GlassTestKeyboard` the test moves, or null for the default
  /// ([GlassScope.keyboardReader]).
  final GlassKeyboardReader? keyboardReader,

  /// What draws the glass, flat by default. A `FakeGlassRenderer` or a
  /// `LiquidGlassRenderer` draws what the pages present too, but other pixels
  /// on other machines.
  final GlassRenderer renderer = const FlatGlassRenderer(),

  /// The reading direction of the pages.
  final TextDirection textDirection = TextDirection.ltr,

  /// Wraps every page under the scope and above the navigator. Its context
  /// stands under the scope too, as that of `GlassApp.builder` does.
  final TransitionBuilder? builder,
  super.key,
}) extends StatelessWidget {
  /// Creates the shell of [home]; the scope's defaults are
  /// [GlassScope]'s.
  this;

  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: const Color(0xFF000000),
    navigatorKey: navigatorKey,
    pageRouteBuilder: <T>(settings, builder) =>
        GlassPageRoute<T>(builder: builder, settings: settings),
    builder: (context, page) => GlassTestScope(
      theme: theme,
      traits: traits,
      barColumnBehavior: barColumnBehavior,
      keyboardReader: keyboardReader,
      child: Directionality(
        textDirection: textDirection,
        child: switch (builder) {
          null => _drawn(page!),
          final builder => _drawn(
            Builder(builder: (context) => builder(context, page)),
          ),
        },
      ),
    ),
    home: home,
  );

  Widget _drawn(Widget child) => renderer is FlatGlassRenderer
      ? child
      : GlassRendererScope(renderer: renderer, child: child);
}
