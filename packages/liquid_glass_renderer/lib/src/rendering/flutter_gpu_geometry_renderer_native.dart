import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart'
    show WidgetsBinding, WidgetsBindingObserver;
import 'package:flutter_gpu/gpu.dart' as gpu;
import 'package:liquid_glass_renderer/painting.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/painting/shape_row.dart';
import 'package:liquid_glass_renderer/src/painting/shape_texels.dart';
import 'package:liquid_glass_renderer/src/rendering/atlas_lease.dart';
import 'package:liquid_glass_renderer/src/rendering/atlas_shaders.dart';
import 'package:liquid_glass_renderer/src/rendering/completed_now.dart';
import 'package:liquid_glass_renderer/src/rendering/geometry_tiling.dart';
import 'package:vector_math/vector_math.dart' as vm;

part 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer_native_pages.dart';
part 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer_native_quads.dart';
part 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer_native_resources.dart';
part 'package:liquid_glass_renderer/src/rendering/geometry_pass_order.dart';

/// Floats per instance of tile_vertex.glsl: rectangle, value and ramp.
const int _quadFloats = 12;

/// The backend of the Flutter GPU context, and what each does differently
/// from the others, in the one place the renderer reads it from.
///
/// Flutter GPU names no backend. A shader bundle holds each shader once a
/// backend and gives the one the context draws with, so the shader
/// [AtlasShader.backend] tells by the member its uniform block has there.
enum _GpuBackend {
  metal('uMetal'),
  vulkan('uVulkan'),

  /// Impeller's OpenGL ES backend, on a desktop's OpenGL too.
  openGLES('uOpenGLES');

  const _GpuBackend(this._member);

  /// The backend [shader], the [AtlasShader.backend], was compiled for.
  factory _GpuBackend.of(gpu.Shader shader) {
    final block = shader.getUniformSlot('Backend');
    return values.firstWhere(
      (backend) => block.getMemberOffsetInBytes(backend._member) != null,
      orElse: () => throw StateError(
        'Flutter GPU draws with a backend the renderer does not know.',
      ),
    );
  }

  /// The backend the context draws with, known once a bundle loaded.
  static late _GpuBackend current;

  final String _member;

  /// Whether a copy recorded before a render pass on the same command
  /// buffer is encoded ahead of it, as on Vulkan and GLES. Metal opens a
  /// blit encoder when the copy is recorded and closes it only on submit,
  /// so the render pass's encoder would nest: there the copy gets its own
  /// command buffer, submitted first.
  bool get uploadsShareCommandBuffer => this != metal;

  /// Whether a pass draws into one color attachment alone: a pass with
  /// more aborts the process there, so an atlas with looks takes a pass a
  /// target (`_Pages._passes`).
  bool get oneColorAttachmentPerPass => this == openGLES;

  /// Whether a texture carries one filter for every sampler it is bound
  /// to, so that the atlas's table is bound filtered as its strips are
  /// (`FlutterGpuGeometryRenderer.atlasTableFilter`).
  bool get oneFilterPerTexture => this == openGLES;

  /// Whether the engine can be asked on Dart's thread for the texture of an
  /// image (`gpu.Texture.fromImage`), which says whether the image is drawn.
  ///
  /// Asking has the engine build a content context, which submits a pass from
  /// this thread. On OpenGL ES that pass waits for a GL context here and never
  /// completes, and from then on the engine takes a new 1 MB buffer each frame
  /// in place of reusing one: an app dies of it after about a minute.
  bool get tellsDrawnImages => this != openGLES;

  // Also true of that backend, and held in the shaders instead of read
  // here: a runtime effect has no `texelFetch` (IMPELLER_TARGET_OPENGLES in
  // the final shaders).
}

const _tileVertexLayout = gpu.VertexLayout(
  buffers: [
    gpu.VertexBuffer(
      strideInBytes: 8,
      attributes: [
        gpu.VertexAttribute(name: 'corner', format: gpu.VertexFormat.float32x2),
      ],
    ),
    gpu.VertexBuffer(
      strideInBytes: _quadFloats * 4,
      stepMode: gpu.VertexStepMode.instance,
      attributes: [
        gpu.VertexAttribute(name: 'rect', format: gpu.VertexFormat.float32x4),
        gpu.VertexAttribute(
          name: 'value',
          format: gpu.VertexFormat.float32x4,
          offsetInBytes: 16,
        ),
        gpu.VertexAttribute(
          name: 'ramp',
          format: gpu.VertexFormat.float32x4,
          offsetInBytes: 32,
        ),
      ],
    ),
  ],
);

