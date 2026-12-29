// A sheet shown from another on an iPad: it takes the place of the one below
// where both stand in the same one, and stands over it as a first sheet where
// it is of another width or at another side. So does a sheet of a navigator
// inside a sheet, in any window: it stands in that sheet's content.
// Wherever two sheets do not stack, the upper one dims what lies below it.
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart' show pageDimOpacities;

typedef _Kind = ({
  GlassSheetSizing sizing,
  GlassSheetPlacement placement,
});

const _Kind _page = (
  sizing: GlassSheetSizing.page,
  placement: GlassSheetPlacement.automatic,
);
const _Kind _column = (
  sizing: GlassSheetSizing.form,
  placement: GlassSheetPlacement.center,
);
const _Kind _leading = (
  sizing: GlassSheetSizing.form,
  placement: GlassSheetPlacement.leading,
);
const _Kind _trailing = (
  sizing: GlassSheetSizing.form,
  placement: GlassSheetPlacement.trailing,
);

final class _Sheet() {
  final controller = GlassSheetController();
  final content = GlobalKey();

  void show(
    BuildContext context,
    _Kind kind,
    GlassSheetDetent detent, {
    PresentationLevel level = PresentationLevel.window,
    bool hasPages = false,
  }) {
    unawaited(
      showGlassSheet<void>(
        context: context,
        controller: controller,
        sizing: kind.sizing,
        placement: kind.placement,
        detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
        initialDetent: detent,
        level: level,
        builder: (_) => AnnotatedRegion(
          value: this,
          child: hasPages
              ? Navigator(
                  onGenerateRoute: (_) => PageRouteBuilder<void>(
                    pageBuilder: (_, _, _) => SizedBox.expand(key: content),
                  ),
                )
              : SizedBox.expand(key: content),
        ),
      ),
    );
  }

  BuildContext get context => content.currentContext!;

  Rect drawnIn(WidgetTester tester) {
    final box = tester.renderObject<RenderBox>(find.byKey(content));
    return MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
  }

  bool isDrawn(WidgetTester tester) => tester.layers
      .whereType<AnnotatedRegionLayer<_Sheet>>()
      .any((layer) => layer.value == this);
}

Future<(_Sheet, _Sheet)> _stack(
  WidgetTester tester, {
  required _Kind lower,
  required _Kind upper,
  required GlassSheetDetent detent,
}) async {
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    GlassTestApp(navigatorKey: navigator, home: const SizedBox()),
  );
  final below = _Sheet()..show(navigator.currentContext!, lower, detent);
  await tester.settleMotion();
  final above = _Sheet()..show(below.context, upper, detent);
  return (below, above);
}

final _dim = moreOrLessEquals(0.2, epsilon: 1e-6);

