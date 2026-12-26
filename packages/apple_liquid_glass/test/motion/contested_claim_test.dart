import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const double _holdSlop = 18;

/// A context menu's hold, which writes how the touch ended for it.
final class _Hold(final List<String> heard) extends LongPressInteraction {
  this
    : super(
        duration: 0.78,
        armAfter: 0.42,
        allowableMovement: const TravelLimit.distance(_holdSlop),
        contendsWithControls: true,
        onStart: (t) => heard.add('held'),
        onFail: (t) => heard.add('gave up'),
      );

  @override
  InteractionUpdate handle(InteractionInput input) {
    if (input is PointerCancelInput && input.pointer == pointer) {
      heard.add('lost');
    }
    return super.handle(input);
  }
}

/// A control whose thumb a finger drags along [axis].
final class _Thumb(final Axis axis) extends PressInteraction {
  @override
  Set<Axis> get dragAxes => {axis};
}

/// A drag that takes the controls inside its region and names no axis it
/// follows.
final class _AnyWay({super.onStart}) extends DragInteraction {
  this : super(slop: 4, contendsWithControls: true);

  @override
  Set<Axis> get dragAxes => const {};
}

Widget _region(List<Interaction> interactions, Widget child) =>
    InputRegion(interactions: interactions, child: child);

Widget _page(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(child: SizedBox(width: 400, height: 200, child: child)),
);

