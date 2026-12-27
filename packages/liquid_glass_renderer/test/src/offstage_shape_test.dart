import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_appearance.dart';
import 'package:liquid_glass_renderer/src/painting/glass_color_model.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/painting/glass_work.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';
import 'package:material_ui/material_ui.dart';

import 'shared.dart';
import 'submitted_scene_binding.dart';

const _width = 240;
const _height = 160;

/// Where the offstage shape would be.
const _offstageSpot = (x: 180, y: 80);

/// The ways Flutter keeps a child it does not paint.
final _hiders = <String, Widget Function(bool hidden, Widget child)>{
  'an Offstage': (hidden, child) => Offstage(offstage: hidden, child: child),
  'an indexed stack': (hidden, child) =>
      IndexedStack(index: hidden ? 0 : 1, children: [const SizedBox(), child]),
  'an indexed stack that shows none': (hidden, child) =>
      IndexedStack(index: hidden ? null : 0, children: [child]),
  'an overlay with an opaque entry': (hidden, child) =>
      _Covered(covered: hidden, child: child),
  'a visibility that keeps its size': (hidden, child) => Visibility(
    visible: !hidden,
    maintainState: true,
    maintainAnimation: true,
    maintainSize: true,
    child: child,
  ),
  'a visibility that keeps everything': (hidden, child) =>
      Visibility.maintain(visible: !hidden, child: child),
  'a sliver offstage': (hidden, child) => _scrolled(
    SliverOffstage(
      offstage: hidden,
      sliver: SliverToBoxAdapter(child: child),
    ),
  ),
  'a sliver of no opacity': (hidden, child) => _scrolled(
    SliverOpacity(
      opacity: hidden ? 0 : 1,
      sliver: SliverToBoxAdapter(child: child),
    ),
  ),
  'a sliver visibility that keeps its state': (hidden, child) => _scrolled(
    SliverVisibility(
      visible: !hidden,
      maintainState: true,
      sliver: SliverToBoxAdapter(child: child),
    ),
  ),
  'a sliver visibility that keeps its size': (hidden, child) => _scrolled(
    SliverVisibility(
      visible: !hidden,
      maintainState: true,
      maintainAnimation: true,
      maintainSize: true,
      sliver: SliverToBoxAdapter(child: child),
    ),
  ),
  'a sliver visibility that keeps everything': (hidden, child) => _scrolled(
    SliverVisibility.maintain(
      visible: !hidden,
      sliver: SliverToBoxAdapter(child: child),
    ),
  ),
  'a sliver visibility around a group of its own': (hidden, child) => _scrolled(
    SliverVisibility.maintain(
      visible: !hidden,
      sliver: SliverToBoxAdapter(
        child: LiquidGlassBlendGroup(child: child),
      ),
    ),
  ),
};

Widget _scrolled(Widget sliver) => CustomScrollView(slivers: [sliver]);

class _Covered extends StatefulWidget {
  const _Covered({required this.covered, required this.child});

  final bool covered;
  final Widget child;

  @override
  State<_Covered> createState() => _CoveredState();
}

class _CoveredState extends State<_Covered> {
  late final _page = OverlayEntry(
    maintainState: true,
    builder: (_) => widget.child,
  );
  late final _cover = OverlayEntry(
    opaque: widget.covered,
    builder: (_) => const SizedBox(),
  );

  @override
  void didUpdateWidget(_Covered oldWidget) {
    super.didUpdateWidget(oldWidget);
    _cover.opaque = widget.covered;
  }