void main() {
  for (final (what, lower, upper) in const [
    ('a column over a page sheet', _page, _column),
    ('a page sheet over a column', _column, _page),
    ('a trailing column over a leading one', _leading, _trailing),
  ]) {
    for (final window in [
      GlassTestWindows.iPadPro11,
      GlassTestWindows.iPadFull,
    ]) {
      testWidgets('$what leaves it drawn at every frame and dims it as a '
          'first sheet, ${window.name}', (tester) async {
        window.apply(tester);
        final (below, above) = await _stack(
          tester,
          lower: lower,
          upper: upper,
          detent: GlassSheetDetent.medium,
        );
        final rest = below.drawnIn(tester);
        for (var frame = 0; frame < 90; frame++) {
          await tester.pump(glassPumpStep);
          expect(below.isDrawn(tester), isTrue, reason: 'frame $frame');
          expect(below.drawnIn(tester), rest, reason: 'frame $frame');
        }
        expect(pageDimOpacities(tester), [_dim, _dim]);

        Navigator.of(above.context).pop();
        await tester.settleMotion();
        expect(below.isDrawn(tester), isTrue);
        expect(pageDimOpacities(tester), [_dim]);
      });

      testWidgets('$what does not press it back at the large detent, '
          '${window.name}', (tester) async {
        window.apply(tester);
        final (below, _) = await _stack(
          tester,
          lower: lower,
          upper: upper,
          detent: GlassSheetDetent.large,
        );
        final rest = below.drawnIn(tester);
        for (var frame = 0; frame < 90; frame++) {
          await tester.pump(glassPumpStep);
          expect(below.isDrawn(tester), isTrue, reason: 'frame $frame');
          expect(below.drawnIn(tester), rest, reason: 'frame $frame');
        }
        expect(pageDimOpacities(tester), [_dim, _dim]);
      });
    }
  }

  for (final (what, kind) in const [
    ('a page sheet over a page sheet', _page),
    ('a column over a column at its side', _trailing),
  ]) {
    testWidgets('$what hides it at a medium height, and the page keeps one '
        'dim', (tester) async {
      GlassTestWindows.iPadPro11.apply(tester);
      final (below, above) = await _stack(
        tester,
        lower: kind,
        upper: kind,
        detent: GlassSheetDetent.medium,
      );
      await tester.settleMotion();
      expect(above.controller.rect.value, below.controller.rect.value);
      expect(below.isDrawn(tester), isFalse);
      expect(above.isDrawn(tester), isTrue);
      expect(pageDimOpacities(tester).where((dim) => dim > 0), [_dim]);
    });
  }

  for (final (window, lower, upper) in const [
    (GlassTestWindows.iPhone, _page, _column),
    (GlassTestWindows.iPhone, _column, _column),
    (GlassTestWindows.iPadPro11, _column, _column),
  ]) {
    for (final frames in [2, 8]) {
      testWidgets('a sheet that goes dims no page as the next takes its place, '
          'a ${upper.sizing.name} sheet over a ${lower.sizing.name} one, '
          '$frames frames after the pop, ${window.name}', (tester) async {
        window.apply(tester);
        final (below, above) = await _stack(
          tester,
          lower: lower,
          upper: upper,
          detent: GlassSheetDetent.medium,
        );
        await tester.settleMotion();
        void expectOneDim(int frame) => expect(
          pageDimOpacities(tester).where((dim) => dim > 0),
          [_dim],
          reason: 'frame $frame',
        );
        Navigator.of(above.context).pop();
        for (var frame = 0; frame < frames; frame++) {
          await tester.pump(glassPumpStep);
          expectOneDim(frame);
        }
        final next = _Sheet()
          ..show(below.context, upper, GlassSheetDetent.medium);
        for (var frame = 0; frame < 60; frame++) {
          await tester.pump(glassPumpStep);
          expectOneDim(frames + frame);
        }
        expect(next.isDrawn(tester), isTrue);
      });
    }
  }

  testWidgets('a column over a page sheet stacks on it once the window is too '
      'narrow for a column, and stands over it again in a wide one', (
    tester,
  ) async {
    GlassTestWindows.iPadPro11.apply(tester);
    final (below, _) = await _stack(
      tester,
      lower: _page,
      upper: _column,
      detent: GlassSheetDetent.medium,
    );
    await tester.settleMotion();
    expect(below.isDrawn(tester), isTrue);

    GlassTestWindows.iPadWindowSmallest.apply(tester);
    await tester.settleMotion();
    expect(below.isDrawn(tester), isFalse);
    expect(pageDimOpacities(tester).where((dim) => dim > 0), [_dim]);

    GlassTestWindows.iPadPro11.apply(tester);
    await tester.settleMotion();
    expect(below.isDrawn(tester), isTrue);
    expect(pageDimOpacities(tester), [_dim, _dim]);
  });

  for (final window in [GlassTestWindows.iPhone, GlassTestWindows.iPadFull]) {
    for (final detent in const [
      GlassSheetDetent.medium,
      GlassSheetDetent.large,
    ]) {
      testWidgets('a sheet on the navigator inside a $detent sheet leaves that '
          'one as it stands and dims its page, ${window.name}', (tester) async {
        window.apply(tester);
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          GlassTestApp(navigatorKey: navigator, home: const SizedBox()),
        );
        final below = _Sheet()
          ..show(navigator.currentContext!, _page, detent, hasPages: true);
        await tester.settleMotion();
        final rest = below.drawnIn(tester);
        final above = _Sheet()
          ..show(below.context, _page, detent, level: PresentationLevel.page);
        for (var frame = 0; frame < 90; frame++) {
          await tester.pump(glassPumpStep);
          expect(below.isDrawn(tester), isTrue, reason: 'frame $frame');
          expect(below.drawnIn(tester), rest, reason: 'frame $frame');
        }
        expect(above.isDrawn(tester), isTrue);
        expect(pageDimOpacities(tester), [_dim, _dim]);
      });
    }
  }

  testWidgets('a sheet of the window over one in a column of a split view dims '
      'the page', (tester) async {
    GlassTestWindows.iPadFull.apply(tester);
    final inColumn = GlobalKey();
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassSplitView(
          primary: Navigator(
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => SizedBox.expand(key: inColumn),
            ),
          ),
          secondary: const SizedBox.expand(),
        ),
      ),
    );
    final below = _Sheet()
      ..show(
        inColumn.currentContext!,
        _page,
        GlassSheetDetent.medium,
        level: PresentationLevel.page,
      );
    await tester.settleMotion();
    expect(pageDimOpacities(tester), [_dim]);
    final above = _Sheet()..show(below.context, _page, GlassSheetDetent.medium);
    await tester.settleMotion();
    expect(above.drawnIn(tester).width, isNot(below.drawnIn(tester).width));
    expect(pageDimOpacities(tester), [_dim, _dim]);
  });

  testWidgets('a sheet pushed on a navigator inside the one it is shown from '
      'dims that navigator', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final nested = GlobalKey<NavigatorState>();
    final beside = GlobalKey();
    await tester.pumpWidget(
      GlassTestApp(navigatorKey: navigator, home: const SizedBox()),
    );
    unawaited(
      showGlassSheet<void>(
        context: navigator.currentContext!,
        builder: (_) => Column(
          children: [
            SizedBox(key: beside, height: 44),
            Expanded(
              child: Navigator(
                key: nested,
                onGenerateRoute: (_) => PageRouteBuilder<void>(
                  pageBuilder: (_, _, _) => const SizedBox.expand(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    nested.currentState!
        .push(
          glassSheetRoute<void>(
            context: beside.currentContext!,
            builder: (_) => const SizedBox.expand(),
          ),
        )
        .ignore();
    await tester.settleMotion();
    expect(pageDimOpacities(tester), [_dim, _dim]);
  });
}
