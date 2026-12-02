import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(_frame);
  }
}

Widget _app(TextEditingController controller, {List<String>? defined}) =>
    WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(supportsShowingSystemContextMenu: true),
        child: GlassScope(renderer: const FlatGlassRenderer(), child: child!),
      ),
      home: Center(
        child: SizedBox(
          width: 300,
          child: GlassTextField(
            controller: controller,
            contextMenuBuilder: defined == null
                ? null
                : (context, editable) => GlassEditMenu.editableText(
                    editableTextState: editable,
                    buttonItems: [
                      ...editable.contextMenuButtonItems,
                      ContextMenuButtonItem(
                        label: 'Define',
                        onPressed: () => defined.add('Define'),
                      ),
                      const ContextMenuButtonItem(
                        label: 'Off',
                        onPressed: null,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );

Future<void> _doubleTap(WidgetTester tester) async {
  final word =
      tester.getTopLeft(find.byType(EditableText)) + const Offset(15, 11);
  await tester.tapAt(word);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tapAt(word);
  await _settle(tester);
}

void main() {
  testWidgets("on iOS a text field's edit menu is the system's own, the "
      "app's items with it and an item without an action left out", (
    tester,
  ) async {
    final shown = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'ContextMenu.showSystemContextMenu') {
          shown.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final controller = TextEditingController(text: 'Hello world');
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller, defined: []));
    await _doubleTap(tester);
    expect(find.byType(GlassEditMenu), findsOneWidget);
    expect(find.byType(SystemContextMenu), findsOneWidget);
    expect(shown, isNotEmpty);
    final items = (shown.last! as Map<Object?, Object?>)['items']! as List;
    final titles = [for (final item in items) (item! as Map)['title']];
    expect(titles, contains('Define'));
    expect(titles, isNot(contains('Off')));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('off iOS the package draws no edit menu', (tester) async {
    final controller = TextEditingController(text: 'Hello world');
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller));
    await _doubleTap(tester);
    expect(find.byType(SystemContextMenu), findsNothing);
    expect(find.text('Copy'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
