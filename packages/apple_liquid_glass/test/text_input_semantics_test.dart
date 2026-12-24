import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => WidgetsApp(
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, page) => GlassTestScope(child: page!),
  home: Center(child: SizedBox(width: 300, height: 100, child: child)),
);

final _fields =
    <
      String,
      Widget Function(
        TextEditingController controller,
        FocusNode focus, {
        bool readOnly,
        bool enabled,
      })
    >{
      'text field': (controller, focus, {readOnly = false, enabled = true}) =>
          GlassTextField(
            controller: controller,
            focusNode: focus,
            readOnly: readOnly,
            enabled: enabled,
          ),
      'text view': (controller, focus, {readOnly = false, enabled = true}) =>
          GlassTextView(
            controller: controller,
            focusNode: focus,
            readOnly: readOnly,
            enabled: enabled,
          ),
      'search field': (controller, focus, {readOnly = false, enabled = true}) =>
          GlassSearchField(
            controller: controller,
            focusNode: focus,
            readOnly: readOnly,
            enabled: enabled,
          ),
    };

const _desktops = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
  TargetPlatform.linux,
});

bool _offers(WidgetTester tester, SemanticsAction action) => tester
    .getSemantics(find.byType(EditableText))
    .getSemanticsData()
    .hasAction(action);

Future<void> _perform(WidgetTester tester, SemanticsAction action) async {
  final node = tester.getSemantics(find.byType(EditableText));
  node.owner!.performAction(node.id, action);
  await tester.pump();
  await tester.pump();
}

(TextEditingController, FocusNode) _held() {
  final controller = TextEditingController(text: 'Hello world');
  final focus = FocusNode();
  addTearDown(controller.dispose);
  addTearDown(focus.dispose);
  return (controller, focus);
}

void main() {
  for (final MapEntry(key: name, value: field) in _fields.entries) {
    testWidgets(
      'a screen reader cuts, copies and pastes in a focused $name',
      (tester) async {
        String? clipboard = 'Bye';
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async => switch (call.method) {
            'Clipboard.hasStrings' => {'value': clipboard != null},
            'Clipboard.getData' => {'text': clipboard},
            'Clipboard.setData' => () {
              clipboard =
                  (call.arguments as Map<Object?, Object?>)['text'] as String?;
            }(),
            _ => null,
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        final (controller, focus) = _held();
        await tester.pumpWidget(_app(field(controller, focus)));
        focus.requestFocus();
        await tester.pump();
        const hello = TextSelection(baseOffset: 0, extentOffset: 5);
        controller.selection = hello;
        await tester.pump();
        await _perform(tester, SemanticsAction.paste);
        expect(controller.text, 'Bye world');
        controller.selection = hello.copyWith(extentOffset: 3);
        await tester.pump();
        clipboard = null;
        await _perform(tester, SemanticsAction.copy);
        expect(clipboard, 'Bye');
        controller.selection = const TextSelection(
          baseOffset: 3,
          extentOffset: 9,
        );
        await tester.pump();
        await _perform(tester, SemanticsAction.cut);
        expect(clipboard, ' world');
        expect(controller.text, 'Bye');
      },
      variant: TargetPlatformVariant.all(),
    );

    testWidgets(
      "a screen reader's tap on a $name takes the focus with the caret after "
      'the text, and none is offered where the text does not change',
      (tester) async {
        final (controller, focus) = _held();
        await tester.pumpWidget(_app(field(controller, focus)));
        await _perform(tester, SemanticsAction.tap);
        expect(focus.hasFocus, isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
        expect(controller.selection, const TextSelection.collapsed(offset: 11));

        controller.selection = const TextSelection.collapsed(offset: 4);
        tester.testTextInput.hide();
        await _perform(tester, SemanticsAction.tap);
        expect(tester.testTextInput.isVisible, isTrue);
        expect(controller.selection, const TextSelection.collapsed(offset: 4));

        await tester.pumpWidget(_app(field(controller, focus, readOnly: true)));
        expect(_offers(tester, SemanticsAction.tap), isFalse);
        await tester.pumpWidget(_app(field(controller, focus, enabled: false)));
        expect(_offers(tester, SemanticsAction.tap), isFalse);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.iOS,
        TargetPlatform.android,
      }),
    );

    testWidgets(
      "a desktop's screen reader that reaches a $name gives it the focus, and "
      'takes it back as it leaves',
      (tester) async {
        final (controller, focus) = _held();
        await tester.pumpWidget(_app(field(controller, focus)));
        await _perform(tester, SemanticsAction.didGainAccessibilityFocus);
        expect(focus.hasFocus, isTrue);
        await _perform(tester, SemanticsAction.didLoseAccessibilityFocus);
        expect(focus.hasFocus, isFalse);

        await tester.pumpWidget(_app(field(controller, focus, enabled: false)));
        expect(
          _offers(tester, SemanticsAction.didGainAccessibilityFocus),
          isFalse,
        );
      },
      variant: _desktops,
    );
  }
}
