import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:liquid_glass_renderer/painting.dart';
import 'package:liquid_glass_renderer/src/rendering/backoff.dart';
import 'package:liquid_glass_renderer/src/rendering/engine_rest.dart';
import 'package:liquid_glass_renderer/src/rendering/final_shader_variant.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_frames.dart';
import 'package:liquid_glass_renderer/src/rendering/running_under_flutter_test.dart';
import 'package:liquid_glass_renderer/src/rendering/shader_programs.dart';
import 'package:liquid_glass_renderer/src/rendering/shaders.dart';
import 'package:liquid_glass_renderer/src/rendering/shading.dart';
import 'package:liquid_glass_renderer/src/rendering/warm_up.dart';

/// Whether every read takes a backdrop of its own, whatever `BackdropKey` it
/// has: on the web, whose engine drops the key. A frame's plan then decides
/// nothing, as no copy is read there either.
@internal
bool debugReadsApart = kIsWeb;

/// Whether full glass draws in this process: loading ([FullGlassPending]),
/// ready to draw ([FullGlassReady]), or not drawn ([FullGlassUnavailable]).
@internal
sealed class FullGlass {
  const FullGlass._();

  /// Whether the engine draws shader filters: Impeller does, Skia and the
  /// web do not.
  static final bool shaderFilters =
      !kIsWeb && ui.ImageFilter.isShaderFilterSupported;

  static final FullGlass _first = shaderFilters
      ? const FullGlassPending._()
      : const FullGlassUnavailable._(
          kIsWeb
              ? 'The web has no Impeller, which full glass draws with.'
              : 'Impeller is off, and full glass draws with it alone.',
        );

  static final ValueNotifier<FullGlass> _state = ValueNotifier(_first);

  /// The state of full glass in this process.
  static ValueListenable<FullGlass> get state => _state;

  static Future<FullGlass>? _loading;
  static bool _loadScheduled = false;

  static FullGlass? _found;

  static int _overrideGeneration = 0;

  static bool _overriddenSince(int generation) =>
      generation != _overrideGeneration;

  /// Loads the Flutter GPU geometry bundle where the engine draws shader
  /// filters, then settles [state].
  ///
  /// Glass loads each of its [programs] as it first draws with it, and the
  /// others follow at rest ([FullGlassReady.loadOthersAtRest]), once
  /// [precache] or full glass has asked for them and a frame has shown. On the
  /// web, where a program loads later than it is asked for, those of fake glass
  /// load here.
  static Future<FullGlass> load() {
    if (_loading case final loading? when identical(_loadingIn, Zone.current)) {
      return loading;
    }
    _loadingIn = Zone.current;
    return _loading = switch (_state.value) {
      FullGlassPending() => _load(),
      final settled => Future.value(settled),
    };
  }

  // The zone [_loading] is a future of. A widget test's stands still once the
  // test is over, and whoever waits in another for a load its glass started
  // waits for good: each zone waits for a future of its own.
  static Zone? _loadingIn;

