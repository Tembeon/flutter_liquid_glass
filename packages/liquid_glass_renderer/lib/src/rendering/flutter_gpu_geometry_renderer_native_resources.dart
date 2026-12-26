part of 'flutter_gpu_geometry_renderer_native.dart';

/// The pipelines of an atlas pass that writes one set of looks, with their
/// uniform slots: one for shapes, one for shapes with paths among them, one for
/// a field. Without looks a field pass reads no shapes, so it has no shape
/// slot.
typedef _TilePipelines = ({
  gpu.RenderPipeline shapes,
  gpu.UniformSlot shapesUniforms,
  gpu.RenderPipeline paths,
  gpu.UniformSlot pathsUniforms,
  gpu.UniformSlot pathsTexture,
  gpu.RenderPipeline field,
  gpu.UniformSlot fieldUniforms,
  gpu.UniformSlot fieldTexture,
  gpu.UniformSlot? fieldShapes,
});

/// Byte offsets of GeometryUniforms' members (geometry_uniforms.glsl).
typedef _GeometryUniformOffsets = ({
  int shapeData,
  int rseData,
  int shapeBounds,
  int shapeLens,
  int lookTints,
  int lookResponses,
});

/// The geometry shader bundle, loaded once ([load]): the pipelines and the
/// pages every renderer on it ([FlutterGpuGeometryRenderer.new]) places its
/// atlases in.
@internal
final class GeometryBundle {
  GeometryBundle._(this._pages);

  factory GeometryBundle._compile(
    gpu.Shader Function(String name) shader, {
    required bool oneTargetPerPass,
  }) {
    final vertex = shader(AtlasShader.vertex);
    gpu.RenderPipeline pipeline(gpu.Shader fragment) =>
        gpu.gpuContext.createRenderPipeline(
          vertex,
          fragment,
          vertexLayout: _tileVertexLayout,
        );
    _TilePipelines of(AtlasLooks looks, {AtlasTarget? only}) {
      final shapes = shader(
        AtlasShader(AtlasBody.shapes, looks, only: only).name,
      );
      final paths = shader(
        AtlasShader(AtlasBody.paths, looks, only: only).name,
      );
      final field = shader(
        AtlasShader(AtlasBody.field, looks, only: only).name,
      );
      final hasLooks = looks != AtlasLooks.none;
      return (
        shapes: pipeline(shapes),
        shapesUniforms: shapes.getUniformSlot('GeometryUniforms'),
        paths: pipeline(paths),
        pathsUniforms: paths.getUniformSlot('GeometryUniforms'),
        pathsTexture: paths.getUniformSlot('uPathFields'),
        field: pipeline(field),
        fieldUniforms: field.getUniformSlot('TileFieldUniforms'),
        fieldTexture: field.getUniformSlot('uField'),
        fieldShapes: hasLooks ? field.getUniformSlot('GeometryUniforms') : null,
      );
    }

    final pipelines = [for (final looks in AtlasLooks.values) of(looks)];
    final onePerTarget = oneTargetPerPass
        ? List<_TilePipelines>.unmodifiable([
            for (final target in AtlasTarget.values)
              of(AtlasLooks.all, only: target),
          ])
        : null;
    final fieldSlot = pipelines.first.fieldUniforms;
    int tileField(String name) =>
        fieldSlot.getMemberOffsetInBytes(name) ??
        (throw StateError('The field shader has no uniform member $name.'));

    final fieldOffsets = (
      bufferToGrid: tileField('uBufferToGrid'),
      gridShift: tileField('uGridShift'),
      fieldSize: tileField('uFieldSize'),
    );
    // The pass with looks reads every member.
    final slot = pipelines[AtlasLooks.all.index].shapesUniforms;
    int member(String name) =>
        slot.getMemberOffsetInBytes(name) ??
        (throw StateError('The tile shaders have no uniform member $name.'));

    final offsets = (
      shapeData: member('uShapeData'),
      rseData: member('uRseData'),
      shapeBounds: member('uShapeBounds'),
      shapeLens: member('uShapeLens'),
      lookTints: member('uLookTints'),
      lookResponses: member('uLookResponses'),
    );
    return GeometryBundle._(
      List.unmodifiable([
        for (final targets in AtlasLooks.values)
          _Pages(
            pipelines: pipelines[targets.index],
            onePerTarget: onePerTarget,
            offsets: offsets,
            uniformSize:
                slot.sizeInBytes ??
                (throw StateError('The tile shaders have no uniform block.')),
            fieldOffsets: fieldOffsets,
            fieldUniformSize:
                fieldSlot.sizeInBytes ??
                (throw StateError('The field shader has no uniform block.')),
            lookCount: targets.count,
          ),
      ]),
    );
  }

