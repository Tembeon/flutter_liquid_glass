import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _low = GlassSheetDetent.height(72);
const _half = GlassSheetDetent.height(330);
const _riding = Key('riding');

/// A page whose mark rides on the top edge of its sheet.
class const _Page({
  required final GlassSheetController controller,
  required final VoidCallback onBuild,
}) extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState() extends State<_Page> {
  late double _height;
  late final _rise = MotionSelection<double>(() {
    final rect = widget.controller.rect.value;
    return rect == null ? 0 : math.min(0, rect.top - _height);
  });

  void show() => unawaited(
    showGlassSheet<void>(
      context: context,
      controller: widget.controller,
      detents: const [_low, _half, GlassSheetDetent.large],
      largestUndimmedDetent: _half,
      builder: (context) => ListView(
        key: const Key('content'),
        controller: GlassSheet.scrollControllerOf(context),
        children: const [SizedBox(height: 60, child: Text('Places'))],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    widget.onBuild();
    _height = MediaQuery.heightOf(context);
    return Align(
      alignment: Alignment.bottomRight,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: MotionTransition(
          translateY: _rise,
          child: const SizedBox.square(key: _riding, dimension: 48),
        ),
      ),
    );
  }
}

// The sheet's content fills the sheet and is drawn with it.
Rect _drawn(WidgetTester tester) =>
    tester.getRect(find.byKey(const Key('content')));

void main() {
  late GlassSheetController controller;
  setUp(() => controller = GlassSheetController());
  tearDown(() => controller.dispose());

  Future<void> open(WidgetTester tester, {VoidCallback? onBuild}) async {
    await tester.pumpWidget(
      GlassTestApp(
        home: _Page(controller: controller, onBuild: onBuild ?? () {}),
      ),
    );
    expect(controller.rect.value, isNull);
    tester.state<_PageState>(find.byType(_Page)).show();
    await tester.pump();
  }

  testWidgets('what follows the rect of a sheet stands on its edge in every '
      'frame, without a build', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    var builds = 0;
    await open(tester, onBuild: () => builds++);
    var frames = 0;
    var moved = 0;
    var last = double.nan;
    void holds() {
      final sheet = controller.rect.value;
      if (sheet == null) return;
      frames++;
      if (sheet.top != last) moved++;
      last = sheet.top;
      expect(
        tester.getRect(find.byKey(_riding)).bottom,
        moreOrLessEquals(math.min(sheet.top, 874) - 16, epsilon: 0.01),
        reason: 'frame $frames',
      );
    }

    Future<void> run(int n) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(glassPumpStep);
        holds();
      }
    }

    await run(60);
    expect(controller.rect.value!.top, closeTo(784, 1));
    controller.animateTo(_half);
    await run(60);
    final finger = await tester.startGesture(
      controller.rect.value!.topCenter + const Offset(0, 20),
    );
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(0, -15));
      await run(1);
    }
    await finger.up();
    await run(60);
    expect(moved, greaterThan(60));
    expect(builds, 1);
  });

  testWidgets('the rect is where the sheet is drawn, null once it is gone', (
    tester,
  ) async {
    for (final window in [GlassTestWindows.iPhone, GlassTestWindows.iPadFull]) {
      window.apply(tester);
      await open(tester);
      await tester.settleMotion();
      for (final detent in [_low, _half, GlassSheetDetent.large]) {
        controller.animateTo(detent);
        await tester.settleMotion();
        expect(
          controller.rect.value,
          rectMoreOrLessEquals(_drawn(tester), epsilon: 0.6),
          reason: '$window at $detent',
        );
      }
      Navigator.of(
        tester.element(find.byKey(const Key('content'))),
        rootNavigator: true,
      ).pop();
      await tester.settleMotion();
      expect(controller.isAttached, isFalse);
      expect(controller.rect.value, isNull);
      expect(
        tester.getRect(find.byKey(_riding)).bottom,
        window.size.height - 16,
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets(
    'the rect goes along with a window that changes under the sheet',
    (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      await open(tester);
      controller.animateTo(_half);
      await tester.pumpMotionFrames(4);
      for (final window in [
        GlassTestWindows.iPadFull,
        GlassTestWindows.iPhoneLandscape,
        GlassTestWindows.duoInnerHalfOpen,
        GlassTestWindows.iPhone,
      ]) {
        window.apply(tester);
        await tester.pumpMotionFrames(3);
        expect(tester.takeException(), isNull);
        await tester.settleMotion();
        expect(
          controller.rect.value,
          rectMoreOrLessEquals(_drawn(tester), epsilon: 0.6),
          reason: '$window',
        );
      }
    },
  );

  testWidgets('the rect is where the sheet is drawn in every frame of a window '
      'a hand resizes', (tester) async {
    Future<void> resize(double width) async {
      GlassTestWindow(
        'iPad window',
        size: Size(width, 1000),
        display: const Size(1376, 1032),
        padding: const EdgeInsets.only(top: 24, bottom: 20),
      ).apply(tester);
      await tester.pumpMotionFrames(1);
    }

    await resize(1300);
    await open(tester);
    for (final detent in [_half, GlassSheetDetent.large]) {
      controller.animateTo(detent);
      await tester.settleMotion();
      for (var i = -40; i <= 40; i++) {
        final width = 500.0 + 20 * i.abs();
        await resize(width);
        final rect = controller.rect.value;
        expect(
          rect,
          rectMoreOrLessEquals(_drawn(tester), epsilon: 0.6),
          reason: '$width',
        );
        await tester.pumpMotionFrames(1);
        expect(
          controller.rect.value,
          rectMoreOrLessEquals(rect!, epsilon: 0.6),
          reason: 'at rest at $width',
        );
      }
      await tester.settleMotion();
    }
  });

  testWidgets('and is in global coordinates where the app is drawn scaled', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      Transform.scale(
        scale: 0.5,
        alignment: Alignment.topLeft,
        child: GlassTestApp(
          home: _Page(controller: controller, onBuild: () {}),
        ),
      ),
    );
    tester.state<_PageState>(find.byType(_Page)).show();
    await tester.settleMotion();
    expect(
      controller.rect.value,
      rectMoreOrLessEquals(_drawn(tester), epsilon: 0.6),
    );
  });
}