/// Renders liquid glass geometry atlases (geometry_tiling.dart) and the
/// looks beside them using flutter_gpu.
///
/// The atlases placed between two flushes share a page: one texture, drawn
/// in one pass and submitted once ([flush]). A renderer holds one atlas,
/// its latest, and with it the page: nothing draws over a page while a
/// renderer holds an atlas in it, nor for [reuseAfterFrames] frames after,
/// while the scenes that read it may still be drawn.
///
/// The image handles are the pages', disposed once every atlas of a page
/// is released. Recorded scenes hold independent native references; a
/// scene rasterized more than [reuseAfterFrames] frames after its atlas was
/// released may show other atlases.
class FlutterGpuGeometryRenderer {
  /// A renderer on [_bundle], with an atlas of its own, which the caller
  /// disposes.
  FlutterGpuGeometryRenderer(this._bundle)
    : assert(() {
        _debugActiveRendererCount++;
        return true;
      }(), 'Track live geometry renderers in debug builds.');

  /// The filter a final shader's sampler of the atlas's table is bound with.
  ///
  /// The table is read texel by texel, so unfiltered. Impeller's OpenGL ES
  /// backend gives a texture one filter for every sampler it is bound to,
  /// and the table's won over the strips', which the same texture holds and
  /// which are read filtered: glass over a copy read its geometry texel by
  /// texel and drew its rim in blocks. There the table is bound filtered
  /// too; it is read at texel centers, where a filtered read returns the
  /// texel. On Metal that is not exact enough (two goldens of blended shapes
  /// moved by 34 and 301 pixels), so the other backends keep the table
  /// unfiltered. An atlas exists only once a bundle loaded, so the backend
  /// is known whenever one is bound.
  static ui.FilterQuality get atlasTableFilter =>
      _GpuBackend.current.oneFilterPerTexture
      ? ui.FilterQuality.low
      : ui.FilterQuality.none;

  /// One scratch for the quads and uniform blocks of every page, so a
  /// layer adds no buffers of its own.
  static final _GpuScratch _scratch = _GpuScratch();

  // These ownership counters exclude clones held by callers and native
  // references retained by submitted scenes; they are not GPU memory metrics.
  static int _debugActiveRendererCount = 0;
  static int _debugActiveAtlasCount = 0;
  static int _debugTotalRenderCount = 0;

  /// The name of the backend the Flutter GPU context draws with, once a
  /// bundle loaded.
  @visibleForTesting
  static String get debugBackend => _GpuBackend.current.name;

  /// Counts atlases drawn across all owners, including temporary renderers.
  @visibleForTesting
  static int get debugTotalRenderCount => _debugTotalRenderCount;

  /// Renderers created and not yet disposed.
  @visibleForTesting
  static int get debugActiveRendererCount => _debugActiveRendererCount;

  /// Renderers that hold an atlas.
  @visibleForTesting
  static int get debugActiveAtlasCount => _debugActiveAtlasCount;

  final GeometryBundle _bundle;
  final _FieldTextures _fieldTextures = _FieldTextures();
  final _PathTexture _pathTexture = _PathTexture();

  // The page holding the latest atlas, which it keeps from being drawn over.
  _Page? _page;

  /// The geometry pipeline, which renderers of one bundle share.
  @visibleForTesting
  Object get debugPipelineIdentity => _bundle._pages.first._passes.first.shapes;

  /// How many host-visible buffers the scratch every renderer shares
  /// holds for quads and uniform blocks.
  @visibleForTesting
  int get debugScratchBuffers => _scratch.debugBuffers;

  /// Number of atlases rendered.
  @visibleForTesting
  int debugRenderCount = 0;

  /// Whether [dispose] ran.
  @visibleForTesting
  bool get debugDisposed => _disposed;

  bool _disposed = false;

  // The corners of the unit square as two triangles, which every quad of
  // every atlas is an instance of.
  static gpu.BufferView? _corners;

  /// Lets go of the latest atlas: its page is drawn over once no renderer
  /// holds an atlas in it. Its images are not to be drawn with after this.
  void releaseAtlas() {
    final page = _page;
    if (page == null) return;
    _page = null;
    page.owner.release(page);
    assert(() {
      _debugActiveAtlasCount--;
      return true;
    }(), 'Track released geometry atlases in debug builds.');
  }

