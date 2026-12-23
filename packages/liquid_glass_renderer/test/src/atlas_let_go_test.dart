// Run with `flutter test --enable-impeller --enable-flutter-gpu`: only
// Flutter GPU draws atlases.
//
// A page of atlases is drawn over only once no glass holds an atlas in it, so
// an atlas nothing draws from costs its whole page.
library;

import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer.dart';

import 'shared.dart';

int get _atlases => FlutterGpuGeometryRenderer.debugActiveAtlasCount;

Widget _glass(double top) => Positioned(
  left: 20,
  top: top,
  child: const LiquidGlassLayer(
    child: LiquidGlass(
      shape: LiquidRoundedSuperellipse(radius: 20),
      child: SizedBox(width: 160, height: 60),
    ),
  ),
);

Widget _page(List<Widget> children) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      Positioned.fill(child: underlayPage()),
      ...children,
    ],
  ),
);

void main() {
  testWidgets(
    'glass that leads no shared read lets go of the atlas it gathered',
    tags: 'composer',
    (tester) async {
      debugLiquidGlassReadsCopies = true;
      useView(tester, const Size(320, 420) * 3, pixelRatio: 3);
      await tester.pumpWidget(_page([_glass(40), _glass(110)]));
      await tester.pump();
      expect(_atlases, 1, reason: 'two glasses share a read and its atlas');

      await tester.pumpWidget(_page([_glass(40)]));
      await tester.pump();
      expect(_atlases, 0, reason: 'one shape alone draws without an atlas');
    },
    skip: !ui.ImageFilter.isShaderFilterSupported,
  );
}
