import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _step = Duration(milliseconds: 8);
const _words = 'one two three four five\nsix seven eight\nnine ten';
const _style = TextStyle(fontSize: 20, color: Color(0xFF000000));

Widget _region(ValueChanged<String> onSelected) => SelectableRegion(
  selectionControls: emptyTextSelectionControls,
  onSelectionChanged: (selected) => onSelected(selected?.plainText ?? ''),
  child: const Text(_words, style: _style),
);

final _selectable = <String, Widget Function(ValueChanged<String> onSelected)>{
  'text': _region,
  'the text of a field': _Field.new,
  'the text of a field drawn at a half': (onSelected) => Transform.scale(
    scale: 0.5,
    alignment: Alignment.topLeft,
    child: _Field(onSelected),
  ),
};

/// A field that selects as Flutter's own do.
class const _Field(
  final ValueChanged<String> onSelected, {
  final bool selects = true,
}) extends StatefulWidget {
  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState()
    extends State<_Field>
    implements TextSelectionGestureDetectorBuilderDelegate {
  final _text = TextEditingController(text: _words);
  final _focus = FocusNode();
  late final _gestures = TextSelectionGestureDetectorBuilder(delegate: this);

  @override
  final editableTextKey = GlobalKey<EditableTextState>();

  @override
  bool get forcePressEnabled => false;

  @override
  bool get selectionEnabled => widget.selects;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _gestures.buildGestureDetector(
    behavior: HitTestBehavior.translucent,
    child: EditableText(
      key: editableTextKey,
      controller: _text,
      focusNode: _focus,
      maxLines: null,
      rendererIgnoresPointer: true,
      enableInteractiveSelection: widget.selects,
      style: _style,
      cursorColor: const Color(0xFF000000),
      backgroundCursorColor: const Color(0xFF000000),
      onSelectionChanged: (selection, cause) =>
          widget.onSelected(selection.textInside(_words)),
    ),
  );
}

/// Shows [inner] in a region that drags along [axis] and gives what the drag
/// says.
Future<List<String>> _show(
  WidgetTester tester,
  Widget inner, {
  Axis? axis,
  bool contendsWithControls = false,
}) async {
  final log = <String>[];
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFFFFFFFF),
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, animation, secondary) => builder(context),
      ),
      home: Align(
        alignment: Alignment.topLeft,
        child: InputRegion(
          interactions: [
            DragInteraction(
              axis: axis,
              slop: 4,
              contendsWithControls: contendsWithControls,
              onStart: (_) => log.add('start'),
              onEnd: (_) => log.add('end'),
            ),
          ],
          child: SizedBox(
            width: 300,
            height: 300,
            child: Align(alignment: Alignment.topLeft, child: inner),
          ),
        ),
      ),
    ),
  );
  return log;
}

Future<void> _drag(
  WidgetTester tester,
  Offset at,
  Offset by, {
  PointerDeviceKind kind = PointerDeviceKind.mouse,
}) async {
  final gesture = await tester.createGesture(kind: kind);
  final fingers = kind == PointerDeviceKind.trackpad;
  await (fingers ? gesture.panZoomStart(at) : gesture.down(at));
  for (var i = 1; i <= 10; i++) {
    final time = _step * i;
    await (fingers
        ? gesture.panZoomUpdate(at, pan: by * (i / 10), timeStamp: time)
        : gesture.moveBy(by / 10, timeStamp: time));
    await tester.pump(_step);
  }
  final time = _step * 11;
  await (fingers
      ? gesture.panZoomEnd(timeStamp: time)
      : gesture.up(timeStamp: time));
  await tester.pumpAndSettle();
}

void main() {
  final platforms = TargetPlatformVariant(TargetPlatform.values.toSet());

  for (final MapEntry(key: what, value: build) in _selectable.entries) {
    for (final contends in [false, true]) {
      testWidgets('a mouse that drags over $what selects it in a region '
          'that drags${contends ? ' before the controls in it' : ''}', (
        tester,
      ) async {
        for (final by in const [Offset(60, 0), Offset(-60, 0), Offset(0, 30)]) {
          var selected = '';
          final log = await _show(
            tester,
            build((text) => selected = text),
            contendsWithControls: contends,
          );
          final text = tester.getRect(find.textContaining('one two'));
          await _drag(tester, text.topLeft + const Offset(90, 8), by);
          expect(selected, isNotEmpty, reason: '$by');
          expect(log, isEmpty, reason: '$by');
          await tester.pumpWidget(const SizedBox());
        }
      }, variant: platforms);
    }

    testWidgets('a mouse beside $what drags the region', (tester) async {
      var selected = '';
      final log = await _show(tester, build((text) => selected = text));
      final text = tester.getRect(find.textContaining('one two'));
      await _drag(
        tester,
        text.bottomLeft + const Offset(20, 40),
        const Offset(60, 0),
      );
      expect(log, ['start', 'end']);
      expect(selected, isEmpty);
    }, variant: platforms);

    testWidgets('two fingers on a trackpad drag the region over $what', (
      tester,
    ) async {
      var selected = '';
      final log = await _show(tester, build((text) => selected = text));
      final text = tester.getRect(find.textContaining('one two'));
      await _drag(
        tester,
        text.topLeft + const Offset(90, 8),
        const Offset(60, 0),
        kind: PointerDeviceKind.trackpad,
      );
      expect(log, ['start', 'end']);
      expect(selected, isEmpty);
    }, variant: platforms);
  }

  testWidgets('a mouse drags the region over text that no one selects', (
    tester,
  ) async {
    for (final text in [
      const Text(_words, style: _style),
      _Field((_) => fail('It was selected'), selects: false),
    ]) {
      final log = await _show(tester, text);
      await _drag(tester, const Offset(90, 8), const Offset(60, 0));
      expect(log, ['start', 'end'], reason: '$text');
      await tester.pumpWidget(const SizedBox());
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
