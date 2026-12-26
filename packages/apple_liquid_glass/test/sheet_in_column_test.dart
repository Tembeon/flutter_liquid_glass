import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A sheet, a popover or a presentation of an app's own shown on a navigator
// inside a split view's column is built under the column. Its bar is its own:
// it takes neither the item the split view adds to its columns' bars nor the
// room a sidebar over the column takes.

final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);

const _page = GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    automaticallyImplyLeading: false,
    title: Text('Customize'),
  ),
  child: SizedBox.expand(),
);

final class _Fade({super.clock}) extends PresentedProgress {
  this : super(openAnimation: Spring.smooth);
}

Future<BuildContext> _pump(
  WidgetTester tester, {
  required GlassSplitViewMode mode,
  double leadingInset = 0,
}) async {
  final inner = GlobalKey();
  await tester.pumpWidget(
    GlassTestApp(
      home: GlassSplitView(
        mode: mode,
        leadingInset: leadingInset,
        primary: const SizedBox.expand(),
        secondary: GlassPageScaffold(
          navigationBar: const GlassNavigationBar(title: Text('Detail')),
          child: PresentationContext(
            child: Navigator(
              onGenerateRoute: (settings) => PageRouteBuilder<void>(
                pageBuilder: (context, _, _) => SizedBox.expand(key: inner),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.settleMotion();
  return inner.currentContext!;
}

void main() {
  Finder sidebar() => find.bySemanticsLabel(RegExp('^(Show|Hide) Sidebar'));

  testWidgets("a sheet in a column takes no sidebar button into its bar", (
    tester,
  ) async {
    GlassTestWindows.iPadFull.apply(tester);
    final context = await _pump(tester, mode: GlassSplitViewMode.secondaryOnly);
    expect(sidebar(), findsOneWidget);
    unawaited(
      Navigator.of(context).push(
        glassSheetRoute<void>(context: context, builder: (context) => _page),
      ),
    );
    await tester.settleMotion();
    expect(find.text('Customize'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(RawGlassSheet),
        matching: sidebar(),
      ),
      findsNothing,
    );
    expect(tester.widgetList(sidebar()).length, lessThanOrEqualTo(1));
  }, variant: _ios);

  testWidgets('a popover in a column takes no sidebar button into its bar', (
    tester,
  ) async {
    GlassTestWindows.iPadFull.apply(tester);
    final context = await _pump(tester, mode: GlassSplitViewMode.secondaryOnly);
    unawaited(
      showGlassPopover<void>(
        context: context,
        anchor: const GlassAnchor.rect(Rect.fromLTWH(300, 300, 40, 40)),
        builder: (context) =>
            const SizedBox(width: 320, height: 300, child: _page),
      ),
    );
    await tester.settleMotion();
    expect(find.text('Customize'), findsOneWidget);
    expect(tester.widgetList(sidebar()).length, lessThanOrEqualTo(1));
  }, variant: _ios);

  for (final (mode, inset) in [
    (GlassSplitViewMode.secondaryOnly, 0.0),
    (GlassSplitViewMode.stacked, 280.0),
  ]) {
    testWidgets("an app's own presentation in a column has a bar of its own, "
        '${mode.name}', (tester) async {
      GlassTestWindows.iPadFull.apply(tester);
      final context = await _pump(tester, mode: mode, leadingInset: inset);
      unawaited(
        showPresentation<void>(
          context,
          PresentationRoute(
            presentation: Presentation<void, _Fade>(
              motion: (environment) => _Fade(clock: environment.clock),
              builder: (context, _) => GlassPresentationBoundary(
                level: GlassInterfaceLevel.elevated,
                // Clear of the window's edges, it has none of their padding.
                child: MediaQuery.removePadding(
                  context: context,
                  removeLeft: true,
                  removeRight: true,
                  child: const Center(
                    child: SizedBox.square(
                      key: Key('own'),
                      dimension: 400,
                      child: _page,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final own = find.byKey(const Key('own'));
      expect(
        find.descendant(of: own, matching: sidebar()),
        findsNothing,
      );
      expect(
        tester.getCenter(find.text('Customize')).dx,
        moreOrLessEquals(tester.getCenter(own).dx, epsilon: 1),
      );
    }, variant: _ios);
  }

  testWidgets("a sheet's bar beside a tab sidebar centers its title in the "
      'sheet', (tester) async {
    GlassTestWindows.iPadFull.apply(tester);
    final context = await _pump(
      tester,
      mode: GlassSplitViewMode.stacked,
      leadingInset: 280,
    );
    unawaited(
      Navigator.of(context).push(
        glassSheetRoute<void>(
          context: context,
          sizing: GlassSheetSizing.form,
          placement: GlassSheetPlacement.trailing,
          detents: const [GlassSheetDetent.medium],
          builder: (context) => _page,
        ),
      ),
    );
    await tester.settleMotion();
    final sheet = tester.getRect(find.byWidget(_page));
    expect(
      tester.getCenter(find.text('Customize')).dx,
      moreOrLessEquals(sheet.center.dx, epsilon: 1),
    );
  }, variant: _ios);
}
