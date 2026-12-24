import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/settings.dart';
import 'package:flutter/widgets.dart';

typedef MonkeyRenderer = GalleryRenderer;

/// An app under the monkey: what it shows, what code does to it, and the
/// same app brought to the same state directly.
abstract class MonkeySubject() {
  String get name;

  /// The app's root navigator.
  GlobalKey<NavigatorState>? get navigator;

  Widget build(TextDirection direction);

  /// What the app's own code may do now, each with its name: the count and
  /// the order do not depend on the state, so a replay picks the same.
  List<(String, void Function())> get code;

  /// Takes back by code what a fresh app does not show, over what a pop of
  /// every route does.
  void settle();

  /// Whether the app shows something that moves until it is told to stop.
  bool get movesOnPurpose => false;

  /// A new app in the state this one is in, routes left out.
  MonkeySubject direct();

  /// What the app holds and gives to its widgets: once they are gone nothing
  /// listens to it.
  List<ChangeNotifier> get held => const [];

  void dispose();
}

/// The shell of a composed app: every route a glass one, under a toaster.
Widget monkeyApp({
  required GlobalKey<NavigatorState> navigator,
  required TextDirection direction,
  required MonkeyRenderer renderer,
  required Widget home,
}) => WidgetsApp(
  navigatorKey: navigator,
  color: const Color(0xFF007AFF),
  debugShowCheckedModeBanner: false,
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => Directionality(
    textDirection: direction,
    child: GlassScope(
      renderer: renderer.renderer,
      child: GlassToaster(child: child!),
    ),
  ),
  home: home,
);

/// An icon that needs no font.
class const MonkeyIcon({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 22,
    child: Placeholder(color: Color(0xFF888888), strokeWidth: 1),
  );
}
