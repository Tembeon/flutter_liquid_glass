import 'package:flutter/foundation.dart';
import 'package:liquid_glass_renderer/painting.dart';
import 'package:liquid_glass_renderer/src/rendering/full_glass.dart';

/// Readies glass on this platform, so that it draws as itself from its first
/// frame.
///
/// Full glass otherwise loads once the first glass layer has shown, which
/// draws the theme's stand-in for a frame or two, by default flat glass
/// (`LiquidGlassStandIn`); on the web, fake glass an app asked for draws them
/// without its surface shader. Glass layers mounted after the returned future
/// completes render real glass from their first frame.
///
/// The engine compiles each shader it loads, and the first frame waits for
/// it. So a shader loads as glass first draws with it, and the others follow
/// after the first frame, one at a time while no frame is asked for.
///
/// This can be awaited before `runApp`, including on Android: loading GPU
/// resources does not depend on rendering a frame. Acquiring the engine's
/// GPU context may add startup time.
///
/// The first glass frame still creates its GPU pipelines, which stalls it
/// on a mid-range Android phone when none are cached. With [warmUp] the
/// precache loads every shader and draws it once, offscreen, the way glass
/// draws it (as backdrop filters, over copies of what lies under glass and
/// as paints), with the shadows of glass under them, so that frame finds
/// its pipelines created. Pipelines are cached on disk, so this
/// spares only the first launch after an install or a cleared cache, while
/// the offscreen draws cost every launch: it is off by default.
///
/// Failures are reported through [FlutterError] and never thrown, and
/// leave glass layers drawing the stand-in.
///
/// The returned [LiquidGlassSupport] is the one [liquidGlassSupport] settles
/// on. A later call loads nothing new, and draws the warm-up only if no
/// earlier call did.
Future<LiquidGlassSupport> precacheLiquidGlass({bool warmUp = false}) =>
    FullGlass.precache(warmUp: warmUp);

/// Whether full glass draws on this device and on what GPU, for code that
/// chooses a cheaper look itself: [LiquidGlassSupport.pending] until
/// [precacheLiquidGlass] or the first glass layer has loaded full glass,
/// then what loading found. Full glass whose frames fail stops drawing for a
/// while and says so here, and draws again once it no longer fails.
///
/// Where the engine draws no shader filters, as on Skia and the web, it
/// says so from the start.
final ValueListenable<LiquidGlassSupport> liquidGlassSupport = _Support();

/// Makes [liquidGlassSupport], and every glass layer, act as if loading full
/// glass had found [support], for a test: [LiquidGlassSupport.pending]
/// forgets what was found until full glass loads again, a
/// [LiquidGlassSupport.unavailable] holds until the next call, and null gives
/// back what loading found. A load under way when it is called leaves what
/// it says.
///
/// Only a load makes full glass draw: a [LiquidGlassSupport.available]
/// throws an [ArgumentError].
@visibleForTesting
void debugOverrideLiquidGlassSupport(LiquidGlassSupport? support) =>
    FullGlass.debugOverride(support);

final class _Support implements ValueListenable<LiquidGlassSupport> {
  @override
  LiquidGlassSupport get value => FullGlass.state.value.support;

  @override
  void addListener(VoidCallback listener) =>
      FullGlass.state.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      FullGlass.state.removeListener(listener);
}
