import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/scroll_cache.dart';
import 'fixtures/frames.dart';

const _after = ValueKey('after');

double _heightOf(int id) => 40.0 + id % 5 * 6;

double _lengthOf(Iterable<int> ids) =>
    ids.fold(0, (length, id) => length + _heightOf(id));

/// A list of [ids] and a box after it, in a view that shows the box alone.
class _Page(final WidgetTester tester, var List<int> ids) {
  final ScrollController scroll = ScrollController();
  final Set<int> built = {};
  late StateSetter _set;

  Future<void> show({required double cache, required double past}) async {
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox.square(
            dimension: 400,
            child: StatefulBuilder(
              builder: (context, setState) {
                _set = setState;
                return CustomScrollView(
                  controller: scroll,
                  scrollCacheExtent: scrollCache(cache),
                  slivers: [
                    SliverMotionList<int>(
                      ids: ids,
                      itemBuilder: (context, id) {
                        built.add(id);
                        return SizedBox(
                          key: ValueKey(id),
                          height: _heightOf(id),
                        );
                      },
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(key: _after, height: 2000),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    scroll.jumpTo(_lengthOf(ids));
    await tester.pump(frame);
    for (var i = 0; i < 4; i++) {
      scroll.jumpTo(scroll.offset + top + past);
      await tester.pump(frame);
    }
    expect(top, -past);
    built.clear();
  }

  double get top =>
      tester.getTopLeft(find.byKey(_after, skipOffstage: false)).dy;

  void change(List<int> to) => withAnimation(
    const Spring.response(0.4),
    () => _set(() => ids = to),
  );
}

void main() {
  for (final count in [40, 5000]) {
    final all = [for (var i = 0; i < count; i++) i];
    final (most, last) = (all.take(count - 10), all.skip(count - 10));
    final come = [for (var i = 0; i < 5; i++) count + i];
    final changes = {
      'is sorted': [...most.take(3), ...last, ...most.skip(3)],
      'is reversed': [...all.reversed],
      'gets rows at its top': [...come, ...all],
      'gets rows at its end': [...all, ...come],
      'loses its first rows': [...all.skip(5)],
      'loses its last rows': [...all.take(count - 5)],
      'is sorted and gets rows': [...come, ...last, ...most],
      'is sorted and loses rows': [...last, ...most.skip(5)],
      'has its last row go first': [all.last, ...all.take(count - 1)],
      'has its last rows go first': [...last, ...most],
    };
    for (final MapEntry(key: name, value: to) in changes.entries) {
      for (final cache in [0.0, 250.0, 800.0]) {
        for (final past in [50.0, 200.0]) {
          testWidgets('a list of $count rows above the view $name, and what '
              'shows stays in its place (cache $cache, $past past its end)', (
            tester,
          ) async {
            final page = _Page(tester, all);
            await page.show(cache: cache, past: past);
            page.change(to);
            for (var i = 0; i < 6; i++) {
              await tester.pump(frame);
              expect(page.top, moreOrLessEquals(-past), reason: 'frame $i');
            }
            await untilRest(tester);
            expect(page.top, moreOrLessEquals(-past));
            expect(page.built.length, lessThan(60));
            for (var at = -past; at < 300; at += 20) {
              expect(page.top, moreOrLessEquals(at), reason: 'on the way back');
              page.scroll.jumpTo(page.scroll.offset - 20);
              await tester.pump(frame);
            }
            var bottom = page.top;
            for (final id in to.reversed) {
              if (bottom <= 0) break;
              expect(
                tester.getRect(find.byKey(ValueKey(id))).bottom,
                moreOrLessEquals(bottom),
              );
              bottom -= _heightOf(id);
            }
          });
        }
      }
    }
  }
}
