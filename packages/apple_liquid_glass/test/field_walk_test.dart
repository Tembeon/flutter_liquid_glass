import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _count = 10;

/// A form of ten fields, each a node and a text of its own.
final class _Form {
  _Form(WidgetTester tester) {
    addTearDown(() {
      for (final node in nodes) {
        node.dispose();
      }
      for (final text in texts) {
        text.dispose();
      }
    });
  }

  final nodes = [
    for (var i = 0; i < _count; i++) FocusNode(debugLabel: 'field $i'),
  ];
  final texts = [
    for (var i = 0; i < _count; i++) TextEditingController(text: 'Text $i'),
  ];

  /// The field with the focus, or -1.
  int get focused => nodes.indexWhere((node) => node.hasPrimaryFocus);

  Widget field(
    int i, {
    GlassClearButtonMode clear = GlassClearButtonMode.never,
  }) => GlassTextField(
    focusNode: nodes[i],
    controller: texts[i],
    clearButtonMode: clear,
    textInputAction: TextInputAction.next,
  );
}

void main() {
  testWidgets('Tab goes on from a field whose clear button shows while it is '
      'edited', (tester) async {
    final form = _Form(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: Column(
          children: [
            for (var i = 0; i < 3; i++)
              form.field(i, clear: GlassClearButtonMode.whileEditing),
          ],
        ),
      ),
    );
    form.nodes.first.requestFocus();
    await tester.pump();
    for (final next in [1, 2]) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(form.focused, next);
    }
  });
}
