// The gallery's tour (test/gallery_test.dart) on a device's own engine and
// GPU backend, where `flutter test` on the host runs flutter_tester's.
//
// On Linux the engine draws with Impeller's OpenGL ES backend, the one an
// Android device without a usable Vulkan driver falls back to. It draws
// into one color attachment a pass, gives a texture one filter for all its
// samplers and aborts the process on what it cannot encode, so glass that
// only Metal and Vulkan draw fails here. On Windows the engine draws with
// the same backend through ANGLE.
//
// xvfb-run flutter test integration_test/gallery_device_test.dart -d linux
//   --enable-impeller --enable-flutter-gpu
import 'dart:io' show Platform, ProcessInfo;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_gpu/gpu.dart' as gpu;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/gallery_test.dart' as gallery;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Every final shader variant and every atlas pass draws once, as an app
  // that warms up at startup has them drawn.
  testWidgets('glass warms up on this backend', (tester) async {
    final support = await tester.runAsync(
      () => precacheGlass(warmUp: true),
    );
    await tester.pump();
    // An adaptive surface draws flat glass where full glass did not load,
    // and the tour would pass on it all the same.
    expect(support, isA<LiquidGlassAvailableSupport>(), reason: '$support');
    // The tour is worth its time on Linux only on the backend it is there
    // for. Flutter GPU names none: rendering into a mip level is what
    // Impeller's OpenGL ES backend lacks. The engine's own log does not
    // reach the test's output, so neither does a pass it refuses without
    // aborting.
    if (Platform.isLinux) {
      expect(
        gpu.gpuContext.doesSupportFramebufferRenderMipmap,
        isFalse,
        reason: 'the Linux engine should draw with OpenGL ES',
      );
    }
  });

  // An engine that waits for a pass that never ends takes new buffers for each
  // frame from there on, and an app dies of it within minutes. Asking the
  // OpenGL ES backend of Impeller for the texture of an image leaves such a
  // pass, and the glass once asked so as it loaded: about 60 MB more after
  // these frames.
  testWidgets('frames take no new memory once the glass has loaded', (
    tester,
  ) async {
    const frames = 120;
    final place = ValueNotifier<double>(-1);
    addTearDown(place.dispose);
    Future<void> draw() async {
      for (var i = 0; i < frames; i++) {
        place.value = i.isEven ? 1 : -1;
        await tester.pump();
      }
    }

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: GlassScope(
          renderer: const LiquidGlassRenderer(),
          child: ColoredBox(
            color: const Color(0xFFFF6482),
            child: ValueListenableBuilder(
              valueListenable: place,
              builder: (_, value, child) =>
                  Align(alignment: Alignment(value, 0), child: child),
              child: const GlassSurface(child: SizedBox.square(dimension: 80)),
            ),
          ),
        ),
      ),
    );
    // What the first frames load stays.
    await draw();
    final before = ProcessInfo.currentRss;
    await draw();
    final grown = (ProcessInfo.currentRss - before) / (1 << 20);
    expect(grown, lessThan(frames / 4), reason: 'megabytes in $frames frames');
  });

  gallery.galleryTests(onDevice: true);
}
