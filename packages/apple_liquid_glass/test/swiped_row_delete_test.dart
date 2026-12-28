import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/list_host.dart';
import 'support/painted_fills.dart';
import 'support/swipe_rows.dart';

const _red = Color(0xFFFF0000);
const _spring = Spring.response(0.5);

/// A list of notes, each a row that swipes on the actions [trailing] gives it
/// for the call that removes it.
class const _Notes({
  required final List<GlassSwipeAction> Function(VoidCallback remove) trailing,
  final bool sliver = false,
  final Map<String, GlassSwipeActionsController> controllers = const {},
}) extends StatefulWidget {
  @override
  State<_Notes> createState() => _NotesState();
}

class _NotesState() extends State<_Notes> {
  static final List<String> all = [
    for (var i = 0; i < 20; i++) String.fromCharCode(97 + i),
  ];

  List<String> notes = all;

  void change(List<String> next) =>
      withSpring(_spring, () => setState(() => notes = next));

  void remove(String note) => change([
    for (final other in notes)
      if (other != note) other,
  ]);

  Widget _row(String note) => GlassSwipeActions(
    key: ValueKey(note),
    controller: widget.controllers[note],
    trailing: widget.trailing(() => remove(note)),
    child: GlassListRow(title: Text(note)),
  );

  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: const Color(0xFF000000),
    builder: (context, _) => GlassTestScope(
      child: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: 402,
          child: widget.sliver
              ? CustomScrollView(
                  slivers: [
                    GlassSliverListSection(
                      ids: notes,
                      itemCount: notes.length,
                      itemBuilder: (context, i) => _row(notes[i]),
                    ),
                  ],
                )
              : ListView(
                  children: [
                    GlassListSection(
                      ids: notes,
                      children: [for (final note in notes) _row(note)],
                    ),
                  ],
                ),
        ),
      ),
    ),
  );
}

GlassSwipeAction _action(
  String title,
  VoidCallback onPressed, {
  bool destructive = true,
  Future<bool> Function()? confirm,
}) => GlassSwipeAction(
  title: title,
  destructive: destructive,
  backgroundColor: _red,
  confirm: confirm,
  onPressed: onPressed,
);

/// How far the content of the row b, the second, stands from its place.
double _moved(WidgetTester tester) =>
    tester.getTopLeft(find.text('b')).dx - tester.getTopLeft(find.text('a')).dx;

/// A finger pulls the row b [pull] points open, holds it and lets go.
Future<void> _swipe(WidgetTester tester, double pull) async {
  final row = tester.getRect(find.byType(GlassSwipeActions).at(1));
  final finger = await tester.startGesture(
    row.centerRight - const Offset(5, 0),
  );
  for (var i = 0; i < 10; i++) {
    await finger.moveBy(Offset(-pull / 10, 0));
    await tester.pump(glassPumpStep);
  }
  await tester.pump(swipeCatchUp);
  await finger.up();
}

/// Pumps frames until the row b is gone, each shown to [see].
Future<void> _untilGone(WidgetTester tester, void Function() see) async {
  for (var i = 0; i < 120; i++) {
    await tester.pump(glassPumpStep);
    if (find.text('b').evaluate().isEmpty) return;
    see();
  }
  fail('the row stays');
}

