import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/liquid.dart';
import 'package:apple_liquid_glass/src/liquid/lens_shadows.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final class const _AppRenderer(final List<GlassLensContent> reported)
    extends GlassRenderer {
  @override
  Widget buildSurface(BuildContext context, GlassSurfaceDetails details) =>
      buildHighlights(
        context,
        details,
        details.role == GlassRole.lens
            ? _AppLens(details: details, reported: reported)
            : FlatGlassSurface(details: details),
      );
}

class const _AppLens({
  required final GlassSurfaceDetails details,
  required final List<GlassLensContent> reported,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => LiquidLensContent(
    details: details,
    child: Builder(
      builder: (context) {
        if (details.lensContent?.value case final content?) {
          reported.add(content);
        }
        return Stack(
          fit: StackFit.passthrough,
          children: [
            FlatGlassSurface(details: details),
            Positioned.fill(child: GlassLensShadows(details: details)),
          ],
        );
      },
    ),
  );
}

void main() {
  testWidgets("an app's own renderer draws a control's bodies flat and its "
      "lens with the package's shadows and bent content, from the public "
      'libraries alone', (tester) async {
    final reported = <GlassLensContent>[];
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: GlassScope(
            renderer: _AppRenderer(reported),
            child: Center(
              child: SizedBox(
                width: 300,
                child: GlassSegmentedControl<String>(
                  segments: const [
                    GlassSegment(value: 'a', label: Text('One')),
                    GlassSegment(value: 'b', label: Text('Two')),
                  ],
                  groupValue: 'a',
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(FlatGlassSurface), findsWidgets);
    expect(reported, isNotEmpty);
    expect(reported.toSet(), hasLength(1));
    final shadows = tester.renderObject<RenderGlassLensShadows>(
      find.byType(GlassLensShadows),
    );
    expect(shadows, paintsNothing);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('One')),
    );
    for (var i = 0; i < 12; i++) {
      await gesture.moveBy(const Offset(4, 0));
      await tester.pump(glassPumpStep);
    }
    expect(shadows, isNot(paintsNothing));
    await gesture.up();
    await tester.settleMotion();
    expect(shadows, paintsNothing);
  });

  test("a renderer that changes one thing of a surface's details keeps "
      'the rest', () {
    final frame = ValueNotifier(const GlassFrame());
    final states = ValueNotifier(<WidgetState>{});
    final content = ValueNotifier<GlassLensContent?>(null);
    addTearDown(frame.dispose);
    addTearDown(states.dispose);
    addTearDown(content.dispose);
    const child = SizedBox();
    final details = GlassSurfaceDetails(
      role: GlassRole.lens,
      glass: const Glass.regular(),
      frame: frame,
      lens: const GlassLens.sliderThumb(),
      statesListenable: states,
      focusColor: const Color(0xFF010203),
      hoverColor: const Color(0xFF040506),
      lensContent: content,
      child: child,
    );

    final clear = details.copyWith(glass: const Glass.clear());
    expect(clear.glass, const Glass.clear());
    expect(clear.role, GlassRole.lens);
    expect(clear.frame, details.frame);
    expect(clear.lens, const GlassLens.sliderThumb());
    expect(clear.statesListenable, same(states));
    expect(clear.focusColor, const Color(0xFF010203));
    expect(clear.hoverColor, const Color(0xFF040506));
    expect(clear.lensContent, same(content));
    expect(clear.child, same(child));
  });

  test("the lens laws an app's renderer reads are the package's", () {
    expect(
      LiquidGlassContentBend.shownDepthThrough(
        GlassLensContentLaw.bends(70),
        11.2,
      ),
      closeTo(11.2, 1e-9),
    );
    expect(
      GlassLensShadowLaw.ringOpacity(
        kind: GlassLensKind.selection,
        brightness: Brightness.light,
      ),
      GlassLensShadowLaw.largeRing,
    );
  });
}
