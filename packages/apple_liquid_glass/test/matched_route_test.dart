import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/matched.dart'
    show RenderMatched;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);
const _home = Key('home');
const _page = Key('page');

Widget _box(Key key, double size) => SizedBox.square(
  key: key,
  dimension: size,
  child: const ColoredBox(color: Color(0xFF2060FF)),
);

Widget _app(GlobalKey<NavigatorState> navigator, {required bool reduce}) =>
    WidgetsApp(
      navigatorKey: navigator,
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: GlassTestScope(child: child!),
        ),
      ),
      home: Align(
        alignment: Alignment.topLeft,
        child: Matched(id: #card, child: _box(_home, 40)),
      ),
    );

GlassPageRoute<void> _route() => GlassPageRoute<void>(
  builder: (_) => Align(
    alignment: Alignment.bottomRight,
    child: Matched(id: #card, child: _box(_page, 80)),
  ),
);

RenderMatched _matched(WidgetTester tester, Key key) =>
    tester.renderObject<RenderMatched>(
      find.ancestor(
        of: find.byKey(key, skipOffstage: false),
        matching: find.byType(Matched, skipOffstage: false),
      ),
    );

extension on RenderMatched {
  double get opacity => participant.membership!.opacity;
}

Future<void> _frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(_frame);
  }
}

void main() {
  testWidgets('a pushed page flies a matched identity from the page below', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(navigator, reduce: false));
    navigator.currentState!.push(_route());
    await tester.pump();
    await _frames(tester, 10);
    expect(_matched(tester, _page).debugPresented, isNotNull);
    expect(_matched(tester, _home).opacity, 0);
    await tester.pumpAndSettle();
  });

  testWidgets('under Prefer Cross-Fade a push and a pop carry a matched '
      'identity on the cross-fade of the pages: each page draws its view '
      'whole until it leaves', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(navigator, reduce: true));
    navigator.currentState!.push(_route());
    await tester.pump();
    for (var i = 0; i < 20; i++) {
      await tester.pump(_frame);
      expect(_matched(tester, _page).debugPresented, isNull);
      expect(_matched(tester, _page).opacity, 1, reason: 'push $i');
      expect(_matched(tester, _home).opacity, 1, reason: 'push $i');
    }
    await tester.pumpAndSettle();
    expect(_matched(tester, _page).opacity, 1);

    navigator.currentState!.pop();
    await tester.pump();
    for (var i = 0; i < 20; i++) {
      await tester.pump(_frame);
      if (find.byKey(_page, skipOffstage: false).evaluate().isEmpty) break;
      expect(_matched(tester, _home).debugPresented, isNull);
      expect(_matched(tester, _home).opacity, 1, reason: 'pop $i');
      expect(_matched(tester, _page).opacity, 1, reason: 'pop $i');
    }
    await tester.pumpAndSettle();
    expect(_matched(tester, _home).opacity, 1);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
