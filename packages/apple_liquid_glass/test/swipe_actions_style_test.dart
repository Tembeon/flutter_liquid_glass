import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _theme = Color(0xFF123456);

Widget _app(Widget child, {GlassThemeData theme = const GlassThemeData()}) =>
    WidgetsApp(
      color: const Color(0xFF000000),
      builder: (context, _) => Directionality(
        textDirection: TextDirection.ltr,
        child: GlassTestScope(
          child: GlassTheme(
            data: theme,
            child: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(width: 402, child: child),
            ),
          ),
        ),
      ),
    );

Widget _row({GlassSwipeActionsStyle? style, Widget? child}) =>
    GlassSwipeActions(
      style: style,
      trailing: [
        GlassSwipeAction(title: 'Delete', destructive: true, onPressed: () {}),
        GlassSwipeAction(title: 'Flag', onPressed: () {}),
      ],
      child: child ?? const GlassListRow(title: Text('Message')),
    );

Color? _revealed(WidgetTester tester) => tester
    .widget<RawGlassSwipeActions>(find.byType(RawGlassSwipeActions))
    .revealColor;

GlassThemeData _revealing(Color color) =>
    GlassThemeData(styles: [GlassSwipeActionsStyle(revealColor: color)]);

void main() {
  testWidgets("a theme's reveal color beats the section's, and a section "
      "shows its page's background where the theme sets none", (tester) async {
    await tester.pumpWidget(_app(GlassListSection(children: [_row()])));
    expect(
      _revealed(tester)?.toARGB32(),
      GlassColors.systemGroupedBackground.color.toARGB32(),
    );
    await tester.pumpWidget(
      _app(
        GlassListSection(layout: GlassListLayout.plain, children: [_row()]),
      ),
    );
    expect(
      _revealed(tester)?.toARGB32(),
      GlassColors.systemBackground.color.toARGB32(),
    );
    await tester.pumpWidget(
      _app(
        GlassListSection(layout: GlassListLayout.plain, children: [_row()]),
        theme: _revealing(_theme),
      ),
    );
    expect(_revealed(tester)?.toARGB32(), _theme.toARGB32());
  });

  testWidgets("a row outside a section shows the theme's reveal color, or "
      'systemGroupedBackground', (tester) async {
    await tester.pumpWidget(_app(_row()));
    expect(
      _revealed(tester)?.toARGB32(),
      GlassColors.systemGroupedBackground.color.toARGB32(),
    );
    await tester.pumpWidget(_app(_row(), theme: _revealing(_theme)));
    expect(_revealed(tester)?.toARGB32(), _theme.toARGB32());
  });

  testWidgets('setting and clearing a theme reveal color keeps the rows of a '
      'section', (tester) async {
    var made = 0;
    Widget app(GlassThemeData theme) => _app(
      GlassListSection(
        children: [
          _row(child: _Made(onInit: () => made++)),
        ],
      ),
      theme: theme,
    );
    await tester.pumpWidget(app(const GlassThemeData()));
    await tester.pumpWidget(app(_revealing(_theme)));
    await tester.pumpWidget(app(const GlassThemeData()));
    expect(made, 1);
  });

  testWidgets("an app's builder that keeps GlassSwipeActionButton lays out "
      'and paints as the default', (tester) async {
    Future<(Rect, Rect, Color)> drawn(GlassSwipeActionsStyle? style) async {
      await tester.pumpWidget(_app(_row(style: style)));
      await tester.drag(
        find.text('Message'),
        const Offset(-200, 0),
        touchSlopX: 0,
      );
      await tester.settleMotion();
      final fill = tester
          .widget<ColoredBox>(
            find
                .ancestor(
                  of: find.text('Delete'),
                  matching: find.byType(ColoredBox),
                )
                .first,
          )
          .color;
      final result = (
        tester.getRect(find.text('Delete')),
        tester.getRect(find.text('Flag')),
        fill,
      );
      await tester.pumpWidget(const SizedBox());
      return result;
    }

    final byDefault = await drawn(null);
    final kept = await drawn(
      GlassSwipeActionsStyle(
        builder: (context, details) => GlassSwipeActionButton(details: details),
      ),
    );
    expect(kept, byDefault);
    final tinted = await drawn(
      const GlassSwipeActionsStyle(destructiveBackgroundColor: _theme),
    );
    expect(tinted.$3.toARGB32(), _theme.toARGB32());
  });

  testWidgets("the row and its actions move on the style's springs, field by "
      "field over the theme's", (tester) async {
    // The furthest the row goes past its strip, and how many frames after the
    // first the second action is half there.
    Future<({double past, int apart})> opened({
      GlassSwipeActionsMotionStyle? own,
      GlassSwipeActionsMotionStyle? theme,
    }) async {
      final controller = GlassSwipeActionsController();
      final shown = <int, ValueListenable<double>>{};
      await tester.pumpWidget(
        _app(
          GlassSwipeActions(
            controller: controller,
            style: GlassSwipeActionsStyle(motion: own),
            trailing: [
              for (final title in ['Delete', 'Flag'])
                GlassSwipeAction(title: title, onPressed: () {}),
            ],
            child: const SizedBox(
              height: 53,
              width: double.infinity,
              child: Text('Message'),
            ),
          ),
          theme: GlassThemeData(
            styles: [
              GlassSwipeActionsStyle(
                motion: theme,
                builder: (context, details) {
                  shown[details.index] = details.shown;
                  return const SizedBox(width: 60);
                },
              ),
            ],
          ),
        ),
      );
      double left() => tester.getTopLeft(find.text('Message')).dx;
      final home = left();
      controller.open();
      var furthest = home;
      final came = <int, int>{};
      for (var frame = 0; frame < 90; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        furthest = math.min(furthest, left());
        shown.forEach((i, it) {
          if (it.value > 0.5) came.putIfAbsent(i, () => frame);
        });
      }
      final rest = left();
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      return (past: rest - furthest, apart: came[1]! - came[0]!);
    }

    final measured = await opened();
    expect(measured.past, closeTo(0, 0.1));
    expect(measured.apart, 0);

    const theme = GlassSwipeActionsMotionStyle(
      spring: Spring(bounce: 0.4),
      stagger: Duration(milliseconds: 160),
    );
    final themed = await opened(theme: theme);
    expect(themed.past, greaterThan(5));
    expect(themed.apart, 10);

    // The row's own stagger, on the theme's spring.
    final both = await opened(
      own: const GlassSwipeActionsMotionStyle(
        stagger: Duration(milliseconds: 80),
      ),
      theme: theme,
    );
    expect(both.past, themed.past);
    expect(both.apart, 5);
  });
}

class const _Made({required final VoidCallback onInit}) extends StatefulWidget {
  @override
  State<_Made> createState() => _MadeState();
}

class _MadeState() extends State<_Made> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) =>
      const GlassListRow(title: Text('Message'));
}
