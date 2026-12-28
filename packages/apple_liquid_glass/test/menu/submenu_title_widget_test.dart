// The title of a submenu that is longer than a line, in its row and in the
// header of its card.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_rows_marks.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/roboto.dart';
import 'menu_stage.dart';

const _title = 'Open in another application';
const _short = 'Open in the other app';

/// The text size 17 grows to in the largest accessibility setting.
const _largest = 53 / 17;

typedef _Drawn = ({Rect rect, List<String> lines, bool cut, double opacity});

/// The texts [title] is drawn in, those of its row first.
List<_Drawn> _drawn(WidgetTester tester, String title) => [
  for (final element in find.text(title).evaluate())
    if (find
            .descendant(
              of: find.byElementPredicate((each) => each == element),
              matching: find.byType(RichText),
            )
            .evaluate()
            .single
            .renderObject!
        case final RenderParagraph text)
      (
        rect: MatrixUtils.transformRect(
          text.getTransformTo(null),
          Offset.zero & text.size,
        ),
        lines: _linesOf(text),
        cut: text.didExceedMaxLines,
        opacity: _opacityOf(text),
      ),
];

List<String> _linesOf(RenderParagraph text) {
  final painter = TextPainter(
    text: text.text,
    textDirection: text.textDirection,
    textScaler: text.textScaler,
    maxLines: text.maxLines,
    textHeightBehavior: text.textHeightBehavior,
  )..layout(maxWidth: text.constraints.maxWidth);
  final all = text.text.toPlainText();
  final lines = <String>[];
  final drawn = painter.computeLineMetrics().length;
  for (var at = 0; at < all.length && lines.length < drawn;) {
    final line = painter.getLineBoundary(TextPosition(offset: at));
    lines.add(line.textInside(all).trim());
    at = line.end > at ? line.end : at + 1;
  }
  painter.dispose();
  return lines;
}

double _opacityOf(RenderObject object) {
  var opacity = 1.0;
  for (RenderObject? at = object; at != null; at = at.parent) {
    if (at is RenderOpacity) opacity *= at.opacity;
  }
  return opacity;
}

/// The chevrons drawn, each where it points.
List<Rect> _chevrons(WidgetTester tester) => [
  for (final element
      in find
          .byWidgetPredicate(
            (widget) =>
                widget is CustomPaint &&
                widget.painter is SubmenuChevronPainter,
          )
          .evaluate())
    tester.getRect(find.byElementPredicate((each) => each == element)),
];

Rect _card(WidgetTester tester) {
  final motion = menuLayerMotion(tester)!;
  return motion.cards.last.rect.shift(motion.menuRect.topLeft);
}

Future<GlassMenuController> _open(
  WidgetTester tester, {
  required bool context,
  double scale = 1,
  TextDirection direction = TextDirection.ltr,
  String title = _title,
  int? sectionLines,
}) async {
  const style = GlassMenuStyle(textStyle: TextStyle(fontFamily: 'Roboto'));
  GlassTestWindows.iPhone.apply(tester);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final controller = GlassMenuController();
  final submenu = GlassSubmenu(
    title: title,
    children: [
      for (final row in ['One', 'Two', 'Three'])
        GlassMenuItem(title: row, onPressed: () {}),
    ],
  );
  final entries = [
    GlassMenuItem(title: 'Copy', onPressed: () {}),
    if (sectionLines == null)
      submenu
    else
      GlassMenuSection(maxTitleLines: sectionLines, children: [submenu]),
  ];
  await tester.pumpWidget(
    GlassTestApp(
      builder: (context, child) =>
          Directionality(textDirection: direction, child: child!),
      home: Align(
        alignment: const Alignment(0, -0.5),
        child: context
            ? GlassContextMenu(
                controller: controller,
                style: style,
                menuChildren: entries,
                child: const SizedBox(width: 200, height: 60),
              )
            : GlassMenuAnchor(
                controller: controller,
                style: style,
                menuChildren: entries,
                child: const SizedBox(width: 120, height: 44),
              ),
      ),
    ),
  );
  controller.open();
  await tester.settleMotion();
  return controller;
}

