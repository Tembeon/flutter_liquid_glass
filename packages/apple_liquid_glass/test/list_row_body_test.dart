import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/list_host.dart';

void main() {
  testWidgets("a style's builder builds the row's body around the row's "
      'content and sees a press as its highlight', (tester) async {
    final seen = <GlassListRowBodyDetails>[];
    await tester.pumpWidget(
      listHost(
        GlassListSection(
          style: GlassListStyle(
            builder: (context, details) {
              seen.add(details);
              return DecoratedBox(
                key: const Key('body'),
                decoration: const BoxDecoration(color: Color(0xFF00FF00)),
                child: details.content,
              );
            },
          ),
          children: [
            GlassListRow(
              title: const Text('Row'),
              accessories: const [GlassListAccessory.disclosureIndicator()],
              onPressed: () {},
            ),
          ],
        ),
      ),
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('body')),
        matching: find.text('Row'),
      ),
      findsOneWidget,
    );
    expect(seen.last.highlights, isTrue);
    expect(seen.last.onCard, isTrue);
    expect(find.byType(GlassListRowBody), findsNothing);
    final highlight = seen.last.highlight;
    expect(highlight.value, 0);
    final builds = seen.length;
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Row')),
    );
    await tester.pumpMotionFrames(20);
    expect(highlight.value, greaterThan(0.5));
    expect(seen.last.states, contains(WidgetState.pressed));
    expect(seen.length - builds, lessThanOrEqualTo(2));
    await gesture.up();
    await tester.settleMotion();
  });

  testWidgets('without a builder the row draws the default body, and a row '
      'that does not highlight shows its content as it is', (tester) async {
    await tester.pumpWidget(
      listHost(
        GlassListSection(
          children: [
            GlassListRow(title: const Text('Pressable'), onPressed: () {}),
            const GlassListRow(title: Text('Still')),
          ],
        ),
      ),
    );
    final bodies = tester
        .widgetList<GlassListRowBody>(find.byType(GlassListRowBody))
        .toList();
    expect(bodies, hasLength(2));
    expect(bodies.map((body) => body.details.highlights), [true, false]);
    expect(
      find.descendant(
        of: find.byWidget(bodies.last),
        matching: find.byType(GlassHighlightPaint),
      ),
      findsNothing,
    );
  });

  testWidgets("a section's styleFrom gives a disabled row its disabled colors, "
      'and without them the plain ones, as UIKit keeps the color an app gave '
      "a cell's text", (tester) async {
    const enabled = Color(0xFF112233);
    const disabled = Color(0xFF445566);
    const secondary = Color(0xFF778899);
    const disabledSecondary = Color(0xFFAABBCC);
    Future<List<Color?>> colorsOf(
      GlassListStyle? style, {
      bool on = false,
    }) async {
      await tester.pumpWidget(
        listHost(
          GlassListSection(
            style: style,
            children: [
              GlassListRow(
                title: const Text('Title'),
                subtitle: const Text('Subtitle'),
                detail: const Text('Detail'),
                onPressed: () {},
                enabled: on,
              ),
            ],
          ),
        ),
      );
      return [
        for (final text in ['Title', 'Subtitle', 'Detail'])
          tester
              .renderObject<RenderParagraph>(find.text(text))
              .text
              .style!
              .color,
      ];
    }

    final own = GlassListSection.styleFrom(
      foregroundColor: enabled,
      secondaryColor: secondary,
    );
    expect(await colorsOf(own, on: true), [enabled, secondary, secondary]);
    expect(await colorsOf(own), [enabled, secondary, secondary]);
    final twins = GlassListSection.styleFrom(
      foregroundColor: enabled,
      disabledForegroundColor: disabled,
      secondaryColor: secondary,
      disabledSecondaryColor: disabledSecondary,
    );
    expect(await colorsOf(twins, on: true), [enabled, secondary, secondary]);
    expect(
      await colorsOf(twins),
      [disabled, disabledSecondary, disabledSecondary],
    );
    final dims = GlassListSection.styleFrom(disabledForegroundColor: disabled);
    final plain = await colorsOf(null, on: true);
    expect(await colorsOf(dims, on: true), plain);
    expect((await colorsOf(dims)).first, disabled);
    final dimmed = await colorsOf(null);
    expect(dimmed.first, isSameColorAs(const Color(0x4C3C3C43)));
    expect(dimmed.last, isNot(isSameColorAs(plain.last!)));
  });

  testWidgets("a row that acts through its list's primary action highlights", (
    tester,
  ) async {
    GlassListRowBodyDetails? drawn;
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassListContextMenu<String>(
          menuBuilder: (context, ids) => const [GlassMenuItem(title: 'X')],
          onPrimaryAction: (_) {},
          child: ListView(
            children: [
              GlassListSection(
                style: GlassListSection.styleFrom(
                  builder: (context, details) {
                    drawn = details;
                    return GlassListRowBody(details: details);
                  },
                ),
                ids: const ['a'],
                children: const [GlassListRow(title: Text('Row'))],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.pump();
    expect(drawn!.states, contains(WidgetState.focused));
    expect(drawn!.highlights, isTrue);
  });
}
