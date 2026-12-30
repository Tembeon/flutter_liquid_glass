import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:liquid_glass_renderer/src/composer/backdrop_warning.dart';
import 'package:liquid_glass_renderer/src/composer/composer_install.dart';
import 'package:liquid_glass_renderer/src/composer/frame_clock.dart';
import 'package:liquid_glass_renderer/src/composer/frame_report.dart';
import 'package:liquid_glass_renderer/src/composer/glass_form.dart';
import 'package:liquid_glass_renderer/src/composer/read.dart';
import 'package:liquid_glass_renderer/src/painting/view_pixels.dart';
import 'package:liquid_glass_renderer/src/plan/compile.dart';
import 'package:liquid_glass_renderer/src/plan/ledger.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/plan/plan_result.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/full_glass.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_frames.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_site.dart';
import 'package:liquid_glass_renderer/src/rendering/running_under_flutter_test.dart';

/// The frame's composer: the planner ([GlassPlanner]) that plans one view's
/// glass from the view's layers.
///
/// After paint it lowers the view's layers into a [GlassForm], asks every
/// site for its facts, compiles the frame's [GlassPlan] and draws it: copies
/// of what lies under glass ([debugLiquidGlassReadsCopies]), held images of
/// them, reads of the backdrop, and one read shared by glass beside glass.
///
/// On the web, which can do none of it but read the backdrop once a glass
/// ([debugReadsApart]), it plans only for a frame's report, and leaves the
/// layers unwalked otherwise, as [DirectReads] does.
@internal
final class GlassComposer implements GlassPlanner {
  /// Creates a view's composer.
  GlassComposer();

  /// Handed each frame's plan, with its reasons, while set.
  @visibleForTesting
  static void Function(GlassForm form, GlassPlan plan)? debugOnPlan;

  final _form = GlassForm();
  final _ledger = PlanLedger();
  final _clock = FrameClock();
  final _emit = GlassEmit();

  final _direct = DirectReads();

  GlassPlan? _last;

  // Whether the frame before held one. The engine moves its raster only as it
  // draws that frame, and may be asked for the next one before it does.
  bool _hadPlatformView = false;

  /// The plan of the last frame it planned, if any.
  @visibleForTesting
  GlassPlan? get debugPlan => _last;

  // Whether a plan would decide nothing: every glass reads its backdrop and
  // no engine layer shares one, and nothing asked to see a plan.
  bool get _decidesNothing =>
      debugReadsApart &&
      !readsCopies &&
      _last == null &&
      !glassFrameReportsWanted &&
      debugOnPlan == null;

  @override
  bool get readsCopies =>
      composerReadsCopies &&
      (kReleaseMode ? FullGlass.shaderFilters : debugLiquidGlassReadsCopies);

  @override
  void plan(
    ContainerLayer root, {
    required bool Function() painted,
    required Iterable<FrameSite> sites,
    bool inImage = false,
  }) {
    if (_decidesNothing) {
      _direct.plan(root, painted: painted, sites: sites, inImage: inImage);
      return;
    }
    final view = root.owner;
    if (view is! RenderView) return;
    final dpr = view.configuration.devicePixelRatio;
    final screen = _screenOf(view);
    final listening = glassFrameReportsWanted;
    final clock = Stopwatch();
    if (listening) clock.start();
    final pixels = ViewPixels(dpr);
    final form = _form
      ..lower(root, dpr, screen)
      ..askSites(pixels);
    _clock.begin(
      form.frame,
      SchedulerBinding.instance.currentSystemFrameTimeStamp,
    );
    final walk = clock.elapsed;
    final basis = PlanBasis(
      screen: form.screen,
      devicePixelRatio: dpr,
      policy: inImage && !plansImagesAsFrames ? _imagePolicy : glassPolicy,
      copies: readsCopies,
      inImage: inImage,
      explain: listening || debugOnPlan != null,
    );
    final last = _last;
    final stands = last != null && planStands(last, form, basis, form.frame);
    if (stands) standPlan(last);
    // A paint empties the slots it fills, so a plan that stands is shown
    // again, as it is where glass that drew the same since is finished.
    final shows = !stands || painted() || _emit.isDue(_clock);
    final kept = !stands && last != null
        ? keepPlan(last, form, _ledger, basis, form.frame)
        : null;
    if (!stands) {
      final (plan, edits) =
          kept ?? compilePlan(form, _ledger, basis, form.frame);
      debugOnPlan?.call(form, plan);
      edits.applyTo(_ledger, form.frame);
      _last = plan;
    }
    final compiled = clock.elapsed;
    if (kDebugMode && debugWarnLiquidGlassBackdropReads && !inImage) {
      debugWarnBackdropReads(_last!, form);
    }
    final whole = !shows || _emit.emit(_last!, form, _ledger, _clock);
    final platformView = form.mayHoldPlatformView;
    if (platformView || _hadPlatformView) {
      FlutterGpuGeometryRenderer.rasterMayMove();
    }
    _hadPlatformView = platformView;
    if (!inImage) _settle(form, _last!);
    for (final node in form.siteNodes) {
      node.frameSite.endFrame();
    }
    if (listening) {
      reportGlassFrame(
        viewId: view.flutterView.viewId,
        frame: form.frame,
        plan: _last!,
        planned: !stands,
        passBudget: basis.policy.maxPasses,
        walk: walk,
        compiled: compiled,
        done: clock.elapsed,
        sites: form.siteNodes,
        view: screen,
        viewPixels: pixels.countIn(screen),
      );
    }
    if (!whole) {
      _last = null;
      if (!inImage) SchedulerBinding.instance.scheduleFrame();
    }
  }

