import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/capturing_view.dart';
import '../support/swipe_rows.dart';

/// Counts how often it is laid out and painted.
class const _Spy({super.key, super.child})
    extends SingleChildRenderObjectWidget {
  @override
  _RenderSpy createRenderObject(BuildContext context) => _RenderSpy();
}

class _RenderSpy() extends RenderProxyBox {
  int layouts = 0;
  int paints = 0;

  void reset() => layouts = paints = 0;

  @override
  void performLayout() {
    layouts++;
    super.performLayout();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    paints++;
    super.paint(context, offset);
  }
}

void main() {
  const content = ValueKey('content');
  const next = ValueKey('next');
  const page = ValueKey('page');

  // A page of a row and what stands under it.
  Widget host({GlassSwipeActionsController? controller}) => swipeHost(
    _Spy(
      key: page,
      child: Column(
        children: [
          RawGlassSwipeActions(
            controller: controller,
            swipedColor: const Color(0xFF808080),
            trailing: [GlassSwipeAction(title: 'A', onPressed: () {})],
            actionBuilder: (context, details) =>
                const SizedBox(width: swipeActionWidth, child: Text('action')),
            child: const _Spy(
              key: content,
              child: SizedBox(
                width: double.infinity,
                height: 44,
                child: Text('row'),
              ),
            ),
          ),
          const _Spy(
            key: next,
            child: SizedBox(width: double.infinity, height: 44),
          ),
        ],
      ),
    ),
  );

  testWidgets('a swipe neither lays out nor paints what is around its row, '
      'and paints the row only as it leaves its place, starts home and comes '
      'back', (
    tester,
  ) async {
    final controller = GlassSwipeActionsController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(host(controller: controller));
    _RenderSpy spy(Key key) => tester.renderObject(find.byKey(key));
    final spies = [spy(page), spy(content), spy(next)];
    void reset() {
      for (final spy in spies) {
        spy.reset();
      }
    }

    reset();
    final finger = await tester.startGesture(
      tester.getCenter(find.text('row')),
    );
    await finger.moveBy(const Offset(-30, 0));
    await tester.pump(swipeCatchUp);
    expect(leftOf(tester, 'row'), closeTo(-5, 0.5));
    for (final spy in spies) {
      expect(spy.layouts, 0);
      expect(spy.paints, lessThanOrEqualTo(1));
    }

    reset();
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(-8, 0));
      await tester.pump(glassPumpStep);
    }
    await tester.pump(swipeCatchUp);
    expect(leftOf(tester, 'row'), closeTo(-101, 0.5));
    await finger.up();
    for (var i = 0; i < 20; i++) {
      await tester.pump(glassPumpStep);
    }
    for (final spy in spies) {
      expect((spy.layouts, spy.paints), (0, 0));
    }

    await tester.settleMotion();
    reset();
    controller.close();
    await tester.settleMotion();
    expect(leftOf(tester, 'row'), 0);
    for (final spy in spies) {
      expect(spy.layouts, 0);
      // The row as it starts home, on its own ground again, and as it is
      // there.
      expect(spy.paints, lessThanOrEqualTo(spy == spies[1] ? 2 : 1));
    }
  });

  testWidgets('a row at rest adds no layer of its own, and one that is '
      'swiped keeps the state of its content', (tester) async {
    int layers() {
      var count = 0;
      void visit(Layer layer) {
        count++;
        if (layer is ContainerLayer) {
          for (
            var child = layer.firstChild;
            child != null;
            child = child.nextSibling
          ) {
            visit(child);
          }
        }
      }

      visit(tester.binding.renderViews.first.debugLayer!);
      return count;
    }

    await tester.pumpWidget(host());
    final rest = layers();
    final row = tester.element(find.text('row'));
    await swipeRow(tester, 'row', -swipeOpen);
    expect(layers(), greaterThan(rest));
    expect(tester.element(find.text('row')), same(row));
    await tester.tapAt(const Offset(40, 22));
    await tester.settleMotion();
    expect(layers(), rest);
    expect(tester.element(find.text('row')), same(row));
  });

  testWidgets('a row that moves by itself stays on its card', (tester) async {
    final controller = GlassSwipeActionsController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      swipeHost(
        RepaintBoundary(
          key: page,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 60),
            child: RawGlassSwipeActions(
              controller: controller,
              trailing: [GlassSwipeAction(title: 'A', onPressed: () {})],
              actionBuilder: (context, details) =>
                  const SizedBox(width: swipeActionWidth),
              child: const SizedBox(
                width: double.infinity,
                height: 44,
                child: ColoredBox(color: Color(0xFFFFFFFF)),
              ),
            ),
          ),
        ),
      ),
    );
    // How opaque the page is beside the card and in it.
    Future<(int, int)> beside() async {
      final pixels = await boundaryPixels(tester, find.byKey(page));
      return (
        pixels.at(const Offset(50, 22)).a,
        pixels.at(const Offset(70, 22)).a,
      );
    }

    expect(await beside(), (0, 255));
    for (final move in [controller.open, controller.close]) {
      move();
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 32));
        expect(await beside(), (0, 255), reason: 'frame $i');
      }
      await tester.settleMotion();
      expect(await beside(), (0, 255));
    }
  });
}
