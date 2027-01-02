import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shared.dart';

/// `testWidgets`, or what runs a part of a workload's tests in its place.
typedef DeclareWidgetTest = void Function(
  String description,
  WidgetTesterCallback callback, {
  bool? skip,
});

/// Captures the submitted scene, without a second layer-tree traversal.
class SubmittedSceneBinding extends AutomatedTestWidgetsFlutterBinding
    with SubmittedSceneCapture {
  /// The binding of this process: test files that share one share it.
  factory SubmittedSceneBinding() => _instance ??= SubmittedSceneBinding._();

  SubmittedSceneBinding._();

  static SubmittedSceneBinding? _instance;

  // The tasks a frame posts run before the next frame, as in an app: the
  // Flutter GPU passes it submitted are among them ([afterTasks]).
  @override
  Future<void> pump([
    Duration? duration,
    EnginePhase newPhase = EnginePhase.sendSemanticsUpdate,
  ]) async {
    final captures = captureNextScene;
    await _pumpWithTasks(duration, newPhase);
    // A scene whose images lack their glass is drawn again at once, in an app
    // too, and the scene a test asks for is the whole one.
    if (captures && !captureNextScene && frameLacksGlass) {
      final lacking = await runAsync(() => captured!);
      lacking!.dispose();
      armCapture();
      await _pumpWithTasks(null, newPhase);
    }
  }

  Future<void> _pumpWithTasks(Duration? duration, EnginePhase newPhase) async {
    await super.pump(duration, newPhase);
    await runAsync(() => afterTasks(() {}));
    // What loaded in that real time, as the first test of a process still
    // does, goes on in the test's own zone, which flutter_test expects empty
    // after a pump.
    await delayed(Duration.zero);
  }
}

/// Shared submitted-scene capture for host and device integration tests.
mixin SubmittedSceneCapture on TestWidgetsFlutterBinding {
  /// Whether this is `flutter_tester`'s binding rather than a device's.
  bool get isFlutterTester => this is! LiveTestWidgetsFlutterBinding;

  static const _defaultWidth = 1080;
  static const _defaultHeight = 2100;

  bool captureNextScene = false;
  Future<ui.Image>? captured;
  int captureWidth = _defaultWidth;
  int captureHeight = _defaultHeight;

  /// Captures scenes of this size in each of the tests declared beside it,
  /// as a `setUp` does. A size set while they are declared would hold for
  /// the first alone, or for the tests of another file in the same process.
  void captureEachAt(num width, num height) => setUp(() {
    captureWidth = width.round();
    captureHeight = height.round();
  });

  @override
  void postTest() {
    super.postTest();
    captureNextScene = false;
    captured = null;
    captureWidth = _defaultWidth;
    captureHeight = _defaultHeight;
  }

  /// The backdrop ids the backdrop filters of the last scene built pushed,
  /// in order: equal ids share one backdrop, null reads one of its own.
  final backdropIds = <int?>[];

  /// Asks for the next scene built; the test's own pump builds it, and
  /// [capturedImage] or [capturedPixels] reads it.
  void armCapture() {
    captured = null;
    captureNextScene = true;
  }

  /// The scene [armCapture] asked for, which the caller disposes; fails
  /// unless a pump since built it.
  Future<ui.Image> capturedImage(WidgetTester tester) async {
    expect(
      captureNextScene,
      isFalse,
      reason: 'a pump since armCapture builds the scene it asked for',
    );
    final image = (await tester.runAsync(() => captured!))!;
    captured = null;
    return image;
  }

  /// The pixels of the scene [armCapture] asked for.
  Future<RgbaImage> capturedPixels(WidgetTester tester) async {
    final image = await capturedImage(tester);
    try {
      return await rgbaImageOf(tester, image);
    } finally {
      image.dispose();
    }
  }

  /// The pixels of the next frame, which this schedules and pumps.
  Future<RgbaImage> nextFramePixels(WidgetTester tester) async {
    armCapture();
    scheduleFrame();
    await tester.pump();
    return await capturedPixels(tester);
  }

  /// The bytes of [nextFramePixels].
  Future<Uint8List> nextFrameBytes(WidgetTester tester) async =>
      (await nextFramePixels(tester)).bytes;

  /// Lays the view out at [physicalSize] and [devicePixelRatio] and
  /// captures scenes of that size, both as they were again after the test.
  void captureView(
    WidgetTester tester,
    Size physicalSize, {
    required double devicePixelRatio,
  }) {
    final size = (captureWidth, captureHeight);
    captureWidth = physicalSize.width.round();
    captureHeight = physicalSize.height.round();
    tester.view
      ..physicalSize = physicalSize
      ..devicePixelRatio = devicePixelRatio;
    addTearDown(() {
      tester.view.reset();
      captureNextScene = false;
      captured = null;
      captureWidth = size.$1;
      captureHeight = size.$2;
    });
  }

  /// The bytes of the scene [pump] builds.
  Future<Uint8List> bytesOf(
    WidgetTester tester,
    Future<void> Function() pump,
  ) async {
    armCapture();
    await pump();
    return (await capturedPixels(tester)).bytes;
  }

  @override
  ui.SceneBuilder createSceneBuilder() {
    backdropIds.clear();
    return _CaptureBuilder(super.createSceneBuilder(), this);
  }
}

