import 'dart:ui' show SceneBuilder;

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drawn.dart'
    show MotionTransitionLayerInternal;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/drags.dart';

final _follower = find.byKey(const Key('follower'));

/// Two lists side by side, whose card "a" has [part] beside its name.
class const _Lists({required final Widget part}) extends StatefulWidget {
  @override
  State<_Lists> createState() => _ListsState();
}

class _ListsState() extends State<_Lists> {
  final lists = [
    ['a', 'b', 'c'],
    ['x'],
  ];

  Widget _list(int at) => Expanded(
    child: CustomScrollView(
      slivers: [
        SliverMotionDragList<String>(
          items: lists[at],
          itemBuilder: (_, name) => SizedBox(
            height: 60,
            child: Row(children: [Text(name), if (name == 'a') widget.part]),
          ),
          onDrop: (drop) => setState(() {
            for (final (i, names) in lists.indexed) {
              lists[i] = drop.outOf(names);
            }
            lists[at] = drop.into(lists[at]);
          }),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Row(children: [_list(0), _list(1)]);
}

/// Shows a follower of [link], over the app from now on.
void _follow(WidgetTester tester, LayerLink link) {
  final entry = OverlayEntry(
    builder: (_) => Positioned(
      left: 0,
      top: 0,
      child: CompositedTransformFollower(
        link: link,
        showWhenUnlinked: false,
        child: const ColoredBox(
          key: Key('follower'),
          color: Color(0xFF00FF00),
          child: SizedBox.square(dimension: 20),
        ),
      ),
    ),
  );
  tester.state<OverlayState>(find.byType(Overlay).first).insert(entry);
  addTearDown(() {
    entry
      ..remove()
      ..dispose();
  });
}

void main() {
  testWidgets('what follows a part of a card is gone while a hand has the '
      'card, and follows it where it was put', (tester) async {
    final link = LayerLink();
    await tester.pumpWidget(
      dragApp(
        _Lists(
          part: CompositedTransformTarget(
            link: link,
            child: const SizedBox.square(key: Key('part'), dimension: 20),
          ),
        ),
      ),
    );
    _follow(tester, link);
    await tester.pumpAndSettle(dragFrame);
    final part = find.byKey(const Key('part'));
    expect(tester.getRect(_follower), tester.getRect(part));

    for (final to in [const Offset(600, 200), const Offset(20, 150)]) {
      final from = dragCenter(tester, 'a');
      final before = tester.getRect(part);
      final finger = await liftThing(tester, 'a');
      expect(_follower.hitTestable(), findsNothing);
      await carryThing(tester, finger, from, to);
      expect(_follower.hitTestable(), findsNothing);
      await finger.up();
      await tester.pumpAndSettle(dragFrame);
      expectDragRest(tester);
      expect(tester.getRect(part), isNot(before));
      expect(_follower.hitTestable(), findsOneWidget);
      expect(tester.getRect(_follower), tester.getRect(part));
    }
  });

  testWidgets('what follows a part of a card inside of it follows it in the '
      'hand', (tester) async {
    final link = LayerLink();
    await tester.pumpWidget(
      dragApp(
        _Lists(
          part: Stack(
            children: [
              CompositedTransformTarget(
                link: link,
                child: const SizedBox.square(dimension: 20),
              ),
              CompositedTransformFollower(
                link: link,
                showWhenUnlinked: false,
                offset: const Offset(5, 5),
                child: const SizedBox.square(
                  key: Key('follower'),
                  dimension: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final beside = tester.getCenter(_follower) - dragCenter(tester, 'a');
    final from = dragCenter(tester, 'a');
    final finger = await liftThing(tester, 'a');
    await carryThing(tester, finger, from, const Offset(300, 300));
    final follower = tester.renderObject<RenderBox>(_follower);
    expect(link.leader, isNotNull);
    final carried =
        follower.localToGlobal(follower.size.center(Offset.zero)) -
        dragCenter(tester, 'a');
    expect(carried.dx, moreOrLessEquals(beside.dx, epsilon: 2));
    expect(carried.dy, moreOrLessEquals(beside.dy, epsilon: 2));
    await finger.up();
    await tester.pumpAndSettle(dragFrame);
    expectDragRest(tester);
  });

  test('a part leads by its link again once the carried layer has lost it, or '
      'is lost itself', () {
    for (final losesPart in [true, false]) {
      final link = LayerLink();
      final part = LeaderLayer(link: link);
      final carried = MotionTransitionLayer()..leadsOutside = false;
      final root = TransformLayer(transform: Matrix4.identity());
      root
        ..attach(root)
        ..append(carried);
      carried.append(part);
      root.buildScene(SceneBuilder()).dispose();
      expect(link.leader, isNull);

      final held = LayerHandle<LeaderLayer>(part);
      root.append(part..remove());
      if (!losesPart) carried.remove();
      root.buildScene(SceneBuilder()).dispose();
      expect(link.leader, part);
      root.detach();
      held.layer = null;
    }
  });

  testWidgets('a card with a field that has the focus is carried without the '
      'handles of its selection, and has them again where it was put', (
    tester,
  ) async {
    final text = TextEditingController(text: 'hello world');
    final focus = FocusNode();
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      dragApp(
        _Lists(
          part: SizedBox(
            width: 200,
            child: EditableText(
              controller: text,
              focusNode: focus,
              style: const TextStyle(fontSize: 16),
              cursorColor: const Color(0xFF0000FF),
              backgroundCursorColor: const Color(0xFF000000),
              selectionControls: emptyTextSelectionControls,
              showSelectionHandles: true,
            ),
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    final field = tester.state<EditableTextState>(find.byType(EditableText));
    field.userUpdateTextEditingValue(
      text.value.copyWith(
        selection: const TextSelection(baseOffset: 0, extentOffset: 5),
      ),
      SelectionChangedCause.longPress,
    );
    await tester.pump(const Duration(milliseconds: 500));

    // The handles in sight, from the corner of the field.
    List<Offset> handles() => [
      for (final handle in tester.renderObjectList<RenderFollowerLayer>(
        find.byWidgetPredicate((w) => w is CompositedTransformFollower),
      ))
        if (handle.link.leader != null)
          MatrixUtils.transformPoint(
                handle.getCurrentTransform(),
                Offset.zero,
              ) -
              tester.getTopLeft(find.byType(EditableText)),
    ];
    final [start, end] = handles();

    final from = dragCenter(tester, 'a');
    final finger = await liftThing(tester, 'a');
    expect(handles(), isEmpty);
    await carryThing(tester, finger, from, const Offset(20, 150));
    // Its caret and the platform change it in the hand.
    field.userUpdateTextEditingValue(
      text.value.copyWith(
        selection: const TextSelection(baseOffset: 0, extentOffset: 8),
      ),
      SelectionChangedCause.keyboard,
    );
    for (var i = 0; i < 40; i++) {
      await tester.pump(dragFrame);
      expect(handles(), isEmpty);
    }
    expect(focus.hasFocus, isTrue);

    await finger.up();
    for (var i = 0; i < 60; i++) {
      await tester.pump(dragFrame);
    }
    expect(dragPlaces(tester).running, isEmpty);
    expect(focus.hasFocus, isTrue);
    final [startNow, endNow] = handles();
    expect(startNow, offsetMoreOrLessEquals(start));
    expect(endNow.dx, greaterThan(end.dx));
    expect(endNow.dy, moreOrLessEquals(end.dy));
  });
}