  // An image is drawn at a scale and from a corner nothing tells the glass. A
  // copy in the scene is filtered by a shader that reads where it lies on the
  // screen, an image of one is painted where the image has the glass. Nor does
  // anything tell which glass the image holds.
  static PlanPolicy get _imagePolicy => glassPolicy.copyWith(
    joinsReads: false,
    forceSource: (_, _) => ReadForce.image,
  );

  // How many frames [_settle] asked for since [_askedFrom].
  int _asked = 0;
  Duration _askedFrom = Duration.zero;

  // The frame in which the glass of a view last asked for the next one, which
  // every view draws.
  static Duration? _askedIn;

  // Asks for the frames the glass of [plan] settles in while a texture shows.
  // The engine draws the last scene again for each frame of a video or a
  // camera, and tells the app of none: glass that waits for its image as the
  // app comes to rest would be read and shaded in all of them. Each rest after
  // the app's own motion may take [PlanPolicy.settleFrames], and so may each
  // [PlanPolicy.settleWindow] of changes one by one. The glass of several views
  // settles in the same frames.
  void _settle(GlassForm form, GlassPlan plan) {
    final scheduler = SchedulerBinding.instance;
    final now = scheduler.currentSystemFrameTimeStamp;
    if (scheduler.hasScheduledFrame && _askedIn != now) {
      _asked = 0;
      return;
    }
    if (!(plan.settles || _emit.settles(_clock)) || !form.showsTexture) return;
    if (now - _askedFrom >= PlanPolicy.settleWindow) _asked = 0;
    if (_asked == PlanPolicy.settleFrames) return;
    if (_asked == 0) _askedFrom = now;
    _asked++;
    _askedIn = now;
    scheduler.scheduleFrame();
  }

  @override
  void dispose() {
    _emit.dispose();
    // A platform view may come and go before the view has a planner again.
    FlutterGpuGeometryRenderer.rasterMayMove();
  }
}

// Where the page of [view] lies on what it draws into, in logical pixels: its
// configuration need not be the window's own.
Rect _screenOf(RenderView view) {
  final ViewConfiguration(:devicePixelRatio, :toMatrix) = view.configuration;
  final toDevice = toMatrix().storage;
  return Rect.fromLTWH(
    toDevice[12] / devicePixelRatio,
    toDevice[13] / devicePixelRatio,
    view.size.width * (toDevice[0] / devicePixelRatio),
    view.size.height * (toDevice[5] / devicePixelRatio),
  );
}

/// Whether glass reads copies of what lies under it in place of its
/// backdrop, where the frame's composer plans its view's glass: without the
/// composer, glass always reads its backdrop.
///
/// A switch for tests and measurements, in debug and profile builds as
/// `debugProfileBuildsEnabled` is, so a profile benchmark can compare the
/// copies with reading the backdrop. Release builds read copies wherever
/// Impeller renders; an app that wants none in every build says so when it
/// installs the composer (`installLiquidGlassComposer`).
///
/// It starts true wherever Impeller renders, and false under `flutter test`,
/// so a test that checks what an app draws turns it on and puts it back.
/// Turning it off makes every glass and every
/// `LiquidGlassBackdropFilterLayer` read its backdrop as a backdrop filter
/// does, which is what a measurement of the copies compares them with; the
/// next frame plans again.
bool debugLiquidGlassReadsCopies =
    FullGlass.shaderFilters && !runningUnderFlutterTest;
