import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);
const _listKey = Key('list');
const _backgroundKey = Key('background');

// What the builders of one test ran and what the sheet asked of its
// presentation.
class _Seen() {
  int backgrounds = 0;
  int grabbers = 0;
  int dismisses = 0;
}

late _Seen _seen;

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(402, 874) * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  tester.view.viewPadding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 90; i++) {
    await tester.pump(_frame);
  }
}

// A sheet of the app's own: the core in its own presentation, a plain
// background and a letter for a grabber. The hooks are the presentation's
// unless a test gives its own.
class const _AppSheet({
  required final SheetMotion motion,
  final bool Function()? canDismiss,
  final ValueListenable<bool>? dismissing,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final handle = PresentationHandle.of(context);
    final allowed =
        canDismiss ?? () => handle.canDismiss(DismissTrigger.interaction);
    return RawGlassSheet(
      motion: motion,
      detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
      showDragHandle: true,
      canDismiss: allowed,
      onDismiss: () {
        _seen.dismisses++;
        if (allowed()) handle.dismiss(DismissTrigger.interaction);
      },
      dismissing: dismissing ?? handle.dismissing,
      background: _background,
      grabber: _grabber,
      builder: (context) => ListView(
        key: _listKey,
        controller: GlassSheet.scrollControllerOf(context),
        children: [
          for (var i = 0; i < 40; i++)
            SizedBox(height: 44, child: Text('row $i')),
        ],
      ),
    );
  }
}

Widget _background(BuildContext context, RawGlassSheetBackgroundDetails _) {
  _seen.backgrounds++;
  return const ColoredBox(key: _backgroundKey, color: Color(0xFFFFFFFF));
}

Widget _grabber(BuildContext context, RawGlassSheetGrabberDetails details) {
  _seen.grabbers++;
  return Text(details.detent.isLarge ? 'L' : 'M');
}

Widget _app(void Function(BuildContext context) onPresent) => WidgetsApp(
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) =>
      GlassTestScope(child: child!),
  home: Builder(
    builder: (context) => Center(
      child: GestureDetector(
        onTap: () => onPresent(context),
        child: const Text('present'),
      ),
    ),
  ),
);

