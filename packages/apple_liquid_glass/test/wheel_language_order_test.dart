// The wheels of a time and of a month stand in the order the app's language
// says them, and go by it for a screen reader, for Tab and for the picker's
// focus. Measured on the iOS 27.3 simulator: Korean says the half of the day
// first, Japanese, Korean and Hungarian the year.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/pickers.dart';
import 'support/roboto.dart';

final class const _Korean() extends DefaultGlassLocalizations {
  @override
  bool get dayPeriodComesFirst => true;

  @override
  bool get yearComesFirst => true;

  @override
  String get anteMeridiemAbbreviation => '오전';

  @override
  String get postMeridiemAbbreviation => '오후';

  @override
  String monthName(int month) => '$month월';

  @override
  String yearName(int year) => '$year년';
}

/// Years with [yearMark] after them before months with [monthMark], or before
/// the twelve [months].
final class const _YearFirst(
  final String yearMark, {
  final String monthMark = '',
  final List<String> months = const [],
}) extends DefaultGlassLocalizations {
  @override
  bool get yearComesFirst => true;

  @override
  String monthName(int month) =>
      months.isEmpty ? '$month$monthMark' : months[month - 1];

  @override
  String yearName(int year) => '$year$yearMark';
}

const _hungarianMonths = [
  ...['január', 'február', 'március', 'április', 'május', 'június', 'július'],
  ...['augusztus', 'szeptember', 'október', 'november', 'december'],
];

class const _Strings(final GlassLocalizations strings)
    extends LocalizationsDelegate<GlassLocalizations> {
  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<GlassLocalizations> load(Locale locale) => SynchronousFuture(strings);

  @override
  bool shouldReload(_Strings old) => strings != old.strings;
}

Widget _app(
  Widget child, {
  GlassLocalizations strings = const _Korean(),
  TextDirection direction = TextDirection.ltr,
}) => WidgetsApp(
  color: const Color(0xFF000000),
  localizationsDelegates: [
    _Strings(strings),
    DefaultWidgetsLocalizations.delegate,
  ],
  builder: (context, _) => GlassTestScope(
    theme: const GlassThemeData(fontFamily: 'Roboto'),
    child: Directionality(
      textDirection: direction,
      child: Center(child: child),
    ),
  ),
);

Widget _time({FocusNode? focusNode, ValueChanged<DateTime>? onChanged}) =>
    GlassTimePicker(
      value: DateTime(2026, 10, 3, 10, 41),
      use24HourFormat: false,
      focusNode: focusNode,
      onChanged: onChanged ?? (_) {},
    );

Widget _month({FocusNode? focusNode, ValueChanged<DateTime>? onChanged}) =>
    GlassMonthYearPicker(
      value: DateTime(2026, 9),
      focusNode: focusNode,
      onChanged: onChanged ?? (_) {},
    );

String? _focused() => FocusManager.instance.primaryFocus?.context
    ?.findAncestorWidgetOfExactType<RawGlassWheel>()
    ?.semanticLabel;

List<String> _read(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.getSemanticsData().label case final label when label.isNotEmpty)
      label,
];

