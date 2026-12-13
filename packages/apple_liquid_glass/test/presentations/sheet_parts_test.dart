import 'dart:async';
import 'dart:ui' show SemanticsAction;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart' show perform;

const _frame = Duration(milliseconds: 16);
const _contentKey = Key('content');
const _drawnKey = Key('drawn');
const _white = Color(0xFFFFFFFF);

// What the builders and the content of one test saw.
class _Seen() {
  int backgrounds = 0;
  int grabbers = 0;
  int content = 0;
  final placements = <SheetPlacement>[];
  final grabberDetails = <GlassSheetGrabberDetails>[];
  GlassSheetBackgroundDetails? background;
}

late _Seen _seen;

Widget _content(BuildContext context) {
  _seen.content++;
  return const SizedBox.expand(key: _contentKey, child: Text('sheet'));
}

Widget _countedBackground(
  BuildContext context,
  GlassSheetBackgroundDetails details,
) {
  _seen.backgrounds++;
  _seen.placements.add(details.placement);
  _seen.background = details;
  return const ColoredBox(key: _drawnKey, color: Color(0xFF30C060));
}

Widget _countedGrabber(BuildContext context, GlassSheetGrabberDetails details) {
  _seen.grabbers++;
  _seen.grabberDetails.add(details);
  return SizedBox(
    key: _drawnKey,
    width: 30,
    height: 8,
    child: Text(details.detent.isLarge ? 'L' : 'M'),
  );
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(402, 874) * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  tester.view.viewPadding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  addTearDown(tester.view.reset);
}

void _landscape(WidgetTester tester) {
  tester.view.physicalSize = const Size(874, 402) * 3;
  tester.view.padding = const FakeViewPadding(
    left: 62 * 3,
    right: 62 * 3,
    bottom: 20 * 3,
  );
  tester.view.viewPadding = const FakeViewPadding(
    left: 62 * 3,
    right: 62 * 3,
    bottom: 20 * 3,
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 90; i++) {
    await tester.pump(_frame);
  }
}

Future<void> _present(
  WidgetTester tester, {
  GlassSheetStyle? style,
  GlassSheetStyle? theme,
  bool showDragHandle = true,
}) async {
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, child) => GlassScope(
        renderer: const FlatGlassRenderer(),
        theme: GlassThemeData(styles: [?theme]),
        child: child!,
      ),
      home: Builder(
        builder: (context) => ColoredBox(
          color: const Color(0xFFF2F2F7),
          child: Center(
            child: GestureDetector(
              onTap: () => unawaited(
                showGlassSheet<void>(
                  context,
                  builder: _content,
                  detents: const [
                    GlassSheetDetent.medium,
                    GlassSheetDetent.large,
                  ],
                  showDragHandle: showDragHandle,
                  style: style,
                ),
              ),
              child: const Text('present'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('present'));
  await _settle(tester);
}

Rect _sheet(WidgetTester tester) => tester.getRect(find.byKey(_contentKey));

GlassSheet _of(WidgetTester tester) =>
    GlassSheet.of(tester.element(find.byKey(_contentKey)));

// Whether [element] shows: no MotionVisibility above it hides it.
bool _shown(Element element) {
  var shown = true;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is MotionVisibility && !widget.visible.value) shown = false;
    return shown;
  });
  return shown;
}

// The colors of the fills that show.
List<int> _fills(WidgetTester tester) => [
  for (final element in tester.elementList(find.byType(ColoredBox)))
    if (_shown(element) && element.widget.key == null)
      (element.widget as ColoredBox).color.toARGB32(),
];

// The colors of the stadiums drawn.
List<int> _handles(WidgetTester tester) => [
  for (final box in tester.widgetList<DecoratedBox>(find.byType(DecoratedBox)))
    if (box.decoration case ShapeDecoration(
      :final color?,
      shape: StadiumBorder(),
    ))
      color.toARGB32(),
];

int _surfaces(WidgetTester tester) =>
    tester.elementList(find.byType(GlassSurface)).where(_shown).length;

