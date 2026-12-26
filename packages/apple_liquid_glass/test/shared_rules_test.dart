// The renderer's own names, which its package keeps to itself.
// ignore_for_file: invalid_use_of_internal_member

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/docs/gpu_platform.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_tuning.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/tab_bar.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_shape.dart'
    show PathShapeBody;
import 'package:liquid_glass_renderer/src/rendering/full_glass.dart'
    show flutterGpuSwitch;

// One rule written twice, where its two places cannot share the code: a change
// of one is a change of the other too.
void main() {
  test("the renderer's hint turns Flutter GPU on as the doctor does", () {
    String plain(String text) => text.replaceAll(RegExp(r'[\s;]'), '');
    for (final (platform, target) in [
      (GpuPlatform.ios, TargetPlatform.iOS),
      (GpuPlatform.macos, TargetPlatform.macOS),
      (GpuPlatform.android, TargetPlatform.android),
      (GpuPlatform.windows, TargetPlatform.windows),
      (GpuPlatform.linux, TargetPlatform.linux),
    ]) {
      final hint = plain(flutterGpuSwitch(target));
      expect(hint, contains(plain(platform.lines)));
      expect(hint, contains(plain(platform.file)));
    }
  });

  testWidgets('a surface of an outline measures it as finely as a path shape '
      'of its size', (tester) async {
    for (final size in const [Size(12, 30), Size(80, 44), Size(400, 500)]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: GlassScope(
            renderer: const LiquidGlassRenderer(),
            child: Center(
              child: GlassSurface(
                key: ValueKey(size),
                outline: const StadiumBorder(),
                child: SizedBox.fromSize(size: size),
              ),
            ),
          ),
        ),
      );
      final layer = tester.widget<LiquidGlassLayer>(
        find.byType(LiquidGlassLayer),
      );
      expect(layer.frame!.value.field!.step, PathShapeBody.stepIn(size));
    }
  });

  test("under Increase Contrast a tab's tint is systemBlue's own variant", () {
    expect(
      (
        TabBarLook.selected.highContrastColor,
        TabBarLook.selected.darkHighContrastColor,
      ),
      (
        GlassColors.systemBlue.highContrastColor,
        GlassColors.systemBlue.darkHighContrastColor,
      ),
    );
  });

  test("a sheet's release projects at UIScrollView's fast rate", () {
    expect(SheetTuning.release.lookahead, Projection.fast.lookahead);
  });
}
