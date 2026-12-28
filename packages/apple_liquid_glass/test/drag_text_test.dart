import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart'
    show DefaultMaterialLocalizations, SelectableText, SelectionArea;

const _words = 'Hello wide world';

// Text in a row that can only be read, how to build it with what hears the
// words selected in it.
final Map<String, Widget Function(ValueChanged<String> selected)> _texts = {
  'selectable text': (selected) => SelectableText(
    _words,
    onSelectionChanged: (selection, _) =>
        selected(selection.textInside(_words)),
  ),
  'text of a selection area': (selected) => SelectionArea(
    onSelectionChanged: (content) => selected(content?.plainText ?? ''),
    child: const Text(_words),
  ),
  'a text view to read': (selected) => _ReadOnly(
    selected,
    build: (text) => GlassTextView(controller: text, readOnly: true),
  ),
  'a text field to read': (selected) => _ReadOnly(
    selected,
    build: (text) => GlassTextField(controller: text, readOnly: true),
  ),
};

class const _ReadOnly(
  final ValueChanged<String> selected, {
  required final Widget Function(TextEditingController text) build,
}) extends StatefulWidget {
  @override
  State<_ReadOnly> createState() => _ReadOnlyState();
}

class _ReadOnlyState() extends State<_ReadOnly> {
  late final _text = TextEditingController(text: _words)..addListener(_changed);

  void _changed() => widget.selected(_text.selection.textInside(_words));

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.build(_text);
}

void main() {
  for (final MapEntry(key: name, value: build) in _texts.entries) {
    for (final direction in TextDirection.values) {
      Future<({List<String> Function() rows, String Function() selected})> pump(
        WidgetTester tester,
      ) async {
        GlassTestWindows.iPhone.apply(tester);
        var rows = ['one', 'two', 'three'];
        var selected = '';
        await tester.pumpWidget(
          GlassTestApp(
            // What Flutter's own selectable text has for its menu.
            builder: (context, page) => Localizations.override(
              context: context,
              delegates: const [DefaultMaterialLocalizations.delegate],
              child: page,
            ),
            home: Directionality(
              textDirection: direction,
              child: StatefulBuilder(
                builder: (context, setState) => CustomScrollView(
                  slivers: [
                    SliverMotionDragList<String>(
                      items: rows,
                      itemBuilder: (_, row) => SizedBox(
                        height: 80,
                        child: row == 'one'
                            ? Center(child: build((words) => selected = words))
                            : Text(row),
                      ),
                      onDrop: (drop) => setState(() => rows = drop.into(rows)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        return (rows: () => rows, selected: () => selected);
      }

      // The middle of the word in the middle.
      Offset onWide(WidgetTester tester) {
        const wide = TextSelection(baseOffset: 6, extentOffset: 10);
        final texts = tester.allRenderObjects.where(
          (object) => switch (object) {
            RenderParagraph() => object.text.toPlainText() == _words,
            RenderEditable() => true,
            _ => false,
          },
        );
        final (box, words) = switch (texts.first) {
          final RenderParagraph text => (text, text.getBoxesForSelection(wide)),
          final RenderEditable text => (text, text.getBoxesForSelection(wide)),
          _ => throw StateError('no text'),
        };
        return (box as RenderBox).localToGlobal(words.first.toRect().center);
      }

      testWidgets('a finger that rests on $name in a row and goes on carries '
          'the row, ${direction.name}', (tester) async {
        final (:rows, :selected) = await pump(tester);
        final finger = await tester.startGesture(onWide(tester));
        await tester.pumpMotionFrames(120);
        expect(DragPlaces.of(tester.view).held, isNotNull);
        for (var i = 0; i < 20; i++) {
          await finger.moveBy(const Offset(0, 5));
          await tester.pump(glassPumpStep);
        }
        await finger.up();
        await tester.settleMotion();
        expect(rows(), ['two', 'one', 'three']);
        expect(selected(), isEmpty);
      });

      testWidgets('a finger that rests on $name in a row and lifts there '
          'selects the word, as it lifts, ${direction.name}', (tester) async {
        final (:rows, :selected) = await pump(tester);
        final finger = await tester.startGesture(onWide(tester));
        await tester.pumpMotionFrames(190);
        expect(selected(), isEmpty);
        await finger.up();
        await tester.pump();
        expect(selected(), 'wide');
        await tester.settleMotion();
        expect(rows(), ['one', 'two', 'three']);
        expect(selected(), 'wide');
      });

      testWidgets('a finger that carries the row off by $name and brings it '
          'back selects nothing, ${direction.name}', (tester) async {
        final (:rows, :selected) = await pump(tester);
        final finger = await tester.startGesture(onWide(tester));
        await tester.pumpMotionFrames(60);
        for (final by in const [Offset(0, 5), Offset(0, -5)]) {
          for (var i = 0; i < 6; i++) {
            await finger.moveBy(by);
            await tester.pump(glassPumpStep);
          }
        }
        await finger.up();
        await tester.settleMotion();
        expect(rows(), ['one', 'two', 'three']);
        expect(selected(), isEmpty);
      });
    }
  }
}
