import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget control) => MediaQuery(
  data: const MediaQueryData(
    size: Size(402, 874),
    padding: EdgeInsets.only(top: 62, bottom: 34),
  ),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: GlassScope(
      renderer: const FlatGlassRenderer(),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          control,
          SliverList.builder(
            itemCount: 40,
            itemBuilder: (context, i) => SizedBox(
              key: ValueKey(i),
              height: 44,
              child: Text('Row $i'),
            ),
          ),
        ],
      ),
    ),
  ),
);

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(402, 874) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

double _top(WidgetTester tester) =>
    tester.getTopLeft(find.byKey(const ValueKey(0))).dy;

ScrollPosition _position(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable)).position;

RenderSliver _sliver(WidgetTester tester) =>
    tester.renderObject<RenderSliver>(find.byType(GlassSliverRefreshControl));

Future<void> _settle(WidgetTester tester, [int frames = 90]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<TestGesture> _pull(WidgetTester tester, double by) async {
  final gesture = await tester.startGesture(const Offset(201, 300));
  for (var moved = 0.0; moved < by; moved += 20) {
    await gesture.moveBy(const Offset(0, 20));
    await tester.pump(const Duration(milliseconds: 16));
  }
  return gesture;
}

// The angle of the first tick the control draws.
double _tickAngle(WidgetTester tester) {
  double? angle;
  expect(
    find
        .descendant(
          of: find.byType(GlassSliverRefreshControl),
          matching: find.byType(CustomPaint),
        )
        .first,
    paints..something((method, arguments) {
      if (method != #rotate) return false;
      angle = arguments.first! as double;
      return true;
    }),
  );
  return angle!;
}

void main() {
  setUp(MotionClock.debugReset);

  late GlassRefreshController controller;
  late List<SchedulerPhase> heard;

  setUp(() {
    controller = GlassRefreshController();
    heard = [];
    controller.addListener(
      () => heard.add(SchedulerBinding.instance.schedulerPhase),
    );
  });

  tearDown(() => controller.dispose());

  testWidgets('beginRefreshing holds the control and spins it above what '
      'shows: the content does not move and onRefresh does not run', (
    tester,
  ) async {
    await _phone(tester);
    var refreshes = 0;
    await tester.pumpWidget(
      _app(
        GlassSliverRefreshControl(
          controller: controller,
          onRefresh: () async => refreshes++,
        ),
      ),
    );
    expect(_top(tester), 62);
    controller.beginRefreshing();
    expect(controller.isRefreshing, isTrue);
    expect(heard, hasLength(1));
    await tester.pump();
    expect(_sliver(tester).geometry!.scrollExtent, 62 + 60);
    expect(_position(tester).pixels, 60);
    expect(_top(tester), 62);
    expect(find.byType(GlassSliverRefreshControl), isNot(paints..rrect()));
    await _settle(tester);
    expect(_top(tester), 62);
    expect(refreshes, 0);

    _position(tester).jumpTo(0);
    await tester.pump();
    expect(_top(tester), 62 + 60);
    final angle = _tickAngle(tester);
    await tester.pump(const Duration(milliseconds: 125));
    expect(_tickAngle(tester), isNot(moreOrLessEquals(angle)));
    expect(refreshes, 0);
    expect(heard, hasLength(1));
  });

  testWidgets('endRefreshing stops the refresh at once and runs the '
      'measured end: the content goes back over the control in 0.33 s', (
    tester,
  ) async {
    await _phone(tester);
    await tester.pumpWidget(
      _app(GlassSliverRefreshControl(controller: controller)),
    );
    controller.beginRefreshing();
    await tester.pump();
    _position(tester).jumpTo(0);
    await _settle(tester, 10);
    expect(_top(tester), 62 + 60);

    controller.endRefreshing();
    expect(controller.isRefreshing, isFalse);
    expect(heard, hasLength(2));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 165));
    expect(_top(tester), inExclusiveRange(62, 122));
    await _settle(tester, 30);
    expect(_top(tester), 62);
    expect(_position(tester).pixels, 0);
    expect(_sliver(tester).geometry!.scrollExtent, 62);
    expect(find.byType(GlassSliverRefreshControl), isNot(paints..rrect()));
  });

  testWidgets('a pull tells the controller once, after the frame, and the '
      'end of onRefresh tells it again', (tester) async {
    await _phone(tester);
    final done = Completer<void>();
    await tester.pumpWidget(
      _app(
        GlassSliverRefreshControl(
          controller: controller,
          onRefresh: () => done.future,
        ),
      ),
    );
    expect(controller.isRefreshing, isFalse);
    final gesture = await _pull(tester, 700);
    expect(controller.isRefreshing, isTrue);
    expect(heard, [SchedulerPhase.idle]);
    await gesture.up();
    await _settle(tester);
    expect(heard, hasLength(1));

    done.complete();
    await tester.pump();
    expect(controller.isRefreshing, isFalse);
    expect(heard, [SchedulerPhase.idle, SchedulerPhase.idle]);
    await _settle(tester, 30);
    expect(_top(tester), 62);
  });

  testWidgets('a pull with a controller and no onRefresh holds until the '
      'controller ends it', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(
      _app(GlassSliverRefreshControl(controller: controller)),
    );
    final gesture = await _pull(tester, 700);
    await gesture.up();
    await _settle(tester);
    expect(controller.isRefreshing, isTrue);
    expect(_top(tester), moreOrLessEquals(62 + 60, epsilon: 0.5));
    await _settle(tester, 180);
    expect(controller.isRefreshing, isTrue);
    expect(_top(tester), moreOrLessEquals(62 + 60, epsilon: 0.5));

    controller.endRefreshing();
    await _settle(tester, 30);
    expect(controller.isRefreshing, isFalse);
    expect(_top(tester), 62);
  });

  testWidgets('the core draws what its builder returns and builds it as the '
      'control starts refreshing, not in every frame of the spin', (
    tester,
  ) async {
    await _phone(tester);
    var builds = 0;
    late GlassRefreshDetails details;
    await tester.pumpWidget(
      _app(
        RawGlassSliverRefreshControl(
          extent: 60,
          controller: controller,
          builder: (context, given) {
            builds++;
            details = given;
            return const Center(child: Text('Fetching'));
          },
        ),
      ),
    );
    expect(builds, 1);
    expect(details.refreshing, isFalse);
    expect(details.reveal.value, 0);

    controller.beginRefreshing();
    await tester.pump();
    _position(tester).jumpTo(0);
    await tester.pump();
    expect(builds, 2);
    expect(details.refreshing, isTrue);
    expect(details.reveal.value, 1);
    expect(details.spin.value.spinning, isTrue);
    expect(
      find.byType(RawGlassSliverRefreshControl),
      paints..paragraph(),
      reason: "the builder's text shows under the inset",
    );
    expect(find.text('Fetching'), findsOneWidget);

    var spun = 0;
    void spin() => spun++;
    details.spin.addListener(spin);
    addTearDown(() => details.spin.removeListener(spin));
    final turns = details.spin.value.turns;
    await _settle(tester, 30);
    expect(spun, greaterThan(4));
    expect(details.spin.value.turns, greaterThan(turns));
    expect(builds, 2);
  });

  testWidgets('a listener that begins a refresh as it hears the end keeps '
      'the control held: the end scroll gives back no height', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(
      _app(GlassSliverRefreshControl(controller: controller)),
    );
    controller.beginRefreshing();
    await tester.pump();
    _position(tester).jumpTo(0);
    await _settle(tester, 10);
    var again = true;
    controller.addListener(() {
      if (controller.isRefreshing || !again) return;
      again = false;
      controller.beginRefreshing();
    });
    controller.endRefreshing();
    await _settle(tester, 40);
    expect(controller.isRefreshing, isTrue);
    expect(_sliver(tester).geometry!.scrollExtent, 62 + 60);
    expect(_top(tester), 62);

    controller.endRefreshing();
    await _settle(tester, 30);
    expect(_sliver(tester).geometry!.scrollExtent, 62);
    expect(_top(tester), 62);
  });

  testWidgets('a control taken out of the tree lets go of its controller '
      'at once', (tester) async {
    await _phone(tester);
    var shown = true;
    late StateSetter setShown;
    final read = <bool>[];
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          setShown = setState;
          return Column(
            children: [
              Expanded(
                child: _app(
                  shown
                      ? GlassSliverRefreshControl(controller: controller)
                      : const SliverToBoxAdapter(),
                ),
              ),
              Builder(
                builder: (context) {
                  read.add(controller.isRefreshing);
                  return const SizedBox.shrink();
                },
              ),
            ],
          );
        },
      ),
    );
    controller.beginRefreshing();
    await tester.pump();
    setShown(() => shown = false);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(read.last, isFalse);
    controller.beginRefreshing();
    expect(controller.isRefreshing, isFalse);
  });

  testWidgets("a style's color draws the ticks while pulled and while "
      'refreshing', (tester) async {
    await _phone(tester);
    const red = Color(0xFFFF0000);
    await tester.pumpWidget(
      _app(
        GlassSliverRefreshControl(
          controller: controller,
          style: const GlassRefreshControlStyle(color: red),
        ),
      ),
    );
    bool redTicks() {
      var seen = false;
      expect(
        find
            .descendant(
              of: find.byType(GlassSliverRefreshControl),
              matching: find.byType(CustomPaint),
            )
            .first,
        paints..something((method, arguments) {
          if (method != #drawRRect) return false;
          final color = (arguments[1]! as Paint).color;
          seen = color.r == 1 && color.g == 0 && color.b == 0;
          return true;
        }),
      );
      return seen;
    }

    final gesture = await _pull(tester, 60);
    expect(redTicks(), isTrue);
    await gesture.up();
    await _settle(tester);
    controller.beginRefreshing();
    await tester.pump();
    _position(tester).jumpTo(0);
    await _settle(tester, 10);
    expect(redTicks(), isTrue);
  });

  test('a control with neither onRefresh nor a controller asserts', () {
    expect(
      () => RawGlassSliverRefreshControl(
        extent: 60,
        builder: (context, details) => const SizedBox(),
      ),
      throwsAssertionError,
    );
  });
}
