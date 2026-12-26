import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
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

final _fields =
    <
      String,
      Widget Function(
        TextEditingController? controller, [
        FocusNode? focus,
        String id,
      ])
    >{
      'text field': (controller, [focus, id = 'input']) => GlassTextField(
        controller: controller,
        focusNode: focus,
        restorationId: id,
      ),
      'text view': (controller, [focus, id = 'input']) => GlassTextView(
        controller: controller,
        focusNode: focus,
        restorationId: id,
      ),
      'search field': (controller, [focus, id = 'input']) => GlassSearchField(
        controller: controller,
        focusNode: focus,
        restorationId: id,
      ),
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

    testWidgets('a $name edited as the app gives it another controller has its '
        'caret at the end of the new text, and a drag selects there', (
      tester,
    ) async {
      final texts = [
        for (final text in ['first', 'second one'])
          TextEditingController(text: text),
      ];
      final focus = FocusNode();
      addTearDown(focus.dispose);
      for (final text in texts) {
        addTearDown(text.dispose);
      }
      await tester.pumpWidget(_app(field(texts[0], focus)));
      focus.requestFocus();
      await tester.pump();
      final box = tester.getRect(find.byType(EditableText));
      final finger = await tester.startGesture(
        box.topLeft + const Offset(20, 9),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpWidget(_app(field(texts[1], focus)));
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      expect(texts[1].selection, const TextSelection.collapsed(offset: 10));
      for (var i = 0; i < 4; i++) {
        await finger.moveBy(const Offset(15, 0));
        await tester.pump();
      }
      expect(tester.takeException(), isNull);
      await finger.up();
      await tester.pumpAndSettle();
    }, variant: TargetPlatformVariant.desktop());

    testWidgets(
      'a $name edited as the app swaps its focus node keeps the keyboard, its '
      'caret and the focus, which follow the node to another field',
      (tester) async {
        final text = TextEditingController(text: 'Hello');
        addTearDown(text.dispose);
        final nodes = [for (var i = 0; i < 2; i++) FocusNode()];
        for (final node in nodes) {
          addTearDown(node.dispose);
        }
        await tester.pumpWidget(_app(field(text, nodes[0])));
        nodes[0].requestFocus();
        await tester.pump();
        text.selection = const TextSelection.collapsed(offset: 2);
        await tester.pumpWidget(_app(field(text, nodes[1])));
        await tester.pump();
        expect(nodes[1].hasFocus, isTrue);
        expect(tester.testTextInput.hasAnyClients, isTrue);
        expect(text.selection, const TextSelection.collapsed(offset: 2));

        Widget two(FocusNode first, FocusNode second) => _app(
          Column(
            children: [
              SizedBox(height: 50, child: field(null, first)),
              SizedBox(height: 50, child: field(null, second, 'other')),
            ],
          ),
        );
        await tester.pumpWidget(two(nodes[0], nodes[1]));
        nodes[0].requestFocus();
        await tester.pump();
        await tester.pumpWidget(two(nodes[1], nodes[0]));
        await tester.pump();
        expect(nodes[0].hasFocus, isTrue);
        expect(nodes[1].hasFocus, isFalse);
        tester.testTextInput.enterText('moved');
        await tester.pump();
        expect(
          [
            for (final state in tester.stateList<EditableTextState>(
              find.byType(EditableText),
            ))
              state.textEditingValue.text,
          ],
          ['', 'moved'],
        );
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.iOS,
        TargetPlatform.macOS,
      }),
    );
  }

  testWidgets('a field edited as its focus node goes to a disabled field goes '
      'on under the node it is given', (tester) async {
    final text = TextEditingController(text: 'Hello');
    addTearDown(text.dispose);
    final nodes = [for (var i = 0; i < 2; i++) FocusNode()];
    for (final node in nodes) {
      addTearDown(node.dispose);
    }
    Widget two(FocusNode first, FocusNode second) => _app(
      Column(
        children: [
          SizedBox(
            height: 50,
            child: GlassTextField(controller: text, focusNode: first),
          ),
          SizedBox(
            height: 50,
            child: GlassTextField(focusNode: second, enabled: false),
          ),
        ],
      ),
    );
    await tester.pumpWidget(two(nodes[0], nodes[1]));
    nodes[0].requestFocus();
    await tester.pump();
    await tester.pumpWidget(two(nodes[1], nodes[0]));
    await tester.pump();
    expect(nodes[1].hasFocus, isTrue);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    tester.testTextInput.enterText('typed');
    await tester.pump();
    expect(text.text, 'typed');
  });

  testWidgets(
    'a field that is disabled as the app swaps its focus node lets the '
    'input of the platform go',
    (tester) async {
      final nodes = [FocusNode(), FocusNode()];
      for (final node in nodes) {
        addTearDown(node.dispose);
      }
      Widget field(FocusNode? node, {required bool enabled}) => _app(
        GlassTextField(focusNode: node, enabled: enabled),
      );
      for (final (before, after) in [
        (nodes[0], nodes[1]),
        (nodes[0], null),
        (null, nodes[0]),
      ]) {
        await tester.pumpWidget(field(before, enabled: true));
        await tester.showKeyboard(find.byType(EditableText));
        expect(tester.testTextInput.hasAnyClients, isTrue);
        await tester.pumpWidget(field(after, enabled: false));
        await tester.pump();
        expect(tester.testTextInput.hasAnyClients, isFalse);
        expect(tester.testTextInput.isVisible, isFalse);
        await tester.pumpWidget(const SizedBox());
      }
    },
    variant: const TargetPlatformVariant({.iOS, .macOS}),
  );
}
