import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fields = <String, Widget Function(TextEditingController text)>{
    'a text field': (text) => GlassTextField(controller: text),
    'a text view': (text) => GlassTextView(controller: text),
    'a search field': (text) => GlassSearchField(controller: text),
  };
  for (final MapEntry(key: name, value: field) in fields.entries) {
    testWidgets('a row with $name that has the focus is picked up and put down '
        'with its focus and its selection', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final text = TextEditingController(text: 'hello world');
      addTearDown(text.dispose);
      var rows = ['one', 'two', 'three'];
      await tester.pumpWidget(
        GlassTestApp(
          home: StatefulBuilder(
            builder: (context, setState) => CustomScrollView(
              slivers: [
                SliverMotionDragList<String>(
                  items: rows,
                  itemBuilder: (_, row) => SizedBox(
                    height: 80,
                    child: Row(
                      children: [
                        SizedBox(width: 100, child: Text(row)),
                        if (row == 'one')
                          SizedBox(width: 200, child: field(text)),
                      ],
                    ),
                  ),
                  onDrop: (drop) => setState(() => rows = drop.into(rows)),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.byType(EditableText));
      await tester.settleMotion();
      final state = tester.state<EditableTextState>(find.byType(EditableText));
      const selection = TextSelection(baseOffset: 0, extentOffset: 5);
      state.userUpdateTextEditingValue(
        text.value.copyWith(selection: selection),
        SelectionChangedCause.longPress,
      );
      await tester.pumpMotionFrames(60);

      final finger = await tester.startGesture(
        tester.getCenter(find.text('one')),
      );
      await tester.pumpMotionFrames(80);
      for (var i = 0; i < 20; i++) {
        await finger.moveBy(const Offset(0, 5));
        await tester.pump(glassPumpStep);
      }
      expect(state.widget.focusNode.hasFocus, isTrue);
      await finger.up();
      await tester.settleMotion();
      expect(rows, ['two', 'one', 'three']);
      expect(state.mounted, isTrue);
      expect(state.widget.focusNode.hasFocus, isTrue);
      expect(text.selection, selection);
    });
  }
}
