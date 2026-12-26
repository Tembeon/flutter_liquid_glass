// What a row at rest weighs: the elements it builds until a hand is on it, for
// each thing it can do. A page of an app builds thousands of them.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

int _elementsOf(Element row) {
  var count = 1;
  row.visitChildren((child) => count += _elementsOf(child));
  return count;
}

void main() {
  const ids = [0, 1, 2, 3];
  late GlassListSelectionController<int> selection;
  setUp(() => selection = GlassListSelectionController());
  tearDown(() => selection.dispose());

  Widget list({GlassListDrag<int>? drag, bool swipes = false}) =>
      CustomScrollView(
        slivers: [
          GlassSliverListSection(
            ids: ids,
            itemCount: ids.length,
            drag: drag,
            itemBuilder: (context, i) {
              final row = GlassListRow(title: Text('Row $i'), onPressed: () {});
              return swipes
                  ? GlassSwipeActions(
                      trailing: [
                        GlassSwipeAction(title: 'Delete', onPressed: () {}),
                      ],
                      child: row,
                    )
                  : row;
            },
          ),
        ],
      );
  Widget selects(Widget list) => GlassListSelection<int>(
    controller: selection,
    ids: ids,
    child: list,
  );
  Widget menus(Widget list) => GlassListContextMenu<int>(
    menuBuilder: (context, ids) => [
      GlassMenuItem(title: 'Copy', onPressed: () {}),
    ],
    child: list,
  );
  final drag = GlassListDrag<int>(onDrop: (_) {});

  for (final (what, build, most) in <(String, Widget Function(), int)>[
    ('is pressed', list, 47),
    ('is selected', () => selects(list()), 47),
    ('is dragged', () => list(drag: drag), 61),
    ('has a menu', () => menus(list()), 72),
    ('swipes', () => list(swipes: true), 70),
    (
      'does it all',
      () => menus(selects(list(drag: drag, swipes: true))),
      109,
    ),
  ]) {
    testWidgets('a row at rest that $what is $most elements', (tester) async {
      await tester.pumpWidget(GlassTestApp(home: build()));
      await tester.settleMotion();
      Element? row;
      tester.element(find.text('Row 1')).visitAncestorElements((element) {
        row = element;
        return element.widget is! KeepAlive;
      });
      expect(_elementsOf(row!), most);
    });
  }
}
