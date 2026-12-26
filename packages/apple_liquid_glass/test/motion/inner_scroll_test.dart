import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _step = Duration(milliseconds: 8);
const _row = SizedBox(height: 50);

Widget _oneBox(ScrollController scroll, {double height = 2000}) =>
    SingleChildScrollView(
      controller: scroll,
      child: SizedBox(width: 300, height: height),
    );

final _scrollViews = <String, Widget Function(ScrollController scroll)>{
  'a list': (scroll) => ListView(
    controller: scroll,
    children: [for (var i = 0; i < 40; i++) _row],
  ),
  'a list apart': (scroll) => ListView.separated(
    controller: scroll,
    itemCount: 20,
    itemBuilder: (context, i) => const Text('row'),
    separatorBuilder: (context, i) => const SizedBox(height: 90),
  ),
  'a scroll view of one box': _oneBox,
  'a scroll view of one box, from its end': (scroll) => SingleChildScrollView(
    controller: scroll,
    reverse: true,
    child: const SizedBox(width: 300, height: 2000),
  ),
  'a scroll view of one box, drawn at a half': (scroll) => Transform.scale(
    scale: 0.5,
    child: Center(child: _oneBox(scroll)),
  ),
  'a wheel': (scroll) => ListWheelScrollView(
    controller: scroll,
    itemExtent: 50,
    children: [for (var i = 0; i < 40; i++) _row],
  ),
  'lines of text': _Lines.new,
  'a scroll view of one box in an overlay': (scroll) => _InOverlay(
    child: SizedBox(width: 300, height: 300, child: _oneBox(scroll)),
  ),
};

class const _Lines(final ScrollController scroll) extends StatefulWidget {
  @override
  State<_Lines> createState() => _LinesState();
}

class _LinesState() extends State<_Lines> {
  final _text = TextEditingController(
    text: [for (var i = 0; i < 80; i++) 'line $i'].join('\n'),
  );
  final _focus = FocusNode();

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => EditableText(
    controller: _text,
    focusNode: _focus,
    scrollController: widget.scroll,
    maxLines: null,
    expands: true,
    style: const TextStyle(fontSize: 20),
    cursorColor: const Color(0xFF000000),
    backgroundCursorColor: const Color(0xFF000000),
  );
}

/// An overlay with [child] shown in it out of a widget that lies elsewhere.
class const _InOverlay({required final Widget child}) extends StatefulWidget {
  @override
  State<_InOverlay> createState() => _InOverlayState();
}

class _InOverlayState() extends State<_InOverlay> {
  final _portal = OverlayPortalController()..show();
  late final _entry = OverlayEntry(
    builder: (context) => Align(
      alignment: Alignment.bottomRight,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) => Center(child: widget.child),
        child: const SizedBox.square(dimension: 10),
      ),
    ),
  );

  @override
  void dispose() {
    _entry
      ..remove()
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Overlay(initialEntries: [_entry]);
}

/// Shows [inner] in a region that drags up and down, and gives what the drag
/// says.
Future<List<String>> _show(
  WidgetTester tester,
  Widget inner, {
  Axis axis = Axis.vertical,
}) async {
  final log = <String>[];
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: MediaQueryData.fromView(tester.view),
        child: Align(
          alignment: Alignment.topLeft,
          child: InputRegion(
            interactions: [
              DragInteraction(
                axis: axis,
                onStart: (_) => log.add('start'),
                onEnd: (_) => log.add('end'),
              ),
            ],
            child: SizedBox(width: 300, height: 300, child: inner),
          ),
        ),
      ),
    ),
  );
  return log;
}

Future<void> _swipe(
  WidgetTester tester,
  Offset by, {
  PointerDeviceKind kind = PointerDeviceKind.touch,
}) async {
  const at = Offset(150, 150);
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
  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.trackpad]) {
    for (final MapEntry(key: what, value: build) in _scrollViews.entries) {
      testWidgets('$what in a region that drags along its axis takes the '
          'swipe of a ${kind.name}', (tester) async {
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        final log = await _show(tester, build(scroll));
        scroll.jumpTo(500);
        await tester.pump();
        await _swipe(tester, const Offset(0, 80), kind: kind);
        expect((scroll.offset - 500).abs(), greaterThan(40));
        expect(log, isEmpty);
      });
    }

    testWidgets('a scroll view of one box leaves the region the swipe of a '
        '${kind.name} it does not scroll with', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      for (final (what, inner, by, axis) in <(String, Widget, Offset, Axis)>[
        (
          'across its axis',
          _oneBox(scroll),
          const Offset(80, 0),
          Axis.horizontal,
        ),
        (
          'with nothing to scroll',
          _oneBox(scroll, height: 200),
          const Offset(0, 80),
          Axis.vertical,
        ),
        (
          'with physics that never scroll',
          SingleChildScrollView(
            controller: scroll,
            physics: const NeverScrollableScrollPhysics(),
            child: const SizedBox(width: 300, height: 2000),
          ),
          const Offset(0, 80),
          Axis.vertical,
        ),
        (
          'under a barrier to pointers',
          IgnorePointer(child: _oneBox(scroll)),
          const Offset(0, 80),
          Axis.vertical,
        ),
        (
          'beside it',
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(height: 100, child: _oneBox(scroll)),
          ),
          const Offset(0, 80),
          Axis.vertical,
        ),
      ]) {
        final log = await _show(tester, inner, axis: axis);
        await _swipe(tester, by, kind: kind);
        expect(log, ['start', 'end'], reason: what);
        expect(scroll.offset, 0, reason: what);
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  testWidgets('a mouse, which no scroll view drags, drags the region over '
      'one', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final log = await _show(tester, _oneBox(scroll));
    await _swipe(tester, const Offset(0, -80), kind: PointerDeviceKind.mouse);
    expect(log, ['start', 'end']);
    expect(scroll.offset, 0);
  });
}
