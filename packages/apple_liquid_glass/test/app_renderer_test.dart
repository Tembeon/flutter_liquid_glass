import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);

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
}) extends StatefulWidget {
  @override
  State<_AppLens> createState() => _AppLensState();
}

class _AppLensState() extends State<_AppLens> {
  final _content = LiquidLensContent();

  @override
  void dispose() {
    final report = widget.details.lensContent;
    if (report != null && identical(report.value, _content)) {
      report.value = null;
    }
    _content.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final details = widget.details;
    final traits = GlassTraits.of(context);
    _content
      ..devicePixelRatio = traits.viewPixelRatio
      ..reduceTransparency = traits.reduceTransparency;
    if (!details.lens.small && details.lensContent != null) {
      details.lensContent!.value = _content;
      widget.reported.add(_content);
    }
    return Stack(
      fit: StackFit.passthrough,
      children: [
        FlatGlassSurface(details: details),
        Positioned.fill(
          child: GlassLensShadows(
            frame: details.frame,
            small: details.lens.small,
            brightness: traits.brightness,
          ),
        ),
      ],
    );
  }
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
      await tester.pump(_frame);
    }
    expect(shadows, isNot(paintsNothing));
    await gesture.up();
    for (var i = 0; i < 120; i++) {
      await tester.pump(_frame);
    }
    expect(shadows, paintsNothing);
  });

  test("the lens laws an app's renderer reads are the package's", () {
    expect(
      GlassLensContentLaw.shownDepth(11.2, shortSide: 70),
      closeTo(11.2, 1e-9),
    );
    expect(
      GlassLensShadowLaw.ringOpacity(
        small: false,
        brightness: Brightness.light,
      ),
      GlassLensShadowLaw.largeRing,
    );
  });
}
