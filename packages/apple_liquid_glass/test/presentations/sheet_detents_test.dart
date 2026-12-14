import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);
const _contentKey = Key('content');

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(402, 874) * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  tester.view.viewPadding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  addTearDown(tester.view.reset);
}

void _tablet(WidgetTester tester, Size size) {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  tester.view.padding = const FakeViewPadding(top: 32 * 2, bottom: 20 * 2);
  tester.view.viewPadding = const FakeViewPadding(top: 32 * 2, bottom: 20 * 2);
  tester.view.display.size = size * 2;
  tester.view.display.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  addTearDown(tester.view.display.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 90; i++) {
    await tester.pump(_frame);
  }
}

Rect _sheet(WidgetTester tester) => tester.getRect(find.byKey(_contentKey));

GlassSheet _of(WidgetTester tester) =>
    GlassSheet.of(tester.element(find.byKey(_contentKey)));

Widget _content(BuildContext context) =>
    const SizedBox.expand(key: _contentKey, child: Text('sheet'));

Future<void> _present(
  WidgetTester tester, {
  required List<GlassSheetDetent> detents,
  WidgetBuilder builder = _content,
  GlassSheetDetent? initialDetent,
  GlassSheetDetent? largestUndimmedDetent,
  GlassSheetController? controller,
  ValueChanged<GlassSheetDetent>? onDetentChanged,
}) async {
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, child) =>
          GlassTestScope(child: child!),
      home: Builder(
        builder: (context) => Align(
          alignment: Alignment.topCenter,
          child: GestureDetector(
            onTap: () => unawaited(
              showGlassSheet<void>(
                context,
                builder: builder,
                detents: detents,
                initialDetent: initialDetent,
                largestUndimmedDetent: largestUndimmedDetent,
                controller: controller,
                onDetentChanged: onDetentChanged,
              ),
            ),
            child: const Text('present'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('present'));
  await _settle(tester);
}

Widget _list(String name) => ListView.builder(
  itemCount: 40,
  itemBuilder: (context, i) => SizedBox(height: 50, child: Text('$name $i')),
);

void main() {
  testWidgets('setDetents keeps the detent the sheet rests at by equality, '
      "else moves to the one asked for on the sheet's spring, else to the "
      'nearest by height, and largestUndimmedDetent reads back', (
    tester,
  ) async {
    _phone(tester);
    final controller = GlassSheetController();
    addTearDown(controller.dispose);
    var heard = 0;
    controller.addListener(() => heard++);
    final picked = <GlassSheetDetent>[];
    await _present(
      tester,
      detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
      initialDetent: GlassSheetDetent.large,
      controller: controller,
      onDetentChanged: picked.add,
    );
    final large = _sheet(tester);
    const quarter = GlassSheetDetent.fraction(0.25);
    controller.setDetents(
      const [quarter, GlassSheetDetent.medium, GlassSheetDetent.large],
      largestUndimmedDetent: GlassSheetDetent.medium,
    );
    await _settle(tester);
    expect(controller.detent, GlassSheetDetent.large);
    expect(_sheet(tester).top, moreOrLessEquals(large.top, epsilon: 0.01));
    expect(heard, 0);
    expect(controller.detents, const [
      quarter,
      GlassSheetDetent.medium,
      GlassSheetDetent.large,
    ]);
    expect(_of(tester).largestUndimmedDetent, GlassSheetDetent.medium);

    controller.setDetents(
      const [quarter, GlassSheetDetent.medium],
      selected: quarter,
      largestUndimmedDetent: controller.largestUndimmedDetent,
    );
    await tester.pump(_frame);
    await tester.pump(_frame);
    await tester.pump(_frame);
    final moving = _sheet(tester).top;
    expect(moving, greaterThan(large.top + 1));
    await _settle(tester);
    final low = _sheet(tester).top;
    expect(moving, lessThan(low - 1));
    expect(controller.detent, quarter);
    expect(heard, 1);
    expect(picked, isEmpty);
    expect(controller.largestUndimmedDetent, GlassSheetDetent.medium);

    _of(tester).setDetents(const [
      GlassSheetDetent.height(150),
      GlassSheetDetent.height(500),
    ]);
    await _settle(tester);
    expect(controller.detent, const GlassSheetDetent.height(150));
    expect(controller.largestUndimmedDetent, isNull);
    expect(picked, isEmpty);
  });

  testWidgets('a bare vertical list in a sheet moves the sheet at its top', (
    tester,
  ) async {
    _phone(tester);
    await _present(
      tester,
      detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
      builder: (context) =>
          SizedBox.expand(key: _contentKey, child: _list('row')),
    );
    final rest = _sheet(tester).top;
    final gesture = await tester.startGesture(Offset(201, rest + 120));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, 12));
      await tester.pump(_frame);
    }
    expect(_sheet(tester).top, greaterThan(rest + 60));
    await gesture.up();
    await _settle(tester);
  }, variant: const TargetPlatformVariant({.android, .iOS}));

  testWidgets('on a desktop two lists in a sheet attach to no primary '
      'controller, so a scroll intent from outside them stays disabled', (
    tester,
  ) async {
    _phone(tester);
    late BuildContext outside;
    await _present(
      tester,
      detents: const [GlassSheetDetent.large],
      builder: (context) => Column(
        key: _contentKey,
        children: [
          Focus(
            autofocus: true,
            child: Builder(
              builder: (context) {
                outside = context;
                return const Text('title');
              },
            ),
          ),
          Expanded(
            child: PageView(
              allowImplicitScrolling: true,
              children: [_list('first'), _list('second')],
            ),
          ),
        ],
      ),
    );
    expect(find.text('second 0', skipOffstage: false), findsOneWidget);
    expect(
      Actions.maybeInvoke(
        outside,
        const ScrollIntent(direction: AxisDirection.down),
      ),
      isNull,
    );
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('a custom detent reads its container and size classes, and one '
      'that turns inactive leaves the sheet at the nearest active detent '
      'until it comes back', (tester) async {
    _tablet(tester, const Size(834, 1210));
    final read = <GlassSheetDetentContext>[];
    final tall = GlassSheetDetent.custom((context) {
      read.add(context);
      return context.container.width > context.container.height ? null : 300;
    }, identifier: 'tall only');
    final picked = <GlassSheetDetent>[];
    await _present(
      tester,
      detents: [tall, GlassSheetDetent.medium, GlassSheetDetent.large],
      onDetentChanged: picked.add,
    );
    expect(read.last.horizontalSizeClass, GlassSizeClass.regular);
    expect(read.last.verticalSizeClass, GlassSizeClass.regular);
    expect(read.last.container, const Size(834, 1210));
    expect(_of(tester).detent, tall);
    final portrait = _sheet(tester).height;

    _tablet(tester, const Size(1210, 834));
    await _settle(tester);
    expect(_of(tester).detent, GlassSheetDetent.medium);
    expect(_sheet(tester).height, greaterThan(portrait + 50));

    _tablet(tester, const Size(834, 1210));
    await _settle(tester);
    expect(_of(tester).detent, tall);
    expect(_sheet(tester).height, moreOrLessEquals(portrait, epsilon: 0.5));
    expect(picked, isEmpty);
  });

  testWidgets('a resolver that changes its answer moves the sheet at '
      'invalidateDetents, not at the next unrelated rebuild', (tester) async {
    _phone(tester);
    var small = true;
    final controller = GlassSheetController();
    addTearDown(controller.dispose);
    final low = GlassSheetDetent.custom(
      (context) => small ? 200 : null,
      identifier: 'low',
    );
    await _present(
      tester,
      controller: controller,
      detents: [low, GlassSheetDetent.medium],
    );
    final before = _sheet(tester);
    small = false;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await _settle(tester);
    expect(_sheet(tester), before);
    expect(controller.detent, low);
    controller.invalidateDetents();
    await _settle(tester);
    expect(controller.detent, GlassSheetDetent.medium);
    expect(_sheet(tester).height, greaterThan(before.height + 100));
  });

  testWidgets("a custom detent follows another detent's value", (
    tester,
  ) async {
    _phone(tester);
    await _present(
      tester,
      detents: const [GlassSheetDetent.medium],
      builder: (context) => const SizedBox.expand(key: _contentKey),
    );
    final medium = _sheet(tester).height;
    Navigator.of(tester.element(find.byKey(_contentKey))).pop();
    await _settle(tester);
    await _present(
      tester,
      detents: [
        GlassSheetDetent.custom(
          (context) => context.resolvedValueOf(GlassSheetDetent.medium)! / 2,
          identifier: 'half the medium',
        ),
      ],
    );
    const bottom = 34 * 386 / 402;
    expect(
      _sheet(tester).height - bottom,
      moreOrLessEquals((medium - bottom) / 2, epsilon: 0.5),
    );
  });

  testWidgets('a sheet whose every detent turns inactive reports it and keeps '
      'the heights it last resolved', (tester) async {
    _phone(tester);
    var active = true;
    final controller = GlassSheetController();
    addTearDown(controller.dispose);
    await _present(
      tester,
      controller: controller,
      detents: [
        GlassSheetDetent.custom(
          (context) => active ? 300 : null,
          identifier: 'while active',
        ),
      ],
    );
    final before = _sheet(tester);
    active = false;
    controller.invalidateDetents();
    await tester.pump(_frame);
    expect(tester.takeException(), isFlutterError);
    await _settle(tester);
    expect(_sheet(tester), before);
  });
}
