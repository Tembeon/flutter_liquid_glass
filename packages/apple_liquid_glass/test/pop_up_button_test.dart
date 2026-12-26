import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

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
