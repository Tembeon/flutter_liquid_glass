import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/foundation/misuse.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/list_host.dart';

/// An id that counts how often a map or a set asked for it, and how often it
/// was compared with another.
@immutable
class const _Id(final int value) {
  static int asked = 0;
  static int compared = 0;

  @override
  bool operator ==(Object other) {
    compared++;
    return other is _Id && other.value == value;
  }

  @override
  int get hashCode {
    asked++;
    return value;
  }
}

Widget _rows(List<_Id> ids) => listHost(
  CustomScrollView(
    slivers: [
      RawGlassList(
        ids: ids,
        itemBuilder: (context, id) =>
            SizedBox(height: 50, child: Text('${(id as _Id).value}')),
      ),
    ],
  ),
);

Widget _section(List<_Id> ids, {ScrollController? controller}) => listHost(
  CustomScrollView(
    controller: controller,
    slivers: [
      GlassSliverListSection(
        ids: ids,
        itemCount: ids.length,
        itemBuilder: (context, i) =>
            GlassListRow(title: Text('${ids[i].value}')),
      ),
    ],
  ),
);

/// How often [ids] are asked for their hash codes as a section of others is
/// given them inside `withSpring`, but for the check of a debug build that no
/// two of them are the same.
Future<int> _askedToBuild(WidgetTester tester, List<_Id> ids) async {
  _Id.asked = 0;
  debugCheckDistinct(ids, owner: '', whose: '', called: '', because: '');
  final checked = _Id.asked;
  _Id.asked = 0;
  late final Future<void> built;
  withSpring(Spring.smooth, () => built = tester.pumpWidget(_section(ids)));
  await built;
  return _Id.asked - checked;
}

