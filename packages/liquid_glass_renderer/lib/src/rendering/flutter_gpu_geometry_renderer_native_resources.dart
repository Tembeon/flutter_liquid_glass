part of 'flutter_gpu_geometry_renderer_native.dart';

/// The pipelines of an atlas pass that writes one set of targets, with their
/// uniform slots: one for shapes, one for shapes with paths among them, one for
/// a field.
///
/// Each is made as it is first drawn with: the engine registers a pipeline's
/// shaders as it makes it, which on Metal compiles their source while the UI
/// thread waits. The slots compile nothing.
final class _TilePipelines {
  _TilePipelines(this._shaders, this._looks, {this._only});

  final _AtlasShaders _shaders;
  final AtlasLooks _looks;
  final AtlasTarget? _only;

  late final gpu.Shader _shapes = _shader(AtlasBody.shapes);
  late final gpu.Shader _paths = _shader(AtlasBody.paths);
  late final gpu.Shader _field = _shader(AtlasBody.field);

  late final gpu.RenderPipeline shapes = _pipeline(_shapes);
  late final gpu.UniformSlot shapesUniforms = _shapes.getUniformSlot(
    'GeometryUniforms',
  );

  late final gpu.RenderPipeline paths = _pipeline(_paths);
  late final gpu.UniformSlot pathsUniforms = _paths.getUniformSlot(
    'GeometryUniforms',
  );
  late final gpu.UniformSlot pathsTexture = _paths.getUniformSlot(
    'uPathFields',
  );

  late final gpu.RenderPipeline field = _pipeline(_field);
  late final gpu.UniformSlot fieldUniforms = _field.getUniformSlot(
    'TileFieldUniforms',
  );
  late final gpu.UniformSlot fieldTexture = _field.getUniformSlot('uField');

  /// Null without looks, where a field pass reads no shapes.
  late final gpu.UniformSlot? fieldShapes = _looks == AtlasLooks.none
      ? null
      : _field.getUniformSlot('GeometryUniforms');

  gpu.Shader _shader(AtlasBody body) =>
      _shaders.of(AtlasShader(body, _looks, only: _only));

  gpu.RenderPipeline _pipeline(gpu.Shader fragment) {
    assert(() {
      FlutterGpuGeometryRenderer.debugPipelineCount++;
      return true;
    }(), 'Count the pipelines made in debug builds.');
    return gpu.gpuContext.createRenderPipeline(
      _shaders.shared(AtlasShader.vertex),
      fragment,
      vertexLayout: _tileVertexLayout,
    );
  }
}

/// Byte offsets of GeometryUniforms' members (geometry_uniforms.glsl).
typedef _GeometryUniformOffsets = ({
  int shapeData,
  int rseData,
  int shapeBounds,
  int shapeLens,
  int shapeCuts,
  int shapeCutCorners,
  int lookTints,
  int lookResponses,
});

/// The geometry's shaders ([AtlasBundle]), loaded once ([load]): the
/// pipelines and the pages every renderer on them
/// ([FlutterGpuGeometryRenderer.new]) places its atlases in.
@internal
final class GeometryBundle {
  GeometryBundle._(this._pages, this._passes);

