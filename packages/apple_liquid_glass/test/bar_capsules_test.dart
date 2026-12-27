import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bar_items.dart';

// The widths iOS draws the two words at, in 17 point medium.
const _edit = 30.33;
const _select = 49.33;

GlassBarItem _text(double width, {VoidCallback? onPressed}) => GlassBarItem(
  label: SizedBox(width: width, height: 20),
  semanticLabel: 'Text',
  onPressed: onPressed ?? () {},
);

Future<List<Rect>> _capsules(
  WidgetTester tester,
  List<GlassBarEntry> items, {
  required bool toolbar,
}) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: GlassTestWindows.iPhone.size,
        devicePixelRatio: GlassTestWindows.iPhone.devicePixelRatio,
        padding: GlassTestWindows.iPhone.padding,
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: GlassTestScope(
          child: GlassPageScaffold(
            navigationBar: toolbar ? null : GlassNavigationBar(trailing: items),
            toolbar: toolbar ? GlassToolbar(items: items) : null,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    ),
  );
  await tester.settleMotion();
  return [
    for (final body in tester.probeGlassContainer().unions)
      if (body.isShown) body.rect,
  ]..sort((a, b) => a.left.compareTo(b.left));
}

void main() {
  for (final toolbar in [false, true]) {
    final name = toolbar ? 'toolbar' : 'navigation bar';
    final height = toolbar ? 48.0 : 44.0;

    void expectRow(List<Rect> capsules, List<double> widths) {
      expect(capsules, hasLength(widths.length), reason: '$capsules');
      for (final (i, width) in widths.indexed) {
        expect(capsules[i].width, moreOrLessEquals(width, epsilon: 0.01));
        expect(capsules[i].height, height);
        if (i == 0) continue;
        expect(
          capsules[i].left - capsules[i - 1].right,
          moreOrLessEquals(12, epsilon: 0.01),
        );
      }
    }

    // iOS 27.2 simulator (bars and navigation API passports).
    testWidgets('a text item of a $name stands in a capsule of its own, 12 '
        'points from its neighbours', (tester) async {
      expectRow(
        await _capsules(
          tester,
          [_text(_edit), _text(_select)],
          toolbar: toolbar,
        ),
        [62.33, 81.33],
      );
      expectRow(
        await _capsules(
          tester,
          [_text(_edit), barIcon('add')],
          toolbar: toolbar,
        ),
        [62.33, height],
      );
    });

    testWidgets('a text item of a $name splits the icons around it', (
      tester,
    ) async {
      final pair = await _capsules(
        tester,
        [barIcon('a'), barIcon('b')],
        toolbar: toolbar,
      );
      expect(pair, hasLength(1));
      expectRow(
        await _capsules(
          tester,
          [barIcon('a'), barIcon('b'), _text(_edit), barIcon('c')],
          toolbar: toolbar,
        ),
        [pair.single.width, 62.33, height],
      );
    });
  }

  testWidgets('six text items of a navigation bar keep four capsules, the '
      'overflow button a circle after them', (tester) async {
    final capsules = await _capsules(
      tester,
      [for (var i = 0; i < 6; i++) _text(_edit)],
      toolbar: false,
    );
    expect(
      [for (final rect in capsules) rect.width],
      [
        for (var i = 0; i < 4; i++) moreOrLessEquals(62.33, epsilon: 0.01),
        44.0,
      ],
    );
    expect(capsules.last.right, moreOrLessEquals(386, epsilon: 0.01));
    expect(find.bySemanticsLabel('More'), findsOneWidget);
  });

  for (final direction in TextDirection.values) {
    testWidgets('under Reduce Motion the capsule of two buttons that goes into '
        'one of a single button stays in the bar and fades there '
        '(${direction.name})', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final items = ValueNotifier<List<GlassBarEntry>>([
        barIcon('a'),
        barIcon('b'),
        const GlassBarSpacer(),
        barIcon('c'),
      ]);
      addTearDown(items.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          textDirection: direction,
          traits: const GlassTraitsOverrideData(reduceMotion: true),
          home: ValueListenableBuilder(
            valueListenable: items,
            builder: (context, items, _) => GlassPageScaffold(
              navigationBar: GlassNavigationBar(trailing: items),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final probe = GlassContinuityProbe(tester)..sample(cut: true);
      items.value = [barIcon('b')];
      await probe.pump(60);
      expect(probe.takeJumps(), isEmpty);
    });
  }
}
