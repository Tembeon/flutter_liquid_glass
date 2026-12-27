// A list of many sections, such as a mail box by day: what a change of the
// app's state, a jump and a key cost where most of it is out of view.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'motion/fixtures/work_meter.dart';

/// Letters in sections by day, flagged by a `setState` around all of them.
class const _Mail({
  required final ScrollController scroll,
  required final int Function(int day) countOf,
  required final bool identified,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Mail> createState() => _MailState();
}

class _MailState() extends State<_Mail> {
  late final List<List<int>> days = () {
    var next = 0;
    return [
      for (var day = 0; day < 125; day++)
        [for (var i = widget.countOf(day); i > 0; i--) next++],
    ];
  }();
  final Set<int> flagged = {};
  double text = 1;

  /// The letters whose rows were built.
  final List<int> built = [];

  void flag(int letter) => setState(() => flagged.add(letter));

  void size(double value) => setState(() => text = value);

  Widget _row(int letter) {
    built.add(letter);
    return GlassListRow(
      title: Text('Letter $letter'),
      subtitle: Text(flagged.contains(letter) ? 'Flagged' : 'Read'),
      onPressed: () {},
    );
  }

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
    child: CustomScrollView(
      controller: widget.scroll,
      slivers: [
        for (final (day, letters) in days.indexed)
          GlassSliverListSection(
            header: Text('Day $day'),
            ids: widget.identified ? letters : null,
            itemCount: letters.length,
            itemBuilder: (context, i) => _row(letters[i]),
          ),
      ],
    ),
  );
}

