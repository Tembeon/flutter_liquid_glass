import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/motion/widgets/matched.dart'
    show RenderMatched;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'presentations/support.dart' show sheetMotion;
import 'support/device_time.dart';

// The parts a source and the page that zooms out of it share: a cover that is
// in both stands at one place all the way, on the zoom's springs and under a
// finger, and each page draws its own once the zoom rests.

const _small = Key('small');
const _large = Key('large');
const _page = Key('page');
const _step = Duration(milliseconds: 16);

Widget _cover(Key key, double side, {Object id = #cover}) => Matched(
  id: id,
  child: SizedBox.square(
    key: key,
    dimension: side,
    child: const ColoredBox(color: Color(0xFFD0402B)),
  ),
);

Widget _home(MotionSource source, {Route<Object?> Function()? onOpen}) =>
    ColoredBox(
      color: const Color(0xFFF2F2F7),
      child: Align(
        alignment: const Alignment(0, 0.9),
        child: GlassZoomSource(
          source: source,
          pullToOpen: onOpen == null ? null : AxisDirection.up,
          openRoute: onOpen,
          child: SizedBox(
            width: 370,
            height: 56,
            child: Align(
              alignment: const AlignmentDirectional(-0.95, 0),
              child: _cover(_small, 38),
            ),
          ),
        ),
      ),
    );

GlassPageRoute<void> _route(MotionSource source, {Widget? page}) =>
    GlassPageRoute<void>(
      source: source,
      builder: (_) => ColoredBox(
        key: _page,
        color: const Color(0xFFFFFFFF),
        child: Align(
          alignment: const Alignment(0, -0.5),
          child: page ?? _cover(_large, 300),
        ),
      ),
    );

/// Where the cover of [key] is drawn on the screen, null where it is not.
Rect? _drawn(WidgetTester tester, Finder key) {
  final box = tester.renderObject<RenderMatched>(
    find.ancestor(of: key, matching: find.byType(Matched, skipOffstage: false)),
  );
  if (box.absent) return null;
  return box.debugPresented?.rect ?? box.restGeometry().rect;
}

/// The small covers: the source's in its place, and its copy in the zoom.
Finder _inPlace() => find.descendant(
  of: find.byType(GlassZoomSource, skipOffstage: false),
  matching: find.byKey(_small, skipOffstage: false),
  skipOffstage: false,
);
Finder _inLook(WidgetTester tester) => find.byElementPredicate(
  (element) =>
      element.widget.key == _small && !_inPlace().evaluate().contains(element),
  skipOffstage: false,
);
final _inPage = find.byKey(_large, skipOffstage: false);

void main() {
  late GlobalKey<NavigatorState> navigator;
  late MotionSource source;

  Future<void> show(
    WidgetTester tester, {
    Widget? page,
    TextDirection direction = TextDirection.ltr,
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    navigator = GlobalKey();
    source = MotionSource();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        textDirection: direction,
        home: _home(source, onOpen: () => _route(source, page: page)),
      ),
    );
  }

  void together(WidgetTester tester, Object? when) {
    // At the page the look draws nothing.
    if (tester.getSize(find.byKey(_page)) case Size(:final width)
        when tester.getRect(find.byKey(_page)).width >= width) {
      return;
    }
    final look = _drawn(tester, _inLook(tester))!;
    final page = _drawn(tester, _inPage)!;
    expect(look, rectMoreOrLessEquals(page, epsilon: 0.01), reason: '$when');
  }

  testWidgets('a page zooms in with the cover it shares with its source, and '
      'shows it once it is in', (tester) async {
    await show(tester);
    final from = _drawn(tester, _inPlace())!;
    navigator.currentState!.push(_route(source)).ignore();
    await tester.pump();
    together(tester, 'the first frame');
    expect(_drawn(tester, _inPage), rectMoreOrLessEquals(from, epsilon: 0.5));
    var last = from;
    for (var i = 0; i < 30; i++) {
      await tester.pump(glassPumpStep);
      together(tester, i);
      final now = _drawn(tester, _inPage)!;
      expect(now.width, greaterThan(last.width - 0.01), reason: '$i');
      last = now;
    }
    await tester.settleMotion();
    expect(
      _drawn(tester, _inPage),
      const Alignment(0, -0.5).inscribe(
        const Size.square(300),
        Offset.zero & const Size(402, 874),
      ),
    );
    navigator.currentState!.pop();
    await tester.pump();
    for (var i = 0; i < 12; i++) {
      await tester.pump(glassPumpStep);
      together(tester, 'back $i');
    }
    await tester.settleMotion();
    expect(_drawn(tester, _inPlace()), from);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  for (final direction in TextDirection.values) {
    testWidgets('under the finger the cover goes with the page, there and '
        'back, ${direction.name}', (tester) async {
      await show(tester, direction: direction);
      final from = _drawn(tester, _inPlace())!;
      final now = pinDeviceTime(tester);
      final finger = await tester.createGesture();
      await finger.down(from.center, timeStamp: now());
      Future<void> drag(double by) async {
        for (var i = 0; i < 20; i++) {
          await finger.moveBy(Offset(0, by / 20), timeStamp: now());
          await tester.pump(_step);
          if (_inPage.evaluate().isNotEmpty) together(tester, i);
        }
        await tester.pumpMotionFrames(30);
        together(tester, 'at rest after $by');
      }

      await drag(-300);
      final up = _drawn(tester, _inPage)!;
      expect(up.width, greaterThan(100));
      await drag(-300);
      expect(_drawn(tester, _inPage)!.width, greaterThan(up.width + 50));
      await drag(300);
      expect(_drawn(tester, _inPage), rectMoreOrLessEquals(up, epsilon: 0.5));
      await drag(290);
      expect(_drawn(tester, _inPage), rectMoreOrLessEquals(from, epsilon: 1));
      await finger.up(timeStamp: now());
      await tester.settleMotion();
      expect(find.byKey(_page), findsNothing);
      expect(_drawn(tester, _inPlace()), from);
    });
  }

  testWidgets('a drag holds the cover in its place on the page, and one that '
      'closes the page carries it back', (tester) async {
    await show(tester);
    navigator.currentState!.push(_route(source)).ignore();
    await tester.settleMotion();
    final open = _drawn(tester, _inPage)!;
    final now = pinDeviceTime(tester);
    final finger = await tester.createGesture();
    await finger.down(const Offset(200, 300), timeStamp: now());
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(0, 15), timeStamp: now());
      await tester.pump(_step);
      final page = tester.getRect(find.byKey(_page));
      final scale = page.width / 402;
      expect(
        _drawn(tester, _inPage),
        rectMoreOrLessEquals(
          page.topLeft + open.topLeft * scale & open.size * scale,
          epsilon: 0.01,
        ),
        reason: '$i',
      );
    }
    expect(_drawn(tester, _inPage)!.width, lessThan(0.9 * open.width));
    await finger.up(timeStamp: now());
    for (var i = 0; i < 10; i++) {
      await tester.pump(_step);
      together(tester, 'let go $i');
    }
    await tester.settleMotion();
    expect(find.byKey(_page), findsNothing);
    expect(_drawn(tester, _inPlace()), isNotNull);
  });

  testWidgets('inside the page an identity still flies between two of its '
      'views, and it flies on to a page pushed over it', (tester) async {
    final large = ValueNotifier(true);
    addTearDown(large.dispose);
    await show(tester);
    navigator.currentState!
        .push(
          _route(
            source,
            page: ValueListenableBuilder(
              valueListenable: large,
              builder: (_, on, _) => on
                  ? KeyedSubtree(
                      key: const ValueKey(0),
                      child: _cover(_large, 300),
                    )
                  : KeyedSubtree(
                      key: const ValueKey(1),
                      child: _cover(const Key('medium'), 100),
                    ),
            ),
          ),
        )
        .ignore();
    await tester.settleMotion();
    large.value = false;
    await tester.pump();
    await tester.pump(glassPumpStep);
    final medium = find.byKey(const Key('medium'));
    expect(_drawn(tester, medium)!.width, greaterThan(150));
    await tester.settleMotion();
    expect(_drawn(tester, medium)!.width, 100);
    navigator.currentState!
        .push(
          GlassPageRoute<void>(
            builder: (_) => Center(child: _cover(const Key('next'), 200)),
          ),
        )
        .ignore();
    await tester.pump();
    await tester.pump(glassPumpStep);
    expect(
      _drawn(tester, find.byKey(const Key('next')))!.width,
      lessThan(180),
    );
    await tester.settleMotion();
  });

  testWidgets('a sheet carries the cover it shares with its source, there and '
      'back', (tester) async {
    await show(tester);
    final from = _drawn(tester, _inPlace())!;
    showGlassSheet<void>(
      context: navigator.currentContext!,
      source: source,
      detents: const [GlassSheetDetent.medium],
      builder: (_) => Align(
        alignment: const Alignment(0, -0.6),
        child: _cover(_large, 200),
      ),
    ).ignore();
    await tester.pump();
    await tester.pump();
    var pairs = 0;
    void pair(Object when) {
      if ((sheetMotion(tester).zoom?.reach ?? 1) >= 1) return;
      pairs++;
      expect(
        _drawn(tester, _inLook(tester)),
        rectMoreOrLessEquals(_drawn(tester, _inPage)!, epsilon: 0.01),
        reason: '$when',
      );
    }

    expect(_drawn(tester, _inPage), rectMoreOrLessEquals(from, epsilon: 4));
    for (var i = 0; i < 40; i++) {
      await tester.pump(glassPumpStep);
      pair(i);
    }
    expect(pairs, greaterThan(10));
    await tester.settleMotion();
    expect(_drawn(tester, _inPage)!.width, greaterThan(180));
    navigator.currentState!.pop();
    for (var i = 0; i < 10; i++) {
      await tester.pump(glassPumpStep);
      pair('back $i');
    }
    await tester.settleMotion();
    expect(_drawn(tester, _inPlace()), from);
  });

  testWidgets('a part of the page alone, and one of the source alone, stay '
      'where they are laid out', (tester) async {
    await show(tester, page: _cover(_large, 300, id: #other));
    navigator.currentState!
        .push(_route(source, page: _cover(_large, 300, id: #other)))
        .ignore();
    await tester.pump();
    await tester.pumpMotionFrames(6);
    for (final part in [_inPage, _inLook(tester)]) {
      final box = tester.renderObject<RenderMatched>(
        find.ancestor(
          of: part,
          matching: find.byType(Matched, skipOffstage: false),
        ),
      );
      expect(box.debugPresented, isNull);
      expect(box.absent, isFalse);
    }
    await tester.settleMotion();
  });
}
