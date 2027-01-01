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

/// Takes a touch that has gone 10 points down over scroll views that have
/// nothing above to bring on, or, with [first] false, does not go before them.
final class _PullsDown(final List<String> log, {final bool first = true})
    extends Interaction {
  this : super(role: InteractionRole.gesture);

  Offset? _from;
  Set<AxisDirection> scrolls = const {};

  @override
  Set<Axis> get dragAxes => const {Axis.vertical};

  @override
  bool goesBeforeScrolls(Axis axis) =>
      first &&
      _from != null &&
      axis == Axis.vertical &&
      !scrolls.contains(AxisDirection.down);

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput():
        _from = input.position;
        scrolls = input.innerScrollDirections;
      case PointerMoveInput(:final position):
        final from = _from;
        if (from == null || position.dy - from.dy < 10) break;
        _from = null;
        if (scrolls.contains(AxisDirection.down)) {
          return const InteractionUpdate(fails: true);
        }
        log.add('pulled');
        return const InteractionUpdate(verdict: .recognized);
      case PointerUpInput() || PointerCancelInput():
        _from = null;
      default:
    }
    return InteractionUpdate.none;
  }
}

/// Shows [inner] in a region that drags along [axis], and gives what the drag
/// says; or in one with the interaction [make] gives for that log.
Future<List<String>> _show(
  WidgetTester tester,
  Widget inner, {
  Axis axis = Axis.vertical,
  Interaction Function(List<String> log)? make,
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
              make?.call(log) ??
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

  testWidgets('a down says which ways the scroll views under it still go', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final beside = ScrollController();
    addTearDown(beside.dispose);
    const up = AxisDirection.up;
    const down = AxisDirection.down;
    const left = AxisDirection.left;
    const right = AxisDirection.right;
    Widget box(
      ScrollController scroll, {
      Axis axis = Axis.vertical,
      bool reverse = false,
      double extent = 2000,
    }) => SingleChildScrollView(
      controller: scroll,
      scrollDirection: axis,
      reverse: reverse,
      child: SizedBox(
        width: axis == Axis.horizontal ? extent : 300,
        height: axis == Axis.vertical ? extent : 300,
      ),
    );

    for (final (what, inner, at, ways)
        in <(String, Widget, double?, Set<AxisDirection>)>[
          ('nothing', const SizedBox.expand(), null, {}),
          ('its start', box(scroll), 0, {up}),
          ('its middle', box(scroll), 500, {up, down}),
          ('its end', box(scroll), 1700, {down}),
          ('from the bottom, its start', box(scroll, reverse: true), 0, {down}),
          ('from the bottom, its end', box(scroll, reverse: true), 1700, {up}),
          (
            'sideways, its start',
            box(scroll, axis: Axis.horizontal),
            0,
            {left},
          ),
          (
            'sideways, its end',
            box(scroll, axis: Axis.horizontal),
            1700,
            {right},
          ),
          (
            'one in the other',
            SingleChildScrollView(
              controller: scroll,
              child: SizedBox(
                height: 400,
                child: box(beside, axis: Axis.horizontal),
              ),
            ),
            40,
            {up, down, left},
          ),
          (
            'one that pulls its container',
            ScrollHandoffRegion(
              handoff: ScrollHandoff.drag(
                DragInteraction(axis: Axis.vertical),
              ),
              child: box(scroll),
            ),
            0,
            {up, down},
          ),
          (
            'one in a region that has its drags',
            ScrollHandoffRegion(
              handoff: ScrollHandoff.none,
              child: box(scroll),
            ),
            0,
            {up, down},
          ),
          (
            'one in a region that has the drags across it',
            ScrollHandoffRegion(
              handoff: ScrollHandoff.none,
              axis: Axis.horizontal,
              child: box(scroll),
            ),
            0,
            {up},
          ),
        ]) {
      late _PullsDown pulls;
      await _show(tester, inner, make: (log) => pulls = _PullsDown(log));
      if (at != null) scroll.jumpTo(at);
      await tester.pump();
      final finger = await tester.startGesture(const Offset(150, 150));
      expect(pulls.scrolls, ways, reason: what);
      await finger.cancel();
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a region around the box says nothing of the ways a down in it '
      'goes', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final pulls = _PullsDown([]);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: MediaQueryData.fromView(tester.view),
          child: ScrollHandoffRegion(
            handoff: ScrollHandoff.none,
            child: InputRegion(
              interactions: [pulls],
              child: _oneBox(scroll),
            ),
          ),
        ),
      ),
    );
    final finger = await tester.startGesture(const Offset(150, 150));
    expect(pulls.scrolls, {AxisDirection.up});
    await finger.cancel();
  });

  for (final step in [4.0, 40.0]) {
    testWidgets('an interaction that goes before the scroll views inside takes '
        'a swipe they cannot scroll along, $step points a move', (
      tester,
    ) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      for (final (first, at, by, pulls) in [
        (true, 0.0, 1, true),
        (true, 500.0, 1, false),
        (true, 0.0, -1, false),
        // Without it a scroll view that completes its drag on the same move
        // has the touch.
        (false, 0.0, 1, step < 10),
      ]) {
        final log = await _show(
          tester,
          SingleChildScrollView(
            controller: scroll,
            physics: const BouncingScrollPhysics(),
            child: const SizedBox(width: 300, height: 2000),
          ),
          make: (log) => _PullsDown(log, first: first),
        );
        scroll.jumpTo(at);
        await tester.pump();
        final finger = await tester.startGesture(const Offset(150, 150));
        for (var moved = 0.0; moved < 80; moved += step) {
          await finger.moveBy(Offset(0, step * by));
          await tester.pump(_step);
        }
        final reason = 'first $first, at $at, by $by';
        expect(log, [if (pulls) 'pulled'], reason: reason);
        expect(scroll.offset, pulls ? at : isNot(at), reason: reason);
        await finger.up();
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  testWidgets('interactions in a relation go before the scroll views inside '
      'as the ones they are made of do', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    for (final (how, relate)
        in <(String, Interaction Function(Interaction, Interaction))>[
          ('exclusively', (a, b) => a.exclusively(b)),
          ('sequenced', (a, b) => a.sequenced(b)),
        ]) {
      final log = await _show(
        tester,
        _oneBox(scroll),
        make: (log) => relate(_PullsDown(log), TapInteraction()),
      );
      final finger = await tester.startGesture(const Offset(150, 150));
      await finger.moveBy(const Offset(0, 40));
      await tester.pump(_step);
      expect(log, ['pulled'], reason: how);
      expect(scroll.offset, 0, reason: how);
      await finger.cancel();
      await tester.pumpWidget(const SizedBox());
    }
  });
}