  // The pages with atlases placed and not yet drawn.
  static final List<_Pages> _openPages = [];
  static bool _postFrameFlushScheduled = false;

  /// Pages drawn and submitted by [flush].
  @visibleForTesting
  static int debugBatchedSubmitCount = 0;

  /// Flushes left to the post-frame safety net because no glass layer of the
  /// frame's scene flushed first.
  @visibleForTesting
  static int debugPostFrameFlushCount = 0;

  /// Atlases placed in a page that a later [flush] drew.
  @visibleForTesting
  static int debugDeferredPassCount = 0;

  // Only the paint and compositing phases are followed by a scene build that
  // flushes before the scene reaches the raster thread.
  static bool get _deferring =>
      SchedulerBinding.instance.schedulerPhase ==
      SchedulerPhase.persistentCallbacks;

  static void _flushAfterFrame() {
    if (_postFrameFlushScheduled) return;
    _postFrameFlushScheduled = true;
    // After the frame: no scene flushed them this frame, nor shows them.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _postFrameFlushScheduled = false;
      if (_openPages.isEmpty) return;
      assert(() {
        debugPostFrameFlushCount++;
        return true;
      }(), 'Count safety-net flushes in debug builds.');
      flush();
    });
  }

  /// Draws the pages holding the atlases placed since the last flush, each
  /// in one pass, and submits them.
  ///
  /// The view's glass calls this once the frame is planned, before the
  /// scene is handed to the raster thread, so every atlas a scene samples
  /// has been submitted ahead of it on the GPU queue.
  ///
  /// An image taken now may lack them ([lacksPasses]).
  static void flush() {
    // Each leaves the list first: where one throws, the next flush draws the
    // others.
    while (_openPages.isNotEmpty) {
      _openPages.removeAt(0).flush();
    }
  }

  /// Whether [image], taken with `toImageSync` since the last [flush] in the
  /// same task, lacks the atlases that flush submitted.
  ///
  /// Where the engine rasters on the thread that runs Dart, it draws an image
  /// inside the call that takes it, while a submitted pass may wait for the
  /// thread's next task: from Flutter 3.52 on with every backend, and before
  /// it with OpenGL ES. The frame's own scene is drawn in a later task, after
  /// its passes, and never lacks one; nor does an image where the engine
  /// rasters on a thread of its own, which takes both in order.
  ///
  /// `flutter_tester` rasters so always, and an Android app while a platform
  /// view in hybrid composition has the engine raster on the platform thread,
  /// where Dart runs (`PlatformViewsService.initExpensiveAndroidView`). With
  /// OpenGL ES the engine cannot say so: on Android, from the first
  /// [rasterMayMove] on, each such image counts as lacking them.
  static bool lacksPasses(ui.Image image) => _PassOrder.lacksPasses(image);

  /// Says that the engine may raster on the thread that runs Dart from the
  /// next frame on, where it had a thread of its own: a platform view is
  /// shown, or may be with nobody to tell. The next [lacksPasses] asks anew.
  static void rasterMayMove() => _PassOrder.rasterMayMove();

  /// Whether a submitted pass waits for the thread's next task, or null while
  /// it is not known.
  ///
  /// What counts what a phone draws sets it to false
  /// (`LiquidGlassFrameReports.asOnDevice`), before its glass loads or while it
  /// does: a phone's engine rasters on a thread of its own,
  /// where [lacksPasses] is false for every image, whichever way this engine
  /// goes and whenever that is learned.
  static bool? get debugPassesWait => _PassOrder._waits;
  static set debugPassesWait(bool? value) => _PassOrder._waits = value;

  /// Waits until [debugPassesWait] is known, for a run of tests whose first
  /// image is to be drawn as every later one.
  @visibleForTesting
  static Future<void> debugLearnPassOrder() => _PassOrder.learn();

  /// How often [lacksPasses] asked the engine whether an image was drawn.
  @visibleForTesting
  static int get debugDrawnAtOnceAsks => _PassOrder._asks;

  /// What [lacksPasses] is told in place of the engine's own answer, whether
  /// an image was drawn as it was taken: `flutter_tester` draws each so.
  @visibleForTesting
  static bool? get debugDrawnAtOnce => _PassOrder._debugSaid;
  static set debugDrawnAtOnce(bool? value) => _PassOrder._debugSaid = value;

  /// Whether the engine can be asked for [debugDrawnAtOnce], in place of what
  /// the backend says: false has a host's test go as on OpenGL ES.
  @visibleForTesting
  static bool? get debugTellsDrawnImages => _PassOrder._debugTells;
  static set debugTellsDrawnImages(bool? value) =>
      _PassOrder._debugTells = value;

  /// Forgets what the engine answered so far, as a new process starts.
  @visibleForTesting
  static void debugForgetDrawnAtOnce() {
    _PassOrder._drawsAtOnce = false;
    _PassOrder._rastersApart = false;
    _PassOrder._mayHaveMoved = false;
  }

  /// Forgets the size the pages grew to and drops the spares, as a new
  /// process starts: where an atlas lies in its page moves a pixel's last
  /// bit (`debugResetLiquidGlass`).
  static void resetPages() {
    flush();
    for (final pages in GeometryBundle._loadedPages) {
      pages.reset();
    }
  }

  /// Frames to wait after a page's last atlas is released before drawing
  /// into it again, and after a field's texture was last bound before copying
  /// into it again.
  ///
  /// A page released in frame E was last read by frame E - 1. The engine's
  /// two-frame pipeline (`Animator.FramePipeline(2)`) submits that scene before
  /// frame E + 1 paints. Flutter GPU uses the same queue, which orders the next
  /// write after those reads (Metal/Vulkan hazards; GLES posting order).
  static const int reuseAfterFrames = 1;

  /// Frames the spare pages outlive the last atlas of their kind, and a
  /// scratch buffer its last write: two seconds at 60 Hz, in which glass that
  /// comes back, or a page of an app that takes the place of another, finds
  /// what the last one drew into.
  static const int keepUnusedFrames = 120;

  static int _completedFrames = 0;
  static bool _countingFrames = false;

  /// Counts scene-submitting frames for page reuse, and lets go of what no
  /// glass has used for [keepUnusedFrames] of them, once the app is off the
  /// screen or once the system runs short of memory.
  ///
  /// Renders outside a frame, as in unit tests, do not advance the count,
  /// so their pages are never reused.
  static void _ensureFrameCounter() {
    if (_countingFrames) return;
    _countingFrames = true;
    SchedulerBinding.instance.addPersistentFrameCallback((_) {
      assert(
        _openPages.isEmpty,
        'An atlas was placed after the last flush of the frame: its scene was '
        'built before the atlas was drawn, so the glass shows it a frame '
        'late. Atlases are placed at paint or while the frame is planned, '
        'which flushes before any scene is built.',
      );
      if (!RendererBinding.instance.sendFramesToEngine) return;
      _completedFrames++;
      for (final pages in GeometryBundle._loadedPages) {
        pages.dropUnused();
      }
      _scratch.dropUnused(_completedFrames - keepUnusedFrames);
    });
    if (RendererBinding.instance case final WidgetsBinding binding) {
      binding.addObserver(_SparesObserver());
    }
  }

  static void _dropSpares() {
    for (final pages in GeometryBundle._loadedPages) {
      pages.dropSpares();
    }
    _scratch.dropUnused(_completedFrames);
  }

  /// Pages kept for atlases to come.
  @visibleForTesting
  static int get debugSparePages => [
    for (final pages in GeometryBundle._loadedPages) pages._spares.length,
  ].fold(0, (sum, count) => sum + count);

  /// The texture of the page holding the latest atlas, compared by identity
  /// in tests.
  @visibleForTesting
  Object? get debugPageTexture => _page?.texture;

  /// Size of the page holding the latest atlas.
  @visibleForTesting
  (int, int)? get debugPageSize => switch (_page) {
    final page? => (page.width, page.height),
    null => null,
  };

  /// Pages drawn into a texture kept from an earlier one instead of a new
  /// one.
  @visibleForTesting
  static int debugReusedTextureCount = 0;

  /// Textures allocated, pages and their looks.
  @visibleForTesting
  static int debugAllocatedTextureCount = 0;

  /// Pipelines made, each as an atlas was first drawn with it or at rest
  /// ([GeometryBundle.pipelines]).
  @visibleForTesting
  static int debugPipelineCount = 0;

  /// Fields copied into textures, a layer's own and those of paths.
  @visibleForTesting
  static int debugFieldCopies = 0;

  /// Textures allocated for fields.
  @visibleForTesting
  static int debugFieldTextures = 0;

  /// Textures dropped. Once a texture has lived a few young GCs its wrapper
  /// is promoted, and dropping it pins its storage until an old-generation
  /// GC.
  @visibleForTesting
  static int debugDroppedTextureCount = 0;

  /// Releases the latest atlas and the field textures and retires this
  /// renderer. Clones of its images and submitted native scenes stay valid.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    releaseAtlas();
    _fieldTextures.release();
    _pathTexture.release();
    assert(() {
      _debugActiveRendererCount--;
      return true;
    }(), 'Track disposed geometry renderers in debug builds.');
  }
}

