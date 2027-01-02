import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:liquid_glass_renderer/src/painting/glass_work.dart';
import 'package:liquid_glass_renderer/src/painting/view_pixels.dart';
import 'package:liquid_glass_renderer/src/rendering/backdrop_filter_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/backoff.dart';
import 'package:liquid_glass_renderer/src/rendering/fade_seed_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/follower_transform.dart';
import 'package:liquid_glass_renderer/src/rendering/full_glass.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_site.dart';
import 'package:liquid_glass_renderer/src/rendering/idle_backdrop_filter_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/opacity_pass_seed.dart';
import 'package:liquid_glass_renderer/src/rendering/shaders.dart';
import 'package:liquid_glass_renderer/src/rendering/transform_tracking_render_object_mixin.dart';
import 'package:liquid_glass_renderer/src/rendering/warm_up.dart';

/// What plans the glass of one view's frame, between paint and the scene
/// ([GlassFrames]).
///
/// Unless another planning is installed ([GlassFrames.install]), each view's
/// glass is planned by [DirectReads]: every glass reads its own backdrop.
@internal
abstract interface class GlassPlanner {
  /// Whether glass reads copies of what lies under it in place of its
  /// backdrop: only a planner that lays copies out and replays them can.
  bool get readsCopies;

  /// Asks every site of the scene under [root] what it needs and has each
  /// draw what the frame's plan gives it, before the scene is built.
  /// [painted] says whether glass painted since the last plan. [sites] are
  /// the sites of the view's glass, for a planner that does not walk the
  /// layers to find them.
  ///
  /// With [inImage] the scene is an image of some layer under [root], which
  /// may reach past the screen and past the clips above that layer.
  void plan(
    ContainerLayer root, {
    required bool Function() painted,
    required Iterable<FrameSite> sites,
    bool inImage = false,
  });

  /// Lets go of what it holds.
  void dispose();
}

/// The planner where none is installed: each glass and each
/// [LiquidGlassBackdropFilterLayer] reads its own backdrop, which it binds as
/// it paints. Every site of the view's glass is prepared, so that it reads
/// where it lies this frame; the layers around them are not walked, so a
/// frame costs what its glass does, however many layers the page holds.
@internal
final class DirectReads implements GlassPlanner {
  /// Creates the planner.
  DirectReads();

  @override
  bool get readsCopies => false;

  @override
  void plan(
    ContainerLayer root, {
    required bool Function() painted,
    required Iterable<FrameSite> sites,
    bool inImage = false,
  }) {
    final view = root.owner;
    if (view is! RenderView) return;
    final pixels = ViewPixels(view.configuration.devicePixelRatio);
    final prepared = sites.toList();
    for (final site in prepared) {
      site.prepare(pixels);
    }
    for (final site in prepared) {
      site.endFrame();
    }
  }

  @override
  void dispose() {}
}

/// How the glass of every view is planned: the planner each view's glass
/// makes and what it adds to the warm-up (`precacheLiquidGlass`).
@internal
final class GlassPlanning {
  /// Creates a planning.
  const GlassPlanning({
    required this.newPlanner,
    this.programs = const [],
    this.warmUp,
  });

  /// The planning where none is installed: each glass reads its own
  /// backdrop ([DirectReads]), and the warm-up draws full glass alone.
  static const direct = GlassPlanning(newPlanner: DirectReads.new);

  /// Makes the planner of one view's glass.
  final GlassPlanner Function() newPlanner;

  /// The programs the reads it plans draw with, beside those of the glass.
  final List<ShaderProgram> programs;

  /// What the planner adds to the warm-up, if anything.
  final CopyWarmUp? warmUp;
}

/// Has an image of the whole view, at its own pixel ratio, draw glass as the
/// frame does, from the copies in it, and says nothing of glass that reads its
/// own backdrop there: for a test that looks at a frame through `toImage`. Any
/// other image draws such glass elsewhere.
bool debugPlansImagesAsFrames = false;

