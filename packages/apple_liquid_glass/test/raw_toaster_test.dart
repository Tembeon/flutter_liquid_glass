import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'presentations/support.dart' show motionOnTestClock, toastWindow;

const _page = Key('page');
const _plain = LayoutPlanner.flip(animation: Spring.smooth);

BuildContext _context(WidgetTester tester) => tester.element(find.byKey(_page));

Widget _app(Widget Function(Widget page) toaster) => WidgetsApp(
  color: const Color(0xFF000000),
  builder: (context, _) => toaster(const SizedBox.expand(key: _page)),
);

Widget _note(String text) =>
    SizedBox(width: 200, height: 50, child: Text(text));

GlassToastEntry _show(WidgetTester tester, String text) => RawGlassToaster.show(
  context: _context(tester),
  toast: _note(text),
  duration: null,
);

Rect _rect(WidgetTester tester, String text) => tester.getRect(
  find.ancestor(of: find.text(text), matching: find.byType(SizedBox)).first,
);

Future<void> _rest(WidgetTester tester) => tester.pumpMotionFrames(90);

Offset _unit(AxisDirection direction) => switch (direction) {
  AxisDirection.up => const Offset(0, -1),
  AxisDirection.down => const Offset(0, 1),
  AxisDirection.left => const Offset(-1, 0),
  AxisDirection.right => const Offset(1, 0),
};

