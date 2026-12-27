// A placeholder that is wider than its field keeps its first words, whichever
// way it and the app read.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final app in TextDirection.values) {
    for (final (language, hint) in [
      ('English', 'Songs, artists and albums'),
      ('Hebrew', 'שירים, אמנים ואלבומים'),
    ]) {
      testWidgets('$language in an app read ${app.name}', (tester) async {
        final search = GlassSearchController();
        addTearDown(search.dispose);
        Future<void> pump(double width) => tester.pumpWidget(
          GlassTestApp(
            textDirection: app,
            home: Center(
              child: SizedBox(
                width: width,
                child: GlassSearchField(controller: search, placeholder: hint),
              ),
            ),
          ),
        );
        Rect letter(int at) {
          final line = tester.renderObject<RenderParagraph>(find.text(hint));
          final box = line
              .getBoxesForSelection(
                TextSelection(baseOffset: at, extentOffset: at + 1),
              )
              .single;
          return MatrixUtils.transformRect(
            line.getTransformTo(null),
            box.toRect(),
          );
        }

        await pump(240);
        await tester.settleMotion();
        final field = tester.getRect(find.byType(GlassSearchField));
        final hebrew = language == 'Hebrew';
        final glyphs = (left: field.left + 32, right: field.right - 32);
        final first = letter(0);
        final last = letter(hint.length - 1);
        expect(first.left, greaterThan(field.left));
        expect(first.right, lessThan(field.right));
        expect(
          hebrew ? last.left < glyphs.left : last.right > glyphs.right,
          isTrue,
          reason: 'its end is past the end of the field',
        );

        await pump(700);
        await tester.settleMotion();
        final wide = tester.getRect(find.byType(GlassSearchField));
        final line = tester.getRect(find.text(hint));
        final (from, to) = app == TextDirection.ltr
            ? (line.left - wide.left, wide.right - line.right)
            : (wide.right - line.right, line.left - wide.left);
        expect(from, lessThan(to), reason: 'it starts where the app does');
      });
    }
  }
}
