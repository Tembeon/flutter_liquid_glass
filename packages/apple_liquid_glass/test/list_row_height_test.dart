import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _symbol = Key('symbol');
const _control = Key('control');

// The edges of what shows of a row's piece of the card.
Rect _card(WidgetTester tester, int row) {
  final clip = tester.renderObject<RenderClipRSuperellipse>(
    find
        .ancestor(
          of: find.byType(GlassListRow).at(row),
          matching: find.byType(ClipRSuperellipse),
        )
        .first,
  );
  return MatrixUtils.transformRect(
    clip.getTransformTo(null),
    Offset.zero & clip.size,
  );
}

class const _App({
  required final Widget Function(BuildContext context, StateSetter set) builder,
  final TextDirection direction = TextDirection.ltr,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassTestApp(
    home: Directionality(
      textDirection: direction,
      child: StatefulBuilder(
        builder: (context, setState) =>
            ListView(children: [builder(context, setState)]),
      ),
    ),
  );
}

void main() {
  for (final direction in TextDirection.values) {
    for (final (name, title, subtitle, detail, scale) in [
      ('whose detail goes under it', 'Stop 0', 'far from 0', '0 km', 1.35),
      (
        'whose title wraps',
        'xxxxxxxxxxxxxxxxxxx yyyyyyyyyyyyyyyyyyy',
        null,
        null,
        1.0,
      ),
      (
        'whose subtitle wraps',
        'Title',
        'xxxxxxxxxxxxxxxxxxx yyyyyyyyyyyyyyyyyyy zz',
        null,
        1.0,
      ),
    ]) {
      testWidgets('a row $name goes into editing and out of it with its words '
          'where they stand and all else in its middle (${direction.name})', (
        tester,
      ) async {
        GlassTestWindows.iPhone.apply(tester);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        var editing = false;
        late StateSetter set;
        await tester.pumpWidget(
          _App(
            direction: direction,
            builder: (context, setState) {
              set = setState;
              return GlassListEditing<int>(
                editing: editing,
                child: GlassListSection(
                  ids: const [0, 1],
                  onReorderItem: (_, _) {},
                  children: [
                    GlassListRow(
                      id: 0,
                      title: Text(title),
                      subtitle: subtitle == null ? null : Text(subtitle),
                      detail: detail == null ? null : Text(detail),
                      leading: const SizedBox.square(
                        key: _symbol,
                        dimension: 20,
                      ),
                      accessories: [
                        GlassListAccessory.delete(onPressed: () {}),
                        const GlassListAccessory.reorder(),
                        const GlassListAccessory.custom(
                          SizedBox.square(key: _control, dimension: 20),
                          displayed: GlassListAccessoryDisplay.always,
                        ),
                      ],
                    ),
                    const GlassListRow(id: 1, title: Text('Below')),
                  ],
                ),
              );
            },
          ),
        );
        final words = tester.getTopLeft(find.text(title)).dy;
        double middle(Key key) => tester.getCenter(find.byKey(key)).dy;
        for (final on in [true, false]) {
          final from = _card(tester, 0).height;
          var last = middle(_symbol);
          withSpring(Spring.smooth, () => set(() => editing = on));
          for (var frame = 0; frame < 60; frame++) {
            await tester.pump(glassPumpStep);
            final reason = 'frame $frame, editing $on';
            expect(
              tester.getTopLeft(find.text(title)).dy,
              moreOrLessEquals(words, epsilon: 0.01),
              reason: reason,
            );
            final card = _card(tester, 0);
            expect(
              card.bottom,
              moreOrLessEquals(_card(tester, 1).top, epsilon: 0.01),
              reason: reason,
            );
            for (final key in [_symbol, _control]) {
              expect(
                middle(key),
                moreOrLessEquals(card.center.dy, epsilon: 0.01),
                reason: '$key, $reason',
              );
            }
            expect((middle(_symbol) - last).abs(), lessThan(3), reason: reason);
            last = middle(_symbol);
          }
          expect((_card(tester, 0).height - from).abs(), greaterThan(10));
        }
      });
    }
  }

  testWidgets(
    'a row that gets a subtitle grows from its top, its title goes to '
    'its new place and its symbol stays in its middle',
    (tester) async {
      var more = false;
      late StateSetter set;
      await tester.pumpWidget(
        _App(
          builder: (context, setState) {
            set = setState;
            return GlassListSection(
              ids: const [0, 1],
              children: [
                GlassListRow(
                  leading: const SizedBox.square(key: _symbol, dimension: 20),
                  title: const Text('Title'),
                  subtitle: more ? const Text('One\nTwo\nThree') : null,
                  detail: const Text('Detail'),
                ),
                const GlassListRow(title: Text('Below')),
              ],
            );
          },
        ),
      );
      double middle(Finder of) => tester.getCenter(of).dy;
      final title = find.text('Title');
      for (final on in [true, false]) {
        final top = _card(tester, 0).top;
        final from = tester.getTopLeft(title).dy;
        withSpring(Spring.smooth, () => set(() => more = on));
        await tester.pump();
        expect(
          tester.getTopLeft(title).dy,
          moreOrLessEquals(from, epsilon: 0.01),
        );
        var last = from;
        for (var frame = 0; frame < 60; frame++) {
          final card = _card(tester, 0);
          expect(card.top, moreOrLessEquals(top, epsilon: 0.01));
          expect(
            card.bottom,
            moreOrLessEquals(_card(tester, 1).top, epsilon: 0.01),
          );
          for (final each in [find.byKey(_symbol), find.text('Detail')]) {
            expect(
              middle(each),
              moreOrLessEquals(card.center.dy, epsilon: 0.01),
            );
          }
          final now = tester.getTopLeft(title).dy;
          expect((now - last).abs(), lessThan(1), reason: 'frame $frame');
          last = now;
          await tester.pump(glassPumpStep);
        }
      }
    },
  );

  testWidgets("an app's own row unfolds from its top, shows no more than its "
      'place, and folds from where it is', (tester) async {
    var open = false;
    late StateSetter turn;
    await tester.pumpWidget(
      _App(
        builder: (context, setState) => GlassListSection(
          ids: const [0, 1],
          children: [
            StatefulBuilder(
              builder: (context, setState) {
                turn = setState;
                return Column(
                  children: [
                    const GlassListRow(title: Text('Head')),
                    if (open) const SizedBox(height: 200),
                  ],
                );
              },
            ),
            const GlassListRow(title: Text('Below')),
          ],
        ),
      ),
    );
    final head = tester.getRect(find.text('Head'));
    void unfolds() {
      expect(tester.getRect(find.text('Head')), rectMoreOrLessEquals(head));
      expect(
        _card(tester, 0).bottom,
        moreOrLessEquals(_card(tester, 1).top, epsilon: 0.01),
      );
    }

    final folded = _card(tester, 0).height;
    withSpring(Spring.smooth, () => turn(() => open = true));
    for (var frame = 0; frame < 6; frame++) {
      await tester.pump(glassPumpStep);
      unfolds();
    }
    final height = _card(tester, 0).height;
    expect(height, inExclusiveRange(folded + 10, folded + 190));
    withSpring(Spring.smooth, () => turn(() => open = false));
    await tester.pump();
    expect(_card(tester, 0).height, moreOrLessEquals(height, epsilon: 0.01));
    var last = height;
    for (var frame = 0; frame < 60; frame++) {
      await tester.pump(glassPumpStep);
      unfolds();
      expect((_card(tester, 0).height - last).abs(), lessThan(25));
      last = _card(tester, 0).height;
    }
    expect(last, folded);

    withSpring(Spring.smooth, () => turn(() => open = true));
    await tester.settleMotion();
    withSpring(Spring.smooth, () => turn(() => open = false));
    for (var frame = 0; frame < 30; frame++) {
      await tester.pump(glassPumpStep);
      unfolds();
    }
  });
}
