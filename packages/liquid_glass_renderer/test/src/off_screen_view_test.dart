// A widget drawn into an image in a view of its own, as packages that turn a
// widget into a picture do: its pipeline is flushed by hand, in no frame.
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';

import 'shared.dart';

const _size = Size(200, 160);

Widget _page() => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      for (var row = 0; row < 12; row++)
        Positioned(
          left: 0,
          right: 0,
          top: row * 15,
          height: 15,
          child: ColoredBox(
            color: row.isEven
                ? const Color(0xFF204080)
                : const Color(0xFFF0C040),
          ),
        ),
      glassButton(50, 50),
    ],
  ),
);

ui.Image _drawOffScreen(WidgetTester tester, Widget page) {
  final boundary = RenderRepaintBoundary();
  final view = RenderView(
    view: tester.view,
    child: boundary,
    configuration: ViewConfiguration(
      logicalConstraints: BoxConstraints.tight(_size),
    ),
  );
  final owner = PipelineOwner()..rootNode = view;
  view.prepareInitialFrame();
  final build = BuildOwner(focusManager: FocusManager());
  RenderObjectToWidgetElement<RenderBox> show(Widget? child) =>
      RenderObjectToWidgetAdapter<RenderBox>(
        container: boundary,
        child: child,
      ).attachToRenderTree(build);
  final root = show(page);
  build
    ..buildScope(root)
    ..finalizeTree();
  owner
    ..flushLayout()
    ..flushCompositingBits()
    ..flushPaint();
  final image = boundary.toImageSync();
  RenderObjectToWidgetAdapter<RenderBox>(
    container: boundary,
  ).attachToRenderTree(build, root);
  build
    ..buildScope(root)
    ..finalizeTree();
  owner.rootNode = null;
  view.dispose();
  owner.dispose();
  return image;
}

void main() {
  for (final copies in [true, false]) {
    testWidgets('holds the glass the screen shows, copies '
        '${copies ? 'on' : 'off'}', (tester) async {
      debugLiquidGlassReadsCopies = copies;
      useView(tester, _size);
      final image = _drawOffScreen(tester, _page());
      final drawn = await rgbaImageOf(tester, image);
      image.dispose();
      expect(glassFrames(), isEmpty);

      const boundary = Key('boundary');
      await tester.pumpWidget(RepaintBoundary(key: boundary, child: _page()));
      await tester.pump();
      final shown = await boundaryPixels(tester, find.byKey(boundary));
      expect(largestDifference(drawn.bytes, shown), 0);
    }, skip: skipProperGlassTests);
  }
}
