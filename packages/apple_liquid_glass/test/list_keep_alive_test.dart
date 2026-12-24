import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A list of forty rows, the third a text field.
class const _Form({
  required final ScrollController scroll,
  required final bool identified,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Form> createState() => _FormState();
}

class _FormState() extends State<_Form> {
  List<int> ids = [for (var i = 0; i < 40; i++) i];

  void change(List<int> next) =>
      withSpring(Spring.smooth, () => setState(() => ids = next));

  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: const Color(0xFF000000),
    builder: (context, _) => Overlay.wrap(
      child: GlassTestScope(
        child: CustomScrollView(
          controller: widget.scroll,
          slivers: [
            GlassSliverListSection(
              ids: widget.identified ? ids : null,
              itemCount: ids.length,
              itemBuilder: (context, i) => ids[i] == 2
                  ? const GlassListRow(
                      key: ValueKey(2),
                      title: GlassTextField(),
                    )
                  : GlassListRow(
                      key: ValueKey(ids[i]),
                      title: Text('row ${ids[i]}'),
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  EditableTextState field(WidgetTester tester) => tester.state(
    find.byType(EditableText, skipOffstage: false),
  );

  for (final identified in [true, false]) {
    testWidgets('a row whose field is being edited keeps its text and its '
        'focus out of view, ${identified ? 'with' : 'without'} ids', (
      tester,
    ) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final form = GlobalKey<_FormState>();
      await tester.pumpWidget(
        _Form(key: form, scroll: scroll, identified: identified),
      );
      await tester.enterText(find.byType(EditableText), 'fern');
      await tester.settleMotion();

      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.settleMotion();
      expect(field(tester).widget.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      tester.testTextInput.enterText('fern and fig');
      await tester.pump();

      scroll.jumpTo(0);
      await tester.settleMotion();
      expect(find.text('fern and fig'), findsOneWidget);
      expect(field(tester).widget.focusNode.hasFocus, isTrue);
    });
  }

  testWidgets('a row kept alive out of view takes part in no change of the '
      'list, and is there where the list puts it as it comes back', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final form = GlobalKey<_FormState>();
    await tester.pumpWidget(_Form(key: form, scroll: scroll, identified: true));
    await tester.enterText(find.byType(EditableText), 'fern');
    await tester.settleMotion();
    final height = tester.getSize(find.byKey(const ValueKey(1))).height;
    scroll.jumpTo(1000);
    await tester.settleMotion();
    final list = form.currentState!;
    // Rows around it go and come, then it moves itself.
    list.change([...list.ids]..remove(0));
    await tester.pumpMotionFrames(3);
    list.change([...list.ids]..insert(20, 50));
    await tester.pumpMotionFrames(3);
    list.change(
      [...list.ids]
        ..remove(2)
        ..insert(4, 2),
    );
    await tester.settleMotion();
    for (var i = 0; i < 3; i++) {
      scroll.jumpTo(0);
      await tester.pump();
    }
    expect(find.text('fern'), findsOneWidget);
    double top(int id) => tester.getTopLeft(find.byKey(ValueKey(id))).dy;
    for (final (at, id) in list.ids.take(8).indexed) {
      expect(top(id) - top(1), moreOrLessEquals(at * height), reason: '$id');
    }
    await tester.settleMotion();

    // Deleted out of view it goes for good.
    scroll.jumpTo(1000);
    await tester.settleMotion();
    list.change([...list.ids]..remove(2));
    await tester.pump();
    expect(find.byType(EditableText, skipOffstage: false), findsNothing);
    await tester.settleMotion();
  });
}
