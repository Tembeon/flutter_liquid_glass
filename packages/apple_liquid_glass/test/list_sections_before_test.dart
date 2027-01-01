import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A page of eight sections under a large title, each of six rows.
class const _Page({
  required final ScrollController scroll,
  required final GlassListLayout layout,
  required final bool identified,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState() extends State<_Page> {
  Map<int, int> sections = {for (var id = 1; id < 9; id++) id: 6};

  void change(Map<int, int> next) => setState(() => sections = next);

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: const GlassNavigationBar(
      title: Text('Mail'),
      largeTitle: Text('Mail'),
    ),
    child: CustomScrollView(
      controller: widget.scroll,
      slivers: [
        for (final MapEntry(key: id, value: rows) in sections.entries)
          GlassSliverListSection(
            key: ValueKey(id),
            layout: widget.layout,
            header: Text('Header $id'),
            footer: id.isEven ? Text('Footer $id') : null,
            ids: widget.identified
                ? [for (var row = 0; row < rows; row++) row]
                : null,
            itemCount: rows,
            itemBuilder: (context, row) => GlassListRow(
              title: Text('Row $id.$row'),
              subtitle: row.isEven ? const Text('Read') : null,
            ),
          ),
      ],
    ),
  );
}

/// Whole sections come and go before what a page shows: the rows stay where
/// they are, and the scroll goes along.
void main() {
  final texts = find.byWidgetPredicate(
    (widget) =>
        widget is Text && RegExp('^(Row|Footer)').hasMatch(widget.data ?? ''),
  );

  Map<String, double> shown(WidgetTester tester) => {
    for (final text in texts.evaluate())
      if (tester.getRect(find.byWidget(text.widget)) case final at
          when at.bottom > 0 && at.top < 800)
        (text.widget as Text).data!: at.top,
  };

  void expectSame(Map<String, double> now, Map<String, double> then) {
    expect(now.keys, unorderedEquals(then.keys));
    for (final MapEntry(key: text, value: top) in then.entries) {
      expect(now[text], moreOrLessEquals(top, epsilon: 0.01), reason: text);
    }
  }

  for (final layout in [
    GlassListLayout.insetGrouped,
    GlassListLayout.grouped,
    GlassListLayout.plain,
  ]) {
    for (final identified in [true, false]) {
      final which = '${layout.name}, ${identified ? 'with' : 'without'} ids';

      Future<(_PageState, ScrollController)> open(WidgetTester tester) async {
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        final page = GlobalKey<_PageState>();
        await tester.pumpWidget(
          GlassTestApp(
            home: _Page(
              key: page,
              scroll: scroll,
              layout: layout,
              identified: identified,
            ),
          ),
        );
        scroll.jumpTo(
          tester.getTopLeft(find.text('Row 2.0')).dy + 300,
        );
        await tester.settleMotion();
        return (page.currentState!, scroll);
      }

      for (final MapEntry(key: what, value: next) in const {
        'a section comes first': {
          20: 7, 1: 6, 2: 6, 3: 6, 4: 6, 5: 6, 6: 6, 7: 6, 8: 6, //
        },
        'forty come first': {
          20: 2, 21: 2, 22: 2, 23: 2, 24: 2, 25: 2, 26: 2, 27: 2, 28: 2, //
          30: 2, 31: 2, 32: 2, 33: 2, 34: 2, 35: 2, 36: 2, 37: 2, 38: 2, //
          40: 2, 41: 2, 42: 2, 43: 2, 44: 2, 45: 2, 46: 2, 47: 2, 48: 2, //
          1: 6, 2: 6, 3: 6, 4: 6, 5: 6, 6: 6, 7: 6, 8: 6, //
        },
        'the first section goes': {2: 6, 3: 6, 4: 6, 5: 6, 6: 6, 7: 6, 8: 6},
      }.entries) {
        for (final spring in [null, Spring.smooth]) {
          final how = spring == null ? 'at once' : 'on a spring';

          testWidgets('$which: $what $how', (tester) async {
            final (page, scroll) = await open(tester);
            final before = shown(tester);
            expect(before, isNotEmpty);
            expect(before.keys, isNot(contains('Row 1.5')));
            final offset = scroll.offset;
            void change() => page.change(next);
            spring == null ? change() : withSpring(spring, change);
            for (var i = 0; i < 40; i++) {
              await tester.pump(const Duration(milliseconds: 16));
              expectSame(shown(tester), before);
            }
            expect(
              scroll.offset,
              next.length < 8 ? lessThan(offset) : greaterThan(offset),
            );
          });
        }
      }
    }
  }
}
