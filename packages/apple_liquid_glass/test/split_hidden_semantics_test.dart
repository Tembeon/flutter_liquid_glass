import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _page(String title) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(title: Text(title)),
  child: Text('body of $title'),
);

void main() {
  for (final (name, pages) in [
    ('its secondary column', null),
    (
      'its pages',
      [GlassPage<void>(key: const ValueKey('page'), child: _page('Detail'))],
    ),
  ]) {
    testWidgets('a split view out of sight moves $name between its columns '
        'and its stack, and a screen reader reads it once it shows again', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final hidden = ValueNotifier(false);
      addTearDown(hidden.dispose);
      const wide = GlassTestWindows.iPadFull;
      const narrow = GlassTestWindows.iPhone;
      for (final (from, to) in [(wide, narrow), (narrow, wide)]) {
        from.apply(tester);
        hidden.value = false;
        await tester.pumpWidget(
          GlassTestApp(
            key: ValueKey(from),
            // As a tab scaffold keeps the tabs it does not show.
            home: ValueListenableBuilder(
              valueListenable: hidden,
              builder: (context, hidden, child) =>
                  Offstage(offstage: hidden, child: child),
              child: GlassSplitView(
                primary: _page('List'),
                secondary: _page('Detail'),
                secondaryPages: pages,
                onDidRemoveSecondaryPage: pages == null ? null : (_) {},
              ),
            ),
          ),
        );
        await tester.settleMotion();
        hidden.value = true;
        await tester.settleMotion();
        to.apply(tester);
        await tester.settleMotion();
        expect(tester.takeException(), isNull, reason: '$from to $to');
        hidden.value = false;
        await tester.settleMotion();
        expect(find.semantics.byLabel('body of Detail'), findsOne);
      }
      handle.dispose();
    });
  }
}
