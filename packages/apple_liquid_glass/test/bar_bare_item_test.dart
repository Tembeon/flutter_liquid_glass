import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';
import 'support/windows.dart';

const _red = Color(0xFFFF0000);
const _shot = Key('shot');
const _status = Key('status content');

void main() {
  final navigator = GlobalKey<NavigatorState>();

  GlassBarItem status({
    LocalKey? key = const ValueKey('status'),
    bool sharesBackground = false,
  }) => GlassBarItem.custom(
    key: key,
    sharesBackground: sharesBackground,
    child: const SizedBox(
      key: _status,
      width: 60,
      height: 20,
      child: ColoredBox(color: _red),
    ),
  );

  Widget page({List<GlassBarEntry>? bar, List<GlassBarEntry>? toolbar}) =>
      GlassPageScaffold(
        backgroundColor: const Color(0xFFFFFFFF),
        navigationBar: bar == null ? null : GlassNavigationBar(trailing: bar),
        toolbar: toolbar == null ? null : GlassToolbar(items: toolbar),
        child: const SizedBox.expand(),
      );

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    GlassRenderer renderer = const FlatGlassRenderer(),
  }) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _shot,
        child: GlassTestApp(
          renderer: renderer,
          navigatorKey: navigator,
          home: home,
        ),
      ),
    );
    await tester.settleMotion();
  }

  Future<void> expectDrawn(WidgetTester tester) async {
    final pixel = await boundaryPixelAt(
      tester,
      find.byKey(_shot),
      tester.getCenter(find.byKey(_status)),
    );
    expect(pixel, (r: 255, g: 0, b: 0, a: 255));
  }

  for (final renderer in [
    const FlatGlassRenderer(),
    const FakeGlassRenderer(),
  ]) {
    testWidgets('an item with a key and no glass draws in a toolbar on '
        '${renderer.runtimeType}', (tester) async {
      await pump(
        tester,
        page(toolbar: [const GlassBarSpacer.flexible(), status()]),
        renderer: renderer,
      );
      await expectDrawn(tester);
    });
  }

  testWidgets('an item with a key and no glass draws in a navigation bar', (
    tester,
  ) async {
    await pump(tester, page(bar: [status()]));
    await expectDrawn(tester);
  });

  testWidgets('an item that gives up its glass goes on drawing, and so does '
      'one that takes it', (tester) async {
    late StateSetter set;
    var shares = true;
    await pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          set = setState;
          return page(bar: [status(sharesBackground: shares)]);
        },
      ),
    );
    await expectDrawn(tester);
    for (final next in [false, true]) {
      set(() => shares = next);
      for (var i = 0; i < 12; i++) {
        await tester.pump(glassPumpStep);
        await expectDrawn(tester);
      }
      await tester.settleMotion();
      await expectDrawn(tester);
    }
  });

  testWidgets('an item without glass draws where the page below has glass '
      'under its key, and that one again on the way back', (tester) async {
    await pump(tester, page(bar: [status(sharesBackground: true)]));
    navigator.currentState!
        .push(GlassPageRoute<void>(builder: (context) => page(bar: [status()])))
        .ignore();
    await tester.pump();
    await tester.settleMotion();
    await expectDrawn(tester);
    navigator.currentState!.pop();
    await tester.pump();
    await tester.settleMotion();
    await expectDrawn(tester);
  });
}
