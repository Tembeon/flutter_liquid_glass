// Titles that stay on one line at the largest text size: they draw smaller
// before they lose a letter, and never smaller than at the default size.

import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/foundation/large_text_fit.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// UIKit's body text at the fifth accessibility size, and at the default one.
const _largest = 53.0;
const _default = 17.0;

Widget _app(
  Widget page, {
  double body = _largest,
  TextDirection direction = TextDirection.ltr,
}) => GlassTestApp(
  builder: (context, page) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(body / _default)),
    child: Directionality(textDirection: direction, child: page!),
  ),
  home: page,
);

// The text as the screen shows it: whether it lost letters, its place, and its
// font's size there.
({bool whole, Rect rect, double size}) _shown(
  WidgetTester tester,
  String text,
) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: find.text(text), matching: find.byType(RichText)),
  );
  final rect = tester.getRect(find.text(text));
  return (
    whole: !paragraph.didExceedMaxLines,
    rect: rect,
    size:
        paragraph.textScaler.scale(paragraph.text.style!.fontSize!) *
        rect.width /
        paragraph.size.width,
  );
}

void main() {
  testWidgets('a title fits its room between the size of its text and the '
      'default one, and is cut below that', (tester) async {
    Future<({bool whole, Rect rect, double size})> at(double width) async {
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: Align(
                alignment: Alignment.topLeft,
                child: Builder(
                  builder: (context) => LargeTextFit(
                    scale: GlassTextScale.of(context),
                    child: const Text(
                      'Ten glyphs',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: _default),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      return _shown(tester, 'Ten glyphs');
    }

    // The test font draws a letter as wide as it is tall.
    final roomy = await at(600);
    expect(roomy.whole, isTrue);
    expect(roomy.size, moreOrLessEquals(_largest));
    expect(roomy.rect.width, moreOrLessEquals(10 * _largest, epsilon: 0.1));
    final tight = await at(300);
    expect(tight.whole, isTrue);
    expect(tight.size, moreOrLessEquals(30, epsilon: 0.1));
    expect(tight.rect.width, moreOrLessEquals(300));
    expect(tight.rect.height, moreOrLessEquals(30, epsilon: 0.5));
    final least = await at(100);
    expect(least.whole, isFalse);
    expect(least.size, greaterThanOrEqualTo(_default - 0.01));
    expect(least.rect.width, lessThanOrEqualTo(100.01));
  });

  testWidgets('an alert says the whole of each action', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(_app(const SizedBox.expand()));
    unawaited(
      showGlassConfirmation(
        context: tester.element(find.byType(SizedBox).first),
        title: const Text('Sure?'),
        confirmLabel: const Text('Remove forever'),
        cancelLabel: const Text('Keep'),
        destructive: true,
      ),
    );
    await tester.settleMotion();
    final long = _shown(tester, 'Remove forever');
    expect(long.whole, isTrue);
    expect(long.size, greaterThan(_default));
    final short = _shown(tester, 'Keep');
    expect(short.whole, isTrue);
    expect(short.size, moreOrLessEquals(2.4 * _default, epsilon: 0.1));
  });

  for (final direction in TextDirection.values) {
    testWidgets('a sidebar row says the whole of its tab clear of the end of '
        'its pill, ${direction.name}', (tester) async {
      GlassTestWindows.iPadPro11.apply(tester);
      await tester.pumpWidget(
        _app(
          direction: direction,
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 280,
              child: GlassTabSidebar(
                selectedIndex: 0,
                onDestinationSelected: (_) {},
                destinations: const [
                  GlassTabDestination(
                    icon: SizedBox.square(dimension: 24),
                    label: Text('Downloads'),
                  ),
                  GlassTabDestination(
                    icon: SizedBox.square(dimension: 24),
                    label: Text('Browse'),
                    badge: GlassBadge.count(12),
                  ),
                  GlassTabDestination(
                    icon: SizedBox.square(dimension: 24),
                    label: Text('Me'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      Rect ahead(Rect rect) => direction == TextDirection.ltr
          ? rect
          : Rect.fromLTRB(-rect.right, 0, -rect.left, 0);
      Rect row(String title) => ahead(
        tester.getRect(
          find.ancestor(
            of: find.text(title),
            matching: find.byType(GlassTabSidebarRow),
          ),
        ),
      );
      final long = _shown(tester, 'Downloads');
      expect(long.whole, isTrue);
      expect(long.size, greaterThanOrEqualTo(_default));
      expect(
        ahead(long.rect).right,
        lessThanOrEqualTo(row('Downloads').right - 16 + 0.01),
      );
      final badged = _shown(tester, 'Browse');
      expect(badged.whole, isTrue);
      expect(
        ahead(badged.rect).right,
        lessThan(ahead(tester.getRect(find.byType(GlassBadge))).left),
      );
      final short = _shown(tester, 'Me');
      expect(short.size, moreOrLessEquals(_largest));
      expect(ahead(short.rect).left, ahead(long.rect).left);
    });
  }

  testWidgets('a calendar names the whole month and its year', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _app(
        Center(
          child: GlassDatePicker(
            value: DateTime(2026, 5, 24),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    final month = _shown(tester, 'May 2026');
    expect(month.whole, isTrue);
    expect(month.size, greaterThanOrEqualTo(_default));
  });
}