/// Returns [image] once two reads of it give the same pixels.
///
/// On a Pixel 6a (Impeller on Vulkan) a read right after `Scene.toImage`
/// sometimes returns what the image's texture held before the scene was
/// drawn into it, the previous capture; read a moment later, it holds the
/// scene.
Future<ui.Image> _drawn(ui.Image image) async {
  ByteData? last;
  for (var read = 0; read < 10; read++) {
    final bytes = (await image.toByteData())!;
    if (last != null && _samePixels(last, bytes)) break;
    last = bytes;
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  return image;
}

bool _samePixels(ByteData a, ByteData b) {
  if (a.lengthInBytes != b.lengthInBytes) return false;
  final x = a.buffer.asUint8List(a.offsetInBytes, a.lengthInBytes);
  final y = b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes);
  for (var i = 0; i < x.length; i++) {
    if (x[i] != y[i]) return false;
  }
  return true;
}

class _CaptureBuilder extends Fake implements ui.SceneBuilder {
  _CaptureBuilder(this.delegate, this.binding);
  final ui.SceneBuilder delegate;
  final SubmittedSceneCapture binding;

  // The one layer at the top of the scene, the view's root.
  ui.EngineLayer? _root;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #build) {
      final scene = delegate.build();
      if (binding.captureNextScene) {
        binding.captureNextScene = false;
        // The frame this scene is of is drawn in a task of its own, once
        // this one ended, and so is its image.
        final shown = sceneAgain(_root!);
        final image = afterTasks(
          () => shown.toImage(binding.captureWidth, binding.captureHeight),
        ).whenComplete(shown.dispose);
        binding.captured = binding.isFlutterTester ? image : image.then(_drawn);
      }
      return scene;
    }
    if (invocation.memberName == #pushBackdropFilter) {
      binding.backdropIds.add(invocation.namedArguments[#backdropId] as int?);
    }
    final method = switch (invocation.memberName) {
      #pushTransform => delegate.pushTransform,
      #pushOffset => delegate.pushOffset,
      #pushClipRect => delegate.pushClipRect,
      #pushClipRRect => delegate.pushClipRRect,
      #pushClipRSuperellipse => delegate.pushClipRSuperellipse,
      #pushClipPath => delegate.pushClipPath,
      #pushOpacity => delegate.pushOpacity,
      #pushColorFilter => delegate.pushColorFilter,
      #pushImageFilter => delegate.pushImageFilter,
      #pushBackdropFilter => delegate.pushBackdropFilter,
      #pushShaderMask => delegate.pushShaderMask,
      #pop => delegate.pop,
      #addRetained => delegate.addRetained,
      #addPicture => delegate.addPicture,
      #addTexture => delegate.addTexture,
      #addPerformanceOverlay => delegate.addPerformanceOverlay,
      #addPlatformView => delegate.addPlatformView,
      _ => throw UnsupportedError('${invocation.memberName}'),
    };
    final result = Function.apply(
      method,
      invocation.positionalArguments,
      invocation.namedArguments,
    );
    if (invocation.memberName == #addRetained) {
      _root ??= invocation.positionalArguments.single as ui.EngineLayer;
    } else if (result is ui.EngineLayer) {
      _root ??= result;
    }
    return result;
  }
}
