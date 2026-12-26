// What the composer reads of the render objects round the glass: how many of
// them, on a page of a thousand. What it finds in them
// `rows_share_read_test.dart` and `painted_past_bounds_test.dart` hold.
@Tags(['composer'])
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/composer/liquid_glass_underlay.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/painted_ink.dart';
import 'package:liquid_glass_renderer/src/rendering/transform_tracking_render_object_mixin.dart';

import 'shared.dart';

const _key = ValueKey('page');

// The times a row was read since it was last set to 0.
int _read = 0;

/// Counts the times what is round it reads its place among its siblings.
class const _Row({super.child}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderRow();
}

class _RenderRow() extends RenderConstrainedBox {
  this
    : super(
        additionalConstraints: const BoxConstraints.tightFor(
          width: 9,
          height: 4,
        ),
      );

  @override
  ParentData? get parentData {
    _read++;
    return super.parentData;
  }
}

Widget _page(List<Widget> rows) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: RepaintBoundary(
      key: _key,
      child: SizedBox(
        width: 200,
        height: 200,
        child: OverflowBox(
          alignment: Alignment.topLeft,
          maxHeight: double.infinity,
          child: Column(children: rows),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('what lies before a glass is read off the rows near it', (
    tester,
  ) async {
    await tester.pumpWidget(
      _page([
        for (var i = 0; i < 500; i++) const _Row(),
        regularGlass,
        const _Row(child: ColoredBox(color: Color(0xFF102030))),
        regularGlass,
        for (var i = 0; i < 500; i++) const _Row(),
      ]),
    );
    final glass = tester.allRenderObjects
        .whereType<RenderLiquidGlassLayer>()
        .last;
    var cut = TransformTrackingRenderObjectMixin.layerOf(glass)!;
    while (cut.previousSibling is! PictureLayer) {
      cut = cut.parent!;
    }
    _read = 0;
    final ink = glass.inkBefore(cut, (object) {
      return object is _RenderRow ? OwnPaint.none : ownPaintOf(object);
    });
    expect(ink, isNotNull);
    expect(_read, lessThan(10));
  });

  group('a boundary that holds more than a walk reads', () {
    late PaintedPast past;
    Future<Rect?> show(WidgetTester tester, List<Widget> rows) async {
      await tester.pumpWidget(_page(rows));
      _read = 0;
      return past.read();
    }

    Future<void> showLong(WidgetTester tester) async {
      await tester.pumpWidget(_page(const []));
      past = PaintedPast(
        tester.renderObject(find.byKey(_key)),
        (object) => object is _RenderRow ? OwnPaint.none : ownPaintOf(object),
      );
      final rows = [for (var i = 0; i < 600; i++) const _Row()];
      expect(await show(tester, rows), isNull);
      expect(_read, greaterThan(500));
    }

    const ink = ColoredBox(color: Color(0xFF102030));

    testWidgets('is not walked again as long as it does', (tester) async {
      await showLong(tester);
      expect(await show(tester, List.filled(600, const _Row())), isNull);
      expect(_read, 0);
      // What repaints or hangs lower holds no fewer.
      expect(
        await show(tester, List.filled(600, const _Row(child: ink))),
        isNull,
      );
      expect(_read, 0);
    });

    testWidgets('is walked again once it holds fewer', (tester) async {
      await showLong(tester);
      final past = await show(tester, List.filled(60, const _Row(child: ink)));
      expect(past?.bottom, 240);
      expect(_read, greaterThan(50));
    });

    testWidgets('is walked again once it shows fewer', (tester) async {
      Widget page({required bool hides}) => Column(
        children: [
          const SizedBox(height: 240),
          const _Row(child: ink),
          Offstage(
            offstage: hides,
            child: Column(children: List.filled(600, const _Row())),
          ),
        ],
      );
      await showLong(tester);
      expect(await show(tester, [page(hides: false)]), isNull);
      expect((await show(tester, [page(hides: true)]))?.bottom, 244);
    });
  });
}
