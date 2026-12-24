import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => WidgetsApp(
  color: const Color(0xFF000000),
  restorationScopeId: 'app',
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, page) => GlassTestScope(child: page!),
  home: Center(child: SizedBox(width: 300, height: 100, child: child)),
);

typedef _Field = Widget Function(TextEditingController? controller);

final _fields = <String, _Field>{
  'text field': (controller) =>
      GlassTextField(controller: controller, restorationId: 'input'),
  'text view': (controller) =>
      GlassTextView(controller: controller, restorationId: 'input'),
  'search field': (controller) =>
      GlassSearchField(controller: controller, restorationId: 'input'),
};

TextEditingValue _value(WidgetTester tester) =>
    tester.state<EditableTextState>(find.byType(EditableText)).textEditingValue;

void main() {
  for (final MapEntry(key: name, value: field) in _fields.entries) {
    testWidgets('a $name whose controller the app takes away goes on with its '
        'text and selection, and restores them', (tester) async {
      final given = TextEditingController(text: 'given');
      await tester.pumpWidget(_app(field(null)));
      await tester.enterText(find.byType(EditableText), 'own');
      await tester.pumpWidget(_app(field(given)));
      expect(_value(tester).text, 'given');
      given.value = const TextEditingValue(
        text: 'edited',
        selection: TextSelection(baseOffset: 1, extentOffset: 3),
      );
      await tester.pumpWidget(_app(field(null)));
      given.dispose();
      expect(_value(tester).text, 'edited');
      expect(
        _value(tester).selection,
        const TextSelection(baseOffset: 1, extentOffset: 3),
      );
      await tester.pump();
      await tester.restartAndRestore();
      expect(_value(tester).text, 'edited');
    });
  }
}
