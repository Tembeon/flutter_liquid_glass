import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _menu = GlassMenuController();

/// What is on the screen as its window shrinks to nothing, as a minimized one
/// on the desktop does and one side of Android's split screen.
void main() {
  final shows = <String, void Function(BuildContext context)>{
    'the bars': (_) {},
    'a sheet': (context) => unawaited(
      showGlassSheet<void>(
        context: context,
        showDragHandle: true,
        detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
        builder: (_) => const Text('Content'),
      ),
    ),
    'an alert': (context) => unawaited(
      showGlassAlert(
        context: context,
        title: const Text('Title'),
        actions: const [GlassAlertAction(value: 'OK', child: Text('OK'))],
      ),
    ),
    'a popover': (context) => unawaited(
      showGlassPopover<void>(
        context: context,
        anchor: GlassAnchor.context(context),
        adaptation: GlassPopoverAdaptation.none,
        builder: (_) => const Text('Content'),
      ),
    ),
    'a menu': (_) => _menu.open(),
  };
  for (final MapEntry(key: what, value: show) in shows.entries) {
    testWidgets('$what in a window that shrinks to nothing and comes back', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final view = tester.view..devicePixelRatio = 1;
      addTearDown(view.reset);
      const open = Size(800, 600);
      final home = GlobalKey();
      for (final small in const [Size.zero, Size(300, 0), Size(0, 300)]) {
        for (final settled in [true, false]) {
          final reason = '$small, ${settled ? 'at rest' : 'as it opens'}';
          view.physicalSize = open;
          await tester.pumpWidget(
            GlassTestApp(
              key: UniqueKey(),
              builder: (context, child) => GlassScope(
                renderer: const LiquidGlassRenderer(),
                child: child!,
              ),
              home: _Page(key: home),
            ),
          );
          await tester.settleMotion();
          final anchor = tester.element(find.text('More'));
          show(anchor);
          await (settled ? tester.settleMotion() : tester.pumpMotionFrames(6));
          final finger = await tester.startGesture(const Offset(400, 565));
          await tester.pump();
          for (final size in [small, open, small]) {
            view.physicalSize = size;
            await tester.pumpMotionFrames(6);
            await finger.moveBy(const Offset(3, 0));
            await tester.pumpMotionFrames(6);
            expect(tester.takeException(), isNull, reason: reason);
          }
          await finger.up();
          view.physicalSize = open;
          await tester.settleMotion();
          expect(tester.takeException(), isNull, reason: reason);
        }
      }
      await tester.pumpWidget(const SizedBox());
      semantics.dispose();
    });
  }
}

class const _Page({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassTabScaffold(
    tabs: [
      for (final name in ['One', 'Two', 'Three'])
        GlassTab(
          id: name,
          icon: const SizedBox.square(dimension: 24),
          label: Text(name),
          builder: (context) => GlassPageScaffold(
            navigationBar: GlassNavigationBar(title: Text('Page $name')),
            child: Center(
              child: GlassMenuAnchor(
                controller: name == 'One' ? _menu : null,
                menuChildren: [GlassMenuItem(title: 'Copy', onPressed: () {})],
                builder: (context, controller, _) => GlassButton(
                  onPressed: controller.open,
                  child: const Text('More'),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
