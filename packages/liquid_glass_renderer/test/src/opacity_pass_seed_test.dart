// Glass that reads its backdrop inside a fade seeds the fade's pass, which
// starts empty, whatever pushed the fade.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/src/rendering/opacity_pass_seed.dart';

import 'shared.dart';

void main() {
  setUp(() => debugLiquidGlassReadsCopies = false);

  final fades = <String, Widget Function(double opacity, Widget child)>{
    'Opacity': (opacity, child) => Opacity(opacity: opacity, child: child),
    'FadeTransition': (opacity, child) => FadeTransition(
      opacity: AlwaysStoppedAnimation(opacity),
      child: child,
    ),
    'SliverOpacity': (opacity, child) => CustomScrollView(
      slivers: [
        SliverOpacity(
          opacity: opacity,
          sliver: SliverToBoxAdapter(child: child),
        ),
      ],
    ),
    'SliverFadeTransition': (opacity, child) => CustomScrollView(
      slivers: [
        SliverFadeTransition(
          opacity: AlwaysStoppedAnimation(opacity),
          sliver: SliverToBoxAdapter(child: child),
        ),
      ],
    ),
    "a render object's pushOpacity": (opacity, child) =>
        _Pushed(opacity: opacity, child: child),
  };

  for (final MapEntry(key: name, value: fade) in fades.entries) {
    testWidgets('under $name', (tester) async {
      bool seeded() =>
          tester.layers.whereType<OpacitySeedLayer>().single.seeded;
      Future<void> show(double opacity) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(child: fade(opacity, regularGlass)),
        ),
      );

      await show(0.5);
      expect(seeded(), isTrue);
      await show(1);
      expect(seeded(), isFalse);
      await show(0.5);
      expect(seeded(), isTrue);
    }, skip: skipProperGlassTests);
  }

  testWidgets('not in a fade that shows nothing', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: _Pushed(
          opacity: 0.5,
          child: _Pushed(opacity: 0, child: regularGlass),
        ),
      ),
    );
    expect(
      tester.layers.whereType<OpacitySeedLayer>().single.seeded,
      isFalse,
    );
  }, skip: skipProperGlassTests);
}

class _Pushed extends SingleChildRenderObjectWidget {
  const _Pushed({required this.opacity, super.child});

  final double opacity;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPushed(opacity);

  @override
  void updateRenderObject(BuildContext context, _RenderPushed renderObject) =>
      renderObject
        ..opacity = opacity
        ..markNeedsPaint();
}

class _RenderPushed extends RenderProxyBox {
  _RenderPushed(this.opacity);

  double opacity;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) => context.pushOpacity(
    offset,
    Color.getAlphaFromOpacity(opacity),
    super.paint,
  );
}