/// Whether an image of the whole view draws glass as the frame does
/// ([debugPlansImagesAsFrames]): never in a release build.
@internal
bool get plansImagesAsFrames => !kReleaseMode && debugPlansImagesAsFrames;

/// Has the glass a test draws from here on be the same to the bit whatever the
/// tests before it drew.
///
/// Glass keeps the shapes it draws in textures that grow with what is on screen
/// and stay so for a while, and where a shape lies in them moves a color by a
/// level here and there. A test that compares pixels calls this before it pumps
/// its glass, in a `setUp`: else its picture may differ between the test alone
/// and the test after others.
void debugResetLiquidGlass() => FlutterGpuGeometryRenderer.resetPages();

/// The glass of one view, seen once a frame between paint and compositing.
///
/// A child [PipelineOwner] of the view's owner. Flutter flushes a child owner
/// after the parent's own nodes, phase by phase, and paints every view before
/// the first scene is built, so [flushCompositingBits] runs after layout and
/// before paint, and [flushPaint] after paint and before any scene. Layer
/// mutations made there are propagated by the update pass that follows.
///
/// Before paint it polls where each tracked object is on the screen, so glass
/// that moved past what its retained layers can follow repaints in this frame,
/// and asks each tracked object with a repaint boundary marked under it whether
/// it would paint late ([TransformTrackingRenderObjectMixin.paintsLate]), and
/// marks it to paint in this frame if so. After paint its [GlassPlanner] plans
/// the frame, before any scene is built. Then it submits the frame's
/// flutter_gpu passes.
///
/// What cannot be known before paint stays a frame late: a shape under a
/// [RenderFollowerLayer] whose leader moved this frame, as the leader's offset
/// exists only after paint. Such a mark is counted apart, in
/// [GlassWork.lateMarks].
///
/// One per view owner, adopted by the first render object holding a glass layer
/// that attaches there, tracked ([track]) or a host ([host]), and dropped and
/// disposed when the last one detaches, so a view owner that is disposed never
/// holds one.
///
/// Another child of the view's owner may lay the view out again while Flutter
/// flushes the children one by one, and glass may come or go in that layout,
/// where the view's owner can take no child and let none go. Glass that comes
/// joins such a child for the frame, which flushes it in its own turn, and the
/// view's owner after it; the last that goes leaves after the frame.
@internal
final class GlassFrames extends PipelineOwner {
  GlassFrames._(this._view) : super(onSemanticsUpdate: _noSemantics);

  factory GlassFrames._adopt(PipelineOwner owner) {
    if (_of(owner) case final frames?) return frames;
    final frames = GlassFrames._(owner);
    _byView[owner] = frames;
    final helper = _inFrame ? _helperOf(owner) : null;
    if (helper == null) {
      owner.adoptChild(frames);
    } else {
      helper.adoptChild(frames);
      // After the frame: only then does nothing flush the view's children.
      SchedulerBinding.instance.addPostFrameCallback((_) => frames._moveIn());
    }
    return frames;
  }

  // The child of [view] that is no view's own: one that may lay [view] out
  // again in its turn.
  static PipelineOwner? _helperOf(PipelineOwner view) {
    PipelineOwner? helper;
    view.visitChildren((child) {
      if (child is! GlassFrames && child.rootNode == null) helper ??= child;
    });
    return helper;
  }

  // The owner this is a child of: the view's, or in the frame it was made in a
  // helper of the view's.
  PipelineOwner? get _parent {
    PipelineOwner? parent;
    void look(PipelineOwner owner) => owner.visitChildren((child) {
      if (identical(child, this)) parent = owner;
    });
    look(_view);
    if (parent == null) {
      _view.visitChildren((child) {
        if (child.rootNode == null) look(child);
      });
    }
    return parent;
  }

  // Moves from the helper that held this for its first frame to the view.
  void _moveIn() {
    final parent = _parent;
    if (parent == null || identical(parent, _view)) return;
    parent.dropChild(this);
    _view.adoptChild(this);
  }

