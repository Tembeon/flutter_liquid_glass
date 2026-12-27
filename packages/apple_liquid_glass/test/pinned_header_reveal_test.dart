import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _section(GlassListLayout layout, {required bool header}) =>
    GlassSliverListSection(
      layout: layout,
      header: header ? const Text('Section') : null,
      itemCount: 30,
      itemBuilder: (_, row) =>
          GlassListRow(title: Text('Row $row'), onPressed: () {}),
    );

void main() {
  for (final layout in GlassListLayout.values) {
    for (final header in [false, true]) {
      testWidgets('a row the keys reach shows whole at the end of a '
          '${layout.name} list ${header ? 'with' : 'without'} a header', (
        tester,
      ) async {
        GlassTestWindows.iPhone.apply(tester);
        await tester.pumpWidget(
          GlassTestApp(
            home: GlassPageScaffold(
              navigationBar: const GlassNavigationBar(title: Text('Library')),
              child: Builder(
                builder: (context) => CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: MediaQuery.paddingOf(context)
                          .copyWith(bottom: 0),
                    ),
                    _section(layout, header: header),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.settleMotion();
        final end =
            GlassTestWindows.iPhone.size.height -
            GlassTestWindows.iPhone.padding.bottom;
        final focus = FocusManager.instance;
        Focus.of(tester.element(find.text('Row 0'))).requestFocus();
        await tester.settleMotion();

        var atEnd = 0;
        for (var row = 1; row < 25; row++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.settleMotion();

          final shown = focus.primaryFocus!.rect;
          expect(shown.bottom, lessThanOrEqualTo(end + 0.01), reason: '$row');
          if (shown.bottom > end - 1) atEnd++;
        }
        expect(atEnd, greaterThan(5));
      });
    }
  }
}
