import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/roboto.dart';
import 'support/windows.dart';

final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);

Widget _app(
  Widget home, {
  GlobalKey<NavigatorState>? navigator,
  GlassThemeData theme = const GlassThemeData(),
}) => WidgetsApp(
  navigatorKey: navigator,
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => GlassTestScope(
    theme: theme,
    child: child!,
  ),
  home: home,
);

void _phone(WidgetTester tester, {double textScale = 3}) {
  iPhoneWithoutSafeArea.apply(tester);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Set<String> _expectOpticalSizesDrawn(WidgetTester tester) {
  final checked = <String>{};
  void spans(InlineSpan root, TextScaler scaler) {
    void visit(InlineSpan span, TextStyle inherited) {
      if (span is! TextSpan) return;
      final style = inherited.merge(span.style);
      final text = span.text;
      final opsz = style.fontVariations?.where((v) => v.axis == 'opsz');
      if (text != null && text.trim().isNotEmpty && opsz != null) {
        final drawn = scaler.scale(style.fontSize ?? kDefaultFontSize);
        expect(
          opsz.single.value,
          closeTo(drawn, 0.01),
          reason: '"$text" draws at $drawn',
        );
        checked.add(text);
      }
      for (final child in span.children ?? const <InlineSpan>[]) {
        visit(child, style);
      }
    }

    visit(root, const TextStyle());
  }

  void walk(RenderObject object) {
    if (object is RenderParagraph) spans(object.text, object.textScaler);
    if (object is RenderEditable) {
      final text = object.text;
      if (text != null) spans(text, object.textScaler);
    }
    object.visitChildren(walk);
  }

  tester.binding.renderViews.forEach(walk);
  return checked;
}

Widget _footnotes({GlassListStyle? listStyle}) => Column(
  mainAxisAlignment: MainAxisAlignment.center,
  children: [
    GlassListSection(
      style: listStyle,
      footer: const Text('Footer'),
      children: const [GlassListRow(title: Text('Row'))],
    ),
    SizedBox(
      width: 360,
      child: GlassSegmentedControl<String>(
        segments: const [
          GlassSegment(value: 'a', label: Text('One')),
          GlassSegment(value: 'b', label: Text('Two')),
        ],
        groupValue: 'a',
        onChanged: (_) {},
      ),
    ),
    GlassMenuAnchor(
      menuChildren: [
        GlassMenuItem(
          title: 'Share',
          subtitle: 'With a note',
          onPressed: () {},
        ),
      ],
      builder: (context, controller, child) =>
          GlassButton(onPressed: controller.open, child: child!),
      child: const Text('Menu'),
    ),
  ],
);

const _notes = GlassThemeData(
  textTheme: GlassTextTheme(
    footnote: TextStyle(fontFamily: 'Notes', fontSize: 15),
  ),
);

TextStyle _styleOf(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(find.text(text).first).text.style!;

double _drawnSize(WidgetTester tester, String text) => tester
    .renderObject<RenderParagraph>(find.text(text).first)
    .textScaler
    .scale(_styleOf(tester, text).fontSize!);

void main() {
  for (final (setting, textScale, footnote) in [
    ('AX5', 53 / 17, 44),
    ('XS', 14 / 17, 12),
  ]) {
    testWidgets("a list footer and a menu row's subtitle draw at the footnote "
        "role's $footnote points at $setting, and a segmented label at its "
        'fixed 13', (tester) async {
      _phone(tester, textScale: textScale);
      await tester.pumpWidget(_app(_footnotes()));
      await tester.tap(find.text('Menu'));
      await tester.settleMotion();
      expect(_drawnSize(tester, 'Footer'), closeTo(footnote, 0.01));
      expect(_drawnSize(tester, 'With a note'), closeTo(footnote, 0.01));
      expect(_drawnSize(tester, 'One'), 13);
    });
  }

  testWidgets("an app's footnote style reaches a list footer and a menu "
      "row's subtitle on the role's curve, and leaves a segmented label in "
      "UIKit's own font", (tester) async {
    _phone(tester, textScale: 53 / 17);
    await tester.pumpWidget(_app(_footnotes(), theme: _notes));
    await tester.tap(find.text('Menu'));
    await tester.settleMotion();
    for (final text in ['Footer', 'With a note']) {
      expect(_styleOf(tester, text).fontFamily, 'Notes', reason: text);
    }
    expect(_styleOf(tester, 'One').fontFamily, isNot('Notes'));
    expect(_drawnSize(tester, 'Footer'), closeTo(15 * 44 / 13, 0.01));
    expect(_drawnSize(tester, 'With a note'), closeTo(15 * 44 / 13, 0.01));
    expect(_drawnSize(tester, 'One'), 13);
  });

  testWidgets("a small button's text grows as a subheadline and a medium "
      "one's as body text, 36 and 40 points at AX3", (tester) async {
    _phone(tester, textScale: 40 / 17);
    await tester.pumpWidget(
      _app(
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final (size, label) in [
              (GlassControlSize.small, 'Small'),
              (GlassControlSize.medium, 'Medium'),
            ])
              GlassButton.gray(
                onPressed: () {},
                style: GlassButton.styleFrom(controlSize: size),
                child: Text(label),
              ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    expect(_drawnSize(tester, 'Small'), closeTo(36, 0.01));
    expect(_drawnSize(tester, 'Medium'), closeTo(40, 0.01));
  });

  testWidgets("a list's footer style wins over the app's footnote style, "
      'whose font still reaches the footer', (tester) async {
    _phone(tester, textScale: 53 / 17);
    await tester.pumpWidget(
      _app(
        _footnotes(
          listStyle: const GlassListStyle(
            footerTextStyle: TextStyle(fontSize: 16),
          ),
        ),
        theme: _notes,
      ),
    );
    await tester.settleMotion();
    final footer = _styleOf(tester, 'Footer');
    expect(footer.fontSize, 16);
    expect(footer.fontFamily, 'Notes');
    expect(_drawnSize(tester, 'Footer'), closeTo(16 * 44 / 13, 0.01));
  });

  testWidgets('an alert resolves and measures its text at its cap, so two '
      'labels that fit side by side at the cap share a row', (tester) async {
    _phone(tester, textScale: 3.5);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(const SizedBox.expand(), navigator: navigator),
    );
    unawaited(
      showGlassAlert(
        context: navigator.currentContext!,
        title: const Text('Title'),
        message: const Text('Message'),
        actions: [
          GlassAlertCommand(onPressed: () {}, child: const Text('Ok')),
          GlassAlertCommand(onPressed: () {}, child: const Text('No')),
        ],
      ),
    );
    await tester.settleMotion();
    expect(
      tester.getCenter(find.text('Ok')).dy,
      tester.getCenter(find.text('No')).dy,
    );
    expect(
      _expectOpticalSizesDrawn(tester),
      containsAll(['Title', 'Message', 'Ok', 'No']),
    );
  }, variant: _ios);

  testWidgets('a date picker at an accessibility size resolves its title, '
      'its one-letter weekdays and its days at its cap', (tester) async {
    _phone(tester);
    await tester.pumpWidget(
      _app(
        Center(
          child: GlassDatePicker(
            value: DateTime(2026, 11, 17),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.settleMotion();
    expect(
      _expectOpticalSizesDrawn(tester),
      containsAll(['November 2026', 'S', '17']),
    );
  }, variant: _ios);

  testWidgets('a time picker resolves its rows unscaled', (tester) async {
    _phone(tester);
    await tester.pumpWidget(
      _app(
        Center(
          child: GlassTimePicker(
            value: DateTime(2026, 11, 17, 9, 41),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.settleMotion();
    expect(_expectOpticalSizesDrawn(tester), containsAll(['41']));
  }, variant: _ios);

  testWidgets('a compact date picker resolves its label and its overlay at '
      'their caps', (tester) async {
    _phone(tester);
    await tester.pumpWidget(
      _app(
        Center(
          child: GlassCompactDatePicker(
            value: DateTime(2026, 11, 17),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final label = _expectOpticalSizesDrawn(tester);
    expect(label, isNotEmpty);
    await tester.tap(find.byType(GlassCompactDatePicker));
    await tester.settleMotion();
    expect(_expectOpticalSizesDrawn(tester), containsAll(['17']));
  }, variant: _ios);

  testWidgets('a search field resolves its placeholder and its text at its '
      'cap', (tester) async {
    _phone(tester);
    await tester.pumpWidget(
      _app(
        const Center(child: SizedBox(width: 360, child: GlassSearchField())),
      ),
    );
    await tester.settleMotion();
    expect(_expectOpticalSizesDrawn(tester), contains('Search'));
    await tester.enterText(find.byType(EditableText), 'glass');
    await tester.settleMotion();
    expect(_expectOpticalSizesDrawn(tester), contains('glass'));
  }, variant: _ios);

  testWidgets('a segmented control, a tab bar with a badge and a navigation '
      'bar resolve their labels at their caps', (tester) async {
    _phone(tester);
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          navigationBar: const GlassNavigationBar(
            title: Text('Inline'),
            largeTitle: Text('Large'),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 360,
                child: GlassSegmentedControl<String>(
                  segments: const [
                    GlassSegment(value: 'a', label: Text('One')),
                    GlassSegment(value: 'b', label: Text('Two')),
                  ],
                  groupValue: 'a',
                  onChanged: (_) {},
                ),
              ),
              GlassTabBar(
                destinations: const [
                  GlassTabDestination(
                    icon: SizedBox.square(dimension: 24),
                    label: Text('Home'),
                    badge: GlassBadge.count(3),
                  ),
                  GlassTabDestination(
                    icon: SizedBox.square(dimension: 24),
                    label: Text('More'),
                  ),
                ],
                selectedIndex: 0,
                onDestinationSelected: (_) {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.settleMotion();
    expect(
      _expectOpticalSizesDrawn(tester),
      containsAll(['Inline', 'Large', 'One', 'Two', 'Home', 'More', '3']),
    );
  }, variant: _ios);

  testWidgets('an open menu measures and draws its rows at one scale, in rows '
      'that hold them', (tester) async {
    _phone(tester);
    await tester.pumpWidget(
      _app(
        Center(
          child: GlassMenuAnchor(
            menuChildren: [
              GlassMenuItem(title: 'Copy', onPressed: () {}),
              GlassMenuItem(
                title: 'Share',
                subtitle: 'With a note',
                icon: const SizedBox.square(dimension: 20),
                onPressed: () {},
              ),
              GlassMenuSection(
                title: 'More',
                children: [GlassMenuItem(title: 'Move', onPressed: () {})],
              ),
            ],
            builder: (context, controller, child) =>
                GlassButton(onPressed: controller.open, child: child!),
            child: const Text('Menu'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Menu'));
    await tester.settleMotion();
    expect(
      _expectOpticalSizesDrawn(tester),
      containsAll(['Menu', 'Copy', 'Share', 'With a note', 'More', 'Move']),
    );

    final screen = Offset.zero & tester.view.physicalSize / 3;
    Rect? above;
    for (final title in ['Copy', 'Share', 'With a note', 'More', 'Move']) {
      final text = tester.getRect(find.text(title));
      // The nearest one spans its row from the top to the bottom.
      final row = tester.getRect(
        find
            .ancestor(of: find.text(title), matching: find.byType(Positioned))
            .first,
      );
      expect(
        row.top <= text.top && text.bottom <= row.bottom,
        isTrue,
        reason: '"$title" at $text lies in its row at $row',
      );
      expect(
        screen.left <= row.left && row.right <= screen.right,
        isTrue,
        reason: 'the row of "$title" at $row lies on the screen',
      );
      if (above != null && title != 'With a note') {
        expect(text.top, greaterThanOrEqualTo(above.bottom));
      }
      above = text;
    }
  }, variant: _ios);

  testWidgets("a tab bar's accessory holds its text at every text size", (
    tester,
  ) async {
    for (final scale in [1.0, 21 / 17, 53 / 17]) {
      _phone(tester, textScale: scale);
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.bottomCenter,
            child: GlassTabBar(
              destinations: const [
                GlassTabDestination(
                  id: 'a',
                  icon: SizedBox.square(dimension: 20),
                  label: Text('One'),
                ),
                GlassTabDestination(
                  id: 'b',
                  icon: SizedBox.square(dimension: 20),
                  label: Text('Two'),
                ),
              ],
              selectedIndex: 0,
              onDestinationSelected: (_) {},
              bottomAccessory: const Center(child: Text('Now playing')),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final text = tester.renderObject<RenderParagraph>(
        find.text('Now playing'),
      );
      // The accessory's glass is 48 tall and clips what is in it.
      expect(
        text.getMaxIntrinsicHeight(double.infinity),
        lessThanOrEqualTo(48),
        reason: 'at $scale',
      );
      expect(text.textScaler.scale(17), 17 * math.min(scale, 21 / 17));
    }
  });

  testWidgets('text is measured as it draws, under Bold Text too', (
    tester,
  ) async {
    await tester.runAsync(() => loadRoboto('Weighed', ['Regular', 'Bold']));
    const text = 'Add to Reading List';
    const style = TextStyle(fontFamily: 'Weighed', fontSize: 17);
    final widths = <double>{};
    for (final (bold, followsBoldText) in [
      (false, true),
      (true, true),
      (true, false),
    ]) {
      late Size measured;
      await tester.pumpWidget(
        GlassTestScope(
          traits: GlassTraitsOverrideData(boldText: bold),
          child: Builder(
            builder: (context) {
              final scale = GlassTextScale.fixed(
                context,
                followsBoldText: followsBoldText,
              );
              measured = scale
                  .measure(text, style, textDirection: TextDirection.ltr)
                  .size;
              return Directionality(
                textDirection: TextDirection.ltr,
                child: Center(
                  child: scale.apply(Text(text, style: scale.resolve(style))),
                ),
              );
            },
          ),
        ),
      );
      final drawn = tester.getSize(find.text(text));
      expect(measured, drawn, reason: 'bold $bold, follows $followsBoldText');
      widths.add(drawn.width);
    }
    expect(widths, hasLength(2));
  }, variant: TargetPlatformVariant.all());

  testWidgets("text is measured as it draws under the reader's own spacing, "
      'the styles inside it too', (tester) async {
    const style = TextStyle(fontSize: 17, height: 1.3);
    const span = TextSpan(
      text: 'Add to ',
      children: [
        TextSpan(
          text: 'Reading List',
          style: TextStyle(height: 2, letterSpacing: 1),
        ),
      ],
    );
    final sizes = <Size>{};
    for (final reader in const [
      MediaQueryData(),
      MediaQueryData(lineHeightScaleFactorOverride: 3),
      MediaQueryData(letterSpacingOverride: 4),
      MediaQueryData(wordSpacingOverride: 9),
    ]) {
      late GlassTextMeasure measured;
      double? line;
      await tester.pumpWidget(
        MediaQuery(
          data: reader,
          child: GlassTestScope(
            child: Builder(
              builder: (context) {
                final scale = GlassTextScale.fixed(context);
                measured = scale.measureSpan(
                  span,
                  style,
                  textDirection: TextDirection.ltr,
                );
                line = scale.readerLineHeight(style);
                return Directionality(
                  textDirection: TextDirection.ltr,
                  child: Center(
                    child: scale.apply(
                      Text.rich(span, style: scale.resolve(style)),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      final drawn = tester.getSize(find.byType(RichText));
      expect(measured.size, drawn, reason: '$reader');
      expect(
        line,
        reader.lineHeightScaleFactorOverride == null ? isNull : drawn.height,
      );
      sizes.add(drawn);
    }
    expect(sizes, hasLength(4));
  });

  testWidgets('the rows of a menu, a text field and a sidebar hold their '
      "lines at the reader's own line height", (tester) async {
    final menu = GlassMenuController();
    for (final height in [null, 3.0]) {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData.fromView(
            tester.view,
          ).withLineHeight(height),
          child: GlassTestScope(
            child: WidgetsApp(
              color: const Color(0xFFFFFFFF),
              builder: (context, child) => Overlay.wrap(
                child: Column(
                  children: [
                    GlassMenuAnchor(
                      controller: menu,
                      menuChildren: [
                        GlassMenuItem(
                          title: 'A title long enough to take two lines of it',
                          subtitle: 'With a note',
                          onPressed: () {},
                        ),
                        GlassMenuItem(title: 'Next', onPressed: () {}),
                      ],
                      builder: (context, _, _) => const Text('More'),
                    ),
                    const GlassTextField(
                      style: GlassTextFieldStyle(
                        borderStyle: GlassTextFieldBorderStyle.roundedRect,
                      ),
                    ),
                    SizedBox(
                      width: 200,
                      height: 260,
                      child: GlassTabSidebar(
                        destinations: const [
                          GlassTabDestination(
                            icon: SizedBox.square(dimension: 24),
                            label: Text('Home'),
                          ),
                          GlassTabDestination(
                            icon: SizedBox.square(dimension: 24),
                            label: Text('Library'),
                          ),
                        ],
                        selectedIndex: 0,
                        onDestinationSelected: (_) {},
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      menu.open();
      await tester.settleMotion();
      expect(tester.takeException(), isNull, reason: 'line height $height');
      final field = tester.getRect(find.byType(GlassTextField));
      final text = tester.getRect(find.byType(EditableText));
      expect(field.height, greaterThan(text.height), reason: '$height');
      final home = tester.renderObject<RenderParagraph>(find.text('Home'));
      expect(
        home.size.height,
        home.getMaxIntrinsicHeight(home.size.width),
        reason: '$height',
      );
      final note = tester.getRect(find.text('With a note'));
      final next = tester.getRect(find.text('Next'));
      expect(next.top, greaterThanOrEqualTo(note.bottom), reason: '$height');
      menu.close();
      await tester.settleMotion();
    }
  });

  testWidgets("a control whose height no text grows draws its lines where they "
      "stand at the reader's own line height too, none past its row", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final wheel = DateTime(2026, 10, 14, 9, 41);
    final controls = <String, Widget>{
      'calendar': GlassDatePicker(value: wheel, onChanged: (_) {}),
      'time wheels': GlassTimePicker(value: wheel, onChanged: (_) {}),
      'count down': GlassCountDownPicker(
        value: const Duration(hours: 2, minutes: 5),
        onChanged: (_) {},
      ),
      'month and year': GlassMonthYearPicker(value: wheel, onChanged: (_) {}),
      'picker': GlassPicker(
        columns: [
          GlassPickerColumn(
            titles: const ['One', 'Two', 'Three'],
            value: 1,
            onChanged: (_) {},
          ),
        ],
      ),
      'segments': GlassSegmentedControl<int>(
        segments: const [
          GlassSegment(value: 0, label: Text('Day')),
          GlassSegment(value: 1, label: Text('Week')),
        ],
        groupValue: 0,
        onChanged: (_) {},
      ),
      'badge': const GlassBadge.count(12),
      'index': SizedBox(
        height: 300,
        child: GlassSectionIndex(
          titles: const ['A', 'B', 'C'],
          onSelected: (_) {},
          child: CustomScrollView(
            slivers: [
              for (var i = 0; i < 3; i++)
                const GlassSectionIndexTarget(
                  sliver: SliverToBoxAdapter(child: SizedBox(height: 400)),
                ),
            ],
          ),
        ),
      ),
      'bar': SizedBox(
        height: 300,
        child: GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Inbox'),
            subtitle: const Text('Now'),
            leading: [
              GlassBarButton(label: const Text('Edit'), onPressed: () {}),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    };
    Future<Map<String, List<Rect>>> glyphs(Widget control, double? line) async {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData.fromView(tester.view).withLineHeight(line),
          child: GlassTestScope(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Center(child: control),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final drawn = <String, List<Rect>>{};
      for (final text in tester.renderObjectList<RenderParagraph>(
        find.byType(RichText),
      )) {
        final label = text.text.toPlainText();
        final boxes = text.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: label.length),
        );
        if (boxes.isEmpty) continue;
        final box = boxes.first.toRect();
        if (line != null) {
          expect(
            box.bottom,
            lessThanOrEqualTo(text.size.height + 0.5),
            reason: '"$label"',
          );
        }
        (drawn[label] ??= []).add(
          MatrixUtils.transformRect(text.getTransformTo(null), box),
        );
      }
      return drawn;
    }

    for (final MapEntry(key: name, value: control) in controls.entries) {
      final own = await glyphs(control, null);
      final read = await glyphs(control, 3);
      expect(own, isNotEmpty, reason: name);
      expect(read.keys, own.keys, reason: name);
      for (final label in own.keys) {
        expect(read[label], hasLength(own[label]!.length));
        for (final (i, rect) in own[label]!.indexed) {
          expect(
            read[label]![i].center.dy,
            closeTo(rect.center.dy, 2.5),
            reason: '$name, "$label"',
          );
        }
      }
    }
  });

  testWidgets(
    "a search field's text stays on its line at the reader's own line "
    'height',
    (tester) async {
      final baselines = <double>[];
      final controller = TextEditingController(text: 'Words');
      addTearDown(controller.dispose);
      for (final height in [null, 3.0]) {
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData.fromView(tester.view).withLineHeight(height),
            child: GlassTestScope(
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Overlay.wrap(
                  child: Center(
                    child: GlassSearchField(controller: controller),
                  ),
                ),
              ),
            ),
          ),
        );
        final text = tester
            .state<EditableTextState>(find.byType(EditableText))
            .renderEditable;
        baselines.add(
          text
              .localToGlobal(
                Offset(
                  0,
                  text.getDryBaseline(
                    BoxConstraints.tight(text.size),
                    TextBaseline.alphabetic,
                  )!,
                ),
              )
              .dy,
        );
      }
      expect(baselines.last, closeTo(baselines.first, 0.1));
    },
  );

  testWidgets("a menu's section header holds its line at the reader's own "
      'line height, the rows after it below it', (tester) async {
    final menu = GlassMenuController();
    for (final height in [null, 3.0]) {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData.fromView(tester.view).withLineHeight(height),
          child: GlassTestScope(
            child: WidgetsApp(
              color: const Color(0xFFFFFFFF),
              builder: (context, child) => Overlay.wrap(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: GlassMenuAnchor(
                    controller: menu,
                    menuChildren: [
                      GlassMenuSection(
                        title: 'Section',
                        children: [
                          GlassMenuItem(title: 'First', onPressed: () {}),
                        ],
                      ),
                    ],
                    builder: (context, _, _) => const Text('More'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      menu.open();
      await tester.settleMotion();
      final header = find.byType(GlassMenuSectionHeader);
      final text = tester.getRect(
        find.descendant(of: header, matching: find.byType(RichText)),
      );
      final first = tester.getRect(find.text('First'));
      expect(text.bottom, lessThanOrEqualTo(tester.getRect(header).bottom));
      expect(first.top, greaterThanOrEqualTo(text.bottom), reason: '$height');
      menu.close();
      await tester.settleMotion();
    }
  });

  group('weights set below a default style', () {
    TextStyle drawn(WidgetTester tester, String text) =>
        tester.renderObject<RenderParagraph>(find.text(text)).text.style!;
    double? axis(TextStyle style, String name) => style.fontVariations
        ?.where((variation) => variation.axis == name)
        .firstOrNull
        ?.value;

    testWidgets('app text that sets its own weight under the scope draws it: '
        'the place lays the body size and no weight axis', (tester) async {
      await tester.pumpWidget(
        _app(
          const Center(
            child: Text('Bold', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ),
      );
      final style = drawn(tester, 'Bold');
      expect(style.fontSize, 17);
      expect(style.fontWeight, FontWeight.w700);
      expect(axis(style, 'wght'), isNull);
    }, variant: _ios);

    testWidgets('a default text style draws the weight given as its style, '
        'on its weight axis', (tester) async {
      await tester.pumpWidget(
        _app(
          const Center(
            child: GlassDefaultTextStyle(
              role: GlassTextRole.title2,
              style: TextStyle(fontWeight: FontWeight.w700),
              child: Text('Title'),
            ),
          ),
        ),
      );
      final style = drawn(tester, 'Title');
      expect(style.fontSize, 22);
      expect(axis(style, 'wght'), 700);
      expect(axis(style, 'opsz'), 22);
    }, variant: _ios);
  });

  // Localizations.maybeLocaleOf, which the scale reads, is what a Text draws
  // in on every Flutter up to 3.51. From 3.52 on a Text in an app that chose no
  // locale draws in the platform's: this then fails, and the scale has to ask
  // as `textLocaleOf` of the motion widgets does.
  for (final (name, supported) in [
    ('that chose no locale', null),
    ('in Urdu', const [Locale('ur')]),
  ]) {
    testWidgets('a scale measures in the language a Text draws in, in an app '
        '$name', (tester) async {
      tester.platformDispatcher.localesTestValue = const [Locale('th', 'TH')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      late GlassTextScale scale;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          supportedLocales: supported ?? const [Locale('en', 'US')],
          locale: supported?.first,
          builder: (context, _) {
            scale = GlassTextScale.of(context);
            return const Text('label');
          },
        ),
      );
      final drawn = tester
          .renderObject<RenderParagraph>(find.byType(RichText))
          .locale;
      if (supported != null) expect(drawn, supported.single);
      expect('$scale', contains('locale: $drawn,'));
    });
  }
}

extension on MediaQueryData {
  // `copyWith` takes none of the reader's own spacing.
  MediaQueryData withLineHeight(double? height) => MediaQueryData(
    size: size,
    devicePixelRatio: devicePixelRatio,
    lineHeightScaleFactorOverride: height,
  );
}
