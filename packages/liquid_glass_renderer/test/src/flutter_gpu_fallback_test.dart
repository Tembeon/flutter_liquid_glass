import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/full_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/consolidated_fake_glass_layer.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';
import 'package:material_ui/material_ui.dart';

const _expectFlutterGpuFallback = bool.fromEnvironment(
  'EXPECT_FLUTTER_GPU_FALLBACK',
);

// What the two modes without full glass name: `flutter test` draws with Skia
// where Impeller is off, and has no Flutter GPU where Impeller alone is on.
// `melos run test-without-impeller` runs both.
final _whyNoFullGlass = ui.ImageFilter.isShaderFilterSupported
    ? 'Flutter GPU is off: run the test with --enable-flutter-gpu.'
    : 'Impeller is off, and full glass draws with it alone.';

void main() {
  test('each platform has its own switch for Flutter GPU', () {
    String of(TargetPlatform platform) => flutterGpuSwitch(platform);
    for (final (platform, names) in [
      (TargetPlatform.iOS, ['FLTEnableFlutterGPU', 'ios/Runner/Info.plist']),
      (
        TargetPlatform.macOS,
        ['FLTEnableFlutterGPU', 'macos/Runner/Info.plist'],
      ),
      (
        TargetPlatform.android,
        [
          'io.flutter.embedding.android.EnableFlutterGPU',
          'AndroidManifest.xml',
        ],
      ),
      (
        TargetPlatform.windows,
        ['set_enable_flutter_gpu(true)', 'windows/runner/main.cpp'],
      ),
      (
        TargetPlatform.linux,
        [
          'fl_dart_project_set_enable_flutter_gpu',
          'linux/runner/my_application.cc',
        ],
      ),
    ]) {
      expect(of(platform), stringContainsInOrder(names), reason: '$platform');
      expect(of(platform), contains('--enable-flutter-gpu'));
    }
  });

  test(
    'the support says why there is no full glass, and reports no error, which '
    'would fail the test',
    skip: !_expectFlutterGpuFallback,
    () async {
      final reported = <FlutterErrorDetails>[];
      final report = FlutterError.onError;
      FlutterError.onError = reported.add;
      addTearDown(() => FlutterError.onError = report);

      // The test configuration loaded it already: load it again.
      debugOverrideLiquidGlassSupport(const LiquidGlassSupport.pending());
      final support = await precacheLiquidGlass();

      expect(
        support,
        isA<LiquidGlassUnavailableSupport>().having(
          (support) => support.reason,
          'reason',
          _whyNoFullGlass,
        ),
      );
      expect(reported, isEmpty);
    },
  );

  testWidgets(
    'draws fake glass and logs when full glass is unavailable',
    skip: !_expectFlutterGpuFallback,
    (tester) async {
      final messages = <String>[];
      final previousDebugPrint = debugPrint;
      debugPrint = (message, {wrapWidth}) {
        if (message != null) messages.add(message);
      };

      try {
        await tester.pumpWidget(
          const MaterialApp(
            home: RawGlassLayer(
              child: RawGlass(
                shape: LiquidRoundedRectangle(radius: 24),
                child: SizedBox.square(dimension: 160),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ConsolidatedFakeGlassLayer), findsOneWidget);
        expect(
          messages,
          contains(
            contains('LiquidGlassLayer draws fake glass'),
          ),
        );
        expect(tester.takeException(), isNull);
      } finally {
        debugPrint = previousDebugPrint;
      }
    },
  );

  testWidgets('loading full glass without Flutter GPU fails no test', (
    tester,
  ) async {
    debugOverrideLiquidGlassSupport(const LiquidGlassSupport.pending());
    final support = await tester.runAsync(precacheLiquidGlass);
    expect(tester.takeException(), isNull);
    expect(support, isA<LiquidGlassUnavailableSupport>());
  }, skip: !_expectFlutterGpuFallback);
}