  factory GeometryBundle._of(
    _AtlasShaders shaders, {
    required bool oneTargetPerPass,
  }) {
    final plain = _TilePipelines(shaders, AtlasLooks.none);
    final onePerTarget = [
      if (oneTargetPerPass)
        for (final target in AtlasTarget.values)
          _TilePipelines(shaders, AtlasLooks.all, only: target),
    ];
    final passes = {
      for (final looks in AtlasLooks.values)
        looks: switch (looks) {
          AtlasLooks.none => [plain],
          _ when oneTargetPerPass => onePerTarget.sublist(0, 1 + looks.count),
          _ => [_TilePipelines(shaders, looks)],
        },
    };

    final fieldSlot = plain.fieldUniforms;
    int tileField(String name) =>
        fieldSlot.getMemberOffsetInBytes(name) ??
        (throw StateError('The field shader has no uniform member $name.'));

    final fieldOffsets = (
      bufferToGrid: tileField('uBufferToGrid'),
      gridShift: tileField('uGridShift'),
      fieldSize: tileField('uFieldSize'),
    );
    final slot = plain.shapesUniforms;
    int member(String name) =>
        slot.getMemberOffsetInBytes(name) ??
        (throw StateError('The tile shaders have no uniform member $name.'));

    final offsets = (
      shapeData: member('uShapeData'),
      rseData: member('uRseData'),
      shapeBounds: member('uShapeBounds'),
      shapeLens: member('uShapeLens'),
      shapeCuts: member('uShapeCuts'),
      shapeCutCorners: member('uShapeCutCorners'),
      lookTints: member('uLookTints'),
      lookResponses: member('uLookResponses'),
    );
    return GeometryBundle._(
      List.unmodifiable([
        for (final MapEntry(key: looks, value: passes) in passes.entries)
          _Pages(
            passes: passes,
            offsets: offsets,
            uniformSize:
                slot.sizeInBytes ??
                (throw StateError('The tile shaders have no uniform block.')),
            fieldOffsets: fieldOffsets,
            fieldUniformSize:
                fieldSlot.sizeInBytes ??
                (throw StateError('The field shader has no uniform block.')),
            lookCount: looks.count,
          ),
      ]),
      {for (final passes in passes.values) ...passes},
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

  /// Loads the shaders of the passes without looks; those of the others load
  /// as an atlas first has looks. A later call gives back what the first one
  /// loaded.
  static Future<GeometryBundle> load() async {
    if (_loaded case final bundle?) return bundle;
    final shaders = _AtlasShaders();
    final backend = _GpuBackend.of(shaders.shared(AtlasShader.backend));
    _GpuBackend.current = backend;
    final bundle = _loaded = GeometryBundle._of(
      shaders,
      oneTargetPerPass: backend.oneColorAttachmentPerPass,
    );
    unawaited(_PassOrder.learn());
    return bundle;
  }

  static GeometryBundle? _loaded;

  static List<_Pages> get _loadedPages => _loaded?._pages ?? const [];

  final List<_Pages> _pages;

  // Those without looks first.
  final Set<_TilePipelines> _passes;

  /// The [pipelines] of shapes that fuse in one look, as a menu does with the
  /// button it opens out of: the shapes and the field of a fusion.
  Iterable<Object> get fusedPipelines sync* {
    final plain = _passes.first;
    yield plain.shapes;
    yield plain.field;
  }

  /// Its pipelines, each made as it is reached if no atlas was drawn with it
  /// yet.
  Iterable<Object> get pipelines sync* {
    for (final passes in _passes) {
      yield passes.shapes;
      yield passes.paths;
      yield passes.field;
    }
  }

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

/// The shaders of the bundles, each bundle loaded as the first of its shaders
/// is asked for: the engine reads it whole, megabytes, on the UI thread.
final class _AtlasShaders {
  final Map<AtlasBundle, gpu.ShaderLibrary> _libraries = {};

  gpu.ShaderLibrary _load(AtlasBundle bundle) {
    final library = completedNow(() => gpu.ShaderLibrary.fromAsset(bundle.key));
    return library is gpu.ShaderLibrary
        ? library
        : throw StateError('${bundle.key} did not load.');
  }

  /// The one of [name] that every backend's passes share.
  gpu.Shader shared(String name) => _named(name, AtlasBundle.plain);

  gpu.Shader of(AtlasShader shader) => _named(shader.name, shader.bundle);

  gpu.Shader _named(String name, AtlasBundle bundle) =>
      (_libraries[bundle] ??= _load(bundle))[name] ??
      (throw StateError(
        'LiquidGlass requires Flutter GPU. Run with Flutter 3.47 or newer '
        'and enable Flutter GPU for the target platform.',
      ));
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
    _copy(field.texels, commands, stage, slot.texture);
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

  // Copies [texels] into [texture], the first at ([x], [y]).
  static void _copy(
    ShapeTexels texels,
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
    final (:samples, :columns, :rows) = texels;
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

/// The one texture that holds the shapes a renderer's draws read from one
/// (`ShapeSet.texelsAt`) side by side, so that a draw which fuses any number of
/// them binds one sampler.
///
/// Each shape has a box of its own, a little larger than it, and stays in it
/// while the glass draws it: a shape that moves copies nothing, one whose
/// outline changes copies its own texels alone, into its own box or one no
/// pass of the frame reads ([FlutterGpuGeometryRenderer.reuseAfterFrames]).
/// Where no box is free or fits, a new texture takes every shape drawn, with
/// a second box for each that had just changed.
final class _PathTexture {
  static const int _bucket = 16;

  gpu.Texture? _texture;
  final List<_PathBox> _boxes = [];

  /// The texture, once [hold] placed shapes in it.
  gpu.Texture get texture => _texture!;

  /// Where the first of [texels] lies, which [hold] placed.
  (int, int) placeOf(ShapeTexels texels) {
    final box = _boxOf(texels)!;
    return (box.x, box.y);
  }

  _PathBox? _boxOf(ShapeTexels texels) {
    for (final box in _boxes) {
      if (identical(box.texels?.samples, texels.samples)) return box;
    }
    return null;
  }

  /// Holds [shapes] for a pass of [frame]. Those it does not hold yet are
  /// copied in by [copy], called once if there are any.
  void hold(
    Iterable<ShapeTexels> shapes,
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
    final missing = <ShapeTexels>[];
    final drawn = <ShapeTexels>[];
    for (final texels in shapes) {
      if (drawn.any((other) => identical(other.samples, texels.samples))) {
        continue;
      }
      drawn.add(texels);
      if (_boxOf(texels) case final box?) {
        box.frame = frame;
      } else {
        missing.add(texels);
      }
    }
    if (missing.isEmpty) return;
    var placed = missing;
    if (!missing.every((texels) => _place(texels, frame))) {
      _grow(drawn, changed: _texture == null ? const [] : missing);
      placed = drawn;
      for (final texels in drawn) {
        final fits = _place(texels, frame);
        assert(fits, 'A new texture has a box for every shape drawn.');
      }
    }
    copy((commands, stage) {
      for (final texels in placed) {
        final (x, y) = placeOf(texels);
        _FieldTextures._copy(texels, commands, stage, texture, x: x, y: y);
      }
    });
  }

  // Puts [texels] in the smallest box free in [frame] that holds them.
  bool _place(ShapeTexels texels, int frame) {
    _PathBox? smallest;
    for (final box in _boxes) {
      if (box.width < texels.columns ||
          box.height < texels.rows ||
          (box.texels != null &&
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
      ..texels = texels
      ..frame = frame;
    return true;
  }

  // A new texture with a box for each of [drawn] and one more for each of
  // [changed], in rows of boxes, the tallest first.
  void _grow(
    List<ShapeTexels> drawn, {
    required List<ShapeTexels> changed,
  }) {
    int room(int texels) => (texels + _bucket - 1) ~/ _bucket * _bucket;
    final sizes = [
      for (final (samples: _, :columns, :rows) in drawn.followedBy(changed))
        (room(columns), room(rows)),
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

/// A part of a [_PathTexture] and the texels it holds, if any, last read by a
/// pass of [frame].
final class _PathBox {
  _PathBox(this.x, this.y, this.width, this.height);

  final int x;
  final int y;
  final int width;
  final int height;
  ShapeTexels? texels;
  int frame = 0;
}