  /// Whether this run has a Flutter GPU context. It creates the engine's, as
  /// [load] does.
  static bool get hasContext {
    try {
      return gpu.gpuContext.minimumUniformByteAlignment > 0;
    } on Object {
      return false;
    }
  }

  /// Loads the bundle at [assetKey]; a later call for the same bundle gives
  /// back what the first one loaded.
  static Future<GeometryBundle> load(String assetKey) async {
    if (_loaded[assetKey] case final bundle?) return bundle;
    final failure = await _loading.of(assetKey, () => _load(assetKey));
    if (failure != null) {
      Error.throwWithStackTrace(failure.error, failure.stackTrace);
    }
    return _loaded[assetKey]!;
  }

  static Future<AsyncError?> _load(String assetKey) async {
    try {
      final library = await gpu.ShaderLibrary.fromAsset(assetKey);
      gpu.Shader shader(String name) =>
          library?[name] ??
          (throw StateError(
            'LiquidGlass requires Flutter GPU. Run with Flutter 3.47 or newer '
            'and enable Flutter GPU for the target platform.',
          ));
      final backend = _GpuBackend.of(shader(AtlasShader.backend));
      _GpuBackend.current = backend;
      _loaded[assetKey] ??= GeometryBundle._compile(
        shader,
        oneTargetPerPass: backend.oneColorAttachmentPerPass,
      );
      unawaited(_PassOrder.learn());
      return null;
    } on Object catch (error, stackTrace) {
      return AsyncError(error, stackTrace);
    }
  }

  static final _loading = ZoneLoads<AsyncError?>();
  static final Map<String, GeometryBundle> _loaded = {};

  final List<_Pages> _pages;

  /// The class of the GPU the Flutter GPU context runs on, by its backend
  /// ([_GpuBackend]) and, on iOS, its ASTC HDR, which starts at the A13
  /// (Apple6).
  LiquidGlassDeviceClass get deviceClass {
    final context = gpu.gpuContext;
    if (_GpuBackend.current == _GpuBackend.openGLES) {
      return Platform.isAndroid
          ? LiquidGlassDeviceClass.gles
          : LiquidGlassDeviceClass.capable;
    }
    if (Platform.isIOS &&
        !context.supportsTextureCompression(
          gpu.TextureCompressionFamily.astcHdr,
        )) {
      return LiquidGlassDeviceClass.appleBeforeA13;
    }
    return LiquidGlassDeviceClass.capable;
  }
}

/// Byte offsets of the tile field pass's uniform members.
typedef _TileFieldUniformOffsets = ({
  int bufferToGrid,
  int gridShift,
  int fieldSize,
});

/// The float textures a renderer uploads its fields into, reused: a body
/// whose field changes every frame - a menu opening - reuses its textures
/// instead of creating one per frame. A field fills the top-left of its
/// texture; the field pass reads only that region. The samples are copied
/// in by a command recorded on the caller's command buffer, from bytes
/// staged in the caller's scratch, which holds them until the GPU has run
/// that copy. At most four textures survive; command buffers in flight retain
/// theirs.
///
/// A slot is copied into again as a page is drawn into again,
/// [FlutterGpuGeometryRenderer.reuseAfterFrames] after its last use: a pass of
/// the frame being built may still bind it.
final class _FieldTextures {
  static const int _maxTextures = 4;
  static const int _bucket = 16;

