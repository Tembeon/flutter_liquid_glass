import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/blocks/photo_viewer.dart';
import 'package:glass_docs_demos/stage.dart';

void main() {
  setUp(MotionClock.debugReset);

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      GlassTestApp(
        home: PhotoGrid(
          shots: [
            for (final photo in Photo.values.take(3))
              (image: photo.image, name: photo.name),
          ],
        ),
      ),
    );
    await tester.runAsync(
      () => Future.wait([
        for (final photo in Photo.values.take(3))
          precacheImage(photo.image, tester.element(find.byType(PhotoGrid))),
      ]),
    );
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('alpine'));
    await tester.pump();
    await tester.settleMotion();
  }

  MotionTransition zoom(WidgetTester tester) => tester.widget(
    find
        .descendant(
          of: find.byType(ZoomablePhoto),
          matching: find.byType(MotionTransition),
        )
        .first,
  );

  testWidgets('opens at the tapped photo and turns pages', (tester) async {
    await open(tester);
    expect(find.bySemanticsLabel('2 of 3'), findsOneWidget);
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1200);
    await tester.settleMotion();
    expect(find.bySemanticsLabel('3 of 3'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Close'));
    await tester.settleMotion();
    expect(find.byType(PhotoViewer), findsNothing);
  });

  Future<void> openAmongHundreds(WidgetTester tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          navigationBar: const GlassNavigationBar(title: Text('Summer')),
          child: PhotoGrid(
            shots: [
              for (var i = 0; i < 300; i++)
                (image: Photo.values[i % 6].image, name: 'photo $i'),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('photo 4'));
    await tester.pump();
    await tester.settleMotion();
  }

  PageController pages(WidgetTester tester) =>
      tester.widget<PageView>(find.byType(PageView)).controller!;

  testWidgets('the grid brings in the card of the photo on show, clear of the '
      'bars', (tester) async {
    await openAmongHundreds(tester);
    for (final to in [160, 299, 40, 0]) {
      pages(tester).jumpToPage(to);
      await tester.pump();
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Close'));
      await tester.settleMotion();
      final card = find.bySemanticsLabel('photo $to');
      final Rect(:top, :bottom) = tester.getRect(card);
      final insets = MediaQuery.paddingOf(
        tester.element(find.byType(PhotoGrid)),
      );
      expect(insets.top, greaterThan(50));
      expect(top, greaterThanOrEqualTo(insets.top - 0.01), reason: '$to');
      expect(
        bottom,
        lessThanOrEqualTo(
          GlassTestWindows.iPhone.size.height - insets.bottom + 0.01,
        ),
        reason: '$to',
      );
      await tester.tap(card);
      await tester.pump();
      await tester.settleMotion();
    }
  });

  testWidgets('a turn builds no photo of the grid again', (tester) async {
    await openAmongHundreds(tester);
    final built = <Widget>[];
    debugOnRebuildDirtyWidget = (element, _) {
      if (element.findAncestorWidgetOfExactType<PhotoGrid>() != null) {
        built.add(element.widget);
      }
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    pages(tester).jumpToPage(5);
    await tester.pump();
    await tester.pump();
    debugOnRebuildDirtyWidget = null;
    expect(built.whereType<Image>(), isEmpty);
  });

  testWidgets('the keys open a photo and turn pages', (tester) async {
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump(const Duration(seconds: 1));
    await tester.settleMotion();
    expect(find.bySemanticsLabel('3 of 3'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.settleMotion();
    expect(find.byType(PhotoViewer), findsOneWidget);
  });

  testWidgets('a double tap zooms in and out', (tester) async {
    await open(tester);
    Future<void> doubleTap() async {
      await tester.tap(find.byType(ZoomablePhoto));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tap(find.byType(ZoomablePhoto));
      await tester.settleMotion();
    }

    await doubleTap();
    expect(zoom(tester).scale!.value, closeTo(2.5, 0.01));
    await doubleTap();
    expect(zoom(tester).scale!.value, closeTo(1, 0.01));
  });

  testWidgets('a photo zoomed by a pinch keeps the drag down', (
    tester,
  ) async {
    await open(tester);
    final middle = tester.getCenter(find.byType(ZoomablePhoto));
    final left = await tester.startGesture(middle - const Offset(40, 0));
    final right = await tester.startGesture(middle + const Offset(40, 0));
    for (var i = 1; i <= 10; i++) {
      await left.moveBy(const Offset(-8, 0));
      await right.moveBy(const Offset(8, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await left.up();
    await right.up();
    await tester.settleMotion();
    expect(zoom(tester).scale!.value, greaterThan(1.5));

    await tester.drag(find.byType(ZoomablePhoto), const Offset(0, 400));
    await tester.settleMotion();
    expect(find.byType(PhotoViewer), findsOneWidget);
  });

  testWidgets('a drag down closes a photo at its own size', (tester) async {
    await open(tester);
    await tester.dragGlassZoomClosed(find.byType(ZoomablePhoto));
    expect(find.byType(PhotoViewer), findsNothing);
  });

  testWidgets('a second finger takes a zoomed photo over from the first, and '
      'one that lifts leaves it where it is', (tester) async {
    await open(tester);
    final middle = tester.getCenter(find.byType(ZoomablePhoto));
    await tester.tapAt(middle);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tapAt(middle);
    await tester.settleMotion();
    Offset offset() => zoom(tester).offset!.value;

    final first = await tester.startGesture(middle);
    for (var i = 0; i < 6; i++) {
      await first.moveBy(const Offset(10, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(offset().dx, closeTo(40, 0.01), reason: 'past the slop');
    final second = await tester.startGesture(middle + const Offset(-60, 80));
    await second.moveBy(const Offset(0.01, 0));
    expect(offset().dx, closeTo(40, 0.1));
    for (var i = 0; i < 20; i++) {
      await second.moveBy(const Offset(-20, 20));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(zoom(tester).scale!.value, greaterThan(4), reason: 'on the band');
    final before = offset();
    await second.up();
    await first.moveBy(const Offset(0.01, 0));
    expect((offset() - before).distance, lessThan(0.1));
    await first.up();
    await tester.settleMotion();
    expect(zoom(tester).scale!.value, closeTo(4, 0.01));
  });

  testWidgets('a screen reader zooms the photo', (tester) async {
    await open(tester);
    tester.semantics.increase(
      find.semantics.byAction(SemanticsAction.increase),
    );
    await tester.settleMotion();
    expect(zoom(tester).scale!.value, closeTo(1.5, 0.01));
  });
}
