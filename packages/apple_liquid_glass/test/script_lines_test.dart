import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/tall_script.dart';
import 'support/windows.dart';

const _behind = TextStyle(
  fontFamily: 'FlutterTest',
  fontFamilyFallback: [tallScript],
);

// Every role with the tall font behind the system's.
const _theme = GlassThemeData(
  textTheme: GlassTextTheme(
    headline: _behind,
    body: _behind,
    subheadline: _behind,
    footnote: _behind,
    caption1: _behind,
    caption2: _behind,
  ),
);

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Locale? locale,
  GlassLocalizations strings = const DefaultGlassLocalizations(),
}) async {
  iPhoneWithoutSafeArea.apply(tester);
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      locale: locale,
      supportedLocales: [locale ?? const Locale('en')],
      localizationsDelegates: [const _AnyLocale(), _Strings(strings)],
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, child) => DefaultTextStyle.merge(
        style: _behind,
        child: GlassTestScope(theme: _theme, child: child!),
      ),
      home: Center(child: child),
    ),
  );
  await tester.settleMotion();
}

class const _AnyLocale() extends LocalizationsDelegate<WidgetsLocalizations> {
  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<WidgetsLocalizations> load(Locale locale) =>
      DefaultWidgetsLocalizations.load(locale);

  @override
  bool shouldReload(_AnyLocale old) => false;
}

List<RenderParagraph> _drawn(WidgetTester tester, String text) => [
  for (final element in find.text(text, findRichText: true).evaluate())
    if (element.renderObject case final RenderParagraph paragraph) paragraph,
];

void _expectWhole(WidgetTester tester, String text) {
  final drawn = _drawn(tester, text);
  expect(drawn, isNotEmpty);
  for (final paragraph in drawn) {
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(paragraph.size.height, paragraph.textSize.height);
    expect(
      paragraph.textSize.height,
      greaterThan(2 * paragraph.text.style!.fontSize!),
      reason: 'the tall font draws it',
    );
  }
}

double _middle(WidgetTester tester, Finder finder) =>
    tester.getCenter(finder).dy;

double _baseline(WidgetTester tester, String text) {
  final paragraph = _drawn(tester, text).single;
  return paragraph.localToGlobal(Offset.zero).dy +
      paragraph.getDryBaseline(paragraph.constraints, TextBaseline.alphabetic)!;
}