  /// Starts [load] after the frame being drawn, unless it started: loading
  /// creates the engine's GPU context, which a first frame need not wait
  /// for.
  static void loadAfterFrame() {
    if (_loading != null || _loadScheduled) return;
    _loadScheduled = true;
    // After the frame: the layers it shows draw what stands in for full glass
    // until the load settles, which is no glass a frame late.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _loadScheduled = false;
      unawaited(load());
    });
  }

  /// Loads full glass ([load]), with [warmUp] draws each of its pipelines
  /// once offscreen, and says what it found.
  static Future<LiquidGlassSupport> precache({bool warmUp = false}) async {
    final glass = await load();
    if (glass is FullGlassReady) {
      if (warmUp) await (_warmUp ??= Zone.root.run(() => _warm(glass)));
      // On a weaker GPU the glass to come may well be flat: there the others
      // wait until full glass draws.
      if (glass._bundle.deviceClass == LiquidGlassDeviceClass.capable) {
        glass._loadOthers();
      }
    }
    return glass.support;
  }

  static Future<void>? _warmUp;

  static Future<void> _warm(FullGlassReady glass) => _guard(() async {
    await GlassShaderPrograms.precacheShaders(programs);
    final renderer = glass.geometryRenderer();
    try {
      await warmLiquidGlassPipelines(renderer);
    } finally {
      renderer.dispose();
    }
  });

  /// Runs the warm-up again where one already ran, so that a planning
  /// installed after `precacheLiquidGlass` finds what it adds to the warm-up
  /// warmed as well (`GlassPlanning.warmUp`).
  static void warmAgain() {
    final ran = _warmUp;
    if (ran == null) return;
    _warmUp = Zone.root.run(() async {
      await ran;
      final glass = await load();
      if (glass is FullGlassReady) await _warm(glass);
    });
  }

  /// The programs glass may draw with, each of which the warm-up draws: where
  /// the engine draws shader filters every final shader and what the reads of
  /// the installed planning draw with, and on any engine those the Flutter tool
  /// builds.
  static List<String> get programs => [
    if (shaderFilters) ...[
      ...FinalShaderVariant.assetKeys,
      for (final program in GlassFrames.planning.programs) program.key,
    ],
    for (final program in ShaderProgram.values)
      if (program.compiler == ShaderCompiler.flutterTool) program.key,
  ];

  // What glass of one shape draws with, as most glass is.
  static final FinalShaderVariant _commonest =
      FinalShaderVariant.all[FinalShaderVariant.indexOf(
        FinalShaderKind.single,
        FinalShaderModels.all,
        shape: true,
      )];

  static Future<FullGlass> _load() async {
    final generation = _overrideGeneration;
    // A run of `flutter test` without it asks for no full glass, and an error
    // reported there would fail the test.
    final noGpu =
        shaderFilters && runningUnderFlutterTest && !GeometryBundle.hasContext;
    // Where the engine does not load a program as it is asked for, no glass
    // can ask for its own as it draws: all of them load ahead of it.
    var loaded =
        shaderFilters && GlassShaderPrograms.load(_commonest.assetKey) != null;
    GeometryBundle? bundle;
    Object? failed;
    await Future.wait<void>([
      if (!loaded) GlassShaderPrograms.precacheShaders(programs),
      if (shaderFilters && !noGpu)
        _guard(() async {
          bundle = await GeometryBundle.load();
        }).then((error) => failed = error),
    ]);
    loaded = FinalShaderVariant.assetKeys.every(
      (key) => loaded || GlassShaderPrograms.cached(key) != null,
    );
    final FullGlass found;
    if (!shaderFilters) {
      found = _first;
    } else if (noGpu) {
      found = const FullGlassUnavailable._(
        'Flutter GPU is off: run the test with --enable-flutter-gpu.',
      );
    } else if (_found case final FullGlassReady ready) {
      // Another load, started in another zone, was done first.
      found = ready;
    } else if (bundle case final bundle? when loaded) {
      found = FullGlassReady._(bundle);
      if (kDebugMode) {
        if (noteOnGpu(bundle.deviceClass) case final note?) debugPrint(note);
      }
    } else {
      found = FullGlassUnavailable._(
        switch (failed) {
          final error? when _isFlutterGpuOff(error) =>
            'Flutter GPU is off. ${flutterGpuSwitch(defaultTargetPlatform)}',
          final error? => 'The Flutter GPU geometry did not load: $error',
          null =>
            'A full-glass program did not load; the error was reported through '
                'FlutterError.',
        },
      );
    }
    _found = found;
    if (!_overriddenSince(generation)) _state.value = found;
    return found;
  }

  /// What a debug build prints once full glass has loaded on a GPU of
  /// [deviceClass], which the default policy leaves out: glass is flat there
  /// with no error to say why. Null for a GPU that draws full glass well.
  @visibleForTesting
  static String? noteOnGpu(LiquidGlassDeviceClass deviceClass) {
    final gpu = switch (deviceClass) {
      LiquidGlassDeviceClass.capable => null,
      LiquidGlassDeviceClass.gles => 'OpenGL ES, with no usable Vulkan driver,',
      LiquidGlassDeviceClass.appleBeforeA13 =>
        'An Apple GPU before the A13, which the iOS Simulator passes for,',
    };
    return gpu == null
        ? null
        : 'liquid_glass_renderer: $gpu draws full glass slowly, so by default '
              'glass is flat here. To see full glass, put '
              'LiquidGlassTheme.merge(fallback: '
              'LiquidGlassFallback.whereUnavailable) above the app.';
  }

  // Full glass that drew and then failed, while it is out of use.
  static FullGlassReady? _failed;

  static final Backoff _backoff = Backoff(
    onRetry: () {
      final failed = _failed;
      if (failed == null) return;
      _failed = null;
      _loading = Future.value(failed);
      _state.value = _found = failed;
    },
  );

  /// Whether full glass draws again after it failed, and gives up the first
  /// time it fails once more.
  static bool get isOnTrial => _backoff.isOnTrial;

  /// Whether full glass is out of use after it failed, or on trial.
  static bool get failedLately => _backoff.failedLately;

  /// Has every layer draw what stands in for full glass from the next frame on,
  /// for [reason]: full glass loaded, but drawing it fails. After a while it is
  /// tried again ([Backoff]): what broke it, such as the GPU short of memory,
  /// may have passed.
  static void giveUp(String reason) {
    final glass = _found;
    if (glass is! FullGlassReady) return;
    _failed = glass;
    final found = _found = FullGlassUnavailable._(reason);
    _loading = Future.value(found);
    _backoff.fail();
    // After the frame: the layers rebuild, which a frame being drawn takes no
    // more of.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (identical(_found, found)) _state.value = found;
    });
  }

  /// Makes [state] say [support] for a test, as if loading full glass had
  /// found it. Only a load makes full glass ready, so an available [support]
  /// throws.
  static void debugOverride(LiquidGlassSupport? support) {
    if (_failed case final failed?) _found = failed;
    _failed = null;
    _backoff.reset();
    final forced = switch (support) {
      LiquidGlassAvailableSupport() => throw ArgumentError.value(
        support,
        'support',
        'Only a load makes full glass ready.',
      ),
      LiquidGlassPendingSupport() => const FullGlassPending._(),
      LiquidGlassUnavailableSupport(:final reason) => FullGlassUnavailable._(
        reason,
      ),
      null => _found,
    };
    _overrideGeneration++;
    _loading = forced == null || forced is FullGlassPending
        ? null
        : Future.value(forced);
    _state.value = forced ?? _first;
  }

  /// What this state says about the device.
  LiquidGlassSupport get support;
}

