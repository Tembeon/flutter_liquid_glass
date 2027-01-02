import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';

Widget _app(Widget page) => Directionality(
  textDirection: TextDirection.ltr,
  child: GlassTestScope(
    child: WidgetsApp(
      color: const Color(0xFFFFFFFF),
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      home: page,
    ),
  ),
);

void main() {
  testWidgets('a pop-up button shows the chosen title and its chevrons 4 '
      'after it, and a row chosen from its menu is reported', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final chosen = <String>[];
    await tester.pumpWidget(
      _app(
        Center(
          child: GlassPopUpButton<String>(
            value: 'one',
            menuChildren: const [
              GlassPopUpItem(value: 'one', title: 'One'),
              GlassPopUpItem(value: 'two', title: 'Two'),
            ],
            onChanged: chosen.add,
          ),
        ),
      ),
    );
    await tester.pump();
    final title = tester.getRect(find.text('One'));
    final chevrons = tester.getRect(
      find
          .descendant(
            of: find.byType(GlassPopUpButton<String>),
            matching: find.byType(CustomPaint),
          )
          .last,
    );
    expect(chevrons.width, moreOrLessEquals(12.33, epsilon: 0.01));
    expect(chevrons.height, moreOrLessEquals(14.67, epsilon: 0.01));
    expect(chevrons.left - title.right, moreOrLessEquals(4, epsilon: 0.01));
    await tester.tap(find.text('One'));
    await tester.settleMotion();
    expect(find.text('Two'), findsOneWidget);
    await tester.tap(find.text('Two'));
    await tester.settleMotion();
    expect(chosen, ['two']);
  });

  // The box of the chevrons beside each size of text.
  for (final (text, box) in const [
    (14.0, Size(12.33 * 14 / 17, 14.67 * 14 / 17)),
    (17.0, Size(12.33, 14.67)),
    (23.0, Size(16.67, 20.67)),
    (28.0, Size(19.67, 25)),
    (53.0, Size(38, 47)),
  ]) {
    testWidgets('the chevrons grow with the title, centered on it, at $text '
        'points', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      tester.platformDispatcher.textScaleFactorTestValue = text / 17;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final label = GlobalKey();
      for (final button in <GlassPopUpButtonBuilder?>[
        null,
        (context, details) => GlassButton.gray(
          onPressed: details.onPressed,
          child: RepaintBoundary(key: label, child: details.label),
        ),
      ]) {
        await tester.pumpWidget(
          _app(
            Center(
              child: SizedBox(
                width: 330,
                child: Center(
                  child: GlassPopUpButton<int>(
                    value: 1,
                    menuChildren: const [
                      GlassPopUpItem(value: 1, title: 'Every other Thursday'),
                    ],
                    onChanged: (_) {},
                    style: GlassPopUpButtonStyle(builder: button),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.settleMotion();
        final title = tester.getRect(find.text('Every other Thursday'));
        final chevrons = find
            .descendant(
              of: find.byType(GlassPopUpButton<int>),
              matching: find.byType(CustomPaint),
            )
            .last;
        final rect = tester.getRect(chevrons);
        expect(rect.width, moreOrLessEquals(box.width, epsilon: 0.01));
        expect(rect.height, moreOrLessEquals(box.height, epsilon: 0.01));
        expect(rect.left - title.right, moreOrLessEquals(4, epsilon: 0.01));
        expect(
          rect.center.dy,
          moreOrLessEquals(title.center.dy, epsilon: 0.01),
        );
        if (button == null) continue;
        final boundary = tester.getRect(find.byKey(label));
        const dpr = 3.0;
        final pixels = await boundaryPixels(
          tester,
          find.byKey(label),
          pixelRatio: dpr,
        );
        final place = rect.shift(-boundary.topLeft);
        Rect? ink;
        for (var y = (place.top * dpr).ceil(); y < place.bottom * dpr; y++) {
          for (var x = (place.left * dpr).ceil(); x < place.right * dpr; x++) {
            if (x >= pixels.width || y >= pixels.height) continue;
            if (pixels.rgbaAt(x, y).a < 128) continue;
            final pixel = Rect.fromLTWH(x / dpr, y / dpr, 1 / dpr, 1 / dpr);
            ink = ink?.expandToInclude(pixel) ?? pixel;
          }
        }
        final across = box.width / 12.33;
        final down = box.height / 14.67;
        final expected = Rect.fromLTWH(
          place.left + 1.67 * across,
          place.top + down,
          8.67 * across,
          12.67 * down,
        );
        expect(ink, within(distance: 0.7, from: expected));
      }
    });
  }

  for (final (place, wrap) in <(String, Widget Function(Widget))>[
    ('on a page', (button) => Center(child: button)),
    (
      'in a list row',
      (button) => GlassListSection(
        children: [
          GlassListRow(
            title: const Text('Repeat'),
            accessories: [GlassListAccessory.custom(button)],
          ),
        ],
      ),
    ),
  ]) {
    testWidgets('a long chosen title at the largest text wraps and keeps every '
        'letter, $place', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      const title = 'Every other Thursday';
      await tester.pumpWidget(
        _app(
          MediaQuery.withClampedTextScaling(
            minScaleFactor: 3,
            child: wrap(
              GlassPopUpButton<String>(
                value: title,
                menuChildren: const [
                  GlassPopUpItem(value: title, title: title),
                ],
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final text = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text(title), matching: find.byType(RichText)),
      );
      final letters = [
        for (var i = 0; i < title.length; i++)
          if (title[i] != ' ')
            text
                .getBoxesForSelection(
                  TextSelection(baseOffset: i, extentOffset: i + 1),
                )
                .single,
      ];
      expect({
        for (final letter in letters) letter.top,
      }, hasLength(greaterThan(1)));
      for (final letter in letters) {
        expect(letter.right, lessThanOrEqualTo(text.size.width + 0.01));
        expect(letter.bottom, lessThanOrEqualTo(text.size.height + 0.01));
      }
      final button = tester.getRect(find.byType(GlassPopUpButton<String>));
      final shown = tester.getRect(find.text(title));
      expect(button.contains(shown.topLeft), isTrue);
      expect(button.contains(shown.bottomRight), isTrue);
    });
  }

  testWidgets("a title menu's circle stands 6 after the title, the two "
      'centered as one block, and a tap on the title opens the menu', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _app(
        const GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: Text('Inbox'),
            titleMenu: [GlassMenuItem(title: 'Rename')],
          ),
          child: SizedBox.expand(),
        ),
      ),
    );
    await tester.pump();
    final title = tester.getRect(find.text('Inbox'));
    final block = tester.getRect(find.byType(RawGlassButton));
    expect(block.width, moreOrLessEquals(title.width + 6 + 20, epsilon: 0.01));
    expect(block.center.dx, moreOrLessEquals(201, epsilon: 0.5));
    await tester.tap(find.text('Inbox'));
    await tester.settleMotion();
    expect(find.text('Rename'), findsOneWidget);
  });

  testWidgets("a title menu's circle grows with the title to 25 points at the "
      'third accessibility text size', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    Future<double> circleAt(double body) async {
      await tester.pumpWidget(
        _app(
          MediaQuery.withClampedTextScaling(
            minScaleFactor: body / 17,
            maxScaleFactor: body / 17,
            child: const GlassPageScaffold(
              navigationBar: GlassNavigationBar(
                title: Text('Inbox'),
                titleMenu: [GlassMenuItem(title: 'Rename')],
              ),
              child: SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();
      final title = tester.getRect(find.text('Inbox'));
      final block = tester.getRect(find.byType(RawGlassButton));
      return block.width - title.width - 6;
    }

    expect(await circleAt(17), moreOrLessEquals(20, epsilon: 0.01));
    expect(await circleAt(19), moreOrLessEquals(22.5, epsilon: 0.01));
    expect(await circleAt(40), moreOrLessEquals(25, epsilon: 0.01));
  });

  testWidgets('a title menu opens on a page of a glass navigator, whose '
      'bar the navigator shares', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Inbox'),
            trailing: [
              GlassBarItem(
                icon: const SizedBox.square(dimension: 22),
                semanticLabel: 'Filter',
                onPressed: () {},
              ),
            ],
            titleMenu: const [GlassMenuItem(title: 'Rename')],
          ),
          child: ListView(
            children: [
              for (var i = 0; i < 30; i++)
                SizedBox(height: 44, child: Text('Row $i')),
            ],
          ),
        ),
      ),
    );
    await tester.settleMotion();
    await tester.tap(find.text('Inbox'));
    await tester.settleMotion();
    expect(find.text('Rename'), findsOneWidget);
  });

  testWidgets('under a large title at rest the hidden inline title opens no '
      'menu; once the large title scrolls away it does', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          navigationBar: const GlassNavigationBar(
            largeTitle: Text('Inbox'),
            titleMenu: [GlassMenuItem(title: 'Rename')],
          ),
          child: GlassContentScroll(
            child: ListView(
              controller: scroll,
              children: [
                for (var i = 0; i < 40; i++)
                  SizedBox(height: 44, child: Text('Row $i')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    await tester.tapAt(const Offset(201, 62 + 22));
    await tester.settleMotion();
    expect(find.text('Rename'), findsNothing);
    scroll.jumpTo(300);
    await tester.settleMotion();
    await tester.tapAt(const Offset(201, 62 + 22));
    await tester.settleMotion();
    expect(find.text('Rename'), findsOneWidget);
  });
}
