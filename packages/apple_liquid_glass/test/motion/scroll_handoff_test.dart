import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);

/// What a pull told its drag: `start`, `by` a translation, `end` at a
/// velocity.
typedef _Told = List<(String, Offset)>;

DragInteraction _drag(_Told told, {bool hearsCancel = false}) =>
    DragInteraction(
      onStart: (drag) => told.add(('start', drag.translation)),
      onUpdate: (drag) => told.add(('by', drag.translation)),
      onEnd: (drag) => told.add(('end', drag.velocity)),
      onCancel: hearsCancel ? (_) => told.add(('cancel', Offset.zero)) : null,
    );

/// A list of 40 rows of 50 points in a window of 600, whose drags go to a
/// drag that writes them down.
Future<ScrollHandoffController> _list(
  WidgetTester tester,
  _Told told, {
  bool Function()? isAway,
  bool reverse = false,
  Axis axis = Axis.vertical,
  TextDirection direction = TextDirection.ltr,
  int rows = 40,
  bool hearsCancel = false,
  ScrollPhysics physics = const ClampingScrollPhysics(),
  ScrollHandoffController? controller,
}) async {
  final scroll =
      controller ??
      ScrollHandoffController.drag(
        _drag(told, hearsCancel: hearsCancel),
        isAway: isAway,
      );
  if (controller == null) addTearDown(scroll.dispose);
  await tester.pumpWidget(
    Directionality(
      textDirection: direction,
      child: ListView.builder(
        controller: scroll,
        reverse: reverse,
        scrollDirection: axis,
        physics: physics,
        itemExtent: 50,
        itemCount: rows,
        itemBuilder: (context, i) => const SizedBox.expand(),
      ),
    ),
  );
  return scroll;
}

/// Moves a finger by each of [steps], a frame each.
Future<TestGesture> _move(
  WidgetTester tester,
  List<Offset> steps, {
  TestGesture? finger,
}) async {
  var at = Duration.zero;
  final moving = finger ?? await tester.startGesture(const Offset(400, 300));
  for (final step in steps) {
    await moving.moveBy(step, timeStamp: at += _frame);
    await tester.pump(_frame);
  }
  return moving;
}

/// A list that disposes of its controller as it goes, as an app's page does.
class const _Owns(final ScrollController controller) extends StatefulWidget {
  @override
  State<_Owns> createState() => _OwnsState();
}

class _OwnsState() extends State<_Owns> {
  @override
  void dispose() {
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: ListView.builder(
      controller: widget.controller,
      itemExtent: 50,
      itemCount: 40,
      itemBuilder: (context, i) => const SizedBox.expand(),
    ),
  );
}

