import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final class const _German() extends DefaultGlassLocalizations {
  @override
  String get alertLabel => 'Hinweis';

  @override
  String get searchLabel => 'Suche';

  @override
  String get loadingLabel => 'Laden';

  @override
  String get datePickerDismissLabel => 'Kalender schliessen';

  @override
  String monthYear(DateTime month) => 'Monat ${month.month} ${month.year}';
}

class const _GermanDelegate()
    extends LocalizationsDelegate<GlassLocalizations> {
  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<GlassLocalizations> load(Locale locale) =>
      SynchronousFuture<GlassLocalizations>(const _German());

  @override
  bool shouldReload(_GermanDelegate old) => false;
}

Widget _app(Widget child, {bool german = true}) => MediaQuery(
  data: const MediaQueryData(
    size: Size(402, 874),
    devicePixelRatio: 3,
    padding: EdgeInsets.only(top: 62, bottom: 34),
  ),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: Localizations(
      locale: Locale(german ? 'de' : 'en'),
      delegates: [
        if (german) const _GermanDelegate(),
        DefaultWidgetsLocalizations.delegate,
      ],
      child: GlassTestScope(child: child),
    ),
  ),
);

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(402 * 3, 874 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('an open alert without words of its own is named in the language '
      'the app changes to', (tester) async {
    await _phone(tester);
    late BuildContext page;
    final navigator = Navigator(
      onGenerateRoute: (_) => PageRouteBuilder<void>(
        pageBuilder: (context, _, _) {
          page = context;
          return const SizedBox();
        },
      ),
    );
    await tester.pumpWidget(_app(navigator, german: false));
    unawaited(
      showGlassAlert<Object>(
        context: page,
        title: const SizedBox.square(dimension: 24),
        actions: const [GlassAlertCancel(child: Text('OK'))],
      ),
    );
    await tester.pumpMotionFrames(60);
    expect(find.bySemanticsLabel('Alert'), findsOneWidget);
    await tester.pumpWidget(_app(navigator));
    await tester.pump();
    expect(find.bySemanticsLabel('Hinweis'), findsOneWidget);
    expect(find.bySemanticsLabel('Alert'), findsNothing);
  });

  testWidgets('a compact date picker in a part of another language and '
      'direction opens a calendar in both, and takes the next ones', (
    tester,
  ) async {
    await _phone(tester);
    final part = ValueNotifier((german: true, direction: TextDirection.rtl));
    addTearDown(part.dispose);
    final navigator = Navigator(
      onGenerateRoute: (_) => PageRouteBuilder<void>(
        pageBuilder: (context, _, _) => ValueListenableBuilder(
          valueListenable: part,
          builder: (_, part, child) => Localizations(
            locale: Locale(part.german ? 'de' : 'en'),
            delegates: [
              if (part.german)
                const _GermanDelegate()
              else
                DefaultGlassLocalizations.delegate,
              DefaultWidgetsLocalizations.delegate,
            ],
            child: Directionality(
              textDirection: part.direction,
              child: child!,
            ),
          ),
          child: Center(
            child: GlassCompactDatePicker(
              value: DateTime(2026, 7, 8),
              today: DateTime(2026, 7, 8),
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(_app(navigator, german: false));
    await tester.tap(find.byType(GlassCompactDatePicker));
    await tester.pumpMotionFrames(60);
    final days = find.byType(GlassDatePicker);
    final kept = tester.element(days);

    void expectCalendar(String month, Locale locale, TextDirection direction) {
      expect(find.text(month), findsOneWidget);
      expect(tester.element(days), same(kept));
      expect(Localizations.localeOf(kept), locale);
      expect(Directionality.of(kept), direction);
      final first = tester.getCenter(find.text('1').first).dx;
      final second = tester.getCenter(find.text('2').first).dx;
      expect(second, direction == .rtl ? lessThan(first) : greaterThan(first));
    }

    expectCalendar('Monat 7 2026', const Locale('de'), TextDirection.rtl);
    expect(find.bySemanticsLabel('Kalender schliessen'), findsOneWidget);
    part.value = (german: false, direction: TextDirection.ltr);
    await tester.pumpMotionFrames(2);
    expectCalendar('July 2026', const Locale('en'), TextDirection.ltr);
  });

  testWidgets('the search circle of the tab bar reads the localized label', (
    tester,
  ) async {
    await _phone(tester);
    final search = GlassSearchController();
    addTearDown(search.dispose);
    await tester.pumpWidget(
      _app(
        GlassTabScaffold(
          search: GlassTabBarSearch(controller: search),
          tabs: [
            for (final name in ['Home', 'Library'])
              GlassTab(
                id: name,
                icon: const SizedBox.square(dimension: 24),
                label: Text(name),
                builder: (context) => const SizedBox(),
              ),
          ],
          searchBuilder: (context) => const SizedBox(),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Suche'), findsOneWidget);
    expect(find.bySemanticsLabel('Search'), findsNothing);
  });

  testWidgets('a deferred menu group loads under the localized title', (
    tester,
  ) async {
    await _phone(tester);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        localizationsDelegates: const [
          _GermanDelegate(),
          DefaultWidgetsLocalizations.delegate,
        ],
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, child) => GlassTestScope(child: child!),
        home: Align(
          alignment: const Alignment(0, -0.6),
          child: GlassMenuAnchor(
            menuChildren: [
              GlassMenuDeferred(() => Completer<List<GlassMenuEntry>>().future),
            ],
            builder: (context, controller, child) => GlassButton(
              onPressed: controller.open,
              child: const Text('More'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('More'));
    await tester.pumpMotionFrames(30);
    expect(find.text('Laden'), findsOneWidget);
    expect(find.text('Loading...'), findsNothing);
  });
}