  final List<_FieldTexture> _textures = [];

  static int _capacity(int nodes) => (nodes + _bucket - 1) ~/ _bucket * _bucket;

  /// The texture already holding [field], marked as used in [frame], or
  /// null.
  gpu.Texture? held(LiquidGlassField field, int frame) {
    for (final entry in _textures) {
      if (identical(entry.samples, field.samples) &&
          entry.cols == field.columns &&
          entry.rows == field.rows) {
        entry.frame = frame;
        return entry.texture;
      }
    }
    return null;
  }

  /// A texture holding [field], its samples staged by [stage] and copied
  /// into it by a command recorded on [commands]; called when no texture
  /// [held] it.
  gpu.Texture upload(
    LiquidGlassField field,
    int frame,
    gpu.CommandBuffer commands,
    gpu.BufferView Function(ByteData bytes) stage,
  ) {
    _FieldTexture? slot;
    for (final entry in _textures) {
      if (entry.texture.width >= field.columns &&
          entry.texture.height >= field.rows &&
          frame - entry.frame >= FlutterGpuGeometryRenderer.reuseAfterFrames) {
        slot = entry;
        break;
      }
    }
    if (slot == null) {
      final width = _capacity(field.columns);
      final height = _capacity(field.rows);
      slot = _FieldTexture(
        _create(width, height),
      );
      if (_textures.length >= _maxTextures) {
        // The one used longest ago: a field held every frame keeps its own.
        _textures.remove(
          _textures.reduce((a, b) => a.frame <= b.frame ? a : b),
        );
      }
      _textures.add(slot);
    }
    _copy(field, commands, stage, slot.texture);
    slot
      ..samples = field.samples
      ..cols = field.columns
      ..rows = field.rows
      ..frame = frame;
    return slot.texture;
  }

  void release() => _textures.clear();

  static gpu.Texture _create(int width, int height) {
    assert(() {
      FlutterGpuGeometryRenderer.debugFieldTextures++;
      return true;
    }(), 'Count allocated field textures in debug builds.');
    return gpu.gpuContext.createTexture(
      gpu.StorageMode.devicePrivate,
      width,
      height,
      format: gpu.PixelFormat.r32g32b32a32Float,
      enableRenderTargetUsage: false,
    );
  }

  // Copies [field] into [texture], its node (0, 0) at ([x], [y]).
  static void _copy(
    LiquidGlassField field,
    gpu.CommandBuffer commands,
    gpu.BufferView Function(ByteData bytes) stage,
    gpu.Texture texture, {
    int x = 0,
    int y = 0,
  }) {
    assert(() {
      FlutterGpuGeometryRenderer.debugFieldCopies++;
      return true;
    }(), 'Count copied fields in debug builds.');
    final LiquidGlassField(:samples, :columns, :rows) = field;
    commands.copyBufferToTexture(
      stage(ByteData.sublistView(samples, 0, columns * rows * 4)),
      gpu.TextureRegion(texture, x: x, y: y, width: columns, height: rows),
    );
  }
}

final class _FieldTexture {
  _FieldTexture(this.texture);

  final gpu.Texture texture;
  Float32List? samples;
  int cols = 0;
  int rows = 0;
  int frame = 0;
}

/// The one texture that holds the fields of a renderer's paths side by side,
/// so that a draw which fuses any number of them binds one sampler.
///
/// Each field has a box of its own, a little larger than it, and stays in it
/// while the glass draws it: a path that moves copies nothing, one whose
/// outline changes copies its own field alone, into its own box or one no
/// pass of the frame reads ([FlutterGpuGeometryRenderer.reuseAfterFrames]).
/// Where no box is free or fits, a new texture takes every field drawn, with
/// a second box for each that had just changed.
final class _PathTexture {
  static const int _bucket = 16;

