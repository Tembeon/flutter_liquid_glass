// Run with `flutter test --enable-impeller --enable-flutter-gpu`.
//
// One layer of glass reads one rect around all of its shapes. Where they lie
// far apart, as the pins of a map do, its shader is cut to them, as that of
// several layers on one read is.
@Tags(['composer'])
library;

import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/glass_composer.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/plan/plan_result.dart';

import 'shared.dart';
import 'submitted_scene_binding.dart';

const _view = Size(900, 900);

// Rows of ink under glass; [shift] draws them anew elsewhere.
class const _Rows(final double shift) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xFFE8E4DA), BlendMode.src);
    for (var i = 0; i < 40; i++) {
      canvas.drawRect(
        Rect.fromLTWH(0, i * 16 + shift, size.width, 6),
        Paint()..color = Color(0xFF000000 | i * 0x2F6B3D),
      );
    }
  }

  @override
  bool shouldRepaint(_Rows oldDelegate) => shift != oldDelegate.shift;
}

Widget _scene(List<Offset> pins, {required double shift, double? blend}) {
  final shapes = Stack(
    children: [
      for (final at in pins)
        Positioned.fromRect(
          rect: Rect.fromCircle(center: at, radius: 22),
          child: const LiquidGlass(
            shape: LiquidOval(),
            child: SizedBox.expand(),
          ),
        ),
    ],
  );
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(child: CustomPaint(painter: _Rows(shift))),
        LiquidGlassLayer(
          child: blend == null
              ? shapes
              : LiquidGlassBlendGroup(blend: blend, child: shapes),
        ),
      ],
    ),
  );
}

const _corners = [Offset(40, 40), Offset(260, 60), Offset(70, 250)];

void main() {
  final binding = SubmittedSceneBinding();
  late GlassRead read;
  setUp(() {
    debugLiquidGlassReadsCopies = true;
    GlassComposer.debugOnPlan = (_, plan) => read = plan.reads.single;
  });
  tearDown(() {
    GlassComposer.debugOnPlan = null;
    debugGlassPolicy = const PlanPolicy();
  });

  var shift = 0.0;
  Future<Uint8List> shown(
    WidgetTester tester,
    List<Offset> pins, {
    required bool cut,
    double? blend,
  }) async {
    final bytes = await binding.bytesOf(
      tester,
      () => tester.pumpWidget(_scene(pins, shift: shift += 1, blend: blend)),
    );
    expect(read.source, isA<SceneRead>());
    expect(read.clipsToGlass, cut);
    return bytes;
  }

  for (final (name, blend) in [('shapes', null), ('a blend group', 24.0)]) {
    testWidgets('a layer of $name far apart is cut to them and shows what it '
        'shows whole', (tester) async {
      binding.captureView(tester, _view, devicePixelRatio: 3);
      final frames = [
        _corners,
        // A fourth comes in, and moves inside what the others span.
        const [..._corners, Offset(150, 140)],
        const [..._corners, Offset(180, 160)],
        // Two that fuse, and one apart.
        const [Offset(40, 40), Offset(90, 52), Offset(260, 250)],
      ];
      Future<List<Uint8List>> run({required bool cut}) async {
        debugGlassPolicy = cut
            ? const PlanPolicy()
            : const PlanPolicy(clipDeadRatio: double.infinity);
        await tester.pumpWidget(const SizedBox());
        shift = 0;
        return [
          for (final pins in frames)
            await shown(tester, pins, blend: blend, cut: cut),
        ];
      }

      final cut = await run(cut: true);
      final whole = await run(cut: false);
      for (final (i, pins) in frames.indexed) {
        expect(largestDifference(cut[i], whole[i]), 0, reason: '$pins');
      }
    }, skip: skipProperGlassTests);
  }

  testWidgets('shapes side by side draw as one', (tester) async {
    binding.captureView(tester, _view, devicePixelRatio: 3);
    await shown(tester, const [Offset(40, 40), Offset(88, 40)], cut: false);
  }, skip: skipProperGlassTests);
}
