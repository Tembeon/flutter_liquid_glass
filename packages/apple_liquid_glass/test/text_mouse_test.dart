import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<BuildContext> _home(WidgetTester tester, Widget home) async {
  await tester.pumpWidget(GlassTestApp(home: home));
  return tester.element(find.byWidget(home));
}

// What drags by its content, with a text input in it.
final _hosts =
    <String, Future<void> Function(WidgetTester tester, Widget input)>{
      'a sheet': (tester, input) async {
        final context = await _home(tester, const SizedBox());
        showGlassSheet<void>(
          context: context,
          detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
          builder: (context) => Center(child: input),
        ).ignore();
      },
      'a row with swipe actions': (tester, input) async {
        await _home(
          tester,
          ListView(
            children: [
              const SizedBox(height: 200),
              GlassSwipeActions(
                leading: [GlassSwipeAction(title: 'Pin', onPressed: () {})],
                trailing: [GlassSwipeAction(title: 'Flag', onPressed: () {})],
                child: GlassListRow(title: input),
              ),
            ],
          ),
        );
      },
      'a drag source': (tester, input) async {
        await _home(
          tester,
          Center(
            child: MotionDragSource<Object>(item: Object(), child: input),
          ),
        );
      },
      'a list that reorders': (tester, input) async {
        await _home(
          tester,
          CustomScrollView(
            slivers: [
              SliverMotionDragList<int>(
                items: const [1, 2, 3],
                onDrop: (_) => fail('A row was dropped'),
                itemBuilder: (context, item) => Padding(
                  padding: const EdgeInsets.all(20),
                  child: item == 2 ? input : const SizedBox(height: 40),
                ),
              ),
            ],
          ),
        );
      },
      'a pushed page': (tester, input) async {
        final context = await _home(tester, const SizedBox());
        if (!context.mounted) return;
        Navigator.of(context)
            .push(
              GlassPageRoute<void>(builder: (context) => Center(child: input)),
            )
            .ignore();
      },
    };

final _inputs = <String, Widget Function(TextEditingController text)>{
  'a text field': (text) => GlassTextField(controller: text),
  'a text view': (text) => GlassTextView(controller: text),
};

const _across = {'right': Offset(60, 0), 'left': Offset(-60, 0)};
const _ways = {
  'a text field': _across,
  'a text view': {..._across, 'down': Offset(0, 40)},
};

/// Shows [input] in [host], drags the pointer over its text by [by] and gives
/// what is selected and where the text came to under the pointer.
Future<({String selected, Offset moved})> _drag(
  WidgetTester tester, {
  required String host,
  required String input,
  required Offset by,
  required PointerDeviceKind kind,
}) async {
  final text = TextEditingController(
    text: 'one two three four five\nsix seven eight\nnine ten',
  );
  addTearDown(text.dispose);
  await _hosts[host]!(
    tester,
    SizedBox(width: 250, height: 120, child: _inputs[input]!(text)),
  );
  await tester.settleMotion();
  final editable = find.byType(EditableText);
  final from = tester.getTopLeft(editable);
  final gesture = await tester.startGesture(
    from + const Offset(75, 10),
    kind: kind,
  );
  for (var i = 1; i <= 10; i++) {
    await gesture.moveBy(by / 10, timeStamp: glassPumpStep * i);
    await tester.pump(glassPumpStep);
  }
  final moved = tester.getTopLeft(editable) - from;
  await gesture.up(timeStamp: glassPumpStep * 11);
  await tester.settleMotion();
  final selection = text.selection;
  return (
    selected: selection.isValid ? selection.textInside(text.text) : '',
    moved: moved,
  );
}

void main() {
  final platforms = TargetPlatformVariant(TargetPlatform.values.toSet());
  for (final host in _hosts.keys) {
    for (final MapEntry(key: input, value: ways) in _ways.entries) {
      for (final MapEntry(key: way, value: by) in ways.entries) {
        testWidgets(
          'a mouse dragged $way over the text of $input in $host selects it',
          (tester) async {
            final (:selected, :moved) = await _drag(
              tester,
              host: host,
              input: input,
              by: by,
              kind: PointerDeviceKind.mouse,
            );
            expect(selected, isNotEmpty);
            // A sheet swells a little under any press.
            expect(moved.distance, lessThan(2));
          },
          variant: platforms,
        );
      }
    }
  }

  for (final (host, by) in const [
    ('a sheet', Offset(0, 40)),
    ('a row with swipe actions', Offset(-60, 0)),
    ('a pushed page', Offset(60, 0)),
  ]) {
    testWidgets('a finger dragged over the text of a text field in $host '
        'moves it', (tester) async {
      final (:selected, :moved) = await _drag(
        tester,
        host: host,
        input: 'a text field',
        by: by,
        kind: PointerDeviceKind.touch,
      );
      expect(selected, isEmpty);
      expect(moved.distance, greaterThan(10));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  Future<TextEditingController> click(
    WidgetTester tester,
    Widget Function(TextEditingController text) build,
  ) async {
    final text = TextEditingController(text: 'one two three');
    addTearDown(text.dispose);
    await _home(
      tester,
      Center(
        child: GlassContextMenu(
          menuChildren: const [GlassMenuItem(title: 'Of the card')],
          child: SizedBox(width: 250, height: 120, child: build(text)),
        ),
      ),
    );
    await tester.tapAt(
      tester.getTopLeft(find.byType(EditableText)) + const Offset(50, 10),
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump(kDoubleTapTimeout);
    await tester.settleMotion();
    return text;
  }

  for (final MapEntry(key: name, value: build) in _inputs.entries) {
    testWidgets('a right click on the text of $name in a context menu is the '
        "text's", (tester) async {
      final text = await click(tester, build);
      expect(find.text('Of the card'), findsNothing);
      expect(text.selection.isValid, isTrue);
    }, variant: platforms);
  }

  testWidgets('a right click on a field that selects nothing opens the '
      'context menu around it', (tester) async {
    await click(
      tester,
      (text) =>
          GlassTextField(controller: text, enableInteractiveSelection: false),
    );
    expect(find.text('Of the card'), findsOne);
  }, variant: platforms);
}
