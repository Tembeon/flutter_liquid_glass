import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

GlassBarItem _item(String name) => GlassBarItem(
  label: Text(name),
  onPressed: () {},
);

Widget _app(
  double width, {
  required bool toolbar,
  required TextDirection direction,
  List<String> leading = const [],
  List<String> trailing = const [],
}) => Directionality(
  textDirection: direction,
  child: GlassTestScope(
    child: Align(
      alignment: Alignment.topRight,
      child: SizedBox(
        width: width,
        child: GlassPageScaffold(
          navigationBar: toolbar
              ? null
              : GlassNavigationBar(
                  leading: [for (final name in leading) _item(name)],
                  trailing: [for (final name in trailing) _item(name)],
                ),
          toolbar: toolbar
              ? GlassToolbar(
                  items: [
                    for (final name in leading) _item(name),
                    const GlassBarSpacer.flexible(),
                    for (final name in trailing) _item(name),
                  ],
                )
              : null,
          child: const SizedBox.expand(),
        ),
      ),
    ),
  ),
);

Iterable<Rect> _glass(WidgetTester tester) => [
  for (final body in tester.probeGlassContainer().unions)
    if (body.isShown) body.rect,
];

void main() {
  for (final toolbar in [false, true]) {
    for (final direction in TextDirection.values) {
      testWidgets('an item that stays through a change of a '
          '${toolbar ? 'toolbar' : 'navigation bar'} that comes with a new '
          'width stands at its end of the bar at once, in its glass '
          '(${direction.name})', (tester) async {
        Future<void> change({
          required String stays,
          required List<String> leading,
          required List<String> trailing,
        }) async {
          Widget app(double width, {required bool changed}) => _app(
            width,
            toolbar: toolbar,
            direction: direction,
            leading: changed || stays == leading.firstOrNull ? leading : [],
            trailing: changed || stays == trailing.firstOrNull ? trailing : [],
          );
          for (final (from, to) in [(700.0, 460.0), (460.0, 700.0)]) {
            await tester.pumpWidget(const SizedBox());
            await tester.pumpWidget(app(from, changed: false));
            await tester.settleMotion();
            await tester.pumpWidget(app(to, changed: true));
            final at = tester.getCenter(find.text(stays));
            for (var frame = 0; frame < 30; frame++) {
              final content = tester.getCenter(find.text(stays));
              expect(
                content.dx,
                moreOrLessEquals(at.dx, epsilon: 0.5),
                reason: '$stays in frame $frame, $from to $to wide',
              );
              expect(
                _glass(tester).map((rect) => rect.center.dx),
                contains(moreOrLessEquals(content.dx, epsilon: 0.5)),
                reason: 'glass of $stays in frame $frame, $from to $to wide',
              );
              await tester.pump(const Duration(milliseconds: 16));
            }
            await tester.settleMotion();
            expect(
              tester.getCenter(find.text(stays)).dx,
              moreOrLessEquals(at.dx, epsilon: 0.5),
            );
          }
        }

        await change(stays: 'Edit', leading: ['Back'], trailing: ['Edit']);
        await change(stays: 'Back', leading: ['Back'], trailing: ['Edit']);
      });
    }
  }
}
