import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A menu, a page or a hand draws the picture of what it came out of. A control
// in the picture leaves the focus, and the focus node an app gave it, to the
// one it is a picture of. That Tab stops at no picture: focus_stops_test.dart.

/// What draws a picture of what it opens from.
enum const _Opens() {
  menu,
  menuWithPreview,
  page,
  fullScreen,
  sheet;

  bool get isMenu => this == menu || this == menuWithPreview;
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.settleMotion();
}

/// [child] in what opens as [opens] says, and a button after it.
class const _Page({
  required final _Opens opens,
  required final Widget child,
  required final FocusNode after,
}) extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState() extends State<_Page> {
  final _source = MotionSource();
  final _menu = GlassMenuController();

  Widget _opened(BuildContext _) => Center(
    child: GlassButton(onPressed: () {}, child: const Text('Opened')),
  );

  void open() {
    switch (widget.opens) {
      case .menu || .menuWithPreview:
        _menu.open();
      case .page:
        unawaited(
          Navigator.of(context).push(
            GlassPageRoute<void>(source: _source, builder: _opened),
          ),
        );
      case .fullScreen:
        unawaited(
          showGlassFullScreen<void>(
            context: context,
            source: _source,
            builder: _opened,
          ),
        );
      case .sheet:
        unawaited(
          showGlassSheet<void>(
            context: context,
            source: _source,
            builder: _opened,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.opens.isMenu)
          GlassContextMenu(
            controller: _menu,
            previewBuilder: widget.opens == .menuWithPreview
                ? (_) => widget.child
                : null,
            menuChildren: [GlassMenuItem(title: 'Copy', onPressed: () {})],
            child: widget.child,
          )
        else
          GlassZoomSource(source: _source, child: widget.child),
        GlassButton(
          focusNode: widget.after,
          onPressed: () {},
          child: const Text('After'),
        ),
      ],
    ),
  );
}

Future<void> _openAndClose(WidgetTester tester) async {
  tester.state<_PageState>(find.byType(_Page)).open();
  await tester.settleMotion();
  await _press(tester, LogicalKeyboardKey.escape);
}

final Map<String, Widget Function(FocusNode node)> _controls = {
  'a button': (node) =>
      GlassButton(focusNode: node, onPressed: () {}, child: const Text('Do')),
  'a segmented control': (node) => GlassSegmentedControl<int>(
    focusNode: node,
    value: 0,
    onChanged: (_) {},
    segments: const [
      GlassSegment(value: 0, label: Text('A')),
      GlassSegment(value: 1, label: Text('B')),
    ],
  ),
  'a text field': (node) => SizedBox(
    width: 200,
    child: GlassTextField(focusNode: node, placeholder: 'Name'),
  ),
  'a time picker': (node) => GlassTimePicker(
    focusNode: node,
    value: DateTime(2026, 6, 9, 9, 41),
    onChanged: (_) {},
  ),
  'a context menu': (node) => GlassContextMenu(
    focusNode: node,
    menuChildren: [GlassMenuItem(title: 'Cut', onPressed: () {})],
    child: const SizedBox(width: 80, height: 40, child: Text('Held')),
  ),
};

void main() {
  late FocusNode after;
  setUp(() => after = FocusNode(debugLabel: 'after'));
  tearDown(() => after.dispose());

  for (final opens in _Opens.values) {
    for (final MapEntry(key: name, value: control) in _controls.entries) {
      testWidgets('$name keeps the node it was given after a ${opens.name}', (
        tester,
      ) async {
        final node = FocusNode(debugLabel: 'given');
        addTearDown(node.dispose);
        await tester.pumpWidget(
          GlassTestApp(
            home: _Page(opens: opens, after: after, child: control(node)),
          ),
        );
        await tester.settleMotion();
        for (var i = 0; i < 2; i++) {
          node.requestFocus();
          await tester.settleMotion();
          expect(node.hasFocus, isTrue, reason: 'round $i');
          await _openAndClose(tester);
          expect(node.hasFocus, isTrue, reason: 'back in round $i');
          after.requestFocus();
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await _press(tester, LogicalKeyboardKey.tab);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          expect(node.hasFocus, isTrue, reason: 'by Tab in round $i');
        }
      });
    }

    testWidgets(
      'a control that takes the focus as it appears leaves it to what '
      'opens in a ${opens.name}',
      (tester) async {
        var pressed = 0;
        await tester.pumpWidget(
          GlassTestApp(
            home: _Page(
              opens: opens,
              after: after,
              child: GlassButton(
                autofocus: true,
                onPressed: () => pressed++,
                child: const Text('Photo'),
              ),
            ),
          ),
        );
        await tester.settleMotion();
        tester.state<_PageState>(find.byType(_Page)).open();
        await tester.settleMotion();
        await _press(tester, LogicalKeyboardKey.space);
        expect(pressed, 0);
      },
    );
  }

  testWidgets('a control keeps its node as a hand carries a copy off', (
    tester,
  ) async {
    final node = FocusNode(debugLabel: 'given');
    addTearDown(node.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MotionDragSource<String>(
                item: 'card',
                operations: const {MotionDragOperation.copy},
                child: _controls['a button']!(node),
              ),
              GlassButton(
                focusNode: after,
                onPressed: () {},
                child: const Text('After'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Do')),
    );
    await tester.pumpMotionFrames(40);
    for (var i = 0; i < 8; i++) {
      await finger.moveBy(const Offset(5, 5));
      await tester.pump(glassPumpStep);
    }
    expect(DragPlaces.of(tester.view).held, isNotNull);
    expect(find.text('Do'), findsNWidgets(2));
    await finger.up();
    await tester.settleMotion();
    after.requestFocus();
    await _press(tester, LogicalKeyboardKey.tab);
    expect(node.hasFocus, isTrue);
  });
}
