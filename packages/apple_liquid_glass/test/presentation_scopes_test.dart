import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Seen = ({Color? accent, bool reduceTransparency, bool reduceMotion});

_Seen _seen(BuildContext context) => (
  accent: GlassTheme.primaryColorOf(context),
  reduceTransparency: GlassTraits.of(context).reduceTransparency,
  reduceMotion: MotionTraitsOverride.of(context).reduceMotion,
);

const _accent = Color(0xFFFF2D55);

void main() {
  setUp(MotionClock.debugReset);

  Future<BuildContext> pump(WidgetTester tester) async {
    late BuildContext source;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, page) =>
            GlassScope(renderer: const FlatGlassRenderer(), child: page!),
        home: GlassTheme(
          data: const GlassThemeData(primaryColor: _accent),
          child: GlassTraitsOverride(
            reduceTransparency: true,
            child: MotionTraitsOverride(
              traits: const MotionTraits(reduceMotion: true),
              child: Builder(
                builder: (context) {
                  source = context;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      ),
    );
    return source;
  }

  const expected = (
    accent: _accent,
    reduceTransparency: true,
    reduceMotion: true,
  );

  testWidgets("a sheet's content keeps the theme, the traits and the motion "
      'preferences around where it was shown from', (tester) async {
    final source = await pump(tester);
    _Seen? seen;
    unawaited(
      showGlassSheet<void>(
        source,
        builder: (context) {
          seen = _seen(context);
          return const SizedBox();
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(seen, expected);
  });

  testWidgets("a popover's content keeps them too", (tester) async {
    final source = await pump(tester);
    _Seen? seen;
    unawaited(
      showGlassPopover<void>(
        source,
        anchorRect: const Rect.fromLTWH(100, 100, 40, 40),
        adaptsToSheet: false,
        builder: (context) {
          seen = _seen(context);
          return const SizedBox(width: 100, height: 100);
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(seen, expected);
  });
}
