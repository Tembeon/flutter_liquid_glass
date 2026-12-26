import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/frames.dart';

void main() {
  late MotionSource from;
  late MotionSource to;
  late BuildContext page;
  late ScrollController scroll;
  var arrived = 0;

  setUp(() {
    from = MotionSource();
    to = MotionSource();
    scroll = ScrollController(initialScrollOffset: 100);
    arrived = 0;
  });
  tearDown(() => scroll.dispose());

  Widget place(MotionSource source) => Align(
    child: MotionSourceBox(
      source: source,
      child: const SizedBox.square(dimension: 40),
    ),
  );

  Widget app({bool reduceMotion = false, bool showsEnd = true}) => WidgetsApp(
    color: const Color(0xFFFFFFFF),
    builder: (context, _) => MotionTraitsOverride(
      reduceMotion: reduceMotion,
      child: Overlay(
        initialEntries: [
          OverlayEntry(
            builder: (context) => DefaultTextStyle(
              style: const TextStyle(fontSize: 21),
              child: Builder(
                builder: (context) {
                  page = context;
                  return ListView(
                    controller: scroll,
                    children: [
                      const SizedBox(height: 200),
                      place(from),
                      const SizedBox(height: 260),
                      if (showsEnd) place(to),
                      const SizedBox(height: 2000),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    ),
  );

  void fly({MotionPose Function(double way)? poseAt, double rise = 80}) =>
      showMotionFlight(
        page,
        from: from,
        to: to,
        rise: rise,
        poseAt: poseAt,
        animation: const TimingCurve.linear(duration: 0.5),
        onArrived: () => arrived++,
        child: const Text('*', key: Key('cheer')),
      );

  Offset at(WidgetTester tester) =>
      tester.getCenter(find.byKey(const Key('cheer')));

  testWidgets('it goes from the middle of one to the middle of the other, '
      'bends up on the way, and is gone', (tester) async {
    await tester.pumpWidget(app());
    final (start, end) = (from.geometry!.rect.center, to.geometry!.rect.center);
    expect(end - start, const Offset(0, 300));
    fly();
    await tester.pump();
    expect(at(tester), offsetMoreOrLessEquals(start, epsilon: 10));
    await tester.pump(const Duration(milliseconds: 250));
    expect(at(tester).dy, closeTo(start.dy + 150 - 80, 10));
    expect(arrived, 0);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(frame);
    expect(arrived, 1);
    expect(find.byKey(const Key('cheer')), findsNothing);
    expect(from.isHidden || to.isHidden, isFalse);
  });

  testWidgets('it goes along with a scroll in the frame of the scroll', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    fly(rise: 0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    for (var i = 0; i < 4; i++) {
      scroll.jumpTo(scroll.offset + 20);
      await tester.pump(frame);
      final (start, end) = (
        from.geometry!.rect.center.dy,
        to.geometry!.rect.center.dy,
      );
      final way = (at(tester).dy - start) / (end - start);
      expect(way, closeTo(0.4 + 0.032 * (i + 1), 0.005));
    }
    await untilRest(tester);
  });

  testWidgets('several fly at once, each to its own end', (tester) async {
    await tester.pumpWidget(app());
    fly();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    fly();
    await tester.pump(frame);
    expect(find.byKey(const Key('cheer')), findsNWidgets(2));
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(frame);
    expect(arrived, 1);
    expect(find.byKey(const Key('cheer')), findsOneWidget);
    await untilRest(tester);
    expect(arrived, 2);
  });

  testWidgets('it wears the text of the place it comes from, and builds '
      'nothing on the way', (tester) async {
    await tester.pumpWidget(app());
    var builds = 0;
    showMotionFlight(
      page,
      from: from,
      to: to,
      child: Builder(
        builder: (context) {
          builds++;
          expect(DefaultTextStyle.of(context).style.fontSize, 21);
          return const Text('*');
        },
      ),
    );
    await pumpFrames(tester, 20);
    expect(builds, 1);
    await untilRest(tester);
  });

  testWidgets('under Reduce Motion it shows at its end alone', (tester) async {
    await tester.pumpWidget(app(reduceMotion: true));
    fly();
    for (var i = 0; i < 12; i++) {
      await tester.pump(frame);
      expect(at(tester), to.geometry!.rect.center);
    }
    await untilRest(tester);
    expect(arrived, 1);
  });

  testWidgets('with no place to go to it has arrived', (tester) async {
    await tester.pumpWidget(app(showsEnd: false));
    fly();
    expect(arrived, 1);
    await tester.pump(frame);
    expect(find.byKey(const Key('cheer')), findsNothing);
  });

  testWidgets('a place that goes on the way is where it was, and an app that '
      'goes hears nothing', (tester) async {
    await tester.pumpWidget(app());
    fly(rise: 0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final before = at(tester);
    scroll.jumpTo(1800);
    await tester.pump(frame);
    expect((at(tester) - before).distance, lessThan(60));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(arrived, 0);
    expect(tester.takeException(), isNull);
  });
}
