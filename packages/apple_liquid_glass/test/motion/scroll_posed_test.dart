import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/described.dart';
import 'fixtures/frames.dart';

final Map<int, MotionScrollPlace> _places = {};

Widget _list(
  ScrollController controller, {
  Axis axis = Axis.vertical,
  TextDirection textDirection = TextDirection.ltr,
  bool reduceMotion = false,
  bool lazy = true,
  bool reverse = false,
  double first = 100,
  AlignmentGeometry alignment = Alignment.center,
  MotionPose Function(MotionScrollPlace place)? poseAt,
}) {
  Widget item(int i) => MotionScrollPosed(
    alignment: alignment,
    poseAt: (place) {
      _places[i] = place;
      return poseAt?.call(place) ?? MotionPose.identity;
    },
    child: SizedBox.square(
      key: ValueKey(i),
      dimension: i == 0 ? first : 100,
      child: const ColoredBox(color: Color(0xFF2060FF)),
    ),
  );
  return Directionality(
    textDirection: textDirection,
    child: MotionTraitsOverride(
      reduceMotion: reduceMotion,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox.square(
          dimension: 300,
          child: lazy
              ? ListView.builder(
                  controller: controller,
                  scrollDirection: axis,
                  reverse: reverse,
                  itemCount: 20,
                  itemBuilder: (context, i) => Center(child: item(i)),
                )
              : SingleChildScrollView(
                  controller: controller,
                  scrollDirection: axis,
                  child: Flex(
                    direction: axis,
                    children: [for (var i = 0; i < 20; i++) item(i)],
                  ),
                ),
        ),
      ),
    ),
  );
}

