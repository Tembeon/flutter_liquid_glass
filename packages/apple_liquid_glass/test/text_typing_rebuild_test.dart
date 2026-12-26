import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'motion/fixtures/work_meter.dart';

void main() {
  // What the field built itself, beside Flutter's editable text and what that
  // puts in the overlay.
  List<Element> ownBuilds(List<Element> built) => [
    for (final element in built)
      if (element.mounted &&
          element.widget is! EditableText &&
          element.findAncestorWidgetOfExactType<EditableText>() == null &&
          element.findAncestorWidgetOfExactType<GlassTestApp>() != null &&
          _inField(element))
        element,
  ];

  for (final (name, field) in [
    (
      'a text field',
      (TextEditingController text) =>
          GlassTextField(controller: text, placeholder: 'Name'),
    ),
    (
      'a text field with a clear button',
      (TextEditingController text) => GlassTextField(
        controller: text,
        placeholder: 'Name',
        clearButtonMode: GlassClearButtonMode.always,
      ),
    ),
    (
      'a search field',
      (TextEditingController text) =>
          GlassSearchField(controller: text, placeholder: 'Name'),
    ),
  ]) {
    testWidgets('$name builds nothing of its own at a key that leaves it with '
        'a text', (tester) async {
      final text = TextEditingController();
      addTearDown(text.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(child: SizedBox(width: 300, child: field(text))),
        ),
      );
      expect(find.text('Name'), findsOneWidget);
      await tester.showKeyboard(find.byType(EditableText));
      await tester.settleMotion();

      tester.testTextInput.enterText('a');
      await tester.pump();
      expect(find.text('Name'), findsNothing);
      await tester.settleMotion();

      final meter = await WorkMeter.watch(() async {
        for (final typed in ['ab', 'abc', 'abcd']) {
          tester.testTextInput.enterText(typed);
          await tester.pump();
        }
      });
      expect(text.text, 'abcd');
      expect(ownBuilds(meter.built), isEmpty);

      tester.testTextInput.enterText('');
      await tester.pump();
      expect(find.text('Name'), findsOneWidget);
      await tester.settleMotion();

      // Another text in its place shows what it holds.
      text.text = 'later';
      await tester.pump();
      expect(find.text('Name'), findsNothing);
    });
  }

  testWidgets('a field given another controller shows the placeholder by that '
      "one's text", (tester) async {
    final full = TextEditingController(text: 'full');
    final empty = TextEditingController();
    addTearDown(full.dispose);
    addTearDown(empty.dispose);
    Widget app(TextEditingController text) => GlassTestApp(
      home: Center(
        child: GlassTextField(controller: text, placeholder: 'Name'),
      ),
    );
    await tester.pumpWidget(app(full));
    expect(find.text('Name'), findsNothing);
    await tester.pumpWidget(app(empty));
    expect(find.text('Name'), findsOneWidget);
    full.text = '';
    empty.text = 'typed';
    await tester.pump();
    expect(find.text('Name'), findsNothing);
  });
}

bool _inField(Element element) {
  var found = false;
  element.visitAncestorElements((ancestor) {
    found =
        ancestor.widget is GlassTextField ||
        ancestor.widget is GlassSearchField;
    return !found;
  });
  return found;
}
