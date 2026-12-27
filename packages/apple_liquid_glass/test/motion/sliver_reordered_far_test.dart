import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/scroll_cache.dart';

const _count = 5000;
const _height = 50.0;

void main() {
  const shows = 3000;
  final all = [for (var i = 0; i < _count; i++) i];
  final others = [...all]..remove(shows + 2);
  final changes = {
    'whose row in view goes first': [shows + 2, ...others],
    'whose row in view goes last': [...others, shows + 2],
    'that is reversed': [...all.reversed],
    'whose halves change places': [
      ...all.skip(shows + 5),
      ...all.take(shows + 5),
    ],
  };
  for (final moves in [false, true]) {
    for (final MapEntry(key: name, value: to) in changes.entries) {
      for (final jump in [null, 0.0, 60000.0, 249400.0]) {
        // The view goes along with a row that moves while it shows.
        if (moves && jump == null) continue;
        testWidgets('a ${moves ? 'moving ' : ''}list $name lays out the rows '
            'that show alone (jump to $jump)', (tester) async {
          final scroll = ScrollController(
            initialScrollOffset: shows * _height,
          );
          addTearDown(scroll.dispose);
          var ids = all;
          var built = 0;
          Widget row(int id) {
            built++;
            return SizedBox(
              key: ValueKey(id),
              height: _height,
              child: Text('$id'),
            );
          }

          late StateSetter set;
          await tester.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: StatefulBuilder(
                builder: (context, setState) {
                  set = setState;
                  return CustomScrollView(
                    controller: scroll,
                    scrollCacheExtent: scrollCache(250),
                    slivers: [
                      if (moves)
                        SliverMotionList<int>(
                          ids: ids,
                          itemBuilder: (context, id) => row(id),
                        )
                      else
                        SliverJumpList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => row(ids[index]),
                            childCount: ids.length,
                            findChildIndexCallback: (key) =>
                                ids.indexOf((key as ValueKey<int>).value),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          );
          scroll.jumpTo(shows * _height);
          await tester.pump();
          expect(find.text('$shows'), findsOneWidget);

          built = 0;
          withAnimation(
            const Spring.response(0.4),
            () => set(() => ids = to),
          );
          if (jump != null) scroll.jumpTo(jump);
          await tester.pump();
          expect(built, lessThan(80));
          await tester.pumpAndSettle();
          expect(scroll.offset, jump ?? shows * _height);
          final first = scroll.offset ~/ _height;
          for (var i = first; i < first + 12; i++) {
            expect(
              tester.getTopLeft(find.text('${to[i]}')).dy,
              moreOrLessEquals(i * _height - scroll.offset),
            );
          }
        });
      }
    }
  }
}