void main() {
  for (final direction in AxisDirection.values) {
    testWidgets('a swipe ${direction.name} dismisses a toast that leaves that '
        'way, and one back brings it home', (tester) async {
      toastWindow.apply(tester);
      motionOnTestClock(tester);
      await tester.pumpWidget(
        _app(
          (page) => RawGlassToaster(
            alignment: Alignment.center,
            dismissDirection: direction,
            planner: _plain,
            child: page,
          ),
        ),
      );
      final note = _show(tester, 'Note');
      await _rest(tester);
      final home = _rect(tester, 'Note');

      await tester.drag(find.text('Note'), _unit(direction) * -60);
      await tester.pump();
      final held = _rect(tester, 'Note').topLeft - home.topLeft;
      expect(held.distance, lessThan(30), reason: 'a pull back resists');
      await _rest(tester);
      expect(note.isShown, isTrue);
      expect(_rect(tester, 'Note'), rectMoreOrLessEquals(home, epsilon: 0.5));

      final finger = await tester.startGesture(home.center);
      for (var step = 0; step < 4; step++) {
        await finger.moveBy(_unit(direction) * 15);
        await tester.pump(const Duration(milliseconds: 16));
      }
      final away = _rect(tester, 'Note').topLeft - home.topLeft;
      final along = _unit(direction);
      expect(away.dx * along.dx + away.dy * along.dy, greaterThan(30));
      await finger.up();
      expect(note.isShown, isFalse);
      await _rest(tester);
      expect(find.text('Note'), findsNothing);
    });
  }

  testWidgets('another way to swipe holds for a toast that is up', (
    tester,
  ) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    Widget leaving(AxisDirection direction) => _app(
      (page) => RawGlassToaster(
        alignment: Alignment.center,
        dismissDirection: direction,
        planner: _plain,
        child: page,
      ),
    );
    await tester.pumpWidget(leaving(AxisDirection.up));
    final note = _show(tester, 'Note');
    await _rest(tester);
    await tester.pumpWidget(leaving(AxisDirection.right));
    await tester.drag(find.text('Note'), const Offset(0, -60));
    await _rest(tester);
    expect(note.isShown, isTrue);
    await tester.drag(find.text('Note'), const Offset(60, 0));
    expect(note.isShown, isFalse);
    await _rest(tester);
  });

  testWidgets("toasts stand in the layout of the app's own, the newest first, "
      'clear of the margin and the keyboard', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    Widget above(double keyboard) => _app(
      (page) => Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(viewInsets: EdgeInsets.only(bottom: keyboard)),
          child: RawGlassToaster(
            alignment: Alignment.bottomCenter,
            margin: 16,
            maxWidth: 300,
            dismissDirection: AxisDirection.down,
            layoutBuilder: (context, notes) => Column(
              mainAxisSize: MainAxisSize.min,
              verticalDirection: VerticalDirection.up,
              spacing: 8,
              children: notes,
            ),
            child: page,
          ),
        ),
      ),
    );
    await tester.pumpWidget(above(0));
    for (final text in ['First', 'Second', 'Third']) {
      _show(tester, text);
      await _rest(tester);
    }
    final screen = tester.getRect(find.byKey(_page));
    final safe = MediaQuery.paddingOf(_context(tester)).bottom;
    final foot = screen.bottom - safe - 16;
    expect(_rect(tester, 'Third').bottom, moreOrLessEquals(foot));
    expect(_rect(tester, 'Second').bottom, moreOrLessEquals(foot - 58));
    expect(_rect(tester, 'First').bottom, moreOrLessEquals(foot - 116));
    expect(_rect(tester, 'First').center.dx, screen.center.dx);

    await tester.pumpWidget(above(200));
    await tester.pump();
    expect(
      _rect(tester, 'Third').bottom,
      moreOrLessEquals(screen.bottom - 200 - 16),
    );
  });

  testWidgets("a toast comes and goes as the app's planner says", (
    tester,
  ) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(
      _app(
        (page) => RawGlassToaster(
          planner: const LayoutPlanner.flip(
            animation: Spring.smooth,
            insert: MotionPose(offsetFraction: Offset(-1, 0)),
            remove: MotionPose(offsetFraction: Offset(1, 0)),
          ),
          child: page,
        ),
      ),
    );
    final note = _show(tester, 'Note');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final middle = tester.getRect(find.byKey(_page)).center.dx;
    final coming = <double>[];
    for (var frame = 0; frame < 12; frame++) {
      coming.add(_rect(tester, 'Note').center.dx);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(coming.first, closeTo(middle - 200, 20));
    expect(coming, orderedEquals([...coming]..sort()));
    await _rest(tester);
    expect(_rect(tester, 'Note').center.dx, moreOrLessEquals(middle));
    note.dismiss();
    for (var frame = 0; frame < 8; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(_rect(tester, 'Note').center.dx, greaterThan(middle + 20));
    await _rest(tester);
    expect(find.text('Note'), findsNothing);
  });

  testWidgets('each way to show a toast finds the nearest toaster of either '
      'kind', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    const inner = Key('inner');
    await tester.pumpWidget(
      GlassTestApp(
        builder: (context, page) => GlassToaster(child: page!),
        home: const Column(
          children: [
            SizedBox(key: _page, height: 200),
            Expanded(
              child: RawGlassToaster(
                planner: _plain,
                child: SizedBox.expand(key: inner),
              ),
            ),
          ],
        ),
      ),
    );
    RawGlassToaster.show(context: _context(tester), toast: _note('Outer'));
    showGlassToast(
      context: tester.element(find.byKey(inner)),
      toast: const GlassToast(title: Text('Inner')),
    );
    await _rest(tester);
    final split = tester.getRect(find.byKey(inner)).top;
    expect(_rect(tester, 'Outer').bottom, lessThan(split));
    expect(tester.getRect(find.text('Inner')).top, greaterThan(split));
  });

  testWidgets(
    'a toast shown with no toaster above says which one it looks for',
    (
      tester,
    ) async {
      await tester.pumpWidget(const SizedBox(key: _page));
      expect(
        () => _show(tester, 'Note'),
        throwsA(
          isA<FlutterError>().having(
            (error) => error.message,
            'message',
            allOf(
              contains('RawGlassToaster.show found no RawGlassToaster'),
              contains('above the navigator'),
            ),
          ),
        ),
      );
    },
  );

  testWidgets('a toast with a marked action stays while a screen reader '
      'navigates, until the mark goes', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(
      _app(
        (page) => Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(accessibleNavigation: true),
            child: RawGlassToaster(child: page),
          ),
        ),
      ),
    );
    final marked = ValueNotifier(true);
    addTearDown(marked.dispose);
    final note = RawGlassToaster.show(
      context: _context(tester),
      duration: const Duration(seconds: 1),
      toast: ValueListenableBuilder(
        valueListenable: marked,
        builder: (context, marked, _) => marked
            ? RawGlassToastAction(child: _note('Undo'))
            : _note('Too late'),
      ),
    );
    await _rest(tester);
    expect(note.hasAction, isTrue);
    await tester.pump(const Duration(seconds: 5));
    expect(note.isShown, isTrue);
    marked.value = false;
    await tester.pump();
    expect(note.hasAction, isFalse);
    note.dismiss();
    await _rest(tester);
  });

  testWidgets(
    'a builder of the theme puts its own ground under what each toast '
    'says in its own colors, and its action counts',
    (tester) async {
      toastWindow.apply(tester);
      motionOnTestClock(tester);
      const ground = Color(0xFF123456);
      await tester.pumpWidget(
        GlassTestApp(
          theme: GlassThemeData(
            styles: [
              GlassToastStyle(
                builder: (context, details) => ColoredBox(
                  color: ground,
                  child: GlassToastContent(details: details),
                ),
              ),
            ],
          ),
          builder: (context, page) => GlassToaster(child: page!),
          home: const SizedBox.expand(key: _page),
        ),
      );
      const ink = Color(0xFFABCDEF);
      final toast = showGlassToast(
        context: _context(tester),
        duration: null,
        toast: GlassToast(
          title: const Text('Sent'),
          action: GlassToastAction(onPressed: () {}, child: const Text('Undo')),
          style: const GlassToastStyle(foregroundColor: ink),
        ),
      );
      await _rest(tester);
      expect(find.byType(GlassToastBackground), findsNothing);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is ColoredBox && widget.color == ground,
        ),
        findsOneWidget,
      );
      final title = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.text('Sent'),
          matching: find.byType(RichText),
          matchRoot: true,
        ),
      );
      expect(title.text.style!.color, ink);
      expect(toast.hasAction, isTrue);
      await tester.tap(find.text('Undo'));
      expect(toast.isShown, isFalse);
      await _rest(tester);
    },
  );

  testWidgets('the ground of a toast is a part with a look of its own', (
    tester,
  ) async {
    toastWindow.apply(tester);
    const look = GlassToastStyle(
      backgroundColor: Color(0x80FF0000),
      metrics: GlassToastMetrics(cornerRadius: 7),
    );
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassToast(
            title: const Text('Sent'),
            style: GlassToastStyle(
              builder: (context, details) => GlassToastBackground(
                details: details,
                style: look,
                child: GlassToastContent(details: details),
              ),
            ),
          ),
        ),
      ),
    );
    final surface = tester.widget<GlassSurface>(
      find.descendant(
        of: find.byType(GlassToastBackground),
        matching: find.byType(GlassSurface),
      ),
    );
    expect(surface.glass.tint, look.backgroundColor);
    expect(
      tester.getSize(find.byType(GlassToast)).height,
      greaterThanOrEqualTo(44),
    );
  });
}