/// Full glass is loading: layers draw what stands in for it meanwhile.
@internal
final class FullGlassPending extends FullGlass {
  const FullGlassPending._() : super._();

  @override
  LiquidGlassSupport get support => const LiquidGlassSupport.pending();
}

/// Full glass draws: the geometry bundle loaded, and the engine loads the
/// final programs.
@internal
final class FullGlassReady extends FullGlass {
  FullGlassReady._(this._bundle)
    : support = LiquidGlassSupport.available(
        deviceClass: _bundle.deviceClass,
      ),
      super._();

  final GeometryBundle _bundle;

  @override
  final LiquidGlassSupport support;

  /// A new shading with the final shaders, which the caller disposes.
  GlassShading shading() {
    _loadOthers();
    return GlassShading();
  }

  /// A new geometry renderer, which the caller disposes.
  FlutterGpuGeometryRenderer geometryRenderer() =>
      FlutterGpuGeometryRenderer(_bundle);

  static bool _othersFollow = false;

  // Has the others follow the app's next frame, once the thread that draws is
  // through with it, which can take it seconds after an install. Under a test,
  // whose clock they would load by, none do.
  void _loadOthers() {
    if (_othersFollow || runningUnderFlutterTest) return;
    final SchedulerBinding scheduler;
    try {
      scheduler = SchedulerBinding.instance;
    } on Object {
      // Glass readied before the app has its binding: they follow the first
      // glass.
      return;
    }
    _othersFollow = true;
    Zone.root.run(() {
      late final TimingsCallback drawn;
      drawn = (_) {
        scheduler.removeTimingsCallback(drawn);
        unawaited(_guard(loadOthersAtRest));
      };
      scheduler.addTimingsCallback(drawn);
    });
  }