  /// How every view's glass is planned: [GlassPlanning.direct] until
  /// another is installed ([install]).
  static GlassPlanning get planning => _planning;
  static GlassPlanning _planning = GlassPlanning.direct;

  /// Has every view's glass planned as [planning] says, from each view's
  /// next frame on, and where a warm-up already ran, runs it again with what
  /// [planning] adds. Only [GlassPlanning.direct] gives way, and once:
  /// installing the same planning again changes nothing.
  static void install(GlassPlanning planning) {
    if (identical(_planning, planning)) return;
    assert(
      identical(_planning, GlassPlanning.direct),
      'Glass is planned by another planning already, which stays once '
      'installed.',
    );
    _planning = planning;
    if (planning.warmUp != null) FullGlass.warmAgain();
  }

  /// Puts [GlassPlanning.direct] back, for a test of what glass draws
  /// without another planning. No glass may be attached then: an app never
  /// goes back.
  @internal
  static void debugInstallDirect() {
    assert(
      _under(RendererBinding.instance.rootPipelineOwner).isEmpty,
      'Glass is attached; put the direct planning back before any attaches.',
    );
    _planning = GlassPlanning.direct;
  }

  /// Whether glass that attached to [owner] reads copies of what lies under
  /// it, as its view's planner decides.
  static bool readsCopies(PipelineOwner owner) =>
      _of(owner)?._planner.readsCopies ?? false;

  // The view's owner, which adopted this and holds its tracked objects.
  final PipelineOwner _view;

  GlassPlanner? _held;
  GlassPlanning? _heldFrom;

  // Whether [_held] planned a scene, of which it holds what it drew.
  bool _hasPlanned = false;

  GlassPlanner get _planner {
    if (_held case final held?) return held;
    return _held = (_heldFrom = _planningNow).newPlanner();
  }

  // The planning of the view's glass: the installed one, but for a while after
  // that failed.
  GlassPlanning get _planningNow =>
      _installed.isOut ? GlassPlanning.direct : _planning;

  /// The plans in a row that may throw before the view's glass gives up what
  /// it is planned by. What is on trial after it failed ([Backoff]) may not
  /// throw once.
  static const int failuresBorne = 3;

  // The plans that threw since the last that did not.
  int _failures = 0;

  // Whether the view's glass gave up the installed planning for [DirectReads].
  final _installed = Backoff();

  // The last error reported: glass that fails as it did before says nothing new
  // until it has stood its trial.
  static String? _reported;

  // Whether the planner read copies when the view last painted.
  bool? _paintedForCopies;

  // Before the view paints, takes a planning installed since the last frame,
  // or the installed one back after it failed, and notes whether its planner
  // reads copies: glass paints for both, so where either changed, each tracked
  // object paints again.
  void _takePlanning() {
    var repaint = false;
    if (_held case final held? when !identical(_heldFrom, _planningNow)) {
      held.dispose();
      _held = null;
      repaint = true;
    }
    final copies = _planner.readsCopies;
    if (_paintedForCopies != null && _paintedForCopies != copies) {
      repaint = true;
    }
    _paintedForCopies = copies;
    if (!repaint) return;
    for (final tracked in _tracked) {
      tracked.markNeedsPaint();
    }
  }

  // Counts the passes that ask tracked objects before paint; each holds the
  // pass that last asked it.
  int _pass = 0;

  // It owns no render object; with semantics enabled it still gets a
  // semantics owner, which never has anything to send.
  static void _noSemantics(SemanticsUpdate update) => update.dispose();

  /// Starts following [tracked] on the glass of [owner]'s view, adopting it
  /// under [owner] if [owner] has none. Call from a render object's `attach`.
  static void track(
    PipelineOwner owner,
    TransformTrackingRenderObjectMixin tracked,
  ) {
    GlassFrames._adopt(owner)._tracked.add(tracked);
  }