  gpu.Texture? _texture;
  final List<_PathBox> _boxes = [];

  /// The texture, once [hold] placed fields in it.
  gpu.Texture get texture => _texture!;

  /// Where node (0, 0) of [field] lies, which [hold] placed.
  (int, int) placeOf(LiquidGlassField field) {
    final box = _boxOf(field)!;
    return (box.x, box.y);
  }

  _PathBox? _boxOf(LiquidGlassField field) {
    for (final box in _boxes) {
      if (identical(box.field?.samples, field.samples)) return box;
    }
    return null;
  }

  /// Holds [fields] for a pass of [frame]. Those it does not hold yet are
  /// copied in by [copy], called once if there are any.
  void hold(
    Iterable<LiquidGlassField> fields,
    int frame,
    void Function(
      void Function(
        gpu.CommandBuffer commands,
        gpu.BufferView Function(ByteData bytes) stage,
      )
      record,
    )
    copy,
  ) {
    final missing = <LiquidGlassField>[];
    final drawn = <LiquidGlassField>[];
    for (final field in fields) {
      if (drawn.any((other) => identical(other.samples, field.samples))) {
        continue;
      }
      drawn.add(field);
      if (_boxOf(field) case final box?) {
        box.frame = frame;
      } else {
        missing.add(field);
      }
    }
    if (missing.isEmpty) return;
    var placed = missing;
    if (!missing.every((field) => _place(field, frame))) {
      _grow(drawn, changed: _texture == null ? const [] : missing);
      placed = drawn;
      for (final field in drawn) {
        final fits = _place(field, frame);
        assert(fits, 'A new texture has a box for every field drawn.');
      }
    }
    copy((commands, stage) {
      for (final field in placed) {
        final (x, y) = placeOf(field);
        _FieldTextures._copy(field, commands, stage, texture, x: x, y: y);
      }
    });
  }

  // Puts [field] in the smallest box free in [frame] that holds it.
  bool _place(LiquidGlassField field, int frame) {
    _PathBox? smallest;
    for (final box in _boxes) {
      if (box.width < field.columns ||
          box.height < field.rows ||
          (box.field != null &&
              frame - box.frame <
                  FlutterGpuGeometryRenderer.reuseAfterFrames)) {
        continue;
      }
      if (smallest == null ||
          box.width * box.height < smallest.width * smallest.height) {
        smallest = box;
      }
    }
    if (smallest == null) return false;
    smallest
      ..field = field
      ..frame = frame;
    return true;
  }

  // A new texture with a box for each of [drawn] and one more for each of
  // [changed], in rows of boxes, the tallest first.
  void _grow(
    List<LiquidGlassField> drawn, {
    required List<LiquidGlassField> changed,
  }) {
    int room(int nodes) => (nodes + _bucket - 1) ~/ _bucket * _bucket;
    final sizes = [
      for (final field in drawn.followedBy(changed))
        (room(field.columns), room(field.rows)),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    var area = 0;
    var width = 0;
    for (final (across, down) in sizes) {
      area += across * down;
      width = math.max(width, across);
    }
    width = math.max(width, room(math.sqrt(area).ceil()));
    _boxes.clear();
    var x = 0;
    var y = 0;
    var tall = 0;
    for (final (across, down) in sizes) {
      if (x + across > width) {
        x = 0;
        y += tall;
        tall = 0;
      }
      _boxes.add(_PathBox(x, y, across, down));
      x += across;
      tall = math.max(tall, down);
    }
    _texture = _FieldTextures._create(width, y + tall);
  }

  void release() {
    _texture = null;
    _boxes.clear();
  }
}

/// A part of a [_PathTexture] and the field it holds, if any, last read by a
/// pass of [frame].
final class _PathBox {
  _PathBox(this.x, this.y, this.width, this.height);

  final int x;
  final int y;
  final int width;
  final int height;
  LiquidGlassField? field;
  int frame = 0;
}
