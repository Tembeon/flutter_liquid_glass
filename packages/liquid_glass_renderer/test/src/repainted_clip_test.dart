// Run with `flutter test --enable-impeller --enable-flutter-gpu`: glass over a
// copy is drawn by a runtime effect, which only Impeller draws.
@Tags(['composer'])
library;

import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/glass_composer.dart';
import 'package:liquid_glass_renderer/src/plan/plan_result.dart';

import 'shared.dart';

const _view = Size(200, 260);
const _clip = Rect.fromLTRB(20, 100, 180, 240);
const _glass = Rect.fromLTRB(30, 170, 170, 230);

Widget _scene(Widget clipped) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      const Positioned.fill(
        child: RepaintBoundary(child: ColoredBox(color: Color(0xFFE8E0D0))),
      ),
      Positioned.fromRect(rect: _clip, child: clipped),
      Positioned.fromRect(
        rect: _glass,
        child: const LiquidGlassLayer(
          settings: LiquidGlassSettings.ios27Clear(),
          child: LiquidGlass(
            shape: LiquidRoundedSuperellipse(radius: 20),
            child: SizedBox.expand(),
          ),
        ),
      ),
    ],
  ),
);

// Rows of a page, [apart] from what holds them: in a repaint boundary, whose
// pictures say themselves where they lie.
Widget _rows(int count, {required bool apart}) {
  final rows = Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: [
      for (var i = 0; i < count; i++)
        const ColoredBox(
          color: Color(0xFF103060),
          child: SizedBox(width: 40, height: 12),
        ),
    ],
  );
  return apart ? RepaintBoundary(child: rows) : rows;
}

final _link = LayerLink();

// An anchor, as a menu's button, [down] a page that is cut to its frame.
Widget _anchored(double down, {required bool apart}) => ClipRect(
  child: Stack(
    clipBehavior: Clip.none,
    children: [
      Positioned(
        left: 60,
        top: down,
        child: CompositedTransformTarget(
          link: _link,
          child: _rows(3, apart: apart),
        ),
      ),
    ],
  ),
);

void main() {
  setUp(() => debugLiquidGlassReadsCopies = true);
  tearDown(() => GlassComposer.debugOnPlan = null);

  // A clip painted again at the rect it had keeps its own instance of it, and
  // its pictures are recorded in another: the copy must still find where
  // what a leader moves in it lies.
  testWidgets('glass shows an anchor moved in a clip that stays', (
    tester,
  ) async {
    GlassPlan? plan;
    GlassComposer.debugOnPlan = (_, next) => plan = next;
    final view = CapturingView(
      tester,
      physicalSize: _view * 2,
      devicePixelRatio: 2,
    );
    Future<Uint8List> drawn(double down, {required bool apart}) async {
      await tester.pumpWidget(
        View(
          key: ValueKey(apart),
          view: view,
          child: _scene(_anchored(down, apart: apart)),
        ),
        wrapWithView: false,
      );
      return await view.bytes(tester);
    }

    for (final down in const [70.0, 60.0, 20.0]) {
      await drawn(0, apart: false);
      final inPlace = await drawn(down, apart: false);
      expect(plan!.reads.single.source, isNot(isA<BackdropRead>()));
      expect(
        largestDifference(inPlace, await drawn(down, apart: true)),
        lessThanOrEqualTo(2),
        reason: 'at $down',
      );
    }
  }, skip: skipProperGlassTests);
}
