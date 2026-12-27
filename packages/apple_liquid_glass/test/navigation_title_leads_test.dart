import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bar_items.dart';

void main() {
  Future<Rect> titleIn(
    WidgetTester tester,
    GlassTestWindow window, {
    TextDirection direction = TextDirection.ltr,
    List<GlassBarEntry> leading = const [],
    Widget? subtitle,
  }) async {
    window.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        textDirection: direction,
        home: GlassPageScaffold(
          key: UniqueKey(),
          navigationBar: GlassNavigationBar(
            title: const Text('Page'),
            subtitle: subtitle,
            leading: leading,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.settleMotion();
    return tester.getRect(find.text('Page'));
  }

  testWidgets("a title stands at the leading end of the row of iPhone Duo's "
      'cover, after the button there', (tester) async {
    const cover = GlassTestWindows.duoCoverClassic;
    expect((await titleIn(tester, cover)).left, 20);
    expect(
      (await titleIn(tester, cover, leading: [barIcon('edit')])).left,
      80,
      reason: 'fold passport, "Vertical bar knobs"',
    );
    expect(
      (await titleIn(tester, cover, subtitle: const Text('Edited today'))).left,
      20,
    );
    expect(tester.getRect(find.text('Edited today')).left, 20);
  });

  testWidgets('a title centers on the row of the inner display and of an '
      'iPhone', (tester) async {
    for (final window in [
      GlassTestWindows.duoInnerClassic,
      GlassTestWindows.iPhone,
    ]) {
      expect(
        (await titleIn(tester, window)).center.dx,
        moreOrLessEquals(window.size.width / 2, epsilon: 0.5),
        reason: '$window',
      );
    }
  });
}
