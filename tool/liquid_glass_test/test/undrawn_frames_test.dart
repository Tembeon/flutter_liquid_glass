import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_test/undrawn_frames.dart';

void main() {
  leaveFramesUndrawn();

  testWidgets('a frame left undrawn is built, and a picture of it has its '
      'pixels', (tester) async {
    for (final color in const [Color(0xFF102030), Color(0xFFA0B0C0)]) {
      await tester.pumpWidget(
        RepaintBoundary(
          child: ColoredBox(color: color, child: const SizedBox.expand()),
        ),
      );
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byType(RepaintBoundary).first,
      );
      late final ByteData pixels;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 0.1);
        pixels = (await image.toByteData())!;
        image.dispose();
      });
      expect(pixels.getUint32(0), color.toARGB32() << 8 & 0xFFFFFFFF | 0xFF);
    }
  });
}