void main() {
  late List<String> heard;
  setUp(() => heard = []);

  List<Interaction> swipe({double slop = 25}) => [
    DragInteraction(
      axis: Axis.horizontal,
      slop: slop,
      onStart: (details) => heard.add('swiped'),
    ),
  ];
  PressInteraction press() => PressInteraction(
    onTap: (t) => heard.add('tapped'),
  );

  Future<TestGesture> drag(
    WidgetTester tester,
    Offset step, {
    required double travel,
  }) async {
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(InputRegion).last),
    );
    for (var gone = 0.0; gone < travel; gone += step.distance) {
      await finger.moveBy(step);
      await tester.pump(const Duration(milliseconds: 16));
    }
    return finger;
  }

  group('a control under a hold', () {
    for (final (name, nest) in [
      (
        'around the hold',
        (List<Interaction> swipe, List<Interaction> hold, Widget control) =>
            _region(swipe, _region(hold, control)),
      ),
      (
        'inside it',
        (List<Interaction> swipe, List<Interaction> hold, Widget control) =>
            _region(hold, _region(swipe, control)),
      ),
    ]) {
      testWidgets('holds the touch once the finger strays from the hold, '
          'against a swipe $name, however fast it goes', (tester) async {
        for (final step in [1.0, 7.0, 40.0]) {
          heard.clear();
          await tester.pumpWidget(
            _page(
              KeyedSubtree(
                key: UniqueKey(),
                child: nest(
                  swipe(),
                  [_Hold(heard)],
                  _region([press()], const SizedBox.expand()),
                ),
              ),
            ),
          );
          final finger = await drag(tester, Offset(step, 0), travel: 60);
          expect(heard, ['gave up'], reason: 'steps of $step');
          await finger.up();
          expect(heard, ['gave up', 'tapped'], reason: 'steps of $step');
        }
      });
    }

    testWidgets('holds it against a list that scrolls, as with no hold around '
        'it', (tester) async {
      for (final hold in [false, true]) {
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        final control = _region([
          PressInteraction(),
        ], const SizedBox.expand());
        await tester.pumpWidget(
          _page(
            ListView(
              key: UniqueKey(),
              controller: scroll,
              children: [
                SizedBox(
                  height: 100,
                  child: hold ? _region([_Hold(heard)], control) : control,
                ),
                const SizedBox(height: 2000),
              ],
            ),
          ),
        );
        final finger = await tester.startGesture(
          tester.getCenter(find.byType(InputRegion).last),
        );
        await tester.pump(const Duration(milliseconds: 200));
        for (var i = 0; i < 10; i++) {
          await finger.moveBy(const Offset(0, -7));
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(scroll.offset, 0, reason: 'a hold around it: $hold');
        await finger.up();
      }
    });

    testWidgets('that a drag moves holds it as soon as the finger drags it, '
        'also against a drag that starts before the hold gives up', (
      tester,
    ) async {
      for (final step in [1.0, 7.0, 40.0]) {
        heard.clear();
        await tester.pumpWidget(
          _page(
            KeyedSubtree(
              key: UniqueKey(),
              child: _region(
                swipe(slop: InteractionSession.panHysteresis),
                _region(
                  [_Hold(heard)],
                  _region([_Thumb(Axis.horizontal)], const SizedBox.expand()),
                ),
              ),
            ),
          ),
        );
        final finger = await drag(tester, Offset(step, 0), travel: 60);
        expect(heard, isNot(contains('swiped')), reason: 'steps of $step');
        await finger.up();
      }
    });

    testWidgets('leaves the touch to the hold once it is due, also where the '
        'frame that runs it comes with a move that strays', (tester) async {
      await tester.pumpWidget(
        _page(
          _region([
            _Hold(heard),
          ], _region([press()], const SizedBox.expand())),
        ),
      );
      final from = tester.getCenter(find.byType(InputRegion).last);
      final finger = await tester.startGesture(from);
      await finger.moveTo(
        from + const Offset(60, 0),
        timeStamp: const Duration(seconds: 1),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(heard, ['held']);
      await finger.up();
      expect(heard, ['held']);
    });
  });

  group('under a drag that contends', () {
    late bool pulled;
    setUp(() => pulled = false);

    Widget sheet(Widget child) => _page(
      _region([
        DragInteraction(
          axis: Axis.vertical,
          slop: 12,
          contendsWithControls: true,
          onStart: (details) => pulled = true,
        ),
      ], _region(swipe(), child)),
    );

    testWidgets('a control dragged across its way holds the touch, and one '
        'dragged along it does not', (tester) async {
      for (final (axis, way, taken) in [
        (Axis.horizontal, const Offset(7, 0), false),
        (Axis.horizontal, const Offset(0, 7), true),
        (Axis.vertical, const Offset(0, 7), true),
      ]) {
        pulled = false;
        heard.clear();
        await tester.pumpWidget(
          sheet(
            _region([_Thumb(axis)], SizedBox.expand(key: UniqueKey())),
          ),
        );
        final finger = await drag(tester, way, travel: 60);
        expect(pulled, taken, reason: 'a $axis thumb moved by $way');
        expect(heard, isEmpty, reason: 'a $axis thumb moved by $way');
        await finger.moveBy(const Offset(0, 60));
        expect(pulled, taken, reason: 'a $axis thumb moved by $way, then down');
        await finger.up();
      }
    });

    testWidgets('a control that no drag moves never holds it', (tester) async {
      await tester.pumpWidget(
        sheet(_region([press()], const SizedBox.expand())),
      );
      final finger = await drag(tester, const Offset(7, 0), travel: 21);
      await finger.moveBy(const Offset(0, 60));
      expect(pulled, isTrue);
      await finger.up();
      expect(heard, isEmpty);
    });

    testWidgets('one that names no axis it follows takes a dragged control at '
        'any speed', (tester) async {
      for (final step in [3.0, 10.0, 30.0]) {
        for (final way in const [Offset(1, 0), Offset(0, 1)]) {
          var dragged = false;
          await tester.pumpWidget(
            _page(
              _region(
                [_AnyWay(onStart: (_) => dragged = true)],
                _region([
                  _Thumb(Axis.horizontal),
                ], SizedBox.expand(key: UniqueKey())),
              ),
            ),
          );
          final finger = await drag(tester, way * step, travel: 60);
          expect(dragged, isTrue, reason: '$way by $step');
          await finger.up();
        }
      }
    });
  });

  test('contestedAxes: the axes a drag follows, both where it names none, and '
      'none for a hold or a pinch of two fingers', () {
    const both = {Axis.horizontal, Axis.vertical};
    LongPressInteraction hold({bool contends = true}) =>
        LongPressInteraction(contendsWithControls: contends);
    DragInteraction drag({bool contends = true}) =>
        DragInteraction(axis: Axis.vertical, contendsWithControls: contends);
    for (final (name, interaction, axes) in [
      ('a drag along an axis', drag(), const {Axis.vertical}),
      ('a drag any way', DragInteraction(contendsWithControls: true), both),
      ('one that names no axis', _AnyWay(), both),
      ('a hold', hold(), const <Axis>{}),
      ('a pinch', PinchInteraction(), const <Axis>{}),
      (
        'a pinch that one finger moves',
        PinchInteraction(movesWithOneFinger: () => true),
        both,
      ),
      ('a hold or a drag', hold().exclusively(drag()), const {Axis.vertical}),
      (
        'a hold or a drag that does not contend',
        hold().exclusively(drag(contends: false)),
        const <Axis>{},
      ),
      ('a hold, then a drag', hold().sequenced(drag()), const <Axis>{}),
      (
        'a hold that does not contend, then a drag',
        hold(contends: false).sequenced(drag()),
        const {Axis.vertical},
      ),
    ]) {
      expect(interaction.contestedAxes, axes, reason: name);
    }
  });

  group('contendsAt', () {
    PointerMoveInput moveTo(double x) => PointerMoveInput(
      time: 0.1,
      pointer: 1,
      position: Offset(x, 0),
      regionBox: const Rect.fromLTWH(0, 0, 100, 100),
    );
    const down = PointerDownInput(
      time: 0,
      pointer: 1,
      position: Offset.zero,
      regionSize: Size(100, 100),
    );

    test('a long press contends until the finger strays, alone, first of a '
        'sequence and in an exclusive pair', () {
      LongPressInteraction hold() => LongPressInteraction(
        allowableMovement: const TravelLimit.distance(18),
        contendsWithControls: true,
      );
      for (final (name, interaction) in [
        ('alone', hold()),
        ('sequenced', hold().sequenced(PressInteraction())),
        ('exclusive', hold().exclusively(PressInteraction())),
      ]) {
        interaction.handle(down);
        expect(interaction.contendsAt(moveTo(18)), isTrue, reason: name);
        expect(interaction.contendsAt(moveTo(19)), isFalse, reason: name);
      }
      expect(LongPressInteraction().contendsAt(moveTo(0)), isFalse);
    });

    test('a drag contends as long as it follows the touch', () {
      final drag = DragInteraction(contendsWithControls: true)..handle(down);
      expect(drag.contendsAt(moveTo(90)), isTrue);
    });
  });
}