  /// Stops following [tracked]. The last tracked object or host to leave
  /// drops the view's glass. Call from a render object's `detach`, before
  /// `super.detach`.
  static void untrack(
    PipelineOwner owner,
    TransformTrackingRenderObjectMixin tracked,
  ) {
    final frames = _of(owner);
    if (frames == null || !frames._tracked.remove(tracked)) return;
    frames._dropIfEmpty();
  }

  /// Plans the scenes of [owner]'s view for [holder], a render object that
  /// holds a glass layer without being tracked, adopting the view's glass
  /// under [owner] if it has none. Call from a render object's `attach`.
  static void host(PipelineOwner owner, LiquidGlassBackdropFilterHost holder) {
    GlassFrames._adopt(owner)._hosts.add(holder);
  }

  /// Stops planning for [holder]. The last tracked object or host to leave
  /// drops the view's glass. Call from a render object's `detach`, before
  /// `super.detach`.
  static void unhost(
    PipelineOwner owner,
    LiquidGlassBackdropFilterHost holder,
  ) {
    final frames = _of(owner);
    if (frames == null || !frames._hosts.remove(holder)) return;
    frames._dropIfEmpty();
  }

  /// Marks the semantics of [box], whose child a frame moved by paint alone,
  /// once it rests: at the end of the first frame of its view that did not
  /// move it again, or after which none is asked for, and at least every
  /// [semanticsHeldFor] of a move that goes on.
  ///
  /// A screen reader's focus does not chase what moves, and a frame that
  /// marks one node has Flutter gather and send the semantics around it. This
  /// asks for no frame of its own.
  static void markSemanticsAtRest(RenderObject box) {
    final owner = box.owner;
    if (owner?.semanticsOwner == null) return;
    final frames = _of(owner!);
    if (frames == null) return box.markNeedsSemanticsUpdate();
    final since = SchedulerBinding.instance.currentSystemFrameTimeStamp;
    final held = frames._unread[box];
    frames._unread[box] = (since: held?.since ?? since, goesOn: true);
  }

  /// The longest a move by paint alone goes on before the semantics hear
  /// where it is ([markSemanticsAtRest]).
  static const semanticsHeldFor = Duration(milliseconds: 500);

  // The moves the semantics have not heard of, and whether each went on since
  // the view last painted.
  final Map<RenderObject, ({Duration since, bool goesOn})> _unread = {};

  void _readRested() {
    if (_unread.isEmpty) return;
    final scheduler = SchedulerBinding.instance;
    final now = scheduler.currentSystemFrameTimeStamp;
    final more = scheduler.hasScheduledFrame;
    _unread
      ..removeWhere((box, move) {
        if (more &&
            move.goesOn &&
            box.attached &&
            now - move.since < semanticsHeldFor) {
          return false;
        }
        if (box.attached) box.markNeedsSemanticsUpdate();
        return true;
      })
      ..updateAll((_, move) => (since: move.since, goesOn: false));
  }

  // Whether the view's layout of this frame is over and its paint is not: a
  // layout in between runs while Flutter flushes the view's children.
  bool _laidOut = false;

