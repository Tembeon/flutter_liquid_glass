import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);
const _contentKey = Key('content');
const _capsule = GlassSheetDetent.height(70);

void _phone(WidgetTester tester, {double bottom = 34, double gestures = 0}) {
  tester.view.physicalSize = const Size(402, 874) * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = FakeViewPadding(top: 62 * 3, bottom: bottom * 3);
  tester.view.viewPadding = FakeViewPadding(top: 62 * 3, bottom: bottom * 3);
  tester.view.systemGestureInsets = FakeViewPadding(bottom: gestures * 3);
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 90; i++) {
    await tester.pump(_frame);
  }
}

Future<void> _present(
  WidgetTester tester,
  WidgetBuilder builder, {
  List<GlassSheetDetent> detents = const [_capsule, GlassSheetDetent.medium],
  GlassSheetDetent? initialDetent,
  GlassSheetController? controller,
}) async {
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, child) =>
          GlassTestScope(child: child!),
      home: Builder(
        builder: (context) => GestureDetector(
          onTap: () => unawaited(
            showGlassSheet<void>(
              context,
              detents: detents,
              initialDetent: initialDetent,
              controller: controller,
              isDismissible: false,
              builder: builder,
            ),
          ),
          child: const Center(child: Text('present')),
        ),
      ),
    ),
  );
  await tester.tap(find.text('present'));
  await _settle(tester);
}

Widget _page({GlassToolbarStyle? style, PreferredSizeWidget? toolbar}) =>
    GlassPageScaffold(
      key: _contentKey,
      navigationBar: const GlassNavigationBar(title: Text('title')),
      toolbar:
          toolbar ??
          GlassToolbar(
            style: style,
            items: const [
              GlassBarItem.custom(
                child: SizedBox(key: Key('item'), width: 160, height: 36),
              ),
            ],
          ),
      child: const SizedBox.expand(),
    );

Rect _sheet(WidgetTester tester) => tester.getRect(find.byKey(_contentKey));

Rect _item(WidgetTester tester) =>
    tester.getRect(find.byKey(const Key('item')));

double _barShift(WidgetTester tester) => tester
    .widget<MotionTransition>(
      find.byWidgetPredicate(
        (w) => w is MotionTransition && w.child is GlassNavigationBar,
      ),
    )
    .translateY!
    .value;

void main() {
  testWidgets('a toolbar of its own height stands centred in the capsule', (
    tester,
  ) async {
    _phone(tester);
    await _present(
      tester,
      (context) => _page(
        style: GlassToolbar.styleFrom(
          metrics: GlassBarMetrics.toolbar.copyWith(capsuleHeight: 60),
        ),
      ),
    );
    expect(
      _item(tester).center.dy,
      moreOrLessEquals(_sheet(tester).center.dy, epsilon: 0.5),
    );
  });

  testWidgets('over a button navigation bar the toolbar still stands centred '
      'in the capsule, from where it really stands', (tester) async {
    _phone(tester, bottom: 48, gestures: 48);
    await _present(tester, (context) => _page());
    expect(
      _item(tester).center.dy,
      moreOrLessEquals(_sheet(tester).center.dy, epsilon: 0.5),
    );
  });

  testWidgets('the page does not build while the sheet becomes a capsule, '
      'its detent change included', (tester) async {
    _phone(tester);
    final sheet = GlassSheetController();
    await _present(
      tester,
      (context) => _page(),
      initialDetent: GlassSheetDetent.medium,
      controller: sheet,
    );
    var builds = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      if (element.widget is GlassPageScaffold) builds++;
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    sheet.animateTo(_capsule);
    await _settle(tester);
    expect(sheet.detent, _capsule);
    expect(_barShift(tester), moreOrLessEquals(-70, epsilon: 1e-6));
    expect(builds, 0);
  });

  testWidgets('a sheet with no capsule detent never notifies a page of its '
      'capsule', (tester) async {
    _phone(tester);
    late BuildContext page;
    await _present(
      tester,
      (context) {
        page = context;
        return _page();
      },
      detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
    );
    final capsule = GlassSheet.capsuleOf(page)!;
    var heard = 0;
    capsule.addListener(() => heard++);
    GlassSheet.of(page).animateTo(GlassSheetDetent.large);
    await _settle(tester);
    GlassSheet.of(page).animateTo(GlassSheetDetent.medium);
    await _settle(tester);
    expect(heard, 0);
    expect(capsule.share, 0);
  });

  testWidgets("an app's widget beside the page reads the capsule as the page "
      'does, in the same frame', (tester) async {
    _phone(tester);
    late BuildContext page;
    GlassSheetCapsule? capsule;
    double? heard;
    await _present(tester, (context) {
      page = context;
      capsule ??= GlassSheet.capsuleOf(context)!
        ..addListener(() => heard = -capsule!.height * capsule!.share);
      return _page();
    }, initialDetent: GlassSheetDetent.medium);
    GlassSheet.of(page).animateTo(_capsule);
    var moved = 0;
    for (var i = 0; i < 60; i++) {
      await tester.pump(_frame);
      final shift = _barShift(tester);
      if (shift != 0) moved++;
      expect(heard ?? 0, moreOrLessEquals(shift, epsilon: 1e-9), reason: '$i');
    }
    expect(moved, greaterThan(5));
  });

  testWidgets('outside a sheet there is no capsule; a toolbar swapped to a '
      'plain bar stops following it', (tester) async {
    _phone(tester);
    late BuildContext outside;
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          outside = context;
          return const SizedBox();
        },
      ),
    );
    expect(GlassSheet.capsuleOf(outside), isNull);

    final plain = ValueNotifier(false);
    addTearDown(plain.dispose);
    await _present(
      tester,
      (context) => ValueListenableBuilder(
        valueListenable: plain,
        builder: (context, plain, _) => _page(
          toolbar: plain
              ? const PreferredSize(
                  preferredSize: Size.fromHeight(50),
                  child: SizedBox(key: Key('plain'), height: 50),
                )
              : null,
        ),
      ),
    );
    Finder follows(Type type) => find.byWidgetPredicate(
      (w) => w is MotionTransition && w.child.runtimeType == type,
    );
    expect(follows(GlassToolbar), findsOneWidget);
    plain.value = true;
    await tester.pump();
    expect(follows(PreferredSize), findsNothing);
    expect(follows(GlassNavigationBar), findsNothing);
  });
}
