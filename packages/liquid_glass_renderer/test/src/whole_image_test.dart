import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shared.dart';

const _view = Size(300, 200);
const _boundary = ValueKey('boundary');

// An opaque page that ends on a backdrop filter in another's.
Widget _page(int shift) => Directionality(
  textDirection: TextDirection.ltr,
  child: RepaintBoundary(
    key: _boundary,
    child: ColoredBox(
      color: Color.fromARGB(255, 255, 255, 255 - shift),
      child: Stack(
        children: [
          Positioned(
            left: 20.0 + shift,
            top: 50,
            right: 100,
            bottom: 50,
            child: _frost(
              Padding(
                padding: const EdgeInsets.fromLTRB(30, 10, 30, 30),
                child: _frost(null),
              ),
            ),
          ),
        ],
      ),
    ),
  ),
);

Widget _frost(Widget? child) => ClipRect(
  child: BackdropFilter(
    filter: ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4),
    child: child ?? const SizedBox.expand(),
  ),
);

void main() {
  // The engine loses parts of such images at random, three of four on Linux.
  const images = 20;

  void expectWhole(RgbaImage image, {required int at}) {
    var lost = 0;
    for (var alpha = 3; alpha < image.bytes.length; alpha += 4) {
      if (image.bytes[alpha] != 255) lost++;
    }
    expect(lost, 0, reason: 'pixels of image $at the page does not fill');
  }

  testWidgets('an image of a boundary holds all of a page that ends on a '
      'filter in a filter', (tester) async {
    useView(tester, _view);
    for (var i = 0; i < images; i++) {
      await tester.pumpWidget(_page(i));
      expectWhole(await boundaryImage(tester, find.byKey(_boundary)), at: i);
    }
  });

  testWidgets('so does an image of the view', (tester) async {
    useView(tester, _view);
    for (var i = 0; i < images; i++) {
      expectWhole(await pumpViewImage(tester, _page(i)), at: i);
    }
  });

  testWidgets('so does the last scene a view showed', (tester) async {
    final view = CapturingView(
      tester,
      physicalSize: _view,
      devicePixelRatio: 1,
    );
    for (var i = 0; i < images; i++) {
      await tester.pumpWidget(
        View(view: view, child: _page(i)),
        wrapWithView: false,
      );
      expectWhole(
        RgbaImage(await view.bytes(tester), width: 300, height: 200),
        at: i,
      );
    }
  });
}