void main() {
  setUp(() {
    MotionClock.debugReset();
    _seen = _Seen();
  });

  testWidgets('a background builder replaces the glass and both fills: the '
      'sheet draws no glass and no fill of its own at any detent', (
    tester,
  ) async {
    _phone(tester);
    await _present(tester);
    expect(_surfaces(tester), 1, reason: 'the default floats on glass');
    _of(tester).animateTo(GlassSheetDetent.large);
    await _settle(tester);
    expect(_fills(tester), contains(_white.toARGB32()));
    expect(_surfaces(tester), 0, reason: 'docked opaque, the glass is off');

    _seen = _Seen();
    await tester.pumpWidget(const SizedBox());
    await _present(
      tester,
      style: const GlassSheetStyle(backgroundBuilder: _countedBackground),
    );
    expect(find.byType(GlassSurface), findsNothing);
    expect(_fills(tester), isNot(contains(_white.toARGB32())));
    expect(tester.getRect(find.byKey(_drawnKey)), _sheet(tester));
    expect(_seen.background!.fill.value, 0);
    expect(_seen.background!.placement.mode, SheetMode.edgeAttached);
    _of(tester).animateTo(GlassSheetDetent.large);
    await _settle(tester);
    expect(find.byType(GlassSurface), findsNothing);
    expect(_fills(tester), isNot(contains(_white.toARGB32())));
    expect(_seen.background!.fill.value, 1);
    expect(_seen.backgrounds, 1);
  });

  testWidgets('the builders run when what they draw changes: not across a '
      'drag within a detent or a keyboard animation; the background on a '
      'placement change, the grabber on a detent change and where its band '
      'shows', (tester) async {
    _phone(tester);
    await _present(
      tester,
      style: const GlassSheetStyle(
        backgroundBuilder: _countedBackground,
        grabberBuilder: _countedGrabber,
      ),
    );
    expect((_seen.backgrounds, _seen.grabbers), (1, 1));
    expect(_seen.grabberDetails.single.detent, GlassSheetDetent.medium);
    expect(_seen.grabberDetails.single.detents, [
      GlassSheetDetent.medium,
      GlassSheetDetent.large,
    ]);
    expect(_seen.grabberDetails.single.shown, isTrue);

    final medium = _sheet(tester).top;
    final drag = await tester.startGesture(
      tester.getCenter(find.text('sheet')),
    );
    for (var i = 0; i < 12; i++) {
      await drag.moveBy(const Offset(0, -4));
      await tester.pump(_frame);
    }
    expect(_sheet(tester).top, lessThan(medium - 20));
    for (var i = 0; i < 12; i++) {
      await drag.moveBy(const Offset(0, 4));
      await tester.pump(_frame);
    }
    await tester.pump(const Duration(milliseconds: 200));
    await drag.up();
    await _settle(tester);
    expect(_of(tester).detent, GlassSheetDetent.medium);
    expect((_seen.backgrounds, _seen.grabbers), (1, 1));

    final insets = <double>[];
    for (final bottom in [
      for (var i = 1; i <= 10; i++) 30.0 * i,
      for (var i = 9; i >= 0; i--) 30.0 * i,
    ]) {
      tester.view.viewInsets = FakeViewPadding(bottom: bottom * 3);
      await tester.pump(_frame);
      insets.add(
        MediaQuery.viewInsetsOf(tester.element(find.byKey(_contentKey))).bottom,
      );
    }
    await _settle(tester);
    expect(insets.toSet().length, greaterThan(5));
    expect((_seen.backgrounds, _seen.grabbers), (1, 1));
    expect(_seen.content, 1);

    final up = await tester.startGesture(tester.getCenter(find.text('sheet')));
    for (var i = 0; i < 10; i++) {
      await up.moveBy(const Offset(0, -30));
      await tester.pump(_frame);
    }
    await up.up();
    await _settle(tester);
    expect(_of(tester).detent, GlassSheetDetent.large);
    expect((_seen.backgrounds, _seen.grabbers), (1, 2));
    expect(_seen.grabberDetails.last.detent, GlassSheetDetent.large);

    _landscape(tester);
    await _settle(tester);
    expect(_seen.placements.last.mode, SheetMode.fullScreen);
    expect(find.bySemanticsLabel('Sheet grabber'), findsNothing);
    expect((_seen.backgrounds, _seen.grabbers), (2, 2));

    _phone(tester);
    await _settle(tester);
    expect(_seen.placements.last.mode, SheetMode.edgeAttached);
    expect((_seen.backgrounds, _seen.grabbers), (3, 3));
    expect(_seen.content, 1);
  });

  testWidgets('a background that reads the detent through GlassSheet.of '
      'redraws as the detent changes, and the content does not build again', (
    tester,
  ) async {
    _phone(tester);
    await _present(
      tester,
      style: GlassSheetStyle(
        backgroundBuilder: (context, details) {
          _seen.backgrounds++;
          final large = GlassSheet.of(context).detent.isLarge;
          return ColoredBox(
            key: _drawnKey,
            color: large ? const Color(0xFF2040C0) : const Color(0xFF30C060),
            child: Text(large ? 'large ground' : 'medium ground'),
          );
        },
      ),
    );
    expect(find.text('medium ground'), findsOneWidget);
    expect((_seen.backgrounds, _seen.content), (1, 1));
    _of(tester).animateTo(GlassSheetDetent.large);
    await _settle(tester);
    expect(find.text('large ground'), findsOneWidget);
    expect((_seen.backgrounds, _seen.content), (2, 1));
  });

  testWidgets("what a grabber builder draws stands in the sheet's band, which "
      'keeps its semantics, its 44 point target and its steps', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    _phone(tester);
    await _present(
      tester,
      style: const GlassSheetStyle(grabberBuilder: _countedGrabber),
    );
    final grabber = find.bySemanticsLabel('Sheet grabber');
    expect(grabber, findsOneWidget);
    expect(find.bySemanticsLabel('M'), findsNothing);
    final node = tester.getSemantics(grabber);
    expect(node.rect.width, greaterThanOrEqualTo(44));
    expect(node.rect.height, greaterThanOrEqualTo(44));
    final data = node.getSemanticsData();
    expect(data.value, 'Medium');
    expect(data.hasAction(SemanticsAction.increase), isTrue);
    expect(
      find.ancestor(of: find.byKey(_drawnKey), matching: grabber),
      findsOneWidget,
    );
    final sheet = _sheet(tester);
    final drawn = tester.getRect(find.byKey(_drawnKey));
    expect(drawn.top - sheet.top, moreOrLessEquals(6, epsilon: 0.5));
    expect(drawn.center.dx, moreOrLessEquals(sheet.center.dx, epsilon: 0.5));
    expect(_handles(tester), isEmpty);

    perform(tester, grabber, SemanticsAction.increase);
    await _settle(tester);
    expect(_of(tester).detent, GlassSheetDetent.large);
    expect(find.text('L'), findsOneWidget);
    await tester.tapAt(tester.getCenter(find.byKey(_drawnKey)));
    await _settle(tester);
    expect(_of(tester).detent, GlassSheetDetent.medium);
    expect(find.text('M'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('without a drag handle a sheet of two detents keeps its band; '
      'the builder hears shown false and the default handle draws nothing', (
    tester,
  ) async {
    _phone(tester);
    await _present(
      tester,
      showDragHandle: false,
      style: GlassSheetStyle(
        grabberBuilder: (context, details) {
          _seen.grabberDetails.add(details);
          return GlassSheetGrabber(details: details);
        },
      ),
    );
    expect(find.bySemanticsLabel('Sheet grabber'), findsOneWidget);
    expect(_seen.grabberDetails.single.shown, isFalse);
    expect(_handles(tester), isEmpty);
  });

  testWidgets("a theme's colors reach builders that keep the default parts, "
      "and a part's own style wins", (tester) async {
    const handle = Color(0xFFC01040);
    const fill = Color(0xFF1040C0);
    const ownHandle = Color(0xFF10C040);
    const ownFill = Color(0xFFC0A010);
    const theme = GlassSheetStyle(
      backgroundColor: fill,
      dragHandleColor: handle,
    );
    _phone(tester);
    await _present(
      tester,
      theme: theme,
      style: GlassSheetStyle(
        backgroundBuilder: (context, details) =>
            GlassSheetBackground(details: details),
        grabberBuilder: (context, details) =>
            GlassSheetGrabber(details: details),
      ),
    );
    expect(_handles(tester), [handle.toARGB32()]);
    _of(tester).animateTo(GlassSheetDetent.large);
    await _settle(tester);
    expect(_fills(tester), contains(fill.toARGB32()));

    await tester.pumpWidget(const SizedBox());
    await _present(
      tester,
      theme: theme,
      style: GlassSheetStyle(
        backgroundBuilder: (context, details) => GlassSheetBackground(
          details: details,
          style: const GlassSheetStyle(backgroundColor: ownFill),
        ),
        grabberBuilder: (context, details) => GlassSheetGrabber(
          details: details,
          style: const GlassSheetStyle(dragHandleColor: ownHandle),
        ),
      ),
    );
    expect(_handles(tester), [ownHandle.toARGB32()]);
    _of(tester).animateTo(GlassSheetDetent.large);
    await _settle(tester);
    expect(_fills(tester), contains(ownFill.toARGB32()));
    expect(_fills(tester), isNot(contains(fill.toARGB32())));
  });

  testWidgets("a theme's builders that keep the default parts draw a sheet's "
      'own colors', (tester) async {
    const ownHandle = Color(0xFF10C040);
    const ownFill = Color(0xFFC0A010);
    _phone(tester);
    await _present(
      tester,
      theme: GlassSheetStyle(
        backgroundColor: const Color(0xFF1040C0),
        dragHandleColor: const Color(0xFFC01040),
        backgroundBuilder: (context, details) =>
            GlassSheetBackground(details: details),
        grabberBuilder: (context, details) =>
            GlassSheetGrabber(details: details),
      ),
      style: const GlassSheetStyle(
        backgroundColor: ownFill,
        dragHandleColor: ownHandle,
      ),
    );
    expect(_handles(tester), [ownHandle.toARGB32()]);
    _of(tester).animateTo(GlassSheetDetent.large);
    await _settle(tester);
    expect(_fills(tester), contains(ownFill.toARGB32()));
  });

  testWidgets('builders that return the default parts draw as a sheet with '
      'none', (tester) async {
    Future<(int, List<int>, Rect, List<int>)> drawn(
      GlassSheetStyle? style,
    ) async {
      await tester.pumpWidget(const SizedBox());
      await _present(tester, style: style);
      final medium = (
        _surfaces(tester),
        _handles(tester),
        tester.getRect(
          find
              .descendant(
                of: find.bySemanticsLabel('Sheet grabber'),
                matching: find.byType(DecoratedBox),
              )
              .first,
        ),
      );
      _of(tester).animateTo(GlassSheetDetent.large);
      await _settle(tester);
      return (medium.$1, medium.$2, medium.$3, _fills(tester));
    }

    _phone(tester);
    final none = await drawn(null);
    expect(none.$1, 1);
    expect(none.$2, hasLength(1));
    expect(none.$4, contains(_white.toARGB32()));
    final kept = await drawn(
      GlassSheetStyle(
        backgroundBuilder: (context, details) =>
            GlassSheetBackground(details: details),
        grabberBuilder: (context, details) =>
            GlassSheetGrabber(details: details),
      ),
    );
    expect(kept.$1, none.$1);
    expect(kept.$2, none.$2);
    expect(kept.$3, none.$3);
    expect(kept.$4, none.$4);
  });

  testWidgets('the default background follows any frame and fill it is '
      'handed, as an app that builds its own sheet hands them', (
    tester,
  ) async {
    const color = Color(0xFF123456);
    final frame = ValueNotifier(const GlassFrame());
    final fill = ValueNotifier<double>(0);
    addTearDown(frame.dispose);
    addTearDown(fill.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, child) => GlassScope(
          renderer: const FlatGlassRenderer(),
          child: GlassSheetBackground(
            details: GlassSheetBackgroundDetails(
              frame: frame,
              fill: fill,
              placement: const SheetPlacement.edgeAttached(),
              style: const GlassSheetStyle(),
            ),
            style: const GlassSheetStyle(backgroundColor: color),
          ),
        ),
      ),
    );
    expect(_surfaces(tester), 1);
    expect(_fills(tester), isNot(contains(color.toARGB32())));
    fill.value = 0.5;
    await tester.pump();
    expect(_surfaces(tester), 1);
    expect(_fills(tester), [color.toARGB32()]);
    fill.value = 1;
    await tester.pump();
    expect(_surfaces(tester), 0);
    expect(_fills(tester), [color.toARGB32()]);
  });
}
