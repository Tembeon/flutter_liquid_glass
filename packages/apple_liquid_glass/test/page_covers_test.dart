// Which page lies over which, as a navigator tells of it: each case is one that
// a page once jumped in.
import 'dart:math' as math;

import 'package:apple_liquid_glass/src/widgets/navigation/page_covers.dart';
import 'package:flutter_test/flutter_test.dart';

class _Route(final String name) {
  bool active = true;

  @override
  String toString() => name;
}

final class _Page(super.name) extends _Route {
  bool shown = true;
  bool inSight = true;

  void pop() => active = shown = false;
}

PageCovers<_Page, _Route> _covers() => PageCovers(
  isActive: (page) => page.active,
  isShown: (page) => page.shown,
  isInSight: (page) => page.inSight,
);

void main() {
  final names = ['a', 'b', 'c', 'd'];
  late PageCovers<_Page, _Route> covers;
  late _Page a;
  late _Page b;
  late _Page c;
  late _Page d;
  setUp(() {
    covers = _covers();
    [a, b, c, d] = names.map(_Page.new).toList();
  });

  test('a page pushed during a pop takes the page below over with the one that '
      'leaves', () {
    covers.put(b, a);
    b.pop();
    covers.put(c, a);
    expect(covers.over(a).value, [b, c]);
    covers.lift(b);
    expect(covers.over(a).value, [c]);
  });

  test(
    'a page that a page list replaces covers the one below until the next is '
    'in',
    () {
      covers.put(b, a);
      b.active = false;
      covers.put(c, a);
      expect(covers.over(a).value, [b, c]);
      covers.forget(b);
      expect(covers.over(a).value, [c]);
    },
  );

  test('a page that takes the place of one covers it, and the one below once '
      'that has gone', () {
    covers.put(b, a);
    b.active = false;
    covers
      ..put(c, a)
      ..replace(b, c, leaves: false)
      ..replace(b, c, leaves: false);
    expect(covers.over(b).value, [c]);
    expect(covers.over(a).value, [b]);
    covers.forget(b);
    expect(covers.over(a).value, [c]);
  });

  test('and over a page of another kind', () {
    final other = _Route('other')..active = false;
    covers
      ..put(b, a)
      ..replace(other, b, leaves: false);
    expect(covers.over(other).value, [b]);
    expect(covers.over(a).value, [b]);
    covers.lift(b);
    expect(covers.over(other).value, isEmpty);
  });

  test('one that was popped goes its own way', () {
    covers.put(b, a);
    b.pop();
    covers
      ..put(c, a)
      ..replace(b, c, leaves: true);
    expect(covers.over(b).value, isEmpty);
    expect(covers.over(a).value, [b, c]);
  });

  test('a page that stays is not replaced', () {
    covers
      ..put(b, a)
      ..replace(a, c, leaves: false);
    expect(covers.over(a).value, [b]);
  });

  test('a page the app took from under one that comes in stays under it', () {
    covers
      ..put(b, a)
      ..put(c, b);
    b.active = false;
    covers
      ..put(c, a)
      ..put(d, a);
    expect(covers.over(b).value, [c]);
    expect(covers.over(a).value, [b, d]);
    covers.lift(c);
    expect(covers.over(b).value, isEmpty);
    expect(covers.over(a).value, [b, d]);
  });

  test('and moves the one below by itself until it is gone', () {
    covers
      ..put(b, a)
      ..put(c, b);
    b.active = false;
    covers.put(c, a);
    expect(covers.over(a).value, [b]);
    covers.forget(b);
    expect(covers.over(a).value, [c]);
  });

  test('a page of another kind hears what lies over it, and covers none', () {
    final other = _Route('other');
    covers
      ..put(b, a)
      ..put(c, other);
    expect(covers.over(other).value, [c]);
    expect(covers.over(a).value, [b]);
    c.pop();
    covers.put(d, other);
    expect(covers.over(other).value, [c, d]);
    covers.lift(c);
    expect(covers.over(other).value, [d]);
    d.pop();
    other.active = false;
    covers.put(d, b);
    expect(covers.over(other).value, [d]);
    expect(covers.over(b).value, [d]);
    covers.forget(d);
    expect(covers.over(other).value, isEmpty);
    expect(covers.over(b).value, isEmpty);
  });

  test('of two pages popped in a row the upper one never covers the last', () {
    covers
      ..put(b, a)
      ..put(c, b);
    c.pop();
    b.pop();
    covers.put(c, a);
    expect(covers.over(a).value, [b]);
    expect(covers.over(b).value, [c]);
  });

  test('nor does it once the one between is out, which is told of late where a '
      'route of another kind went from under the three', () {
    covers
      ..put(b, null)
      ..put(c, b);
    c.pop();
    b.pop();
    covers
      ..lift(b)
      ..put(d, a)
      ..put(c, a);
    expect(covers.over(a).value, [d]);
  });

  test('a pop to the first page leaves it to the one on top', () {
    covers
      ..put(b, a)
      ..put(c, b);
    b
      ..pop()
      ..inSight = false;
    c.pop();
    covers.put(c, a);
    expect(covers.over(a).value, [b, c]);
  });

  test('a page between two leaves them to each other as it goes', () {
    covers
      ..put(b, a)
      ..put(c, b)
      ..put(d, c);
    d.pop();
    c.pop();
    covers.put(d, b);
    b.pop();
    covers
      ..forget(c)
      ..put(d, a);
    expect(covers.over(a).value, [b]);
  });

  test('a page hears only of a change over it', () {
    var heard = 0;
    covers
      ..put(b, a)
      ..over(a).addListener(() => heard++)
      ..put(c, b)
      ..put(b, a);
    expect(heard, 0);
    covers.lift(b);
    expect(heard, 1);
  });

  test(
    'whatever comes and goes, no page is named once it is gone, and one alone '
    'has none over it',
    () {
      for (var seed = 0; seed < 500; seed++) {
        final random = math.Random(seed);
        covers = _covers();
        final pages = [_Page('0')];
        final gone = <_Page>{};
        _Page? below(_Page page) => pages
            .take(pages.indexOf(page))
            .where((page) => page.active)
            .lastOrNull;
        for (var i = 1; i < 60; i++) {
          final page = pages[random.nextInt(pages.length)];
          switch (random.nextInt(5)) {
            case 0 || 1:
              final next = _Page('$i');
              pages.add(next);
              covers.put(next, below(next));
            case 2 when page != pages.first:
              page.pop();
            case 3 when page != pages.first && page.active:
              page.active = false;
            case 4 when !page.active:
              covers.forget(page);
              pages.remove(page);
              gone.add(page);
            default:
          }
          for (final page in pages.skip(1)) {
            covers.put(page, below(page));
          }
          for (final page in pages) {
            final over = covers.over(page).value;
            expect(over.toSet().intersection(gone), isEmpty, reason: '$seed');
            expect(over.toSet(), hasLength(over.length), reason: '$seed');
            for (final cover in over) {
              expect(
                pages.indexOf(cover),
                greaterThan(pages.indexOf(page)),
                reason: 'seed $seed',
              );
            }
          }
          expect(covers.over(pages.last).value, isEmpty, reason: 'seed $seed');
        }
      }
    },
  );
}