void main() {
  testWidgets('a pull past the start of the content moves the drag, and the '
      'content scrolls once the finger is back where the pull began', (
    tester,
  ) async {
    final told = <(String, Offset)>[];
    final scroll = await _list(tester, told);
    final finger = await _move(tester, const [
      Offset(0, 20),
      Offset(0, 30),
      Offset(0, 10),
      Offset(0, -15),
    ]);
    expect(told, [
      ('start', Offset.zero),
      ('by', const Offset(0, 20)),
      ('by', const Offset(0, 50)),
      ('by', const Offset(0, 60)),
      ('by', const Offset(0, 45)),
    ]);
    expect(scroll.offset, 0);

    await _move(tester, const [Offset(0, -60)], finger: finger);
    expect(told.skip(5), [('by', Offset.zero), ('end', Offset.zero)]);
    expect(scroll.offset, 60);
    await finger.up();
    await tester.pump(const Duration(seconds: 1));
    expect(told.where((it) => it.$1 == 'end'), hasLength(1));
  });

  testWidgets('a drag inside the content scrolls it, and pulls once the '
      'content is at its start', (tester) async {
    final told = <(String, Offset)>[];
    final scroll = await _list(tester, told);
    scroll.jumpTo(50);
    await tester.pump();
    final finger = await _move(tester, const [
      Offset(0, 20),
      Offset(0, 30),
    ]);
    expect(told, isEmpty);
    expect(scroll.offset, 0);
    await _move(tester, const [Offset(0, 25)], finger: finger);
    expect(told.last, ('by', const Offset(0, 25)));
    await finger.up();
    await tester.pump();
    expect(told.last.$1, 'end');
  });

  testWidgets('a container away from its place takes the drag wherever the '
      'content stands, until it is home', (tester) async {
    final told = <(String, Offset)>[];
    var away = true;
    final scroll = await _list(tester, told, isAway: () => away);
    scroll.jumpTo(300);
    await tester.pump();
    final finger = await _move(tester, const [
      Offset(0, -20),
      Offset(0, -30),
    ]);
    expect(told.last, ('by', const Offset(0, -50)));
    expect(scroll.offset, 300);
    away = false;
    await _move(tester, const [Offset(0, -10)], finger: finger);
    expect(told.last, ('end', Offset.zero));
    expect(scroll.offset, 310);
    await finger.up();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets("a release has the finger's own velocity along every axis", (
    tester,
  ) async {
    for (final (axis, reverse, direction, way) in const [
      (Axis.vertical, false, TextDirection.ltr, Offset(0, 1)),
      (Axis.vertical, true, TextDirection.ltr, Offset(0, -1)),
      (Axis.horizontal, false, TextDirection.ltr, Offset(1, 0)),
      (Axis.horizontal, false, TextDirection.rtl, Offset(-1, 0)),
    ]) {
      final told = <(String, Offset)>[];
      await tester.pumpWidget(const SizedBox());
      await _list(
        tester,
        told,
        axis: axis,
        reverse: reverse,
        direction: direction,
      );
      final finger = await _move(tester, [
        for (var i = 0; i < 8; i++) way * 16,
      ]);
      await finger.up(timeStamp: _frame * 9);
      final (what, velocity) = told.last;
      expect(what, 'end');
      final speed = velocity.dx * way.dx + velocity.dy * way.dy;
      expect(speed, greaterThan(300), reason: '$axis $direction');
      expect(told[told.length - 2].$2, way * (16 * 8));
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('a list in the region of the drag it hands on to scrolls under a '
      'finger, and pulls only from its start', (tester) async {
    final told = <(String, Offset)>[];
    final drag = DragInteraction(
      axis: Axis.vertical,
      onStart: (drag) => told.add(('start', drag.translation)),
      onUpdate: (drag) => told.add(('by', drag.translation)),
      onEnd: (drag) => told.add(('end', drag.velocity)),
    );
    final scroll = ScrollHandoffController.drag(drag);
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: InputRegion(
          interactions: [drag],
          child: Column(
            children: [
              const SizedBox(
                height: 100,
                width: double.infinity,
                child: ColoredBox(color: Color(0xFF000000)),
              ),
              Expanded(
                child: ListView.builder(
                  controller: scroll,
                  physics: const ClampingScrollPhysics(),
                  itemExtent: 50,
                  itemCount: 40,
                  itemBuilder: (context, i) => const SizedBox.expand(),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    // Steps of a real finger: the drag's 10 points come before the list's 18.
    var finger = await _move(tester, List.filled(30, const Offset(0, -6)));
    await finger.up();
    await tester.pumpAndSettle();
    expect(told, isEmpty);
    expect(scroll.offset, greaterThan(100));

    final before = scroll.offset;
    finger = await _move(tester, List.filled(12, const Offset(0, 6)));
    expect(told, isEmpty);
    expect(scroll.offset, lessThan(before));
    await finger.up();
    await tester.pumpAndSettle();

    // From the start the list hands on.
    scroll.jumpTo(0);
    finger = await _move(tester, List.filled(12, const Offset(0, 6)));
    expect(told.first.$1, 'start');
    expect(scroll.offset, 0);
    await finger.up();
    expect(told.last.$1, 'end');
    expect(told.where((call) => call.$1 == 'start'), hasLength(1));
    told.clear();

    // Beside the list the drag starts as it always does.
    final header = await tester.startGesture(const Offset(400, 50));
    finger = await _move(
      tester,
      List.filled(2, const Offset(0, 6)),
      finger: header,
    );
    expect(told.single, ('start', const Offset(0, 2)));
    await finger.up();
  });

  testWidgets('a drag after a hold on a list follows the finger from its first '
      'point', (tester) async {
    final told = <Offset>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: InputRegion(
          interactions: [
            LongPressInteraction(armAfter: 0.2).sequenced(
              DragInteraction(
                axis: Axis.vertical,
                slop: 0,
                onStart: (drag) => told.add(drag.translation),
              ),
            ),
          ],
          child: ListView.builder(
            itemExtent: 50,
            itemCount: 40,
            itemBuilder: (context, i) => const SizedBox.expand(),
          ),
        ),
      ),
    );
    final finger = await tester.startGesture(const Offset(400, 300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await finger.moveBy(const Offset(0, 4));
    await tester.pump(_frame);
    expect(told, [const Offset(0, 4)]);
    await finger.up();
  });

  testWidgets('content that fits hands its drags on too', (tester) async {
    final told = <(String, Offset)>[];
    await _list(tester, told, rows: 2);
    final finger = await _move(tester, const [Offset(0, 20), Offset(0, 30)]);
    expect(told.last, ('by', const Offset(0, 50)));
    await finger.up();
    await tester.pump(const Duration(seconds: 1));
    expect(told.where((it) => it.$1 == 'end'), hasLength(1));
  });

  testWidgets('a list the app scrolls or takes away under the finger cancels '
      'the pull, or ends it at no speed for a drag that hears no cancel', (
    tester,
  ) async {
    for (final hearsCancel in [true, false]) {
      for (final goes in [true, false]) {
        final told = <(String, Offset)>[];
        await tester.pumpWidget(const SizedBox());
        final scroll = await _list(tester, told, hearsCancel: hearsCancel);
        final finger = await _move(tester, const [
          Offset(0, 20),
          Offset(0, 30),
        ]);
        expect(told.last, ('by', const Offset(0, 50)));
        if (goes) {
          await tester.pumpWidget(const SizedBox());
        } else {
          scroll.jumpTo(100);
        }
        await tester.pump();
        expect(told.last, (hearsCancel ? 'cancel' : 'end', Offset.zero));
        final ended = told.length;
        await finger.up();
        await tester.pump(const Duration(seconds: 1));
        expect(told, hasLength(ended));
      }
    }
  });

  testWidgets('a pull goes on in a list given other physics under the finger', (
    tester,
  ) async {
    final told = <(String, Offset)>[];
    final scroll = await _list(tester, told, hearsCancel: true);
    final finger = await _move(tester, const [Offset(0, 30), Offset(0, 20)]);
    final before = told.last.$2.dy;
    expect(before, greaterThan(0));
    final position = scroll.position;
    await _list(
      tester,
      told,
      controller: scroll,
      physics: const BouncingScrollPhysics(),
    );
    expect(scroll.position, isNot(same(position)));
    await _move(tester, const [Offset(0, 20)], finger: finger);
    expect(told.last, ('by', Offset(0, before + 20)));
    await _move(tester, const [Offset(0, -10)], finger: finger);
    expect(told.last, ('by', Offset(0, before + 10)));
    expect(scroll.offset, 0);
    await finger.up();
    await tester.pumpAndSettle();
    expect([for (final (what, _) in told) what].where((w) => w != 'by'), [
      'start',
      'end',
    ]);
  });

  testWidgets('a pull whose list the app scrolls in a build ends as that frame '
      'does, where the app may set its state', (tester) async {
    final told = <String>[];
    late StateSetter setState;
    late StateSetter rebuildList;
    var jumps = false;
    final scroll = ScrollHandoffController.drag(
      DragInteraction(
        onStart: (_) => told.add('start'),
        onCancel: (_) => setState(() => told.add('cancel')),
      ),
    );
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            StatefulBuilder(
              builder: (context, set) {
                setState = set;
                return const SizedBox();
              },
            ),
            Expanded(
              child: StatefulBuilder(
                builder: (context, set) {
                  rebuildList = set;
                  if (jumps) scroll.jumpTo(100);
                  jumps = false;
                  return ListView.builder(
                    controller: scroll,
                    itemExtent: 50,
                    itemCount: 40,
                    itemBuilder: (context, i) => const SizedBox.expand(),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    final finger = await _move(tester, const [Offset(0, 20), Offset(0, 30)]);
    rebuildList(() => jumps = true);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(told, ['start', 'cancel']);
    await finger.up();
    await tester.pump(const Duration(seconds: 1));
    expect(told, ['start', 'cancel']);
  });

  testWidgets('a pull whose list goes with the state that made its controller '
      'tells its cancel', (tester) async {
    final told = <(String, Offset)>[];
    final scroll = ScrollHandoffController.drag(
      _drag(told, hearsCancel: true),
    );
    await tester.pumpWidget(_Owns(scroll));
    final finger = await _move(tester, const [Offset(0, 20), Offset(0, 30)]);
    expect(told.last, ('by', const Offset(0, 50)));
    await tester.pumpWidget(const SizedBox());
    expect(told.last, ('cancel', Offset.zero));
    await finger.up();
  });

  testWidgets('a pull whose start throws goes on, and ends', (tester) async {
    final told = <String>[];
    final scroll = ScrollHandoffController.drag(
      DragInteraction(
        onStart: (_) => throw StateError('the app'),
        onUpdate: (_) => told.add('by'),
        onEnd: (_) => told.add('end'),
      ),
    );
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListView.builder(
          controller: scroll,
          itemExtent: 50,
          itemCount: 40,
          itemBuilder: (context, i) => const SizedBox.expand(),
        ),
      ),
    );
    final finger = await _move(tester, const [Offset(0, 20), Offset(0, 30)]);
    expect(tester.takeException(), isStateError);
    await finger.up();
    await tester.pump(const Duration(seconds: 1));
    expect(told, ['by', 'by', 'end']);
  });
}
