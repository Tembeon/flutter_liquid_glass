import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/held_clips.dart';

import 'submitted_scene_binding.dart';

// What a rounded card paints after a backdrop read lies in layers that add the
// card's clip again (`HeldClipsLayer`). As the card changes a part at a time,
// each of its frames is the frame of a card built as it is then.

const _view = Size(320, 240);

typedef _Card = ({
  bool read,
  bool turned,
  Color cover,
  double shift,
  bool last,
});

const _Card _first = (
  read: true,
  turned: false,
  cover: Color(0x8000A000),
  shift: 0,
  last: true,
);

Widget _cardOf(_Card card) => Directionality(
  textDirection: TextDirection.ltr,
  child: ColoredBox(
    color: const Color(0xFFF0E0C0),
    child: Center(
      child: Transform.rotate(
        angle: card.turned ? 0.2 : 0,
        child: SizedBox(
          width: 200,
          height: 120,
          child: ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(30)),
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ClipRect(child: ColoredBox(color: Color(0xFF4060F0))),
                RepaintBoundary(
                  child: Stack(
                    children: [
                      Positioned(
                        left: 60,
                        top: 30,
                        width: 80,
                        height: 40,
                        child: card.read
                            ? const LiquidGlassBackdropFilter(
                                effect: LiquidGlassFilterEffect.frost(sigma: 8),
                                child: ColoredBox(color: Color(0x40FFFFFF)),
                              )
                            : const SizedBox(),
                      ),
                      const Positioned(
                        left: 0,
                        top: 0,
                        width: 30,
                        height: 30,
                        child: ColoredBox(color: Color(0xFFF0F000)),
                      ),
                    ],
                  ),
                ),
                RepaintBoundary(
                  child: Transform.translate(
                    offset: Offset(card.shift, 0),
                    child: ColoredBox(color: card.cover),
                  ),
                ),
                if (card.last)
                  const Align(
                    alignment: Alignment.bottomRight,
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: ColoredBox(color: Color(0xFFF00000)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  ),
);

// Draws its child in rounded corners, or faded in a layer that keeps its place
// at an opacity of zero, as a page transition does: the child's own layer goes
// from one to the other as it is.
class _Page extends SingleChildRenderObjectWidget {
  const _Page({required this.alpha, required super.child});

  final int? alpha;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPage(alpha);

  @override
  void updateRenderObject(BuildContext context, _RenderPage renderObject) =>
      renderObject.alpha = alpha;
}

class _RenderPage extends RenderProxyBox {
  _RenderPage(this._alpha);

  int? get alpha => _alpha;
  int? _alpha;
  set alpha(int? value) {
    if (value == _alpha) return;
    _alpha = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_alpha case final alpha?) {
      context.pushOpacity(offset, alpha, super.paint);
    } else {
      context.pushClipRRect(
        true,
        offset,
        Offset.zero & size,
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(30)),
        super.paint,
      );
    }
  }
}

void main() {
  final binding = SubmittedSceneBinding();

  setUp(() {
    binding
      ..captureWidth = _view.width.toInt()
      ..captureHeight = _view.height.toInt();
  });

  Future<void> prepare(WidgetTester tester) async {
    await tester.runAsync(precacheLiquidGlass);
    tester.view
      ..physicalSize = _view
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('a card that changes draws as one built so', (tester) async {
    await prepare(tester);
    Future<List<int>> frame(_Card card) async {
      await tester.pumpWidget(_cardOf(card));
      return (await binding.nextFramePixels(tester)).bytes;
    }

    final cards = <String, _Card>{
      'as it was': _first,
      'with its cover repainted': (
        read: true,
        turned: false,
        cover: const Color(0x80A00000),
        shift: 0,
        last: true,
      ),
      'with its cover moved': (
        read: true,
        turned: false,
        cover: const Color(0x80A00000),
        shift: 40,
        last: true,
      ),
      'with its last part gone': (
        read: true,
        turned: false,
        cover: const Color(0x80A00000),
        shift: 40,
        last: false,
      ),
      'with the read gone': (
        read: false,
        turned: false,
        cover: const Color(0x80A00000),
        shift: 40,
        last: false,
      ),
      'with the read back': _first,
      'turned': (
        read: true,
        turned: true,
        cover: const Color(0x8000A000),
        shift: 0,
        last: true,
      ),
    };
    final built = <String, List<int>>{};
    for (final MapEntry(:key, :value) in cards.entries) {
      built[key] = await frame(value);
      await tester.pumpWidget(const SizedBox());
    }
    for (final MapEntry(:key, :value) in cards.entries) {
      expect(await frame(value), built[key], reason: 'The card $key.');
    }
  });

  testWidgets('a card at rest keeps its layers', (tester) async {
    await prepare(tester);
    await tester.pumpWidget(_cardOf(_first));
    final layers = tester.layers;
    expect(
      layers.whereType<HeldClipsLayer>(),
      hasLength(ui.ImageFilter.isShaderFilterSupported ? 2 : 0),
    );
    binding.scheduleFrame();
    await tester.pump();
    expect(tester.layers, layers);

    // The cover's own layer paints again, and what it lies in stays.
    await tester.pumpWidget(
      _cardOf((
        read: true,
        turned: false,
        cover: const Color(0x80A00000),
        shift: 0,
        last: true,
      )),
    );
    expect(
      tester.layers.whereType<HeldClipsLayer>(),
      layers.whereType<HeldClipsLayer>(),
    );
  });

  testWidgets('a page that turns from rounded corners to a fade draws '
      'the frame it is hidden in', (tester) async {
    await prepare(tester);
    Future<List<int>> frame(int? alpha) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ColoredBox(
            color: const Color(0xFFF0E0C0),
            child: _Page(
              alpha: alpha,
              child: const RepaintBoundary(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: LiquidGlassBackdropFilter(
                        effect: LiquidGlassFilterEffect.frost(sigma: 8),
                        child: ColoredBox(color: Color(0x8000A000)),
                      ),
                    ),
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: ColoredBox(color: Color(0x40A00000)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      return (await binding.nextFramePixels(tester)).bytes;
    }

    final built = <int?, List<int>>{};
    for (final alpha in [null, 0, 128, 255]) {
      built[alpha] = await frame(alpha);
      await tester.pumpWidget(const SizedBox());
    }
    for (final alpha in [null, 0, 128, null, 0, 255]) {
      expect(await frame(alpha), built[alpha], reason: 'At $alpha.');
    }
  });
}