void main() {
  for (final (days, countOf) in <(String, int Function(int))>[
    ('forty letters a day', (_) => 40),
    ('one to three letters a day', (day) => 1 + day % 3),
  ]) {
    for (final identified in [true, false]) {
      final which = '$days, ${identified ? 'with' : 'without'} ids';

      Future<_MailState> open(
        WidgetTester tester,
        ScrollController scroll,
      ) async {
        addTearDown(scroll.dispose);
        final mail = GlobalKey<_MailState>();
        await tester.pumpWidget(
          GlassTestApp(
            home: _Mail(
              key: mail,
              scroll: scroll,
              countOf: countOf,
              identified: identified,
            ),
          ),
        );
        await tester.settleMotion();
        return mail.currentState!;
      }

      testWidgets('a flag builds the letters around the view alone, $which', (
        tester,
      ) async {
        final scroll = ScrollController();
        final mail = await open(tester, scroll);
        for (final to in [0.0, 0.5, 1.0]) {
          scroll.jumpTo(scroll.position.maxScrollExtent * to);
          await tester.settleMotion();
          mail
            ..built.clear()
            ..flag(3);
          await tester.pump();
          expect(mail.built, hasLength(lessThan(35)), reason: 'at $to');
        }
      });

      testWidgets('a scroll lays out the days around the view alone, $which', (
        tester,
      ) async {
        final scroll = ScrollController();
        await open(tester, scroll);
        for (final to in [0.1, 0.5, 0.9]) {
          scroll.jumpTo(scroll.position.maxScrollExtent * to);
          await tester.settleMotion();
          final meter = await WorkMeter.watch(() async {
            for (var i = 0; i < 10; i++) {
              scroll.jumpTo(scroll.offset + 4);
              await tester.pump();
            }
          });
          final labels = meter.laidOut.where(
            (type) => type == 'RenderSliverToBoxAdapter',
          );
          expect(labels.length / 10, lessThan(40), reason: 'at $to');
        }
      });

      testWidgets('the way back from the end builds the first letters alone, '
          '$which', (tester) async {
        final scroll = ScrollController();
        final mail = await open(tester, scroll);
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.settleMotion();
        mail.built.clear();
        scroll.jumpTo(0);
        await tester.pump();
        expect(find.text('Letter 0'), findsOneWidget);
        expect(mail.built, hasLength(lessThan(35)));
        expect(mail.built, everyElement(lessThan(35)));
      });

      testWidgets('the days out of view are as long as their letters are at '
          'the text size of now, $which', (tester) async {
        final scroll = ScrollController();
        final mail = await open(tester, scroll);
        double length() => scroll.position.maxScrollExtent;
        final before = length();
        mail.size(1.5);
        await tester.settleMotion();
        final after = length();
        expect(after, greaterThan(before * 1.1));
        mail.size(1);
        await tester.settleMotion();
        expect(length(), moreOrLessEquals(before, epsilon: before / 100));
      });
    }

    testWidgets('a letter typed goes to a row far away in one frame, $days', (
      tester,
    ) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final selection = GlassListSelectionController<int>();
      addTearDown(selection.dispose);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      var next = 0;
      final sections = [
        for (var day = 0; day < 125; day++)
          [for (var i = countOf(day); i > 0; i--) next++],
      ];
      final sought = next * 3 ~/ 4;
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassListSelection<int>(
            controller: selection,
            focusNode: focus,
            ids: [for (final ids in sections) ...ids],
            labelOf: (id) => id == sought ? 'Zebra' : 'Letter $id',
            child: CustomScrollView(
              controller: scroll,
              slivers: [
                for (final (day, ids) in sections.indexed)
                  GlassSliverListSection(
                    header: Text('Day $day'),
                    ids: ids,
                    itemCount: ids.length,
                    itemBuilder: (context, i) =>
                        GlassListRow(title: Text('Letter ${ids[i]}')),
                  ),
              ],
            ),
          ),
        ),
      );
      focus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ, character: 'z');
      await tester.pump();
      expect(find.text('Letter $sought'), findsOneWidget);
      final landed = scroll.offset;
      await tester.settleMotion();
      expect(scroll.offset, moreOrLessEquals(landed, epsilon: 300));
      expect(find.text('Letter $sought'), findsOneWidget);
    });
  }

  testWidgets('a jump to the end shows it, whatever the days there turn out '
      'to be', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: CustomScrollView(
          controller: scroll,
          slivers: [
            for (var day = 0; day < 125; day++)
              GlassSliverListSection(
                header: Text('Day $day'),
                itemCount: 1,
                itemBuilder: (context, i) => SizedBox(
                  height: day < 90 ? 60 : 300,
                  child: Text('Letter of day $day'),
                ),
              ),
            const SliverToBoxAdapter(
              child: SizedBox(height: 30, child: Text('The end')),
            ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    tester.view.physicalSize = const Size(600, 1000) * 3;
    addTearDown(tester.view.reset);
    await tester.settleMotion();
    final view = tester.getRect(find.byType(CustomScrollView));
    scroll.jumpTo(scroll.position.maxScrollExtent);
    for (var i = 0; i < 3; i++) {
      await tester.pump();
      final end = tester.getRect(find.text('The end').hitTestable());
      expect(end.bottom, moreOrLessEquals(view.bottom, epsilon: 1e-3));
      expect(scroll.offset, scroll.position.maxScrollExtent);
    }
  });

  for (final (name, key, shift, layout) in [
    ('Shift+Tab', LogicalKeyboardKey.tab, true, GlassListLayout.insetGrouped),
    (
      'the up arrow',
      LogicalKeyboardKey.arrowUp,
      false,
      GlassListLayout.insetGrouped,
    ),
    (
      'Shift+Tab, where headers pin,',
      LogicalKeyboardKey.tab,
      true,
      GlassListLayout.plain,
    ),
  ]) {
    testWidgets('$name goes from day to day over those out of view', (
      tester,
    ) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final buttons = [
        for (var day = 0; day < 40; day++) FocusNode(debugLabel: '$day'),
      ];
      addTearDown(() {
        for (final button in buttons) {
          button.dispose();
        }
      });
      await tester.pumpWidget(
        GlassTestApp(
          home: CustomScrollView(
            controller: scroll,
            slivers: [
              for (final (day, button) in buttons.indexed)
                GlassSliverListSection(
                  layout: layout,
                  // Buttons of one trailing edge and widths of their own.
                  header: Row(
                    children: [
                      Text('Day $day'),
                      const Spacer(),
                      GlassButton(
                        focusNode: button,
                        onPressed: () {},
                        child: Text('All $day'),
                      ),
                    ],
                  ),
                  itemCount: day == 38 ? 30 : 1,
                  itemBuilder: (context, i) =>
                      GlassListRow(title: Text('Letter $day.$i')),
                ),
            ],
          ),
        ),
      );
      await tester.settleMotion();
      while (scroll.offset < scroll.position.maxScrollExtent) {
        scroll.jumpTo(
          (scroll.offset + 100).clamp(0, scroll.position.maxScrollExtent),
        );
        await tester.pump();
      }
      buttons.last.requestFocus();
      await tester.settleMotion();
      for (var day = 38; day > 30; day--) {
        if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(key);
        if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.settleMotion();
        expect(FocusManager.instance.primaryFocus?.debugLabel, '$day');
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  }
}
