import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(ValueNotifier<double> opacity, FocusNode node, Widget beside) =>
      Directionality(
        textDirection: TextDirection.ltr,
        child: FocusScope(
          autofocus: true,
          child: Column(
            children: [
              beside,
              InputZones<String>(
                zones: [
                  InputZone(
                    id: 'a',
                    autofocus: true,
                    focusNode: node,
                    interactions: [PressInteraction()],
                  ),
                ],
                frameOf: (id) => InputZoneFrame(
                  const Rect.fromLTWH(0, 0, 40, 40),
                  opacity: opacity.value,
                ),
                frames: opacity,
                child: const SizedBox(width: 40, height: 40),
              ),
            ],
          ),
        ),
      );

  testWidgets('a zone that fades in takes the focus it asks for once it '
      'shows', (tester) async {
    final opacity = ValueNotifier<double>(0);
    final node = FocusNode();
    addTearDown(opacity.dispose);
    addTearDown(node.dispose);
    await tester.pumpWidget(host(opacity, node, const SizedBox()));
    await tester.pump();
    expect(node.hasFocus, isFalse);

    opacity.value = 0.5;
    await tester.pump();
    expect(node.hasFocus, isTrue);

    node.unfocus();
    opacity.value = 0;
    await tester.pump();
    opacity.value = 1;
    await tester.pump();
    expect(node.hasFocus, isFalse, reason: 'it asks once');
  });

  testWidgets('and leaves it to what took it meanwhile', (tester) async {
    final opacity = ValueNotifier<double>(0);
    final node = FocusNode();
    final other = FocusNode();
    addTearDown(opacity.dispose);
    addTearDown(node.dispose);
    addTearDown(other.dispose);
    await tester.pumpWidget(
      host(opacity, node, Focus(focusNode: other, child: const SizedBox())),
    );
    other.requestFocus();
    await tester.pump();

    opacity.value = 1;
    await tester.pump();
    expect(node.hasFocus, isFalse);
    expect(other.hasFocus, isTrue);
  });
}