void main() {
  for (final sliver in [false, true]) {
    testWidgets('a tap on Delete in a ${sliver ? 'sliver' : 'box'} section '
        'stretches the button over the row, which goes on off its place as the '
        'rows below close up', (tester) async {
      await tester.pumpWidget(
        _Notes(
          sliver: sliver,
          trailing: (remove) => [_action('Delete', remove)],
        ),
      );
      final row = tester.getRect(find.byType(GlassSwipeActions).at(1));
      final view = tester.renderObject<RenderBox>(find.byType(_Notes));
      final top = tester.getTopLeft(find.text('c')).dy;
      Rect button() => paintedFills(view, _red).single.shown;
      // How far the content still stands in the row.
      double left() => math.max(_moved(tester), -row.width);

      await _swipe(tester, 120);
      await tester.settleMotion();
      final from = button().width;
      await tester.tap(find.text('Delete'));
      var content = left();
      var width = from;
      var closed = 0.0;
      for (var i = 0; i < 40; i++) {
        await tester.pump(glassPumpStep);
        closed = (top - tester.getTopLeft(find.text('c')).dy) / row.height;
        if (closed > 0.97) break;
        // The content goes on the way it was swiped, never back, and the
        // button grows into all the room it leaves.
        expect(left(), lessThanOrEqualTo(content + 0.01), reason: '$i');
        content = left();
        expect(button().width, greaterThanOrEqualTo(width - 0.01));
        width = button().width;
        expect(
          (width - from) / (row.width - 2 * 10 - from),
          closeTo(closed, 0.12),
          reason: 'frame $i',
        );
      }
      expect(closed, greaterThan(0.97));
      expect(width, greaterThan(row.width - 40));
      await tester.settleMotion();
      expect(find.text('b'), findsNothing);
      expect(paintedFills(view, _red), isEmpty);
    });
  }

  for (final (what, swipe, title, after) in const [
    ('a tap on Delete', 120.0, 'Delete', 100),
    ('a tap on Delete', 120.0, 'Delete', 300),
    ('a tap on Delete', 120.0, 'Delete', 800),
    ('a full swipe of Archive', 350.0, 'Archive', 200),
    ('a full swipe of Archive', 350.0, 'Archive', 24),
  ]) {
    testWidgets('a row that $what sent home goes on closing as its app deletes '
        'it $after ms later', (tester) async {
      await tester.pumpWidget(
        _Notes(
          trailing: (remove) => [
            _action(
              title,
              () => Timer(Duration(milliseconds: after), remove),
              destructive: title == 'Delete',
            ),
          ],
        ),
      );
      await _swipe(tester, swipe);
      if (title == 'Delete') {
        await tester.settleMotion();
        await tester.tap(find.text(title));
      }
      var moved = _moved(tester);
      expect(moved, lessThan(-50));
      // Delete first takes the row further off its place.
      var turned = title != 'Delete';
      await _untilGone(tester, () {
        final now = _moved(tester);
        turned = turned || now > moved + 0.01;
        if (turned) {
          expect(
            now,
            inInclusiveRange(moved - 0.01, 0.01),
            reason: 'after $moved',
          );
        }
        moved = now;
      });
      // Deleted at once, the rows below cover it before it is all the way home.
      expect(moved, closeTo(0, after <= 100 ? 15 : 5));
    });
  }

  for (final (moment, after, asks) in const [
    ('at once', 0, false),
    ('200 ms later', 200, false),
    ('after its confirm', 200, true),
  ]) {
    testWidgets("a full swipe keeps Delete's title at the button's edge until "
        'the row its app deletes $moment is gone', (tester) async {
      const wait = Duration(milliseconds: 200);
      await tester.pumpWidget(
        _Notes(
          trailing: (remove) => [
            _action(
              'Delete',
              after == 0 || asks ? remove : () => Timer(wait, remove),
              confirm: asks ? () => Future.delayed(wait, () => true) : null,
            ),
          ],
        ),
      );
      final view = tester.renderObject<RenderBox>(find.byType(_Notes));
      void see() => expect(
        tester.getTopLeft(find.text('Delete')).dx -
            paintedFills(view, _red).single.whole.left,
        moreOrLessEquals(16, epsilon: 0.1),
      );
      await _swipe(tester, 350);
      see();
      final height = tester.getSize(find.byType(GlassSwipeActions).at(1));
      await _untilGone(tester, () {
        // A row closed up to nothing draws no button.
        if (tester.getTopLeft(find.text('c')).dy -
                tester.getTopLeft(find.text('a')).dy >
            height.height * 1.1) {
          see();
        }
      });
    });
  }

  final gestures =
      <
        String,
        Future<void> Function(
          WidgetTester tester,
          Map<String, GlassSwipeActionsController> controllers,
        )
      >{
        'a touch outside it': (tester, _) => tester.tap(find.text('d')),
        'a scroll': (tester, _) async => unawaited(
          tester
              .state<ScrollableState>(find.byType(Scrollable))
              .position
              .animateTo(
                20,
                duration: const Duration(milliseconds: 100),
                curve: Curves.linear,
              ),
        ),
        'another row that opens': (_, controllers) async =>
            controllers['c']!.open(),
        'its controller that closes': (_, controllers) async =>
            controllers['b']!.close(),
        'its controller that opens': (_, controllers) async =>
            controllers['b']!.open(),
      };
  for (final MapEntry(key: what, value: act) in gestures.entries) {
    testWidgets('$what does not bring back a deleted row', (tester) async {
      final controllers = {
        for (final note in ['b', 'c']) note: GlassSwipeActionsController(),
      };
      for (final controller in controllers.values) {
        addTearDown(controller.dispose);
      }
      await tester.pumpWidget(
        _Notes(
          controllers: controllers,
          trailing: (remove) => [_action('Delete', remove)],
        ),
      );
      await _swipe(tester, 120);
      await tester.settleMotion();
      await tester.tap(find.text('Delete'));
      await tester.pumpMotionFrames(4);
      var moved = _moved(tester);
      expect(moved, lessThan(-150));
      await act(tester, controllers);
      await _untilGone(tester, () {
        expect(_moved(tester), lessThan(moved + 0.01));
        moved = _moved(tester);
      });
      expect(controllers['b']!.openSide, isNull);
    });
  }

  for (final yes in [true, false]) {
    testWidgets('a confirm that answers $yes for a row already deleted does '
        'not bring it back', (tester) async {
      final answer = Completer<bool>();
      var ran = 0;
      await tester.pumpWidget(
        _Notes(
          trailing: (_) => [
            _action('Delete', () => ran++, confirm: () => answer.future),
          ],
        ),
      );
      await _swipe(tester, 120);
      await tester.settleMotion();
      await tester.tap(find.text('Delete'));
      await tester.settleMotion();
      tester.state<_NotesState>(find.byType(_Notes)).remove('b');
      await tester.pumpMotionFrames(4);
      var moved = _moved(tester);
      expect(moved, lessThan(-150));
      answer.complete(yes);
      await _untilGone(tester, () {
        expect(_moved(tester), lessThan(moved + 0.01));
        moved = _moved(tester);
      });
      expect(ran, yes ? 1 : 0);
    });
  }

  testWidgets('a tapped Delete that asks takes the row away under its button, '
      'where the answer yes closes the rows below up over it', (tester) async {
    final answer = Completer<bool>();
    await tester.pumpWidget(
      _Notes(
        trailing: (remove) => [
          _action('Delete', remove, confirm: () => answer.future),
        ],
      ),
    );
    final view = tester.renderObject<RenderBox>(find.byType(_Notes));
    final row = tester.getRect(find.byType(GlassSwipeActions).at(1));
    final below = tester.getTopLeft(find.text('c')).dy;
    await _swipe(tester, 120);
    await tester.settleMotion();
    await tester.tap(find.text('Delete'));
    await tester.settleMotion();
    expect(_moved(tester), closeTo(-row.width, 0.5));
    expect(tester.getTopLeft(find.text('c')).dy, below);
    final button = paintedFills(view, _red).single.whole;
    expect(button.width, closeTo(row.width - 20, 0.5));
    expect(
      tester.getTopLeft(find.text('Delete')).dx - button.left,
      closeTo(16, 0.1),
    );
    answer.complete(true);
    var last = below;
    await _untilGone(tester, () {
      expect(_moved(tester), lessThan(-row.width + 0.5));
      expect(tester.getTopLeft(find.text('c')).dy, lessThan(last + 0.01));
      last = tester.getTopLeft(find.text('c')).dy;
    });
  });

  testWidgets('a row that comes back into its list as another row that had its '
      'controller goes has it again', (tester) async {
    final controller = GlassSwipeActionsController();
    addTearDown(controller.dispose);
    // Two sections, the note b in one of them.
    final first = ValueNotifier(true);
    addTearDown(first.dispose);
    GlassListSection section(List<String> notes) => GlassListSection(
      ids: notes,
      children: [
        for (final note in notes)
          GlassSwipeActions(
            key: ValueKey(note),
            controller: note == 'b' ? controller : null,
            trailing: [_action('Delete', () {})],
            child: GlassListRow(title: Text(note)),
          ),
      ],
    );
    await tester.pumpWidget(
      listHost(
        ValueListenableBuilder(
          valueListenable: first,
          builder: (context, first, _) => Column(
            children: [
              section(['a', if (first) 'b', 'c']),
              section(['d', if (!first) 'b', 'e']),
            ],
          ),
        ),
      ),
    );
    Future<void> move() async {
      withSpring(_spring, () => first.value = !first.value);
      await tester.pumpMotionFrames(3);
    }

    await move();
    await move();
    await tester.settleMotion();
    expect(find.text('b'), findsOneWidget);
    controller.open();
    await tester.settleMotion();
    expect(controller.openSide, GlassSwipeSide.trailing);
    expect(_moved(tester), lessThan(-50));
  });

  testWidgets('a deleted row that comes back on its way off closes', (
    tester,
  ) async {
    await tester.pumpWidget(
      _Notes(
        sliver: true,
        trailing: (remove) => [
          _action('Delete', remove),
          GlassSwipeAction(title: 'Flag', onPressed: () {}),
        ],
      ),
    );
    await _swipe(tester, 200);
    await tester.settleMotion();
    final open = _moved(tester);
    await tester.tap(find.text('Delete'));
    await tester.pumpMotionFrames(6);
    expect(_moved(tester), lessThan(open - 50));
    tester.state<_NotesState>(find.byType(_Notes)).change(_NotesState.all);
    await tester.settleMotion();
    expect(_moved(tester), closeTo(0, 0.5));
    await _swipe(tester, 200);
    await tester.settleMotion();
    expect(_moved(tester), closeTo(open, 0.5));
    expect(find.text('Flag'), findsOneWidget);
  });

  testWidgets('a row put back as its full swipe deletes it closes with the '
      'title where the swipe stood it, at the edge toward the row', (
    tester,
  ) async {
    await tester.pumpWidget(
      _Notes(trailing: (remove) => [_action('Delete', remove)]),
    );
    double inset() {
      final title = find.text('Delete');
      final button = find
          .ancestor(of: title, matching: find.byType(ClipRRect))
          .first;
      return tester.getTopLeft(title).dx - tester.getTopLeft(button).dx;
    }

    await _swipe(tester, 390);
    await tester.pumpMotionFrames(4);
    final stood = inset();
    expect(stood, moreOrLessEquals(16, epsilon: 0.1));
    tester.state<_NotesState>(find.byType(_Notes)).change(_NotesState.all);
    for (var moved = _moved(tester); moved < -120;) {
      // No further in, as the button scales out.
      expect(inset(), lessThan(stood + 0.01), reason: 'at $moved');
      await tester.pump(glassPumpStep);
      moved = _moved(tester);
    }
    await tester.settleMotion();
    expect(_moved(tester), closeTo(0, 0.5));
  });

  testWidgets(
    "a tap on an action that asks takes a full swipe's row from its "
    "finger, and leaves Delete's title at the button's edge until its strip",
    (
      tester,
    ) async {
      final asked = Completer<bool>();
      await tester.pumpWidget(
        _Notes(
          trailing: (_) => [
            _action('Delete', () {}, confirm: () => asked.future),
          ],
        ),
      );
      final view = tester.renderObject<RenderBox>(find.byType(_Notes));
      final row = tester.getRect(find.byType(GlassSwipeActions).at(1));
      final finger = await tester.startGesture(
        row.centerRight - const Offset(5, 0),
      );
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(const Offset(-36, 0));
        await tester.pump(glassPumpStep);
      }
      for (var i = 0; i < 30; i++) {
        await tester.pump(glassPumpStep);
      }
      double inset() =>
          tester.getTopLeft(find.text('Delete')).dx -
          paintedFills(view, _red).single.whole.left;
      final before = inset();
      expect(before, closeTo(16, 0.2));
      await tester.tap(find.text('Delete'));
      await tester.pump(glassPumpStep);
      await tester.pump(glassPumpStep);
      expect(_moved(tester), lessThan(-200));
      expect(inset(), closeTo(before, 0.5));
      await finger.up();
      asked.complete(false);
      await tester.settleMotion();
      expect(_moved(tester), 0);
    },
  );

  testWidgets('a row deleted as its list stops editing, which takes its '
      'Delete away, does not go off over an empty strip', (tester) async {
    var notes = ['a', 'b', 'c'];
    var editing = true;
    await tester.pumpWidget(
      listHost(
        StatefulBuilder(
          builder: (context, setState) => GlassListEditing(
            editing: editing,
            child: GlassListSection(
              ids: notes,
              children: [
                for (final note in notes)
                  GlassListRow(
                    key: ValueKey(note),
                    title: Text(note),
                    accessories: [
                      GlassListAccessory.delete(
                        onPressed: () => withSpring(
                          _spring,
                          () => setState(() {
                            notes = ['a', 'c'];
                            editing = false;
                          }),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    final row = tester.getRect(find.byType(GlassListRow).at(1));
    await tester.tapAt(row.centerLeft + const Offset(32, 0));
    await tester.settleMotion();
    var moved = _moved(tester);
    expect(moved, lessThan(-50));
    await tester.tap(find.text('Delete'));
    await _untilGone(tester, () {
      expect(_moved(tester), greaterThan(moved - 0.01));
      moved = _moved(tester);
    });
  });
}