void main() {
  setUpAll(() => loadRoboto('Roboto', ['Regular', 'Medium', 'Bold']));

  Rect band(WidgetTester tester, Type picker, String text) => tester
      .getRect(find.text(text).last)
      .shift(-tester.getTopLeft(find.byType(picker)));

  testWidgets('the half of the day stands before the hours, as far from them '
      'and they from the minutes as in Korean', (tester) async {
    await tester.pumpWidget(_app(_time()));
    await settlePicker(tester);
    final period = band(tester, GlassTimePicker, '오전').center.dx;
    final hour = band(tester, GlassTimePicker, '10').center.dx;
    final minute = band(tester, GlassTimePicker, '41').center.dx;
    expect(hour - period, closeTo(54, 1));
    expect(minute - hour, closeTo(72, 1));
  });

  testWidgets('right to left the half of the day that comes first stands on '
      'the right', (tester) async {
    await tester.pumpWidget(_app(_time(), direction: TextDirection.rtl));
    await settlePicker(tester);
    expect(
      band(tester, GlassTimePicker, '오전').left,
      greaterThan(band(tester, GlassTimePicker, '41').right),
    );
  });

  testWidgets('a time of 24 hours stands as in every language', (tester) async {
    final at = <double>[];
    for (final strings in const [DefaultGlassLocalizations(), _Korean()]) {
      await tester.pumpWidget(
        _app(
          GlassTimePicker(
            value: DateTime(2026, 10, 3, 10, 41),
            use24HourFormat: true,
            onChanged: (_) {},
          ),
          strings: strings,
        ),
      );
      await settlePicker(tester);
      at.add(band(tester, GlassTimePicker, '10').center.dx);
    }
    expect(at.first, at.last);
  });

  // Measured on the iOS 27.3 simulator in the band of the wheels, 288 points
  // wide. Roboto's digits are narrower than San Francisco's, and so is its box
  // for a letter it does not have.
  for (final (language, strings, year, month) in const [
    ('Japanese', _YearFirst('年', monthMark: '月'), 108.2, 163.0),
    ('Korean', _YearFirst('년', monthMark: '월'), 109.1, 162.0),
    ('Hungarian', _YearFirst('.', months: _hungarianMonths), 71.6, 116.0),
  ]) {
    testWidgets('a year before its month stands with it in the middle, as far '
        'in as their words leave it, in $language', (tester) async {
      for (final direction in TextDirection.values) {
        await tester.pumpWidget(
          _app(
            GlassMonthYearPicker(
              value: DateTime(2026, 12),
              onChanged: (_) {},
            ),
            strings: strings,
            direction: direction,
          ),
        );
        await settlePicker(tester);
        final yearAt = band(
          tester,
          GlassMonthYearPicker,
          strings.yearName(2026),
        );
        final monthAt = band(
          tester,
          GlassMonthYearPicker,
          strings.monthName(12),
        );
        final (center, start) = direction == TextDirection.ltr
            ? (yearAt.center.dx, monthAt.left)
            : (288 - yearAt.center.dx, 288 - monthAt.right);
        expect(center, closeTo(year, 5), reason: direction.name);
        expect(start, closeTo(month, 5), reason: direction.name);
      }
    });
  }

  for (final direction in TextDirection.values) {
    testWidgets('the year stands before the month, both whole and apart, '
        '${direction.name}', (tester) async {
      await tester.pumpWidget(_app(_month(), direction: direction));
      await settlePicker(tester);
      final year = band(tester, GlassMonthYearPicker, '2026년');
      final month = band(tester, GlassMonthYearPicker, '9월');
      if (direction == TextDirection.ltr) {
        expect(year.right, lessThan(month.left));
      } else {
        expect(month.right, lessThan(year.left));
      }
    });
  }

  testWidgets('a drag on the year turns the year, and one on the month the '
      'month', (tester) async {
    final picked = <DateTime>[];
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => GlassMonthYearPicker(
            value: picked.lastOrNull ?? DateTime(2026, 9),
            onChanged: (month) => setState(() => picked.add(month)),
          ),
        ),
      ),
    );
    await settlePicker(tester);
    for (final (text, expected) in [
      ('2026년', DateTime(2028, 9)),
      ('9월', DateTime(2028, 11)),
    ]) {
      final at = tester.getRect(find.text(text).last);
      await tester.timedDragFrom(
        Offset(at.right - 1, at.center.dy),
        const Offset(0, -64),
        const Duration(milliseconds: 375),
      );
      await settlePicker(tester);
      expect(picked.last, expected, reason: text);
    }
  });

  for (final direction in TextDirection.values) {
    for (final (of, picker, labels) in [
      ('a time', _time, ['AM/PM', 'Hour', 'Minute']),
      ('a month', _month, ['Year', 'Month']),
    ]) {
      testWidgets('a screen reader, Tab and the focus of $of go by the order '
          'of the language, ${direction.name}', (tester) async {
        final semantics = tester.ensureSemantics();
        final node = FocusNode();
        addTearDown(node.dispose);
        await tester.pumpWidget(
          _app(picker(focusNode: node), direction: direction),
        );
        await settlePicker(tester);
        expect(_read(tester), labels);
        node.requestFocus();
        await tester.pump();
        final stops = [_focused()];
        for (final _ in labels.skip(1)) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          stops.add(_focused());
        }
        expect(stops, labels);
        semantics.dispose();
      });
    }
  }

  testWidgets('a screen reader reads the pickers of a page one after another', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [_time(), _time()],
        ),
        strings: const DefaultGlassLocalizations(),
      ),
    );
    await settlePicker(tester);
    expect(
      _read(tester),
      [
        ...['Hour', 'Minute', 'AM/PM'],
        ...['Hour', 'Minute', 'AM/PM'],
      ],
    );
    semantics.dispose();
  });

  testWidgets("the wheels under a calendar's title stand in the order of the "
      'language', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        SizedBox(
          width: 320,
          child: GlassDatePicker(
            value: DateTime(2026, 9, 3),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await settlePicker(tester);
    await tester.tap(find.text('9월 2026년'));
    await settlePicker(tester);
    expect(_read(tester), ['Hide year picker', 'Year', 'Month']);
    expect(
      tester.getRect(find.text('2026년').last).right,
      lessThan(tester.getRect(find.text('9월').last).left),
    );
    semantics.dispose();
  });

  testWidgets('wheels that show already change places with the language, and '
      'the focus stays on its wheel', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _app(_time(focusNode: node), strings: const DefaultGlassLocalizations()),
    );
    await settlePicker(tester);
    node.requestFocus();
    await tester.pump();
    for (var i = 0; i < 2; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(_focused(), 'AM/PM');
    await tester.pumpWidget(_app(_time(focusNode: node)));
    await settlePicker(tester);
    expect(_focused(), 'AM/PM');
    expect(node.hasFocus, isTrue);
    expect(
      band(tester, GlassTimePicker, '오전').right,
      lessThan(band(tester, GlassTimePicker, '10').left),
    );
  });
}