  @override
  void dispose() {
    for (final entry in [_page, _cover]) {
      entry
        ..remove()
        ..dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Overlay(initialEntries: [_page, _cover]);
}

void main() {
  final binding = SubmittedSceneBinding()..captureEachAt(_width, _height);
  int differingBytes(RgbaImage a, RgbaImage b) {
    var count = 0;
    for (var i = 0; i < a.bytes.length; i++) {
      if ((a.bytes[i] - b.bytes[i]).abs() > 2) count++;
    }
    return count;
  }

  for (final MapEntry(key: hider, value: hide) in _hiders.entries) {
    for (final (fake, grouped) in [
      for (final fake in [false, true])
        for (final grouped in [false, true]) (fake, grouped),
    ]) {
      final variant = 'in $hider, ${fake ? 'fake' : 'real'} grouped=$grouped';

      Widget shape() => const RawGlass(
        shape: LiquidOval(),
        child: SizedBox.square(dimension: 80),
      );

      /// A layer with one onstage shape, unless [alone], and, unless [second]
      /// is null, a second shape that is hidden as [second] says, behind a
      /// [RepaintBoundary] of a fixed size so toggling it neither lays out
      /// nor repaints the layer.
      Widget scene(ValueNotifier<bool>? second, {bool alone = false}) {
        final children = Stack(
          children: [
            if (!alone) Positioned(left: 20, top: 40, child: shape()),
            if (second != null)
              Positioned(
                left: 140,
                top: 40,
                child: SizedBox.square(
                  dimension: 80,
                  child: RepaintBoundary(
                    child: ValueListenableBuilder<bool>(
                      valueListenable: second,
                      builder: (_, hidden, child) => hide(hidden, child!),
                      child: shape(),
                    ),
                  ),
                ),
              ),
          ],
        );
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Stack(
            children: [
              const Positioned.fill(child: ColoredBox(color: Colors.white)),
              const Positioned.fill(child: GridPaper(color: Colors.black)),
              RawGlassLayer(
                fake: fake,
                settings: const GlassOptics(
                  blur: 8,
                ),
                defaultAppearance: const GlassAppearance(
                  colorModel: GlassColorModel.direct(
                    brightness: Brightness.light,
                  ),
                  tint: Color(0x80FF0000),
                ),
                child: grouped
                    ? LiquidGlassBlendGroup(child: children)
                    : children,
              ),
            ],
          ),
        );
      }

      testWidgets('an offstage shape in a layer is not rendered: $variant', (
        tester,
      ) async {
        useView(tester, Size(_width.toDouble(), _height.toDouble()));
        final offstage = ValueNotifier(true);
        addTearDown(offstage.dispose);

        await tester.pumpWidget(scene(null));
        await tester.pumpAndSettle();
        final without = await binding.nextFramePixels(tester);

        await tester.pumpWidget(scene(offstage));
        await tester.pumpAndSettle();
        expect(
          differingBytes(without, await binding.nextFramePixels(tester)),
          0,
          reason: 'the offstage shape draws nothing',
        );

        offstage.value = false;
        await tester.pumpAndSettle();
        final onstage = await binding.nextFramePixels(tester);
        expect(
          onstage.rgbaAt(_offstageSpot.x, _offstageSpot.y),
          isNot(without.rgbaAt(_offstageSpot.x, _offstageSpot.y)),
          reason: 'the shape draws once it is onstage',
        );

        offstage.value = true;
        await tester.pumpAndSettle();
        expect(
          differingBytes(without, await binding.nextFramePixels(tester)),
          0,
          reason: 'the shape draws nothing once offstage again',
        );
      });

      for (final alone in [false, true]) {
        testWidgets('a shape turning onstage and offstage under its own '
            'boundary shows in that frame: $variant alone=$alone', (
          tester,
        ) async {
          useView(tester, Size(_width.toDouble(), _height.toDouble()));
          final offstage = ValueNotifier(true);
          addTearDown(offstage.dispose);

          await tester.pumpWidget(scene(offstage, alone: alone));
          await tester.pumpAndSettle();
          final without = await binding.nextFramePixels(tester);

          GlassWork.lateMarks = 0;
          offstage.value = false;
          // One frame: the capture's pump is the one the change lands in.
          final onstage = await binding.nextFramePixels(tester);
          expect(
            onstage.rgbaAt(_offstageSpot.x, _offstageSpot.y),
            isNot(without.rgbaAt(_offstageSpot.x, _offstageSpot.y)),
            reason: 'the shape draws in the frame it comes onstage',
          );
          expect(
            GlassWork.lateMarks,
            0,
            reason: 'nothing is drawn a frame late',
          );

          offstage.value = true;
          expect(
            differingBytes(without, await binding.nextFramePixels(tester)),
            0,
            reason: 'the shape draws nothing from the frame it goes offstage',
          );
          expect(
            GlassWork.lateMarks,
            0,
            reason: 'nothing is drawn a frame late',
          );
        });
      }
    }
  }

  testWidgets('glass a visibility shows in place of its child draws, also as '
      'one around it hides it and shows it', (tester) async {
    useView(tester, Size(_width.toDouble(), _height.toDouble()));
    final around = ValueNotifier(true);
    addTearDown(around.dispose);
    const glass = RawGlass(
      shape: LiquidOval(),
      child: SizedBox.square(dimension: 80),
    );
    // Its child is built once: what is around it reaches the glass alone.
    const replaced = Visibility(
      visible: false,
      replacement: glass,
      child: SizedBox(),
    );
    Widget scene(Widget child) => Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: Colors.white,
        child: RawGlassLayer(
          defaultAppearance: const GlassAppearance(
            colorModel: GlassColorModel.direct(brightness: Brightness.light),
            tint: Color(0x80FF0000),
          ),
          child: Align(alignment: Alignment.centerRight, child: child),
        ),
      ),
    );
    await tester.pumpWidget(scene(glass));
    final drawn = await binding.nextFramePixels(tester);
    await tester.pumpWidget(scene(const SizedBox()));
    final empty = await binding.nextFramePixels(tester);
    expect(differingBytes(drawn, empty), isPositive);

    await tester.pumpWidget(
      scene(
        ValueListenableBuilder(
          valueListenable: around,
          builder: (_, visible, child) =>
              Visibility.maintain(visible: visible, child: child!),
          child: replaced,
        ),
      ),
    );
    expect(differingBytes(await binding.nextFramePixels(tester), drawn), 0);
    around.value = false;
    expect(differingBytes(await binding.nextFramePixels(tester), empty), 0);
    around.value = true;
    expect(differingBytes(await binding.nextFramePixels(tester), drawn), 0);
  });
}
