import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _menu(String item, Widget child) => GlassContextMenu(
  menuChildren: [GlassMenuItem(title: item)],
  child: child,
);

Future<void> _show(WidgetTester tester, Widget inside) async {
  await tester.pumpWidget(
    GlassTestApp(
      home: Center(
        child: _menu(
          'Of the card',
          ColoredBox(
            color: const Color(0xFFDDDDDD),
            child: SizedBox(
              width: 300,
              height: 200,
              child: Align(alignment: Alignment.topLeft, child: inside),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _click(WidgetTester tester, Offset at) async {
  await tester.tapAt(
    at,
    buttons: kSecondaryButton,
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump(kDoubleTapTimeout);
  await tester.settleMotion();
}

void _expectMenus({bool card = false, bool row = false}) {
  expect(find.text('Of the card'), card ? findsOne : findsNothing);
  expect(find.text('Of the row'), row ? findsOne : findsNothing);
}

void main() {
  final platforms = TargetPlatformVariant(TargetPlatform.values.toSet());
  const row = SizedBox(width: 100, height: 60);

  testWidgets('a secondary click on a context menu inside another opens the '
      'inner one alone', (tester) async {
    await _show(tester, _menu('Of the row', row));
    await _click(tester, tester.getCenter(find.byWidget(row)));
    _expectMenus(row: true);
  }, variant: platforms);

  testWidgets('a secondary click beside the inner menu opens the outer one', (
    tester,
  ) async {
    await _show(tester, _menu('Of the row', row));
    await _click(
      tester,
      tester.getBottomRight(find.byWidget(row)) + const Offset(40, 40),
    );
    _expectMenus(card: true);
  }, variant: platforms);

  testWidgets('a finger held on a context menu inside another opens the '
      'inner one alone', (tester) async {
    await _show(tester, _menu('Of the row', row));
    final finger = await tester.startGesture(
      tester.getCenter(find.byWidget(row)),
    );
    await tester.pump(const Duration(seconds: 1));
    await finger.up();
    await tester.settleMotion();
    _expectMenus(row: true);
  }, variant: platforms);
}
