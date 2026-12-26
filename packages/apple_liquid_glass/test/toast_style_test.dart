import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'presentations/support.dart' show motionOnTestClock, toastWindow;

const _page = Key('page');
const _wide = Key('wide');

Widget _app([
  GlassToastStyle? style,
  TextDirection direction = TextDirection.ltr,
  List<Widget> above = const [],
]) => WidgetsApp(
  color: const Color(0xFF000000),
  builder: (context, _) => Directionality(
    textDirection: direction,
    child: GlassTestScope(
      theme: GlassThemeData(styles: [?style]),
      child: GlassToaster(
        child: Stack(
          children: [
            const SizedBox.expand(key: _page),
            ...above,
          ],
        ),
      ),
    ),
  ),
);

void _show(WidgetTester tester, Widget title, {GlassToastStyle? style}) =>
    showGlassToast(
      context: tester.element(find.byKey(_page)),
      duration: null,
      toast: GlassToast(title: title, style: style),
    );

void main() {
  for (final direction in TextDirection.values) {
    testWidgets("a toast's action stands under its text at the accessibility "
        'text sizes, where beside it the words would break, '
        '${direction.name}', (tester) async {
      for (final (scale, under) in [(1.0, false), (53 / 17, true)]) {
        toastWindow.apply(tester);
        motionOnTestClock(tester);
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Directionality(textDirection: direction, child: _app()),
          ),
        );
        showGlassToast(
          context: tester.element(find.byKey(_page)),
          duration: null,
          toast: Directionality(
            textDirection: direction,
            child: GlassToast(
              icon: const SizedBox.square(dimension: 20),
              title: const Text('Added to list'),
              action: GlassButton.plain(
                onPressed: () {},
                child: const Text('Undo'),
              ),
            ),
          ),
        );
        await tester.settleMotion();
        final title = tester.getRect(find.text('Added to list'));
        final action = tester.getRect(find.byType(GlassButton));
        final body = tester.getRect(find.byType(GlassToast));
        expect(action.top >= title.bottom, under, reason: 'at $scale');
        final end = direction == TextDirection.ltr
            ? body.right - action.right
            : action.left - body.left;
        expect(end, const GlassToastMetrics().actionInset);
        // Nothing beside the title takes its room but the icon.
        if (under) expect(title.width, greaterThan(body.width * 0.7));
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  testWidgets('a toast puts an action that leaves its text less than half the '
      'room under it, within the window, right to left too', (tester) async {
    motionOnTestClock(tester);
    const GlassTestWindow(
      'a narrow phone',
      size: Size(320, 568),
    ).apply(tester);
    const long = 'Benachrichtigungseinstellungen verwalten';
    for (final direction in TextDirection.values) {
      Future<(Rect, Rect)> shown(String action) async {
        await tester.pumpWidget(
          KeyedSubtree(key: UniqueKey(), child: _app(null, direction)),
        );
        showGlassToast(
          context: tester.element(find.byKey(_page)),
          duration: null,
          toast: GlassToast(
            title: const Text('Nachricht archiviert und verschoben'),
            action: GlassButton.plain(
              onPressed: () {},
              child: Text(action),
            ),
          ),
        );
        await tester.settleMotion();
        expect(tester.takeException(), isNull);
        return (
          tester.getRect(find.textContaining('Nachricht')),
          tester.getRect(find.byType(GlassButton)),
        );
      }

      final (text, button) = await shown('OK');
      expect(button.center.dy, moreOrLessEquals(text.center.dy, epsilon: 0.5));
      expect(
        button.center.dx > text.center.dx,
        direction == TextDirection.ltr,
      );
      final (over, under) = await shown(long);
      expect(under.top, greaterThanOrEqualTo(over.bottom - 0.01));
      expect(over.width, greaterThan(200));
      expect(under.left, greaterThanOrEqualTo(0));
      expect(under.right, lessThanOrEqualTo(320));
    }
  });

  testWidgets('a toast is as large as its text over its action, which takes '
      'its taps, and turns with the direction of the page', (tester) async {
    toastWindow.apply(tester);
    var pressed = 0;
    Future<(Rect, Rect, Rect)> shown(
      Size text,
      Size action,
      TextDirection direction,
    ) async {
      await tester.pumpWidget(
        _app(null, direction, [
          Center(
            child: SizedBox(
              width: 300,
              child: Align(
                child: GlassToast(
                  title: SizedBox.fromSize(key: const Key('text'), size: text),
                  action: GestureDetector(
                    key: const Key('action'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => pressed++,
                    child: SizedBox.fromSize(size: action),
                  ),
                ),
              ),
            ),
          ),
        ]),
      );
      return (
        tester.getRect(find.byType(GlassToast)),
        tester.getRect(find.byKey(const Key('text'))),
        tester.getRect(find.byKey(const Key('action'))),
      );
    }

    const metrics = GlassToastMetrics();
    final insets = Offset(
      metrics.leadingInset + metrics.actionInset,
      2 * metrics.actionInset,
    );
    for (final (text, action) in const [
      (Size(200, 30), Size(180, 40)),
      (Size(160, 30), Size(220, 40)),
    ]) {
      final (body, over, under) = await shown(text, action, TextDirection.ltr);
      expect(
        body.size,
        Size(math.max(text.width, action.width), 70) + insets,
      );
      expect(under.top, over.bottom);
      expect(under.right, body.right - metrics.actionInset);
      final (_, first, last) = await shown(text, action, TextDirection.rtl);
      expect(first.right, body.right - metrics.leadingInset);
      expect(last.left, body.left + metrics.actionInset);
    }

    // Beside each other where the text is short, though the action is not.
    final (body, text, action) = await shown(
      const Size(40, 20),
      const Size(180, 40),
      TextDirection.ltr,
    );
    expect(body.size, const Size(40 + 180, 40) + insets.translate(8, 0));
    expect(action.left, text.right + metrics.actionGap);
    expect(action.center.dy, text.center.dy);
    await tester.tap(find.byKey(const Key('action')));
    expect(pressed, 1);
  });

  testWidgets("a toast's icon grows with the text size as its title does", (
    tester,
  ) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    double? icon;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(40 / 17)),
        child: _app(),
      ),
    );
    showGlassToast(
      context: tester.element(find.byKey(_page)),
      duration: null,
      toast: GlassToast(
        icon: Builder(
          builder: (context) {
            icon = IconTheme.of(context).size;
            return const SizedBox.square(dimension: 1);
          },
        ),
        title: const Text('Copied'),
      ),
    );
    await tester.settleMotion();
    final title = tester.renderObject<RenderParagraph>(find.text('Copied'));
    final drawn = title.textScaler.scale(title.text.style!.fontSize!);
    expect(drawn, greaterThan(GlassTextRole.subheadline.size * 2));
    expect(
      icon,
      moreOrLessEquals(
        const GlassToastMetrics().iconSize *
            drawn /
            GlassTextRole.subheadline.size,
        epsilon: 0.01,
      ),
    );
  });

  testWidgets("the theme's toast metrics round the body, bound its width and "
      'place the stack', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(
      _app(
        const GlassToastStyle(
          metrics: GlassToastMetrics(
            cornerRadius: 12,
            maxWidth: 300,
            margin: 20,
          ),
        ),
      ),
    );
    _show(tester, const SizedBox(key: _wide, width: double.infinity));
    await tester.settleMotion();
    final toast = find.byType(GlassToast);
    final rect = tester.getRect(toast);
    expect(rect.top, 50 + 20);
    expect(rect.width, 300);
    final body = tester.widget<FlatGlassSurface>(
      find.descendant(of: toast, matching: find.byType(FlatGlassSurface)),
    );
    expect(
      body.details.frame.value.shape,
      const LiquidRoundedSuperellipse(radius: 12),
    );
  });

  testWidgets("a toast's own style tints and rounds its body and leaves the "
      "stack to the theme's metrics", (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(_app());
    _show(
      tester,
      const Text('Copied'),
      style: const GlassToastStyle(
        backgroundColor: Color(0x80FF0000),
        metrics: GlassToastMetrics(cornerRadius: 12, margin: 40),
      ),
    );
    await tester.settleMotion();
    final toast = find.byType(GlassToast);
    expect(tester.getRect(toast).top, 50 + const GlassToastMetrics().margin);
    final surface = find.descendant(
      of: toast,
      matching: find.byType(GlassSurface),
    );
    expect(
      tester.widget<GlassSurface>(surface).glass.tint,
      const Color(0x80FF0000),
    );
    final body = tester.widget<FlatGlassSurface>(
      find.descendant(of: toast, matching: find.byType(FlatGlassSurface)),
    );
    expect(
      body.details.frame.value.shape,
      const LiquidRoundedSuperellipse(radius: 12),
    );
  });

  testWidgets("the theme's title style merges before the role resolves: a "
      'bold title draws on the weight axis', (tester) async {
    toastWindow.apply(tester);
    motionOnTestClock(tester);
    await tester.pumpWidget(
      _app(
        const GlassToastStyle(
          titleTextStyle: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
    _show(tester, const Text('Copied'));
    await tester.settleMotion();
    final style = tester
        .renderObject<RenderParagraph>(find.text('Copied'))
        .text
        .style!;
    expect(style.fontWeight, FontWeight.w700);
    expect(
      style.fontVariations
          ?.where((variation) => variation.axis == 'wght')
          .single
          .value,
      700,
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