void main() {
  setUpAll(loadTallScript);

  testWidgets("a menu's rows grow to a tall script's title and subtitle, and "
      'keep their height in Latin', (tester) async {
    double rowOf(String title) => tester
        .getSize(
          find.ancestor(
            of: find.text(title).first,
            matching: find.byType(GlassMenuRow),
          ),
        )
        .height;
    await _pump(
      tester,
      GlassMenuAnchor(
        menuChildren: [
          GlassMenuItem(
            title: tallWord,
            subtitle: tallWord,
            onPressed: () {},
          ),
          GlassMenuItem(title: 'Latin', subtitle: 'Latin', onPressed: () {}),
        ],
        builder: (context, controller, child) => GlassButton(
          onPressed: controller.open,
          child: const Text('Open'),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
    _expectWhole(tester, tallWord);
    expect(rowOf('Latin'), moreOrLessEquals(60));
    expect(rowOf(tallWord), greaterThan(17 * 2.5 + 13 * 2.5));
  });

  testWidgets("a badge is as wide and as tall as a script the app's default "
      'text style brings a font for', (tester) async {
    await _pump(tester, const GlassBadge.text(tallWord));
    _expectWhole(tester, tallWord);
  });

  testWidgets("a wheel's titles and a segment's label are not cut to a line "
      "of their control's height, and keep their middle on it", (tester) async {
    await _pump(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlassPicker(
            columns: [
              GlassPickerColumn(
                titles: const ['1', tallWord, '3'],
                value: 1,
                onChanged: (_) {},
              ),
            ],
          ),
          GlassSegmentedControl<int>(
            groupValue: 0,
            onChanged: (_) {},
            segments: const [
              GlassSegment(value: 0, label: Text(tallWord)),
              GlassSegment(value: 1, label: Text('2')),
            ],
          ),
        ],
      ),
    );
    for (final control in [
      find.byType(GlassPicker),
      find.byType(GlassSegmentedControl<int>),
    ]) {
      final label = find.descendant(of: control, matching: find.text(tallWord));
      expect(
        _middle(tester, label.first),
        moreOrLessEquals(_middle(tester, control), epsilon: 0.5),
      );
    }
    _expectWhole(tester, tallWord);
  });

  testWidgets("the date picker's wheels do not cut a tall month name", (
    tester,
  ) async {
    await _pump(
      tester,
      GlassMonthYearPicker(value: DateTime(2026, 5), onChanged: (_) {}),
      strings: const _Tall(),
    );
    _expectWhole(tester, tallWord);
  });

  testWidgets("a text view's lines are as far apart as a tall script needs", (
    tester,
  ) async {
    final controller = TextEditingController(text: tallWord);
    addTearDown(controller.dispose);
    Future<double> heightOf(String text) async {
      controller.text = text;
      await _pump(
        tester,
        SizedBox(width: 340, child: GlassTextView(controller: controller)),
      );
      return tester
          .renderObject<RenderBox>(find.byType(EditableText))
          .size
          .height;
    }

    final latin = await heightOf('A');
    expect(await heightOf('A\nB'), moreOrLessEquals(2 * latin, epsilon: 1));
    expect(
      await heightOf('$tallWord\n$tallWord'),
      moreOrLessEquals(2 * 2.5 * 17, epsilon: 2),
    );
  });

  testWidgets('a placeholder in a tall script stands on the line of the text '
      'typed in its place', (tester) async {
    for (final field in [
      (String placeholder) => GlassTextField(placeholder: placeholder),
      (String placeholder) => GlassSearchField(placeholder: placeholder),
    ]) {
      await _pump(tester, SizedBox(width: 340, child: field('Latin')));
      final latin = _baseline(tester, 'Latin');
      await _pump(tester, SizedBox(width: 340, child: field(tallWord)));
      expect(
        _baseline(tester, tallWord),
        moreOrLessEquals(latin, epsilon: 0.5),
      );
      final paragraph = _drawn(tester, tallWord).single;
      expect(paragraph.size.height, paragraph.textSize.height);
    }
  });

  testWidgets("a tab sidebar's row grows to a tall script's line", (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(
      tester,
      SizedBox(
        width: 280,
        height: 600,
        child: GlassTabSidebar(
          selectedIndex: 0,
          onDestinationSelected: (_) {},
          destinations: const [
            GlassTabDestination(icon: SizedBox(), label: Text(tallWord)),
            GlassTabDestination(icon: SizedBox(), label: Text('Home')),
          ],
        ),
      ),
    );
    _expectWhole(tester, tallWord);
  });

  testWidgets('a text measures as wide as it draws in the language around it', (
    tester,
  ) async {
    late double measured;
    await _pump(
      tester,
      Builder(
        builder: (context) {
          final scale = GlassTextScale.of(context);
          final style = DefaultTextStyle.of(context).style;
          measured = scale
              .measure(arabicWord, style, textDirection: TextDirection.rtl)
              .size
              .width;
          return Text(arabicWord, style: scale.resolve(style));
        },
      ),
      locale: const Locale('ur'),
    );
    expect(_drawn(tester, arabicWord).single.size.width, measured);
    expect(measured, moreOrLessEquals(4 * 0.9 * 17, epsilon: 1));
  });
}

final class const _Tall() extends DefaultGlassLocalizations {
  @override
  String monthName(int month) => month == 5 ? tallWord : 'Month';
}

class const _Strings(final GlassLocalizations strings)
    extends LocalizationsDelegate<GlassLocalizations> {
  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<GlassLocalizations> load(Locale locale) => SynchronousFuture(strings);

  @override
  bool shouldReload(_Strings old) => strings != old.strings;
}
