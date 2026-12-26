import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:liquid_glass_renderer/painting.dart';
import 'package:liquid_glass_renderer/src/rendering/final_shader_variant.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer.dart';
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

  /// Loads the fake glass programs everywhere and, where the engine draws
  /// shader filters, every full-glass program and the Flutter GPU geometry
  /// bundle, then settles [state].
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
    // After the frame: the layers it shows draw fake glass until the load
    // settles, which is no glass a frame late.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _loadScheduled = false;
      unawaited(load());
    });
  }

  /// Loads full glass ([load]), with [warmUp] draws each of its pipelines
  /// once offscreen, and says what it found.
  static Future<LiquidGlassSupport> precache({bool warmUp = false}) async {
    final glass = await load();
    if (warmUp && glass is FullGlassReady) {
      await (_warmUp ??= Zone.root.run(() => _warm(glass)));
    }
    return glass.support;
  }

  static Future<void>? _warmUp;

  static Future<void> _warm(FullGlassReady glass) => _guard(() async {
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

  /// The programs [load] loads, each of which the warm-up draws: those the
  /// Flutter tool builds, drawn on any engine, and where the engine draws
  /// shader filters the hook's too, every final shader among them.
  static final List<String> programs = [
    for (final program in ShaderProgram.values)
      if (shaderFilters || program.compiler == ShaderCompiler.flutterTool)
        program.key,
    if (shaderFilters) ...FinalShaderVariant.assetKeys,
  ];

  static Future<FullGlass> _load() async {
    final generation = _overrideGeneration;
    final finals = FinalShaderVariant.assetKeys;
    // A run of `flutter test` without it asks for no full glass, and an error
    // reported there would fail the test.
    final noGpu =
        shaderFilters && runningUnderFlutterTest && !GeometryBundle.hasContext;
    GeometryBundle? bundle;
    Object? failed;
    await Future.wait<void>([
      GlassShaderPrograms.precacheShaders(programs),
      if (shaderFilters && !noGpu)
        _guard(() async {
          bundle = await GeometryBundle.load(
            geometryBundleKey,
          );
        }).then((error) => failed = error),
    ]);
    final loaded = finals.map(GlassShaderPrograms.cached).nonNulls.toList();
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
    } else if (bundle case final bundle? when loaded.length == finals.length) {
      found = FullGlassReady._(loaded, bundle);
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

  /// Has every layer draw fake glass from the next frame on, for [reason]:
  /// full glass loaded, but drawing it fails. Holds for the life of the
  /// process.
  static void giveUp(String reason) {
    final found = _found = FullGlassUnavailable._(reason);
    _loading = Future.value(found);
    // After the frame: the layers rebuild, which a frame being drawn takes no
    // more of.
    SchedulerBinding.instance.addPostFrameCallback((_) => _state.value = found);
  }

  /// Makes [state] say [support] for a test, as if loading full glass had
  /// found it. Only a load makes full glass ready, so an available [support]
  /// throws.
  static void debugOverride(LiquidGlassSupport? support) {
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

/// Full glass is loading: layers draw fake glass meanwhile.
@internal
final class FullGlassPending extends FullGlass {
  const FullGlassPending._() : super._();

  @override
  LiquidGlassSupport get support => const LiquidGlassSupport.pending();
}

/// Full glass draws: every final program and the geometry bundle loaded.
@internal
final class FullGlassReady extends FullGlass {
  FullGlassReady._(List<ui.FragmentProgram> programs, this._bundle)
    : support = LiquidGlassSupport.available(
        deviceClass: _bundle.deviceClass,
      ),
      _programs = FinalPrograms(programs),
      super._();

  final FinalPrograms _programs;

  final GeometryBundle _bundle;

  @override
  final LiquidGlassSupport support;

  /// A new shading with the final shaders, which the caller disposes.
  GlassShading shading() => GlassShading(_programs);

  /// A new geometry renderer, which the caller disposes.
  FlutterGpuGeometryRenderer geometryRenderer() =>
      FlutterGpuGeometryRenderer(_bundle);
}

/// Full glass does not draw, for [reason]: layers draw fake glass.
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
              'Glass draws as fake glass until Flutter GPU is on. '
              '${flutterGpuSwitch(defaultTargetPlatform)}',
            ),
        ],
      ),
    );
    return error;
  }
}