  void _dropIfEmpty() {
    if (_tracked.isNotEmpty || _hosts.isNotEmpty) return;
    if (_laidOut && _inFrame) {
      // After the frame: only then does nothing flush the view's children.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _laidOut = false;
        if (_parent != null) _dropIfEmpty();
      });
      return;
    }
    for (final box in _unread.keys) {
      if (box.attached) box.markNeedsSemanticsUpdate();
    }
    _parent?.dropChild(this);
    _byView[_view] = null;
    dispose();
  }

  @override
  void flushLayout() {
    super.flushLayout();
    _laidOut = true;
  }

  // The pipeline owner of the view whose scene [layer] is in, if a view's.
  static PipelineOwner? _viewOwnerOf(Layer layer) => switch (layer.owner) {
    RenderView(:final owner?) => owner,
    _ => null,
  };

  // Each tracked object that paints asks for it.
  static final _byView = Expando<GlassFrames>();

  static GlassFrames? _of(PipelineOwner view) => _byView[view];

  /// The glass of the views under [root] and its descendant owners, for
  /// benches and tests.
  @visibleForTesting
  static List<GlassFrames> debugAllUnder(PipelineOwner root) => _under(root);

  static List<GlassFrames> _under(PipelineOwner root) {
    final all = <GlassFrames>[];
    void visit(PipelineOwner owner) {
      if (owner is GlassFrames) all.add(owner);
      owner.visitChildren(visit);
    }

    visit(root);
    return all;
  }

  /// The planner this view's glass is planned by, for tests.
  @visibleForTesting
  GlassPlanner get debugPlanner => _planner;

  /// Whether this view's glass is being planned, for tests.
  @visibleForTesting
  bool get debugInPlan => _inPlan;

  /// Marks [node] to paint again from a decision made between paint and the
  /// scene. While its view's glass is planned, the frame's paint is over
  /// and the node paints in the next frame, as a mark made while the scene
  /// is built would.
  static void repaint(RenderObject node) {
    if (!kReleaseMode) GlassWork.marks++;
    final owner = node.owner;
    if (owner == null || !(_of(owner)?._inPlan ?? false)) {
      node.markNeedsPaint();
      return;
    }
    if (!kReleaseMode) GlassWork.lateMarks++;
    // After the frame: paint is over, so the mark is the next frame's.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (node.attached) node.markNeedsPaint();
    });
  }

  final Set<TransformTrackingRenderObjectMixin> _tracked = Set.identity();
  final Set<LiquidGlassBackdropFilterHost> _hosts = Set.identity();
  bool _inPlan = false;

  // Whether glass painted since the last plan: it paints a slot the plan fills.
  bool _painted = true;

  /// Notes that a tracked object of [owner]'s view painted this frame.
  static void trackedPainted(PipelineOwner owner) {
    _of(owner)?._painted = true;
  }

  // The frame this view's glass was last planned in, if in any.
  Duration? _planned;

  /// What this view's glass saw since it was adopted.
  @visibleForTesting
  final GlassFramesCensus census = GlassFramesCensus();

  /// Sites that rested since this was last cleared.
  @internal
  static int debugRests = 0;

  @override
  void flushCompositingBits() {
    super.flushCompositingBits();
    _takePlanning();
    for (final tracked in _tracked) {
      if (tracked.repaintsOnMove) tracked.layer?.pollTransform();
    }
    _askOverDirtyBoundaries();
  }

  // Asks the nearest tracked object above each boundary the view is about to
  // paint whether it would paint late. A layout may run this again in the frame
  // (a resolve phase), which asks again.
  void _askOverDirtyBoundaries() {
    final dirty = _view.nodesNeedingPaint;
    if (dirty.isEmpty || _tracked.isEmpty) return;
    final pass = ++_pass;
    var shallowest = -1;
    for (final tracked in _tracked) {
      if (shallowest < 0 || tracked.depth < shallowest) {
        shallowest = tracked.depth;
      }
    }
    var marks = false;
    for (final node in dirty) {
      for (
        var parent = node.parent;
        parent != null && parent.depth >= shallowest;
        parent = parent.parent
      ) {
        if (parent is! TransformTrackingRenderObjectMixin) continue;
        if (parent.paintsLateAsked != pass) {
          parent.paintsLateAsked = pass;
          if (parent.paintsLate()) {
            parent.paintsLateMarked = pass;
            marks = true;
          }
        }
        break;
      }
    }
    // Marking adds to the list walked above.
    if (!marks) return;
    for (final tracked in _tracked) {
      if (tracked.paintsLateMarked == pass) repaint(tracked);
    }
  }

  @override
  void flushPaint() {
    super.flushPaint();
    _laidOut = false;
    _readRested();
    census.frames++;
    census.tracked += _tracked.length;
    if (_root() case final root?) {
      _putStandIns();
      _planFrame(root);
    } else {
      // The glass painted, and what stands around it then left it out: its
      // atlases are drawn all the same.
      FlutterGpuGeometryRenderer.flush();
      // All the glass is under a page that has none, for as long as that is
      // read: the planner would hold its images and layers all the while, and
      // its plan stand for a scene that is back as it was, with empty slots.
      if (_hasPlanned) _dropPlanner();
    }
    for (final tracked in _tracked) {
      tracked.noteScene();
    }
    for (final host in _hosts) {
      host.backdropFilterLayer?.noteScene();
    }
  }

  // Puts what draws the layers above the glass in their place, where the
  // engine would leave it nothing to read.
  void _putStandIns() {
    void put(Layer? layer) {
      if (layer == null) return;
      IdleBackdropFilterLayer.standInAbove(layer);
      if (debugSeedsOpacities) SeededOpacityLayer.seedAbove(layer);
    }

    for (final tracked in _tracked) {
      put(tracked.layer);
    }
    for (final host in _hosts) {
      put(host.backdropFilterLayer);
    }
  }

  void _planFrame(ContainerLayer root) {
    _inPlan = true;
    _hasPlanned = true;
    final clock = kReleaseMode ? null : (Stopwatch()..start());
    try {
      // A tracked object's poll may paint it again while the plan's facts are
      // filled.
      _plan(_planner, root, painted: () => _painted, sites: _sites());
      _seedFades();
      _painted = false;
      _failures = 0;
    } on Object catch (error, stackTrace) {
      _planFailed(error, stackTrace);
    } finally {
      if (_inFrame) _planned = SchedulerBinding.instance.currentFrameTimeStamp;
      _inPlan = false;
      if (clock != null) census.planMicroseconds += clock.elapsedMicroseconds;
    }
  }

  final _fades = FadeSeeds();

  // Has the fades that glass or a filter which reads its own backdrop shares
  // with other content start on that backdrop, where the engine would have them
  // start empty.
  void _seedFades() {
    if (debugSeedsOpacities) return;
    if (_view.rootNode case RenderView(:final configuration)) {
      _fades.place(_sites(), ViewPixels(configuration.devicePixelRatio));
      // The atlases a site placed anew.
      FlutterGpuGeometryRenderer.flush();
    }
  }

  // Shows the frame all the same: thrown on, the error would leave this frame
  // and each after it without a scene, and the app standing still. The glass
  // reads its own backdrop in this frame, and a new planner, which holds
  // nothing of the one that threw, plans the next. Where that throws as well,
  // [failuresBorne] in a row, the view's glass is planned by [DirectReads],
  // and where those throw, no glass of the app is full glass. Each comes back
  // once what broke it may have passed ([Backoff]).
  void _planFailed(Object error, StackTrace stackTrace) {
    _failures++;
    final onTrial = _installed.isOnTrial || FullGlass.isOnTrial;
    final known =
        '$error' == _reported &&
        (_installed.failedLately || FullGlass.failedLately);
    if (_failures <= failuresBorne && !known) {
      _reported = '$error';
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'liquid_glass_renderer',
          context: ErrorDescription("while planning a view's glass"),
        ),
      );
    }
    final failed = _held;
    _held = null;
    try {
      failed?.dispose();
    } on Object {
      // What broke its plan can break its end, and the plan's is reported.
    }
    _painted = true;
    if (onTrial || _failures >= failuresBorne) {
      if (_installed.isOut) {
        FullGlass.giveUp('Planning it threw $error.');
      } else {
        _installed.fail();
        _failures = 0;
      }
    }
    for (final site in _sites().toList()) {
      try {
        _readBackdropOf(site);
      } on Object {
        // It fails as the plan did, which is reported, and draws what it last
        // did.
      }
    }
    try {
      // The atlases the sites placed since the plan drew its own.
      FlutterGpuGeometryRenderer.flush();
    } on Object {
      // As above.
    }
  }

  // Has [site] read its own backdrop, where no plan covers it.
  void _readBackdropOf(FrameSite site) {
    if (_view.rootNode case RenderView(:final configuration)) {
      site
        ..prepare(ViewPixels(configuration.devicePixelRatio))
        ..readOwnBackdrop()
        ..endFrame();
    }
  }

  static void _plan(
    GlassPlanner planner,
    ContainerLayer root, {
    required bool Function() painted,
    required Iterable<FrameSite> sites,
    bool inImage = false,
  }) {
    FrameAncestors.current = FrameAncestors();
    try {
      planner.plan(root, painted: painted, sites: sites, inImage: inImage);
    } finally {
      FrameAncestors.current = null;
      // The atlases of a frame whose plan draws none.
      FlutterGpuGeometryRenderer.flush();
    }
  }

  // The next plan makes another, which holds nothing yet.
  void _dropPlanner() {
    _held?.dispose();
    _held = null;
    _hasPlanned = false;
  }

  @override
  void dispose() {
    _installed.reset();
    _dropPlanner();
    super.dispose();
  }

  // The sites of the view's glass whose layers are in its scene.
  Iterable<FrameSite> _sites() sync* {
    for (final tracked in _tracked) {
      if (tracked.layer case final layer? when layer.attached) yield layer;
    }
    for (final host in _hosts) {
      if (host.backdropFilterLayer case final layer? when layer.attached) {
        yield layer.site;
      }
    }
  }

  ContainerLayer? _root() {
    for (final tracked in _tracked) {
      if (_rootOf(tracked.layer) case final root?) return root;
    }
    for (final host in _hosts) {
      if (_rootOf(host.backdropFilterLayer) case final root?) return root;
    }
    return null;
  }

  static ContainerLayer? _rootOf(Layer? layer) =>
      layer == null || !layer.attached ? null : _topOf(layer);

  // Whether a frame is being drawn: a view off the screen, which an app draws
  // into an image, may be flushed in none, and there is no time of it then.
  static bool get _inFrame =>
      SchedulerBinding.instance.schedulerPhase ==
      SchedulerPhase.persistentCallbacks;

  static bool _plannedAhead(Layer layer) {
    if (!_inFrame) return false;
    final owner = _viewOwnerOf(layer);
    if (owner == null) return false;
    final frames = _of(owner);
    return frames != null &&
        frames._planned == SchedulerBinding.instance.currentFrameTimeStamp;
  }

  // The roots a scene no view's glass planned was planned for, until the
  // scene's update pass is over: every glass layer of the scene asks.
  static final _plannedRoots = Set<ContainerLayer>.identity();

  /// Scenes planned alone since this was last cleared.
  @visibleForTesting
  static int debugPlannedAlone = 0;

  // An image of layers in no view, as a [SnapshotWidget] takes of its child
  // while it paints: no plan covers it, so [layer] reads its own backdrop in
  // it, where it lies in the image. What it reads stands until its view's
  // next plan.
  static void _readAlone(Layer layer) {
    for (final frames in _under(RendererBinding.instance.rootPipelineOwner)) {
      final site = frames._siteOf(layer);
      final view = frames._view.rootNode;
      if (site == null || view is! RenderView) continue;
      final inPlan = frames._inPlan;
      frames
        .._painted = true
        .._inPlan = true;
      try {
        site
          ..prepare(ViewPixels(view.configuration.devicePixelRatio))
          ..readOwnBackdrop();
      } finally {
        frames._inPlan = inPlan;
        FlutterGpuGeometryRenderer.flush();
      }
      scheduleMicrotask(site.endFrame);
      return;
    }
  }

  // The site of [layer], where an object of this view holds it.
  FrameSite? _siteOf(Layer layer) {
    if (layer case TransformTrackingLayer(:final tracked?)) {
      return _tracked.contains(tracked) ? layer : null;
    }
    for (final host in _hosts) {
      if (host.backdropFilterLayer case final held?
          when identical(held, layer)) {
        return held.site;
      }
    }
    return null;
  }

  // A scene the view's glass did not plan: an image of a subtree taken
  // outside a frame, which plans once from nothing held. What it draws stands
  // until the next plan.
  static void _planAlone(Layer layer) {
    final root = _topOf(layer);
    if (!_plannedRoots.add(root)) return;
    if (_plannedRoots.length == 1) {
      scheduleMicrotask(_plannedRoots.clear);
    }
    assert(
      !_inFrameUnregistered(root),
      '$layer is composited in a frame, but no render object of its view is '
      "registered with the view's GlassFrames, so nothing planned the scene "
      'ahead. A render object that holds a LiquidGlassBackdropFilterLayer '
      'mixes in LiquidGlassBackdropFilterHost and returns the layer from '
      'backdropFilterLayer.',
    );
    if (!kReleaseMode) debugPlannedAlone++;
    final frames = switch (_viewOwnerOf(root)) {
      final owner? => _of(owner),
      null => null,
    };
    // What the plan drew stands in the view's layers, so the view's own
    // planner shows its plan again.
    frames?._painted = true;
    final planner = _planning.newPlanner();
    assert(
      planner.readsCopies || _debugWarnImage(),
      'Told once, and never fails.',
    );
    try {
      _plan(
        planner,
        root,
        painted: () => true,
        sites: frames?._sites() ?? const [],
        inImage: true,
      );
      frames?._seedFades();
    } finally {
      planner.dispose();
    }
  }

  /// Whether a debug build said that an image was taken of glass that reads
  /// its own backdrop, which it says once.
  @visibleForTesting
  static bool debugWarnedImage = false;

  static bool _debugWarnImage() {
    if (debugWarnedImage ||
        plansImagesAsFrames ||
        FullGlass.state.value is! FullGlassReady) {
      return true;
    }
    debugWarnedImage = true;
    debugPrint(
      'liquid_glass_renderer: an image was taken of glass that reads its own '
      'backdrop. Such glass draws where it lies on the screen, which is '
      'elsewhere in an image of less than the whole view or at another '
      'pixelRatio than its own. Glass over copies draws right in any image: '
      'install the composer (installLiquidGlassComposer), and in a test set '
      'debugLiquidGlassReadsCopies to true. An image of the whole view at its '
      'own pixelRatio is right as it is: set debugPlansImagesAsFrames around '
      'it.',
    );
    return true;
  }

  static ContainerLayer _topOf(Layer layer) {
    var top = layer;
    while (top.parent != null) {
      top = top.parent!;
    }
    return top as ContainerLayer;
  }

  static bool _inFrameUnregistered(ContainerLayer root) =>
      _inFrame &&
      switch (_viewOwnerOf(root)) {
        final owner? => _of(owner) == null,
        null => false,
      };
}

