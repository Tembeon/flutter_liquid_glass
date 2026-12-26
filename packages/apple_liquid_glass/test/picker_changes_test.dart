import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Eastern Arabic digits, as an app gives them for ar.
final class const _Digits() extends DefaultGlassLocalizations {
  @override
  String formatDigits(int number, {int minimumDigits = 1}) => super
      .formatDigits(number, minimumDigits: minimumDigits)
      .replaceAllMapped(
        RegExp('[0-9]'),
        (digit) => String.fromCharCode(0x0660 + int.parse(digit[0]!)),
      );
}

class const _Delegate(final GlassLocalizations strings)
    extends LocalizationsDelegate<GlassLocalizations> {
  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<GlassLocalizations> load(Locale locale) => SynchronousFuture(strings);

  @override
  bool shouldReload(_Delegate old) => old.strings != strings;
}

/// Every picker with numbers in it, on one page, as the settings change.
class const _Pickers() extends StatefulWidget {
  @override
  State<_Pickers> createState() => _PickersState();
}

class _PickersState() extends State<_Pickers> {
  GlassLocalizations strings = const DefaultGlassLocalizations();
  bool twentyFour = false;
  double scale = 1;
  TextDirection direction = TextDirection.ltr;
  DateTime value = DateTime(2026, 10, 14, 21, 41);
  Duration count = const Duration(hours: 2, minutes: 5);

  final turns = ValueNotifier(0);

  @override
  void dispose() {
    turns.dispose();
    super.dispose();
  }

  void change(VoidCallback change) {
    setState(change);
    turns.value++;
  }

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQueryData.fromView(View.of(context)).copyWith(
      alwaysUse24HourFormat: twentyFour,
      textScaler: TextScaler.linear(scale),
    ),
    child: Localizations(
      locale: const Locale('en'),
      delegates: [
        _Delegate(strings),
        DefaultWidgetsLocalizations.delegate,
      ],
      child: Directionality(
        textDirection: direction,
        child: Navigator(
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (context, _, _) => _page(),
          ),
        ),
      ),
    ),
  );

  // Built again by what the pickers read and by [turns].
  Widget _page() => ListenableBuilder(
    listenable: turns,
    builder: (context, _) => SingleChildScrollView(
      child: Column(
        children: [
          GlassDatePicker(
            value: value,
            today: DateTime(2026, 10, 3),
            onChanged: (next) => change(() => value = next),
          ),
          GlassTimePicker(
            value: value,
            onChanged: (next) => change(() => value = next),
          ),
          GlassMonthYearPicker(
            value: value,
            onChanged: (next) => change(() => value = next),
          ),
          GlassCountDownPicker(
            value: count,
            onChanged: (next) => change(() => count = next),
          ),
          GlassCompactDatePicker(
            mode: GlassDatePickerMode.dateAndTime,
            value: value,
            onChanged: (next) => change(() => value = next),
          ),
        ],
      ),
    ),
  );
}

void main() {
  Future<_PickersState> show(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(402, 1700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const GlassTestScope(child: _Pickers()));
    await tester.settleMotion();
    return tester.state(find.byType(_Pickers));
  }

  Iterable<String> texts(WidgetTester tester) => tester
      .renderObjectList<RenderParagraph>(find.byType(RichText))
      .map((text) => text.text.toPlainText());

  testWidgets("numbers show in the locale's digits on a calendar, its wheels, "
      "and every picker's, none in others, as the locale changes too", (
    tester,
  ) async {
    final pickers = await show(tester);
    final latin = RegExp('[0-9]');
    final eastern = RegExp('[\u0660-\u0669]');
    expect(texts(tester).where(latin.hasMatch), isNotEmpty);
    expect(texts(tester).where(eastern.hasMatch), isEmpty);
    for (final twentyFour in [false, true]) {
      pickers.change(() {
        pickers
          ..strings = const _Digits()
          ..twentyFour = twentyFour;
      });
      await tester.pump();
      expect(texts(tester).where(latin.hasMatch), isEmpty);
      expect(
        texts(tester),
        containsAll(['٣١', '٢٠٢٦', '٤١', '٥']),
      );
      await tester.settleMotion();
      // The calendar's own month and year wheels.
      await tester.tap(find.bySemanticsLabel('Show year picker'));
      await tester.settleMotion();
      expect(texts(tester).where(latin.hasMatch), isEmpty);
      await tester.tap(find.bySemanticsLabel('Hide year picker'));
      await tester.settleMotion();
      pickers.change(() => pickers.strings = const DefaultGlassLocalizations());
      await tester.pump();
      expect(texts(tester).where(eastern.hasMatch), isEmpty);
    }
  });

  testWidgets('an open compact picker shows no mix as the digits, the 24-hour '
      'switch and the text size change under it', (tester) async {
    final pickers = await show(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(GlassCompactDatePicker),
        matching: find.textContaining('PM'),
      ),
    );
    await tester.settleMotion();
    expect(find.byType(GlassTimePicker), findsNWidgets(2));
    for (final change in <VoidCallback>[
      () => pickers.strings = const _Digits(),
      () => pickers.twentyFour = true,
      () => pickers.scale = 2,
    ]) {
      pickers.change(change);
      await tester.pump();
      await tester.pumpMotionFrames(2);
      expect(tester.takeException(), isNull);
      expect(find.byType(GlassTimePicker), findsNWidgets(2));
      expect(texts(tester).where(RegExp('[0-9]').hasMatch), isEmpty);
      expect(
        texts(tester).where((text) => text.contains('PM')),
        pickers.twentyFour ? isEmpty : isNotEmpty,
      );
      await tester.settleMotion();
    }
  });

  testWidgets('the 24-hour switch, the text size and the direction turned in '
      'the middle of a turn leave every wheel on a row and one value', (
    tester,
  ) async {
    final pickers = await show(tester);
    final hours = find.descendant(
      of: find.byType(GlassTimePicker),
      matching: find.byType(ListWheelScrollView),
    );
    var change = 0;
    for (final turn in <VoidCallback>[
      () => pickers.twentyFour = true,
      () => pickers.scale = 3,
      () => pickers.direction = TextDirection.rtl,
      () => pickers.twentyFour = false,
      () => pickers.strings = const _Digits(),
      () => pickers.scale = 1,
      () => pickers.direction = TextDirection.ltr,
    ]) {
      change++;
      for (final wheel in [hours.first, hours.at(1)]) {
        await tester.fling(wheel, const Offset(0, -40), 300);
        await tester.pumpMotionFrames(6);
        if (wheel == hours.at(1)) pickers.change(turn);
      }
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'change $change');
      await tester.settleMotion();
      final value = pickers.value;
      final shown = [
        for (final wheel in hours.evaluate())
          ((wheel.widget as ListWheelScrollView).controller!
                  as FixedExtentScrollController)
              .selectedItem,
      ];
      final count = pickers.twentyFour ? 24 : 12;
      expect(shown.first % count, value.hour % count, reason: '$change $value');
      expect(shown[1] % 60, value.minute, reason: 'change $change');
      if (!pickers.twentyFour) expect(shown.last, value.hour ~/ 12);
      for (final wheel in hours.evaluate()) {
        final position =
            (wheel.widget as ListWheelScrollView).controller!.position;
        final row = position.pixels / 32;
        // As near as Flutter's own scroll comes to rest: a point.
        expect(row, closeTo(row.roundToDouble(), 1 / 32));
      }
    }
  });
}