void main() {
  late ScrollController controller;
  setUp(() {
    _places.clear();
    controller = ScrollController();
  });
  tearDown(() => controller.dispose());

  for (final lazy in [true, false]) {
    testWidgets('it knows its place in the frame that draws it, in a '
        '${lazy ? 'lazy list' : 'column that scrolls'}', (tester) async {
      await tester.pumpWidget(_list(controller, lazy: lazy));
      expect(_places[0]!.phase, 0);
      expect(_places[0]!.center, closeTo(-2 / 3, 1e-9));
      expect(_places[1]!.center, closeTo(0, 1e-9));
      expect(_places[1]!.away, closeTo(0, 1e-9));
      expect(_places[3]!.phase, 1);

      controller.jumpTo(25);
      await tester.pump();
      expect(_places[0]!.phase, closeTo(-0.25, 1e-9));
      expect(_places[1]!.phase, 0);
      expect(_places[3]!.phase, closeTo(0.75, 1e-9));
    });
  }

  testWidgets('a scroll builds and paints none of the items', (tester) async {
    await tester.pumpWidget(
      _list(
        controller,
        poseAt: (place) => MotionPose(scale: 1 - 0.2 * place.away),
      ),
    );
    final layer =
        tester.renderObject(find.byType(MotionScrollPosed).at(1)).debugLayer!
            as MotionTransitionLayer;
    expect(layer.total.getMaxScaleOnAxis(), 1);
    final rebuilt = <Widget>[];
    debugOnRebuildDirtyWidget = (element, _) => rebuilt.add(element.widget);
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    controller.jumpTo(75);
    await tester.pump();
    debugOnRebuildDirtyWidget = null;
    expect(rebuilt.whereType<SizedBox>(), isEmpty);
    expect(
      tester.renderObject(find.byType(MotionScrollPosed).at(1)).debugLayer,
      same(layer),
    );
    expect(layer.total.entry(0, 0), closeTo(0.9, 1e-9));
  });

  testWidgets('it follows a neighbor that grows without a scroll', (
    tester,
  ) async {
    await tester.pumpWidget(_list(controller));
    await tester.pumpWidget(_list(controller, first: 150));
    expect(_places[1]!.center, closeTo(1 / 3, 1e-9));
  });

  testWidgets('from right to left the start is the right, and a move along '
      'the scroll turns with it', (tester) async {
    await tester.pumpWidget(
      _list(
        controller,
        axis: Axis.horizontal,
        textDirection: TextDirection.rtl,
        poseAt: (place) => MotionPose(offset: place.along(10)),
      ),
    );
    expect(_places[0]!.center, closeTo(-2 / 3, 1e-9));
    expect(tester.getTopLeft(find.byKey(const ValueKey(0))).dx, 190);
    controller.jumpTo(50);
    await tester.pump();
    expect(_places[0]!.phase, closeTo(-0.5, 1e-9));
  });

  testWidgets('in a list that grows up the start is the bottom', (
    tester,
  ) async {
    await tester.pumpWidget(
      _list(
        controller,
        reverse: true,
        poseAt: (place) => MotionPose(offset: place.along(10)),
      ),
    );
    expect(_places[0]!.center, closeTo(-2 / 3, 1e-9));
    expect(tester.getTopLeft(find.byKey(const ValueKey(0))).dy, 190);
    controller.jumpTo(50);
    await tester.pump();
    expect(_places[0]!.phase, closeTo(-0.5, 1e-9));
    expect(_places[3]!.phase, closeTo(0.5, 1e-9));
  });

  testWidgets('the point it turns about follows the direction of the text', (
    tester,
  ) async {
    Rect first() => tester.getRect(find.byKey(const ValueKey(0)));
    for (final (direction, left) in [
      (TextDirection.ltr, 100.0),
      (TextDirection.rtl, 150.0),
    ]) {
      await tester.pumpWidget(
        _list(
          controller,
          textDirection: direction,
          alignment: AlignmentDirectional.centerStart,
          poseAt: (_) => const MotionPose(scale: 0.5),
        ),
      );
      expect(first().left, left, reason: '$direction');
      expect(first().width, 50);
    }
  });

  testWidgets('an item larger than the view shows while it fills it', (
    tester,
  ) async {
    await tester.pumpWidget(_list(controller, lazy: false, first: 900));
    for (final (pixels, phase) in [
      (0.0, 0.0),
      (300.0, 0.0),
      (600.0, 0.0),
      (750.0, -0.5),
      (900.0, -1.0),
    ]) {
      controller.jumpTo(pixels);
      await tester.pump();
      expect(_places[0]!.phase, closeTo(phase, 1e-9), reason: '$pixels');
    }
  });

  testWidgets('under Reduce Motion it wears the opacity alone', (tester) async {
    await tester.pumpWidget(
      _list(
        controller,
        reduceMotion: true,
        poseAt: (_) => const MotionPose(offset: Offset(0, 40), opacity: 0.5),
      ),
    );
    expect(tester.getTopLeft(find.byKey(const ValueKey(0))).dy, 0);
    final layer =
        tester.renderObject(find.byType(MotionScrollPosed).first).debugLayer!
            as MotionTransitionLayer;
    expect(layer.alpha, 128);
  });

  testWidgets('it takes touches where it is drawn', (tester) async {
    await tester.pumpWidget(
      _list(
        controller,
        poseAt: (_) => const MotionPose(offset: Offset(0, 40)),
      ),
    );
    final item = tester.renderObject(find.byKey(const ValueKey(0)));
    bool hit(double y) => tester
        .hitTestOnBinding(Offset(150, y))
        .path
        .any((entry) => entry.target == item);
    expect(hit(20), isFalse);
    expect(hit(60), isTrue);
  });

  testWidgets('outside a scroll view it stands in the middle, and asks for no '
      'frames', (tester) async {
    MotionScrollPlace? seen;
    await tester.pumpWidget(
      MotionScrollPosed(
        poseAt: (place) {
          seen = place;
          return MotionPose.identity;
        },
      ),
    );
    expect(seen, const MotionScrollPlace(phase: 0, center: 0));
    expect(await framesDrawn(tester), 0);
  });

  testWidgets('it follows the scroll view of its axis', (tester) async {
    final pages = PageController();
    addTearDown(pages.dispose);
    late MotionScrollPlace seen;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: PageView(
          controller: pages,
          children: [
            ListView(
              controller: controller,
              children: [
                MotionScrollPosed(
                  axis: Axis.horizontal,
                  poseAt: (place) {
                    seen = place;
                    return MotionPose.identity;
                  },
                  child: const SizedBox(height: 900),
                ),
              ],
            ),
            const SizedBox(),
          ],
        ),
      ),
    );
    controller.jumpTo(100);
    await tester.pump();
    expect(seen.phase, 0);
    pages.jumpTo(400);
    await tester.pump();
    expect(seen.phase, closeTo(-0.5, 1e-9));
  });

  test('describes itself', () {
    expect(
      described(
        MotionScrollPosed(
          axis: Axis.horizontal,
          poseAt: (_) => MotionPose.identity,
        ),
      ).join('\n'),
      contains('axis: horizontal'),
    );
    expect(
      '${const MotionScrollPlace(phase: 0.5, center: 1)}',
      'MotionScrollPlace(phase: 0.5, center: 1.0, direction: down)',
    );
  });
}