Future<void> _present(
  WidgetTester tester, {
  bool Function()? canDismiss,
  ValueListenable<bool>? dismissing,
}) async {
  await tester.pumpWidget(
    _app(
      (context) => unawaited(
        showPresentation<void>(
          context,
          PresentationRoute(
            presentation: Presentation<void, SheetMotion>(
              motion: (environment) =>
                  SheetMotion.presented(clock: environment.clock),
              builder: (context, motion) => _AppSheet(
                motion: motion,
                canDismiss: canDismiss,
                dismissing: dismissing,
              ),
              dim: (motion) =>
                  motion.isLaidOut ? motion.dimOpacity * motion.dimming : 0,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('present'));
  await _settle(tester);
}

final _dims = find.byWidgetPredicate(
  (widget) => widget is ColoredBox && widget.color == const Color(0xFF000000),
);

double _top(WidgetTester tester) =>
    tester.getTopLeft(find.byKey(_backgroundKey)).dy;

GlassSheet _sheet(WidgetTester tester) =>
    GlassSheet.of(tester.element(find.byKey(_listKey)));

ScrollPosition _scroll(WidgetTester tester) => GlassSheet.scrollControllerOf(
  tester.element(find.byKey(_listKey)),
).position;

Future<void> _drag(WidgetTester tester, Finder from, double dy) async {
  final drag = await tester.startGesture(tester.getCenter(from));
  for (var i = 0; i < 10; i++) {
    await drag.moveBy(Offset(0, dy / 10));
    await tester.pump(_frame);
  }
  await drag.up();
  await _settle(tester);
}

void main() {
  setUp(() {
    MotionClock.debugReset();
    _seen = _Seen();
  });

  testWidgets("a sheet of the app's own drags between its detents, its "
      'builders running once across a drag within a detent', (tester) async {
    _phone(tester);
    await _present(tester);
    expect(_sheet(tester).detent, GlassSheetDetent.medium);
    expect((_seen.backgrounds, _seen.grabbers), (1, 1));
    final medium = _top(tester);
    expect(medium, greaterThan(300));

    final drag = await tester.startGesture(tester.getCenter(find.text('M')));
    for (var i = 0; i < 12; i++) {
      await drag.moveBy(const Offset(0, -4));
      await tester.pump(_frame);
    }
    expect(_top(tester), lessThan(medium - 20));
    for (var i = 0; i < 12; i++) {
      await drag.moveBy(const Offset(0, 4));
      await tester.pump(_frame);
    }
    await tester.pump(const Duration(milliseconds: 200));
    await drag.up();
    await _settle(tester);
    expect(_sheet(tester).detent, GlassSheetDetent.medium);
    expect((_seen.backgrounds, _seen.grabbers), (1, 1));

    await _drag(tester, find.text('M'), -300);
    expect(_sheet(tester).detent, GlassSheetDetent.large);
    expect(_top(tester), lessThan(medium - 200));
    await _drag(tester, find.text('L'), 300);
    expect(_sheet(tester).detent, GlassSheetDetent.medium);
    expect(_top(tester), moreOrLessEquals(medium, epsilon: 0.5));
    expect(_seen.dismisses, 0);
  });

  testWidgets('a scroll view in its content hands the sheet its drags at its '
      'top, then scrolls', (tester) async {
    _phone(tester);
    await _present(tester);
    final medium = _top(tester);

    await _drag(tester, find.text('row 2'), -300);
    expect(_sheet(tester).detent, GlassSheetDetent.large);
    expect(_scroll(tester).pixels, 0);
    expect(_top(tester), lessThan(medium - 200));

    await _drag(tester, find.text('row 4'), -200);
    expect(_sheet(tester).detent, GlassSheetDetent.large);
    expect(_scroll(tester).pixels, greaterThan(100));

    _scroll(tester).jumpTo(0);
    await tester.pump();
    await _drag(tester, find.text('row 2'), 300);
    expect(_sheet(tester).detent, GlassSheetDetent.medium);
    expect(_top(tester), moreOrLessEquals(medium, epsilon: 0.5));
  });

  testWidgets('a tap on its band steps the detents, as a glass sheet does', (
    tester,
  ) async {
    _phone(tester);
    await _present(tester);
    final medium = _top(tester);

    await tester.tap(find.text('M'));
    await _settle(tester);
    expect(_sheet(tester).detent, GlassSheetDetent.large);
    expect(_top(tester), lessThan(medium - 200));
    expect(_seen.grabbers, 2);

    await tester.tap(find.text('L'));
    await _settle(tester);
    expect(_sheet(tester).detent, GlassSheetDetent.medium);
    expect(_top(tester), moreOrLessEquals(medium, epsilon: 0.5));
  });

  testWidgets('a drag down past the smallest detent asks the presentation to '
      'close once, and it closes', (tester) async {
    _phone(tester);
    await _present(tester);

    await _drag(tester, find.text('M'), 500);
    expect(_seen.dismisses, 1);
    expect(find.byKey(_listKey), findsNothing);
  });

  testWidgets('with canDismiss false the same drag leaves the sheet up at its '
      'smallest detent', (tester) async {
    _phone(tester);
    await _present(tester, canDismiss: () => false);
    final medium = _top(tester);

    await _drag(tester, find.text('M'), 500);
    expect(find.byKey(_listKey), findsOneWidget);
    expect(_sheet(tester).detent, GlassSheetDetent.medium);
    expect(_top(tester), moreOrLessEquals(medium, epsilon: 0.5));
  });

  testWidgets('while dismissing the sheet takes no drag', (tester) async {
    _phone(tester);
    await _present(tester, dismissing: ValueNotifier(true));
    final medium = _top(tester);

    final drag = await tester.startGesture(tester.getCenter(find.text('M')));
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(const Offset(0, -30));
      await tester.pump(_frame);
    }
    expect(_top(tester), moreOrLessEquals(medium, epsilon: 0.5));
    await drag.up();
    await _settle(tester);
    expect(_sheet(tester).detent, GlassSheetDetent.medium);
    expect(_seen.dismisses, 0);
  });

  testWidgets("a sheet shown from a form sheet's card stacks on nothing: it "
      'dims the page as a first sheet', (tester) async {
    tester.view.physicalSize = const Size(834, 1210) * 2;
    tester.view.devicePixelRatio = 2;
    tester.view.padding = const FakeViewPadding(top: 32 * 2, bottom: 20 * 2);
    tester.view.display.size = const Size(834, 1210) * 2;
    tester.view.display.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.view.display.reset);
    late BuildContext card;
    await tester.pumpWidget(
      _app(
        (context) => unawaited(
          showGlassSheet<void>(
            context,
            sizing: GlassSheetSizing.form,
            builder: (context) {
              card = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('present'));
    await _settle(tester);
    expect(_dims, findsOneWidget);

    unawaited(
      showGlassSheet<void>(
        card,
        builder: (context) => const SizedBox.expand(key: Key('over')),
      ),
    );
    await _settle(tester);
    expect(find.byKey(const Key('over')), findsOneWidget);
    expect(_dims, findsNWidgets(2));
  });
}
