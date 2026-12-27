// A placeholder that is wider than its field keeps its first words and stands
// where they start, whichever way it and the app read.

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
        await pump(240);
        await tester.settleMotion();
        final field = tester.getRect(find.byType(GlassSearchField));
        final line = tester.renderObject<RenderParagraph>(find.text(hint));
        expect(line.didExceedMaxLines, isTrue);
        List<TextBox> boxesOf(int at) => line.getBoxesForSelection(
          TextSelection(baseOffset: at, extentOffset: at + 1),
        );
        expect(boxesOf(hint.length - 1), isEmpty, reason: 'its end is cut');
        final first = MatrixUtils.transformRect(
          line.getTransformTo(null),
          boxesOf(0).single.toRect(),
        );
        final (left, right) = app == TextDirection.ltr
            ? (40.67, 13.33)
            : (13.33, 40.67);
        expect(
          language == 'Hebrew'
              ? field.right - first.right
              : first.left - field.left,
          moreOrLessEquals(language == 'Hebrew' ? right : left, epsilon: 0.01),
        );

        await pump(700);
        await tester.settleMotion();
        final wide = tester.getRect(find.byType(GlassSearchField));
        final whole = tester.getRect(find.text(hint));
        final (from, to) = app == TextDirection.ltr
            ? (whole.left - wide.left, wide.right - whole.right)
            : (wide.right - whole.right, whole.left - wide.left);
        expect(from, lessThan(to), reason: 'it starts where the app does');
      });
    }
  }
}
