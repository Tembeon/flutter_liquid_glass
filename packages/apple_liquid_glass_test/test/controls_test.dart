import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child, {TextDirection direction = TextDirection.ltr}) =>
    WidgetsApp(
      color: const Color(0xFF000000),
      builder: (context, _) => Directionality(
        textDirection: direction,
        child: GlassTestScope(
          child: Center(child: SizedBox(width: 360, child: child)),
        ),
      ),
    );

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(402, 874) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('selectGlassSegment taps a segment by its value, an icon '
      'segment too', (tester) async {
    var unit = 'km';
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, set) => GlassSegmentedControl<String>(
            groupValue: unit,
            segments: const [
              GlassSegment(value: 'km', label: Text('km')),
              GlassSegment(value: 'mi', label: Text('mi')),
              GlassSegment(
                value: 'steps',
                label: SizedBox.square(dimension: 16),
                semanticLabel: 'Steps',
              ),
            ],
            onChanged: (value) => set(() => unit = value),
          ),
        ),
      ),
    );
    await tester.selectGlassSegment(
      find.byType(GlassSegmentedControl<String>),
      'mi',
    );
    expect(unit, 'mi');
    await tester.selectGlassSegment(
      find.byType(GlassSegmentedControl<String>),
      'steps',
    );
    expect(unit, 'steps');
  });

  for (final (name, direction, axis) in [
    ('left to right', TextDirection.ltr, null),
    ('right to left', TextDirection.rtl, null),
    ('on end', TextDirection.ltr, AxisDirection.down),
  ]) {
    testWidgets('pickGlassPage steps a page control there and back, $name', (
      tester,
    ) async {
      var page = 0;
      await tester.pumpWidget(
        _app(
          direction: direction,
          StatefulBuilder(
            builder: (context, set) => Center(
              child: GlassPageControl(
                count: 6,
                page: page,
                direction: axis,
                onChanged: (value) => set(() => page = value),
              ),
            ),
          ),
        ),
      );
      await tester.pickGlassPage(find.byType(GlassPageControl), 4);
      expect(page, 4);
      await tester.pickGlassPage(find.byType(GlassPageControl), 1);
      expect(page, 1);
    });
  }

  Widget refreshing(GlassRefreshCallback onRefresh) => MediaQuery(
    data: const MediaQueryData(
      size: Size(402, 874),
      padding: EdgeInsets.only(top: 62, bottom: 34),
    ),
    child: _app(
      SizedBox(
        height: 874,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            GlassSliverRefreshControl(onRefresh: onRefresh),
            SliverList.builder(
              itemCount: 30,
              itemBuilder: (context, i) =>
                  SizedBox(height: 44, child: Text('Row $i')),
            ),
          ],
        ),
      ),
    ),
  );

  testWidgets('pullGlassRefresh pulls the content until it refreshes and '
      'waits for the content to go back', (tester) async {
    await _phone(tester);
    var refreshes = 0;
    await tester.pumpWidget(refreshing(() async => refreshes++));
    final top = tester.getTopLeft(find.text('Row 0')).dy;
    await tester.pullGlassRefresh(find.byType(CustomScrollView));
    expect(refreshes, 1);
    expect(tester.getTopLeft(find.text('Row 0')).dy, top);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('pullGlassRefresh waits while the refresh runs on the fake '
      'clock', (tester) async {
    await _phone(tester);
    final done = Completer<void>();
    var finished = false;
    await tester.pumpWidget(
      refreshing(() {
        Timer(const Duration(seconds: 2), done.complete);
        return done.future.then((_) => finished = true);
      }),
    );
    final top = tester.getTopLeft(find.text('Row 0')).dy;
    await tester.pullGlassRefresh(find.byType(CustomScrollView));
    expect(finished, isTrue);
    expect(tester.getTopLeft(find.text('Row 0')).dy, top);
  });

  testWidgets('clearGlassField clears a search field and a text field', (
    tester,
  ) async {
    final search = TextEditingController();
    final name = TextEditingController();
    addTearDown(search.dispose);
    addTearDown(name.dispose);
    await tester.pumpWidget(
      _app(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GlassSearchField(controller: search),
            GlassTextField(
              controller: name,
              placeholder: 'Name',
              clearButtonMode: GlassClearButtonMode.always,
            ),
          ],
        ),
      ),
    );
    await tester.typeIntoGlassField(find.byType(GlassSearchField), 'fern');
    expect(search.text, 'fern');
    await tester.clearGlassField(find.byType(GlassSearchField));
    expect(search.text, isEmpty);
    await tester.typeIntoGlassField(find.byType(GlassTextField), 'Moss');
    await tester.clearGlassField(find.byType(GlassTextField));
    expect(name.text, isEmpty);
  });

  testWidgets('find.glassListRow finds a row by its value or its title', (
    tester,
  ) async {
    final opened = <String>[];
    await tester.pumpWidget(
      _app(
        GlassListSection(
          children: [
            GlassListRow(
              title: const Text('Wi-Fi'),
              onPressed: () => opened.add('wifi'),
            ),
            GlassListRow(
              value: 'bt',
              title: const Text('Bluetooth'),
              onPressed: () => opened.add('bt'),
            ),
          ],
        ),
      ),
    );
    expect(find.glassListRow('Wi-Fi'), findsOneWidget);
    expect(find.glassListRow('bt'), findsOneWidget);
    expect(find.glassListRow('Bluetooth'), findsOneWidget);
    expect(find.glassListRow('Cellular'), findsNothing);
    await tester.tap(find.glassListRow('bt'));
    await tester.settleMotion();
    expect(opened, ['bt']);
  });
}
