// Glass that comes to its place in the frame's resolve phase, after the view's
// layout. Run with `flutter test --enable-impeller --enable-flutter-gpu`:
// without Impeller there is no glass to mount.
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';

import 'support/glass_reads.dart';

/// Lays its child out at [target] wide, which it takes in the resolve phase.
class const _Late(final ValueNotifier<double> target, {super.child})
    extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLate(target);
}

class _RenderLate(final ValueNotifier<double> target)
    extends RenderProxyBox
    with MotionResolveHost {
  this {
    target.addListener(markNeedsLayout);
  }

  late double _width = target.value;

  @override
  void performLayout() {
    child!.layout(BoxConstraints.tightFor(width: _width, height: 100));
    size = constraints.biggest;
    scheduleResolve();
  }

  @override
  void resolve() {
    if (_width == target.value) return;
    _width = target.value;
    markNeedsLayout();
  }

  @override
  void dispose() {
    target.removeListener(markNeedsLayout);
    super.dispose();
  }
}

void main() {
  for (final (name, inOverlay) in [
    ('a LayoutBuilder', false),
    ('an OverlayPortal under a LayoutBuilder', true),
  ]) {
    testWidgets("a view's first glass may come in $name after the layout, and "
        'go there', (tester) async {
      await tester.runAsync(precacheGlass);
      glassHostWindow.apply(tester);
      final width = ValueNotifier<double>(50);
      addTearDown(width.dispose);
      late OverlayPortalController portal;
      const glass = Center(
        child: SizedBox(
          width: 50,
          height: 50,
          child: GlassSurface(child: SizedBox.expand()),
        ),
      );
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => GlassScope(
            renderer: const LiquidGlassRenderer(),
            child: Overlay(
              initialEntries: [
                OverlayEntry(
                  builder: (context) => _Late(
                    width,
                    child: LayoutBuilder(
                      builder: (context, constraints) =>
                          switch (constraints.maxWidth) {
                            < 100 => const SizedBox(),
                            _ when !inOverlay => glass,
                            _ => OverlayPortal(
                              controller: portal,
                              overlayChildBuilder: (context) => glass,
                            ),
                          },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      for (final (to, shown) in [(150.0, 1), (50.0, 0), (150.0, 1)]) {
        portal = OverlayPortalController()..show();
        width.value = to;
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'at $to wide');
        expect(find.byType(GlassSurface), findsExactly(shown));
        await tester.pump();
      }
    });
  }

  testWidgets('the glass of a menu whose source goes stays the frame its '
      'source goes in, over what lies there then', (tester) async {
    debugLiquidGlassReadsCopies = true;
    await tester.runAsync(precacheGlass);
    glassHostWindow.apply(tester);
    final reads = GlassReadsProbe();
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => GlassScope(
          renderer: const LiquidGlassRenderer(),
          child: Overlay(
            initialEntries: [
              OverlayEntry(
                builder: (context) => ColoredBox(
                  color: const Color(0xFF204060),
                  child: Center(
                    child: ValueListenableBuilder(
                      valueListenable: shown,
                      builder: (context, shown, _) => !shown
                          ? const Text('Gone')
                          : GlassMenuAnchor(
                              menuChildren: [
                                GlassMenuItem(title: 'Copy', onPressed: () {}),
                              ],
                              builder: (context, controller, child) =>
                                  GlassButton(
                                    onPressed: controller.open,
                                    child: const Text('More'),
                                  ),
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('More'));
    await reads.pumpFrames(tester, 40);
    reads.expectReadsCopies();
    shown.value = false;
    for (var i = 0; i < 4; i++) {
      await reads.pumpFrames(tester, 1);
      expect(tester.takeException(), isNull);
      expect(find.text('Copy'), findsOneWidget);
      reads.expectReadsCopies();
    }
    await reads.pumpFrames(tester, 40);
    expect(find.text('Copy'), findsNothing);
  }, skip: skipWithoutCopies);
}
