import 'dart:ui' show PointerDeviceKind;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Who asked for the focus while a menu is open keeps it as the menu closes.
void main() {
  final field = FocusNode(debugLabel: 'field');
  tearDownAll(field.dispose);
  late BuildContext page;
  late GlassMenuController menu;

  Future<void> pump(WidgetTester tester, {VoidCallback? onRow}) async {
    GlassTestWindows.iPhone.apply(tester);
    menu = GlassMenuController();
    await tester.pumpWidget(
      GlassTestApp(
        home: Builder(
          builder: (context) {
            page = context;
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GlassTextField(focusNode: field),
                  GlassMenuAnchor(
                    controller: menu,
                    menuChildren: [
                      GlassMenuItem(
                        title: 'Row',
                        keepsMenuOpen: true,
                        onPressed: onRow ?? () {},
                      ),
                    ],
                    child: const Text('Menu'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    menu.open();
    await tester.settleMotion();
    expect(field.hasFocus, isFalse);
  }

  testWidgets('a field that a row gives the focus before it closes the menu '
      'has it', (tester) async {
    await pump(
      tester,
      onRow: () {
        field.requestFocus();
        menu.close();
      },
    );
    await tester.tap(find.text('Row'));
    await tester.settleMotion();
    expect(menu.isOpen, isFalse);
    expect(field.hasFocus, isTrue);
  });

  testWidgets('an alert over a menu with the mouse on a row has the focus', (
    tester,
  ) async {
    await pump(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('Row')));
    await tester.pumpMotionFrames(2);
    showGlassAlert<Object>(context: page, title: const Text('Alert')).ignore();
    await tester.settleMotion();
    expect(menu.isOpen, isTrue);
    final focused = FocusManager.instance.primaryFocus!.context!;
    expect(ModalRoute.of(focused), isNot(ModalRoute.of(page)));
  });

  testWidgets('a page over a menu gives the focus to its own field with the '
      'keyboard in use', (tester) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await pump(tester);
    final own = FocusNode();
    addTearDown(own.dispose);
    Navigator.of(page)
        .push(
          GlassPageRoute<void>(
            builder: (_) => Column(
              children: [
                const SizedBox(height: 80),
                GlassButton(onPressed: () {}, child: const Text('Button')),
                GlassTextField(focusNode: own, autofocus: true),
              ],
            ),
          ),
        )
        .ignore();
    await tester.settleMotion();
    expect(menu.isOpen, isFalse);
    expect(own.hasFocus, isTrue);
  });

  testWidgets('the field of an alert that opens in one frame with a menu has '
      'the focus once the menu has gone', (tester) async {
    await pump(tester);
    menu.close();
    await tester.settleMotion();
    menu.open();
    showGlassAlert<Object>(
      context: page,
      title: const Text('Alert'),
      textFields: const [GlassAlertTextField(placeholder: 'Name')],
    ).ignore();
    await tester.settleMotion();
    menu.close();
    await tester.settleMotion();
    final focused = FocusManager.instance.primaryFocus!.context!;
    expect(ModalRoute.of(focused), isNot(ModalRoute.of(page)));
    expect(tester.testTextInput.isVisible, isTrue);
  });
}