void main() {
  setUpAll(() => loadRoboto('Roboto', ['Regular', 'Medium', 'Bold']));

  for (final context in [false, true]) {
    for (final (scale, title) in [(1.0, _title), (_largest, _short)]) {
      for (final direction in TextDirection.values) {
        testWidgets('a long title is whole in the row and in the header of its '
            'card, beside their chevrons: '
            '${context ? 'context menu' : 'menu'}, ${direction.name}, '
            'text ${scale.toStringAsFixed(1)}', (tester) async {
          await _open(
            tester,
            context: context,
            scale: scale,
            direction: direction,
            title: title,
          );
          final row = _drawn(tester, title).single;
          expect(row.cut, isFalse);
          expect(row.lines.length, greaterThan(1));
          expect(row.rect.overlaps(_chevrons(tester).single), isFalse);
          final copy = tester.getRect(find.text('Copy'));
          expect(row.rect.top, greaterThan(copy.bottom));

          await tester.tapAt(row.rect.center);
          await tester.settleMotion();
          final header = _drawn(tester, title).last;
          expect(header.opacity, 1);
          expect(header.cut, isFalse);
          // Turned down the chevron is as wide as it was tall, and at the
          // largest text it reaches 1.4 points into the room of the title, as
          // on iOS, where the title ends at 298 of 370 points.
          expect(
            header.rect.overlaps(_chevrons(tester).last.deflate(1.5)),
            isFalse,
          );
          expect(header.rect.top, greaterThan(_card(tester).top));
          expect(
            tester.getRect(find.text('One')).top,
            greaterThan(header.rect.bottom),
          );
        });
      }
    }
  }

  testWidgets('the title keeps its lines as the card grows out of the row and '
      'goes back into it', (tester) async {
    const title = 'Open this in another app now';
    await _open(tester, context: false, title: title);
    final row = _drawn(tester, title).single;
    var frames = 0;
    Set<String>? kept;
    Future<void> watch() async {
      for (var i = 0; i < 40; i++) {
        await tester.pump(glassPumpStep);
        final now = {
          for (final text in _drawn(tester, title).skip(1))
            text.lines.join('/'),
        };
        if (now.isEmpty) continue;
        frames++;
        expect(now, kept ??= now);
      }
    }

    await tester.tapAt(row.rect.center);
    await watch();
    await tester.settleMotion();
    expect(kept, contains(row.lines.join('/')));
    await tester.tapAt(_drawn(tester, title).last.rect.center);
    await watch();
    expect(frames, greaterThan(50));
    expect(_drawn(tester, title).last.rect, row.rect);
  });

  testWidgets('the header takes the most lines its row does', (tester) async {
    await _open(tester, context: false, sectionLines: 1);
    final row = _drawn(tester, _title).single;
    expect(row.lines, hasLength(1));
    await tester.tapAt(row.rect.center);
    await tester.settleMotion();
    final header = _drawn(tester, _title).last;
    expect(header.lines, hasLength(1));
    expect(header.rect.overlaps(_chevrons(tester).last), isFalse);
  });

  testWidgets('a header leaves room for the rows under it, however long its '
      'title is', (tester) async {
    final title = List.filled(4, _short).join(' ');
    await _open(tester, context: false, scale: _largest, title: title);
    expect(_drawn(tester, title).single.cut, isFalse);
    await tester.tapAt(menuLayerMotion(tester)!.menuRect.center);
    await tester.settleMotion();
    expect(menuLayerMotion(tester)!.cards, hasLength(2));
    final header = _drawn(tester, title).last;
    expect(header.cut, isTrue);
    expect(header.lines.length, greaterThan(2));
    final first = tester.getRect(find.text('One'));
    expect(first.top, greaterThan(header.rect.bottom));
    expect(first.bottom, lessThan(_card(tester).bottom));
  });

  testWidgets('and in a menu that opened over a keyboard, once that has gone '
      'and the menu is opened again on its way out', (tester) async {
    final title = List.filled(4, _short).join(' ');
    addTearDown(tester.view.resetViewInsets);
    tester.view.viewInsets = FakeViewPadding(
      bottom: 500 * tester.view.devicePixelRatio,
    );
    final controller = await _open(
      tester,
      context: false,
      scale: _largest,
      title: title,
    );
    tester.view.resetViewInsets();
    await tester.pump(glassPumpStep);
    controller.close();
    await tester.pump(glassPumpStep * 6);
    controller.open();
    await tester.settleMotion();
    await tester.dragFrom(
      menuLayerMotion(tester)!.menuRect.center,
      const Offset(0, -60),
    );
    await tester.settleMotion();
    await tester.tapAt(menuLayerMotion(tester)!.menuRect.center);
    await tester.settleMotion();
    expect(menuLayerMotion(tester)!.cards, hasLength(2));
    final first = tester.getRect(find.text('One'));
    expect(first.top, greaterThan(_drawn(tester, title).last.rect.bottom));
    expect(first.bottom, lessThan(_card(tester).bottom));
  });
}