/// Plans the scene [layer] is built in, where the view's glass did not plan
/// it ahead.
///
/// A layer whose decisions for a frame are the frame's plan's calls it as
/// the scene is built. A scene the view's [GlassFrames] did not plan, an
/// image of a subtree taken outside a frame, plans here; in one of layers in
/// no view [layer] reads its own backdrop. In a frame the
/// view's glass plans ahead for the render object that holds the layer,
/// tracked ([GlassFrames.track]) or a [LiquidGlassBackdropFilterHost].
@internal
void planUnlessPlanned(Layer layer) {
  if (!isInView(layer)) {
    GlassFrames._readAlone(layer);
  } else if (!GlassFrames._plannedAhead(layer)) {
    GlassFrames._planAlone(layer);
  }
}

/// Whether the view's glass planned the scene [layer] is being built in.
@visibleForTesting
bool debugPlannedAhead(Layer layer) => GlassFrames._plannedAhead(layer);

/// Counts of a [GlassFrames]'s frames.
@internal
final class GlassFramesCensus {
  /// Frames painted while the view had a tracked object or a host.
  int frames = 0;

  /// Tracked objects summed over [frames].
  int tracked = 0;

  /// The microseconds the view's planner took over [frames], in debug and
  /// profile builds.
  int planMicroseconds = 0;
}