  /// Loads the [FullGlass.programs] and makes the pipelines of the geometry
  /// that nothing has drawn with yet, one at a time, each in a moment in which
  /// no frame is asked for.
  ///
  /// The engine compiles a program as it loads it, on the thread that draws or
  /// ahead of what that thread waits for: 4 to 16 ms each on a desktop that has
  /// compiled them before. A pipeline of the geometry it makes on the UI
  /// thread, where Metal compiles its shaders and Android unpacks megabytes of
  /// them. Loaded before the first frame, every one of them held it up; loaded
  /// as glass first draws with it, one holds up the frame a menu opens in.
  ///
  /// So what a menu opens with comes first: one program and the pipelines of
  /// shapes that fuse. On a page that never rests, as under a spinner, these
  /// load between two of its frames; the rest there loads as it is drawn with.
  @visibleForTesting
  Future<void> loadOthersAtRest() async {
    await _loadProgram(_fused.assetKey, patience: _patience);
    await _makePipelines(_bundle.fusedPipelines, patience: _patience);
    for (final program in FullGlass.programs) {
      await _loadProgram(program);
    }
    await _makePipelines(_bundle.pipelines);
  }

  // What glass whose shapes fuse in one look draws with.
  static final FinalShaderVariant _fused =
      FinalShaderVariant.all[FinalShaderVariant.indexOf(
        FinalShaderKind.single,
        FinalShaderModels.all,
      )];

  static Future<void> _loadProgram(String program, {Duration? patience}) async {
    if (GlassShaderPrograms.cached(program) != null) return;
    await engineRest(patience: patience);
    await GlassShaderPrograms.precacheShader(program);
  }

  static Future<void> _makePipelines(
    Iterable<Object> pipelines, {
    Duration? patience,
  }) async {
    final making = pipelines.iterator;
    do {
      await engineRest(patience: patience);
    } while (making.moveNext());
  }

  /// How long what fused glass draws with waits for a page to rest: with all
  /// of it a menu opens two seconds after the first frame at the latest, about
  /// as soon as anybody asks for one.
  static const Duration _patience = Duration(milliseconds: 500);
}

/// Full glass does not draw, for [reason]: layers draw what stands in for it.
@internal
final class FullGlassUnavailable extends FullGlass {
  const FullGlassUnavailable._(this.reason) : super._();

  /// Why full glass does not draw.
  final String reason;

  @override
  LiquidGlassSupport get support => LiquidGlassSupport.unavailable(reason);
}

// The engine throws a plain Exception where Flutter GPU is off, so its text is
// what tells it from a bundle that does not load.
bool _isFlutterGpuOff(Object error) =>
    '$error'.contains('Flutter GPU must be enabled');

/// How an app on [platform] turns Flutter GPU on, which Flutter leaves off.
@internal
String flutterGpuSwitch(TargetPlatform platform) {
  final how = switch (platform) {
    TargetPlatform.iOS || TargetPlatform.macOS =>
      'add <key>FLTEnableFlutterGPU</key><true/> to '
          '${platform == TargetPlatform.iOS ? 'ios' : 'macos'}'
          '/Runner/Info.plist',
    TargetPlatform.android || TargetPlatform.fuchsia =>
      'add <meta-data '
          'android:name="io.flutter.embedding.android.EnableFlutterGPU" '
          'android:value="true" /> to the <application> of '
          'android/app/src/main/AndroidManifest.xml',
    TargetPlatform.windows =>
      'call project.set_enable_flutter_gpu(true) in windows/runner/main.cpp',
    TargetPlatform.linux =>
      'call fl_dart_project_set_enable_flutter_gpu(project, TRUE) in '
          'linux/runner/my_application.cc',
  };
  return 'To turn it on, $how, then stop the app and build it again. '
      '"flutter run --enable-flutter-gpu" turns it on for one run.';
}

// Reports what [load] throws, and gives it back.
Future<Object?> _guard(Future<void> Function() load) async {
  try {
    await load();
    return null;
  } on Object catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'liquid_glass_renderer',
        context: ErrorDescription('while loading liquid glass shaders'),
        informationCollector: () => [
          if (_isFlutterGpuOff(error))
            ErrorHint(
              'No glass draws as full glass until Flutter GPU is on. '
              '${flutterGpuSwitch(defaultTargetPlatform)}',
            ),
        ],
      ),
    );
    return error;
  }
}
