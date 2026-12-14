// Run with `flutter test --enable-impeller --enable-flutter-gpu`: glass is
// drawn as on a device, and fake glass otherwise.
@Tags(['composer'])
library;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_test/liquid_glass_test.dart';
import 'package:material_ui/material_ui.dart';

import 'plan/scroll_under_chrome.dart';
import 'shared.dart';

void main() {
  setUp(() => debugLiquidGlassReadsCopies = true);

  group('the report', () {
    testWidgets('says what the frame read and made', (tester) async {
      useView(tester, const Size(400, 800));
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(scrollUnderChrome(controller));
      await tester.pump();

      final report = await expectGlassBudget(tester);
      final text = '$report';
      expect(report.reads, isNotEmpty);
      expect(text, contains('reads ${report.reads.length}'));
      expect(text, contains('R0 '));
      expect(report.walkDuration, isNot(Duration.zero));
    }, skip: skipProperGlassTests);

    testWidgets('names a layer type nobody registered', (tester) async {
      useView(tester, const Size(400, 800));
      const settings = GlassOptics.ios27Regular();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(400, 800)),
            child: Stack(
              children: [
                const Positioned.fill(child: _Foreign()),
                chromeButton(8, 100, settings),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      final report = await expectGlassBudget(tester, backdropReads: 1);
      expect(
        report.notes.join('\n'),
        allOf(
          contains('_ForeignLayer (unregistered)'),
          contains('LiquidGlassUnderlay.registerLayer'),
        ),
      );
    }, skip: skipProperGlassTests);

    testWidgets('stops when nobody listens', (tester) async {
      final seen = <LiquidGlassFrameReport>[];
      void note(LiquidGlassFrameReport report) => seen.add(report);
      LiquidGlassFrameReports.addListener(note);
      LiquidGlassFrameReports.removeListener(note);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(scrollUnderChrome(controller));
      await tester.pump();
      expect(seen, isEmpty);
    });

    testWidgets('prints every frame while the switch is on', (tester) async {
      final printed = <String>[];
      final print = debugPrint;
      debugPrint = (message, {wrapWidth}) => printed.add(message ?? '');
      debugPrintLiquidGlassFrameReports = true;
      try {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(scrollUnderChrome(controller));
        await tester.pump();
        expect(printed.where((line) => line.startsWith('view ')), isNotEmpty);
        debugPrintLiquidGlassFrameReports = false;
        printed.clear();
        tester.binding.scheduleFrame();
        await tester.pump();
        expect(printed, isEmpty);
      } finally {
        debugPrintLiquidGlassFrameReports = false;
        debugPrint = print;
      }
    }, skip: skipProperGlassTests);

    testWidgets('shows over the app in an overlay', (tester) async {
      useView(tester, const Size(400, 800));
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        LiquidGlassReportOverlay(child: scrollUnderChrome(controller)),
      );
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('reads '), findsOneWidget);
    }, skip: skipProperGlassTests);

    testWidgets('places itself by the directionality above it', (
      tester,
    ) async {
      useView(tester, const Size(400, 800));
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: LiquidGlassReportOverlay(
            alignment: AlignmentDirectional.topStart,
            padding: const EdgeInsetsDirectional.only(start: 20),
            child: scrollUnderChrome(controller),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      final report = tester.getRect(find.textContaining('reads '));
      expect(report.right, 380);
    }, skip: skipProperGlassTests);
  });
}

class _ForeignLayer extends ContainerLayer {}

class _Foreign extends LeafRenderObjectWidget {
  const _Foreign();

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderForeign();
}

class _RenderForeign extends RenderBox {
  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.biggest;

  @override
  void paint(PaintingContext context, Offset offset) {
    context.pushLayer(_ForeignLayer(), (context, offset) {}, offset);
  }
}
