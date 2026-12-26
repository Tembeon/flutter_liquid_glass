import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bar_items.dart';

const _field = Key('field');
const _hints = Key('hints');

// A search field of the app's own with its suggestions right under it.
class const _Search() extends StatefulWidget {
  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState() extends State<_Search> {
  final _portal = OverlayPortalController()..show();

  @override
  Widget build(BuildContext context) => OverlayPortal.overlayChildLayoutBuilder(
    controller: _portal,
    overlayChildBuilder: (context, info) {
      final at = MatrixUtils.transformPoint(
        info.childPaintTransform,
        Offset(0, info.childSize.height),
      );
      return Positioned(
        left: at.dx,
        top: at.dy + 8,
        width: info.childSize.width,
        height: 120,
        child: const ColoredBox(key: _hints, color: Color(0xFFEEEEEE)),
      );
    },
    child: const SizedBox(key: _field, width: 120, height: 36),
  );
}

Widget _inTitle(List<GlassBarEntry> buttons) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: const Text('Library'),
    titleItem: const GlassBarItem.custom(
      key: ValueKey('search'),
      child: _Search(),
    ),
    trailing: buttons,
  ),
  child: const SizedBox.expand(),
);

Widget _inToolbar(List<GlassBarEntry> buttons) => GlassPageScaffold(
  toolbar: GlassToolbar(
    items: [
      const GlassBarItem.custom(
        key: ValueKey('search'),
        child: _Search(),
      ),
      const GlassBarSpacer.flexible(),
      ...buttons,
    ],
  ),
  child: const SizedBox.expand(),
);

void main() {
  for (final direction in TextDirection.values) {
    for (final (name, page) in [
      ('a title item', _inTitle),
      ('a toolbar item', _inToolbar),
    ]) {
      testWidgets('what OverlayPortal.overlayChildLayoutBuilder shows under '
          '$name stays under it in every frame as the buttons beside it come '
          'and go (${direction.name})', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final navigator = GlobalKey<NavigatorState>();
        final names = ValueNotifier(['a']);
        addTearDown(names.dispose);
        Widget shown() => ValueListenableBuilder(
          valueListenable: names,
          builder: (context, names, _) =>
              page([for (final name in names) barIcon(name)]),
        );
        await tester.pumpWidget(
          WidgetsApp(
            navigatorKey: navigator,
            color: const Color(0xFF000000),
            pageRouteBuilder: <T>(settings, builder) =>
                GlassPageRoute<T>(builder: builder, settings: settings),
            builder: (context, child) => Directionality(
              textDirection: direction,
              child: GlassTestScope(child: child!),
            ),
            home: shown(),
          ),
        );
        await tester.settleMotion();
        void expectUnder() {
          expect(tester.takeException(), isNull);
          final field = tester.getRect(find.byKey(_field));
          final hints = tester.getRect(find.byKey(_hints));
          expect(hints.left, moreOrLessEquals(field.left, epsilon: 0.01));
          expect(hints.width, moreOrLessEquals(field.width, epsilon: 0.01));
          expect(hints.top, moreOrLessEquals(field.bottom + 8, epsilon: 0.01));
        }

        expectUnder();
        for (final next in [
          ['a', 'b', 'c'],
          <String>[],
          ['a'],
        ]) {
          names.value = next;
          for (var frame = 0; frame < 30; frame++) {
            await tester.pump(const Duration(milliseconds: 16));
            expectUnder();
          }
          await tester.settleMotion();
          expectUnder();
        }

        unawaited(
          navigator.currentState!.push(
            GlassPageRoute<void>(builder: (_) => shown()),
          ),
        );
        for (var frame = 0; frame < 30; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(tester.takeException(), isNull);
        }
        await tester.settleMotion();
        expectUnder();
      });
    }
  }
}
