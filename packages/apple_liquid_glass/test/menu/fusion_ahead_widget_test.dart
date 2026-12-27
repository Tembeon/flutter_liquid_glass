import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_fusion.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_fusion_worker.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(microseconds: 16667);
const _touched = Key('touched');
const _look = SizedBox(key: _touched, width: 80, height: 44);

Widget _menu(
  Widget Function(GlassMenuController controller) control, [
  GlassMenuController? controller,
]) => GlassMenuAnchor(
  controller: controller,
  menuChildren: [
    for (final title in ['Copy', 'Paste', 'Rename', 'Share'])
      GlassMenuItem(title: title, onPressed: () {}),
  ],
  builder: (context, controller, child) => control(controller),
);

Widget _glass(GlassMenuController menu) =>
    GlassButton(onPressed: menu.open, child: _look);

Widget _button(Alignment alignment) =>
    Align(alignment: alignment, child: _menu(_glass));

Widget _barItem(List<GlassBarEntry> beside) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: const Text('Page'),
    trailing: [
      ...beside,
      GlassBarItem(
        icon: const SizedBox.square(key: _touched, dimension: 22),
        semanticLabel: 'More',
        menuChildren: [
          for (final title in ['Copy', 'Paste', 'Rename', 'Share'])
            GlassMenuItem(title: title, onPressed: () {}),
        ],
      ),
    ],
  ),
  child: const SizedBox.expand(),
);

void main() {
  setUp(() {
    MenuFusion.debugPrefetch = true;
    MenuFusion.debugReset();
  });
  tearDown(() {
    MenuFusion.debugPrefetch = null;
    MenuFusion.debugReset();
    FusionWorker.reset();
  });

  Future<void> frames(WidgetTester tester, int count) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(_frame);
      await tester.runAsync(() async {
        while (!FusionWorker.debugIsIdle) {
          await Future<void>.delayed(const Duration(milliseconds: 1));
        }
      });
    }
  }

  Future<({int served, int here})> fusions(
    WidgetTester tester,
    Widget page,
    Future<void> Function() open,
  ) async {
    tester.view.display.refreshRate = 60;
    addTearDown(tester.view.display.resetRefreshRate);
    await tester.pumpWidget(GlassTestApp(home: page));
    await tester.settleMotion();
    final served = MenuFusion.debugServedAhead;
    final here = MenuFusion.debugFusedHere;
    await open();
    await frames(tester, 24);
    return (
      served: MenuFusion.debugServedAhead - served,
      here: MenuFusion.debugFusedHere - here,
    );
  }

  for (final (name, page) in [
    ('a glass button low on the page', _button(const Alignment(0.6, 0.7))),
    ('a glass button high on the page', _button(const Alignment(-0.4, -0.6))),
    ('a bar item alone', _barItem(const [])),
    (
      'a bar item in a capsule',
      _barItem([
        GlassBarItem(
          icon: const SizedBox.square(dimension: 22),
          semanticLabel: 'Like',
          onPressed: () {},
        ),
      ]),
    ),
  ]) {
    for (final held in const [0, 1, 3, 12]) {
      testWidgets('the menu of $name fuses no frame of its own after a tap of '
          '$held frames', (tester) async {
        final fused = await fusions(tester, page, () async {
          final finger = await tester.startGesture(
            tester.getCenter(find.byKey(_touched)),
          );
          await frames(tester, held);
          await finger.up();
        });
        expect(fused.here, 0, reason: '$fused');
        expect(fused.served, greaterThan(15), reason: '$fused');
      });
    }

    testWidgets('the menu of $name held open fuses no frame of its own', (
      tester,
    ) async {
      late TestGesture finger;
      final fused = await fusions(tester, page, () async {
        finger = await tester.startGesture(
          tester.getCenter(find.byKey(_touched)),
        );
        await frames(tester, 24);
      });
      await finger.up();
      expect(fused.here, 0, reason: '$fused');
      expect(fused.served, greaterThan(15), reason: '$fused');
    });
  }

  final button = _button(Alignment.center);

  testWidgets('a finger that leaves the button before its hold opens the menu '
      'leaves no fusion behind', (tester) async {
    final fused = await fusions(tester, button, () async {
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(_touched)),
      );
      await frames(tester, 13);
      expect(FusionWorker.debugHasReady, isTrue);
      await finger.cancel();
      expect(FusionWorker.debugHasReady, isFalse);
    });
    expect(fused, (served: 0, here: 0));
  });

  testWidgets('a menu closed before its tap opens it leaves no fusion behind', (
    tester,
  ) async {
    final menu = GlassMenuController();
    final page = Center(child: _menu(_glass, menu));
    final fused = await fusions(tester, page, () async {
      await tester.tap(find.byKey(_touched));
      await frames(tester, 5);
      expect(FusionWorker.debugHasReady, isTrue);
      menu.close();
      expect(FusionWorker.debugHasReady, isFalse);
    });
    expect(fused, (served: 0, here: 0));
  });

  testWidgets('a menu that fades in place asks for no fusion as its tap waits '
      'to open it', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final fused = await fusions(tester, button, () async {
      await tester.tap(find.byKey(_touched));
      await frames(tester, 5);
      expect(FusionWorker.debugHasReady, isFalse);
    });
    expect(find.text('Copy'), findsOneWidget);
    expect(fused, (served: 0, here: 0));
  });
}