void main() {
  testWidgets('a rebuild that changes no row looks up the rows in view, not '
      'the thousands out of it', (tester) async {
    final ids = [for (var i = 0; i < 5000; i++) _Id(i)];
    await tester.pumpWidget(_rows(ids));

    _Id.asked = 0;
    await tester.pumpWidget(_rows(ids));
    expect(_Id.asked, lessThan(1000), reason: 'the same list');

    _Id.asked = 0;
    await tester.pumpWidget(_rows(List.of(ids)));
    expect(_Id.asked, lessThan(1000), reason: 'an equal list');
  });

  testWidgets('a section that changes no row looks up the rows in view, not '
      'the thousands out of it', (tester) async {
    final ids = [for (var i = 0; i < 5000; i++) _Id(i)];
    await tester.pumpWidget(_section(ids));
    expect(await _askedToBuild(tester, ids), lessThan(1000));
    expect(await _askedToBuild(tester, List.of(ids)), lessThan(1000));
  });

  testWidgets('a row that comes or goes asks each of the thousands out of view '
      'a few times', (tester) async {
    final ids = [for (var i = 0; i < 5000; i++) _Id(i)];
    final moved = List.of(ids)
      ..insert(3, ids[1])
      ..removeAt(1);
    await tester.pumpWidget(_section(ids));
    for (final (change, next) in [
      ('comes', List.of(ids)..insert(1, const _Id(-1))),
      ('goes', ids),
      ('moves', moved),
      ('leaves the end', moved.sublist(0, 4999)),
    ]) {
      final asked = await _askedToBuild(tester, next);
      await tester.settleMotion();
      expect(asked, lessThan(10 * 5000), reason: 'a row that $change');
    }
  });

  testWidgets('a scroll compares the ids of the rows about, not the thousands '
      'out of view, down and up', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final ids = [for (var i = 0; i < 5000; i++) _Id(i)];
    await tester.pumpWidget(_section(ids, controller: controller));
    controller.jumpTo(controller.position.maxScrollExtent / 2);
    await tester.pump();

    for (final (way, by) in [('down', 100.0), ('up', -100.0)]) {
      _Id.compared = 0;
      for (var i = 0; i < 20; i++) {
        controller.jumpTo(controller.offset + by);
        await tester.pump();
      }
      expect(_Id.compared, lessThan(10000), reason: way);
    }
  });

  testWidgets('a jump across thousands of rows builds those it lands on', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final built = <int>[];
    final ids = [for (var i = 0; i < 5000; i++) _Id(i)];
    // Rows of two heights: where a row stands is an estimate until it shows.
    double heightOf(int row) => row % 7 == 0 ? 80 : 50;
    await tester.pumpWidget(
      listHost(
        CustomScrollView(
          controller: controller,
          slivers: [
            RawGlassList(
              ids: ids,
              itemBuilder: (context, id) {
                final row = (id as _Id).value;
                built.add(row);
                return SizedBox(height: heightOf(row), child: Text('$row'));
              },
            ),
          ],
        ),
      ),
    );
    final position = controller.position;

    built.clear();
    controller.jumpTo(position.maxScrollExtent);
    await tester.pump();
    controller.jumpTo(position.maxScrollExtent);
    await tester.pump();
    expect(find.text('4999').hitTestable(), findsOneWidget);
    expect(built.length, lessThan(200), reason: 'to the end');

    built.clear();
    controller.jumpTo(position.maxScrollExtent / 2);
    await tester.pump();
    expect(built.length, lessThan(200), reason: 'to the middle');
    expect(built, everyElement(inInclusiveRange(2300, 2700)));

    // On from there the rows follow each other without a gap.
    final shown = [
      for (final text in tester.widgetList<Text>(find.byType(Text)))
        int.parse(text.data!),
    ];
    for (final (row, next) in [
      for (var i = 1; i < shown.length; i++) (shown[i - 1], shown[i]),
    ]) {
      expect(next, row + 1);
      expect(
        tester.getTopLeft(find.text('$next')).dy -
            tester.getTopLeft(find.text('$row')).dy,
        moreOrLessEquals(heightOf(row)),
      );
    }

    built.clear();
    controller.jumpTo(0);
    await tester.pump();
    expect(built.length, lessThan(200), reason: 'to the start');
    expect(tester.getTopLeft(find.text('0')).dy, 0);
  });

  testWidgets('a section without ids builds what a jump lands on alone', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var built = 0;
    await tester.pumpWidget(
      listHost(
        CustomScrollView(
          controller: controller,
          slivers: [
            GlassSliverListSection(
              itemCount: 5000,
              itemBuilder: (context, index) {
                built++;
                return GlassListRow(title: Text('$index'));
              },
            ),
          ],
        ),
      ),
    );
    built = 0;
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    expect(find.text('4999').hitTestable(), findsOneWidget);
    expect(built, lessThan(200));
    controller.jumpTo(0);
    await tester.pump();
    expect(find.text('0').hitTestable(), findsOneWidget);
    expect(built, lessThan(200));
  });

  testWidgets('scrolled back to its start by hand after a jump, a list starts '
      'with its first row', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final ids = [for (var i = 0; i < 1000; i++) _Id(i)];
    await tester.pumpWidget(
      listHost(
        CustomScrollView(
          controller: controller,
          slivers: [
            RawGlassList(
              ids: ids,
              itemBuilder: (context, id) {
                final row = (id as _Id).value;
                return SizedBox(
                  height: row < 200 ? 90 : 40,
                  child: Text('$row'),
                );
              },
            ),
          ],
        ),
      ),
    );
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    for (var i = 0; i < 400 && controller.offset > 0; i++) {
      controller.jumpTo(controller.offset > 300 ? controller.offset - 300 : 0);
      await tester.pump();
    }
    expect(tester.getTopLeft(find.text('0')).dy, 0);
    expect(tester.getTopLeft(find.text('1')).dy, 90);
  });

  testWidgets('a list the app changes in place shows its rows', (tester) async {
    final ids = [const _Id(0), const _Id(1)];
    await tester.pumpWidget(_rows(ids));
    ids.insert(0, const _Id(2));
    await tester.pumpWidget(_rows(ids));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('2')).dy,
      lessThan(tester.getTopLeft(find.text('0')).dy),
    );
    ids.removeAt(1);
    await tester.pumpWidget(_rows(ids));
    await tester.pumpAndSettle();
    expect(find.text('0'), findsNothing);
    expect(
      tester.getTopLeft(find.text('1')).dy -
          tester.getTopLeft(find.text('2')).dy,
      50,
    );
  });
}