/// The renderer's atlas, which only the rendering library draws and reads.
extension FlutterGpuGeometryRendererAtlas on FlutterGpuGeometryRenderer {
  /// Places the geometry atlas of [tiling] (geometry_tiling.dart) in the
  /// page of this frame: the constant tiles, the table and every ring
  /// strip, the strips evaluating the tiling's shapes, or its field. With
  /// [Tiling.looks] the page holds each texel's look beside it, in textures
  /// of its size.
  ///
  /// Table texels hold their tile's entry in x and y, the strip's texels a
  /// pixel in z (0 for a constant tile) and 1 in w. The page is drawn by
  /// [flush]: at once outside a frame, else once for every atlas of the
  /// frame, before its scene is built.
  ///
  /// The lease stands until this renderer renders another atlas or releases
  /// this one. The page's images are disposed once every atlas of the page
  /// is released; a clone lives on, and [reuseAfterFrames] frames later may
  /// show other atlases.
  AtlasLease renderAtlas(
    Tiling tiling,
  ) {
    assert(() {
      debugRenderCount++;
      FlutterGpuGeometryRenderer._debugTotalRenderCount++;
      return true;
    }(), 'Track geometry submissions in debug builds.');
    FlutterGpuGeometryRenderer._ensureFrameCounter();
    assert(
      tiling.layout.height <= AtlasLayout.maxSize,
      'A geometry atlas outgrew ${AtlasLayout.maxSize} rows at an inward '
      'reach of 1.',
    );
    final pages = _bundle._pages[AtlasLooks.of(tiling.looks).index];
    final (page, place) = pages.add(
      tiling,
      fieldTextures: _fieldTextures,
      pathTexture: _pathTexture,
    );
    page.leases++;
    releaseAtlas();
    _page = page;
    assert(() {
      FlutterGpuGeometryRenderer._debugActiveAtlasCount++;
      return true;
    }(), 'Track held geometry atlases in debug builds.');
    if (FlutterGpuGeometryRenderer._deferring) {
      assert(() {
        FlutterGpuGeometryRenderer.debugDeferredPassCount++;
        return true;
      }(), 'Count deferred atlases in debug builds.');
      FlutterGpuGeometryRenderer._flushAfterFrame();
    } else {
      FlutterGpuGeometryRenderer.flush();
    }
    return AtlasLease(image: page.image, looks: page.lookImages, place: place);
  }
}

/// Lets go of the spare pages and scratch buffers as the app leaves the
/// screen, where no frame counts how long they go unused, and as the system
/// runs short of memory.
///
/// The garbage collector frees a texture nothing refers to, and the engine
/// runs it before the app hears that memory is short: Android and iOS then
/// free what the app let go of as it left, and only later what it lets go of
/// as it hears.
final class _SparesObserver with WidgetsBindingObserver {
  @override
  void didHaveMemoryPressure() => FlutterGpuGeometryRenderer._dropSpares();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden) {
      FlutterGpuGeometryRenderer._dropSpares();
    }
  }
}

/// What a draw of a field atlas binds besides the shapes.
final class _FieldDraw {
  const _FieldDraw(this.uniforms, this.texture);

  final gpu.BufferView uniforms;
  final gpu.Texture texture;
}

/// A run of a page's quads: where the run starts and how many it has, the
/// block its shapes are read from where the pipeline reads shapes, and what
/// the field pipeline binds where the run is a field's, or the texture of the
/// fields its paths are read from where it reaches any.
typedef _Draw = ({
  int first,
  int count,
  gpu.BufferView? shapes,
  _FieldDraw? field,
  gpu.Texture? paths,
});
