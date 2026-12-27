import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_fusion.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_fusion_worker.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _touched = Key('touched');
const _look = SizedBox(key: _touched, width: 80, height: 44);

Widget _menu(Widget Function(GlassMenuController controller) control) =>
    GlassMenuAnchor(
      menuChildren: [GlassMenuItem(title: 'Copy', onPressed: () {})],
      builder: (context, controller, child) => control(controller),
    );

void main() {
  setUp(() {
    FusionWorker.debugStop();
    MenuFusion.debugPrefetch = true;
  });
  tearDown(() {
    MenuFusion.debugPrefetch = null;
    FusionWorker.debugStop();
  });

  Future<void> touch(WidgetTester tester) async {
    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(_touched)),
    );
    await finger.cancel();
    await tester.settleMotion();
  }

  Future<void> show(WidgetTester tester, Widget control) async {
    await tester.pumpWidget(GlassTestApp(home: Center(child: control)));
    expect(FusionWorker.debugStarted, 0, reason: 'nothing starts as it builds');
  }

  for (final (name, control) in [
    (
      "a menu's glass button",
      _menu(
        (menu) => GlassButton(onPressed: menu.open, child: _look),
      ),
    ),
    ("a menu's control without glass", _menu((_) => _look)),
    (
      'a glass button a sheet zooms out of',
      GlassZoomSource(
        source: MotionSource(),
        child: GlassButton(onPressed: () {}, child: _look),
      ),
    ),
  ]) {
    testWidgets('$name starts the isolates that fuse ahead as it is touched, '
        'once', (tester) async {
      await show(tester, control);
      for (var i = 0; i < 2; i++) {
        await touch(tester);
        expect(FusionWorker.debugStarted, MenuFusion.prefetchFrames);
      }
    });
  }

  testWidgets('a button nothing grows out of starts none', (tester) async {
    await show(tester, GlassButton(onPressed: () {}, child: _look));
    await touch(tester);
    expect(FusionWorker.debugStarted, 0);
  });

  testWidgets('a build that fuses nothing ahead starts none', (tester) async {
    MenuFusion.debugPrefetch = false;
    await show(tester, _menu((_) => _look));
    await touch(tester);
    expect(FusionWorker.debugStarted, 0);
  });
}
