import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Shows a page over the whole screen, sliding up from the bottom, and
/// completes with the result it is closed with.
///
/// UIKit: `present(_:animated:)` with `.fullScreen` and `coverVertical`.
/// SwiftUI: `fullScreenCover`. Flutter: a `fullscreenDialog` page route.
///
/// [builder] builds the page, on [GlassColors.systemBackground] unless it
/// paints its own, its text 17 points in the label color unless it sets
/// its own; `Navigator.pop(context, result)` inside it closes the page with
/// a result. The page slides up over the one below on UIKit's critically
/// damped spring of response 0.344 and back down on the same spring when
/// it closes. No touch closes it: Back and `Navigator.pop` do, and so do
/// Escape and a screen reader's dismiss unless `isDismissible` is false,
/// as UIKit's `isModalInPresentation` keeps a presentation up. A `PopScope`
/// in it that vetoes Back or Escape calls `onDismissAttempt`, as
/// `presentationControllerDidAttemptToDismiss` reports a refused
/// dismissal. Android's predictive back slides it down with the gesture. Once
/// it covers the screen the page below stops building and painting, as
/// UIKit takes the presenter's view out of the window, and comes back as
/// the page leaves. `onDismissed` runs once the page has gone, as SwiftUI's
/// `fullScreenCover(onDismiss:)` does. Screen readers hear it as a route named
/// [semanticLabel], its route named by `routeSettings` as `showDialog`'s
/// is. The [context] needs a [Navigator] above it; with
/// `level` at its default the page covers the whole app, bars and tabs
/// included. [glassFullScreenRoute] is the route it pushes.
///
/// ```dart
/// Future<void> showPlayer(BuildContext context) =>
///     showGlassFullScreen<void>(
///       context,
///       builder: (context) => GlassPageScaffold(
///         navigationBar: const GlassNavigationBar(title: Text('Now Playing')),
///         child: const Center(child: Text('Song')),
///       ),
///     );
/// ```
///
/// Fidelity. Fitted to iOS 27.2 simulator frames: the slide, presented and
/// dismissed (presentation passport, "Full-screen slide, frame by frame").
/// NEAR: UIKit cuts it at 0.5 s, about a point short of its end, which this one
/// rests through instead.
///
/// See also:
///
///  * [glassFullScreenRoute], the route it pushes.
///  * `showGlassSheet`, a sheet that leaves the page below in sight.
///  * `GlassPageRoute`, a page that slides in from the side.
Future<T?> showGlassFullScreen<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  String? semanticLabel,
  bool isDismissible = true,
  VoidCallback? onDismissAttempt,
  VoidCallback? onDismissed,
  RouteSettings? routeSettings,
  PresentationLevel level = PresentationLevel.window,
}) => showPresentation(
  context,
  glassFullScreenRoute<T>(
    builder: builder,
    semanticLabel: semanticLabel,
    isDismissible: isDismissible,
    onDismissAttempt: onDismissAttempt,
    onDismissed: onDismissed,
    routeSettings: routeSettings,
  ),
  level: level,
);

/// The route [showGlassFullScreen] pushes, for a navigator that restores it:
/// build it in the static builder `Navigator.restorablePush` takes, and the
/// page comes back after the app is restarted.
///
/// ```dart
/// @pragma('vm:entry-point')
/// static Route<void> _player(BuildContext context, Object? arguments) =>
///     glassFullScreenRoute<void>(builder: (context) => const Player());
///
/// Navigator.restorablePush(context, _player);
/// ```
///
/// Its parameters are [showGlassFullScreen]'s; callbacks given in the static
/// builder come back with it, and the page is presented from the navigator
/// it is pushed on. It is a [PageRoute] to `RouteAware` observers and to its
/// neighbours, as [PresentationPageRoute] is.
///
/// See also:
///
///  * [showGlassFullScreen], which pushes it.
///  * `glassSheetRoute`, the route of a sheet.
PresentationPageRoute<T> glassFullScreenRoute<T>({
  required WidgetBuilder builder,
  String? semanticLabel,
  bool isDismissible = true,
  VoidCallback? onDismissAttempt,
  VoidCallback? onDismissed,
  RouteSettings? routeSettings,
}) => _FullScreenRoute<T>(
  settings: routeSettings,
  builder: builder,
  semanticLabel: semanticLabel,
  isDismissible: isDismissible,
  onDismissAttempt: onDismissAttempt,
  onDismissed: onDismissed,
);

class _FullScreenRoute<T> extends PresentationPageRoute<T> {
  _FullScreenRoute({
    required this.builder,
    required this.isDismissible,
    super.settings,
    this.semanticLabel,
    this.onDismissAttempt,
    this.onDismissed,
  });

  final WidgetBuilder builder;
  final String? semanticLabel;
  final bool isDismissible;
  final VoidCallback? onDismissAttempt;
  final VoidCallback? onDismissed;

  @override
  late final Presentation<T, FullScreenMotion> presentation = Presentation(
    motion: (environment) => FullScreenMotion(
      height: environment.bounds.height,
      clock: environment.clock,
    ),
    builder: (context, motion) =>
        _FullScreenPage(motion: motion, builder: builder),
    dismiss: isDismissible
        ? const DismissPolicy({
            DismissTrigger.back,
            DismissTrigger.escape,
            DismissTrigger.accessibility,
          })
        : const DismissPolicy({DismissTrigger.back}),
    modal: (motion) => true,
    semanticsLabel: semanticLabel,
    semanticsRole: SemanticsRole.dialog,
    onVeto: onDismissAttempt == null ? null : (_) => onDismissAttempt!(),
    onDismissed: onDismissed == null ? null : (_) => onDismissed!(),
  );
}

class _FullScreenPage extends StatefulWidget {
  const _FullScreenPage({required this.motion, required this.builder});

  final FullScreenMotion motion;
  final WidgetBuilder builder;

  @override
  State<_FullScreenPage> createState() => _FullScreenPageState();
}

class _FullScreenPageState extends State<_FullScreenPage> {
  double _height = 0;
  late MotionSelection<double> _drop = _dropOf();

  MotionSelection<double> _dropOf() {
    final height = _height;
    return widget.motion.select((m) => (1 - m.progress) * height);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final height = MediaQuery.sizeOf(context).height;
    if (height == _height) return;
    _height = height;
    _drop = _dropOf();
  }

  @override
  Widget build(BuildContext context) => MotionTransition(
    translateY: _drop,
    child: ColoredBox(
      color: GlassDynamicColor.resolve(GlassColors.systemBackground, context),
      child: DefaultTextStyle(
        style: GlassTextScale.of(context).resolve(
          TextStyle(
            fontSize: 17,
            color: GlassDynamicColor.resolve(
              GlassTheme.labelColorOf(context),
              context,
            ),
          ),
        ),
        child: GlassOwnBars(child: Builder(builder: widget.builder)),
      ),
    ),
  );
}
