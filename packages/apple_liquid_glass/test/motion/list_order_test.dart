import 'dart:math' as math;

import 'package:apple_liquid_glass/src/motion/list_order/list_order.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// A thing that counts how often a table asks for it.
@immutable
final class const _Thing(final int number, {final String name = ''}) {
  static int hashed = 0;

  @override
  int get hashCode {
    hashed++;
    return number.hashCode;
  }

  @override
  bool operator ==(Object other) => other is _Thing && other.number == number;

  @override
  String toString() => '$number';
}

List<_Thing> _things(int count) => [
  for (var i = 0; i < count; i++) _Thing(i),
];

void main() {
  for (final seed in List.generate(40, (i) => i)) {
    test('knows every place through whatever changes ($seed)', () {
      final random = math.Random(seed);
      final most = const [0, 5, 130, 1000][seed % 4];
      var next = most;
      var now = [for (var i = 0; i < most; i++) i];
      final order = ListOrder<int>()..take(now);
      for (var turn = 0; turn < 60; turn++) {
        final last = now;
        now = [...now];
        int any(int length) => length == 0 ? 0 : random.nextInt(length);
        switch (random.nextInt(8)) {
          case 0:
            now.insert(any(now.length + 1), next++);
          case 1 when now.isNotEmpty:
            now.removeAt(any(now.length));
          case 2 when now.isNotEmpty:
            final id = now.removeAt(any(now.length));
            now.insert(any(now.length + 1), id);
          case 3 when now.length > 1:
            final at = any(now.length - 1);
            now.insert(at, now.removeAt(at + 1));
          case 4:
            final at = any(now.length + 1);
            now.insertAll(at, [for (var i = 0; i < any(200); i++) next++]);
          case 5:
            final at = any(now.length + 1);
            now.removeRange(at, at + any(now.length - at + 1));
          case 6 when turn % 5 == 0:
            now.shuffle(random);
          case 7 when turn % 7 == 0:
            now = [for (var i = 0; i < any(300); i++) next++];
        }
        final changed = order.take(now);
        expect(changed, last.toString() != now.toString());
        expect(order.things, now);
        expect(order.length, now.length);
        for (final (i, id) in now.indexed) {
          expect(order[id], i);
        }
        expect(order[-1], isNull);
        if (!changed) continue;
        final was = {for (final (i, id) in last.indexed) id: i};
        final stands = {for (final (i, id) in now.indexed) id: i};
        expect(order.gone, last.where((id) => !stands.containsKey(id)));
        for (final id in {...last, ...now}) {
          expect(order.before(id), was[id]);
          expect(order.has(id), stands.containsKey(id));
          if (order.has(id)) expect(order.isNew(id), was[id] == null);
        }
        var after = 0;
        expect(order.since([for (var i = 0; i <= last.length; i++) i]), [
          0,
          for (final id in last)
            after = switch (stands[id]) {
              final at? => at + 1,
              null => after,
            },
        ]);
        final (left, came) = changedBetween(last, now);
        expect(left.difference(came), order.gone);
        expect(came.difference(left), now.where(order.isNew));
        final near = any(now.length + 1);
        for (final id in {...last.take(9), ...now.take(9)}) {
          expect(indexNear(now, id, near), stands[id]);
        }
      }
    });
  }

  test('a thing that comes, leaves or moves asks for few of thousands', () {
    final now = _things(30000);
    final order = ListOrder<_Thing>()..take(now);
    expect(order[now[20]], 20);
    int asked(void Function(List<_Thing> things) change) {
      change(now);
      _Thing.hashed = 0;
      expect(order.take(now), isTrue);
      expect(order[now[29000]], 29000);
      return _Thing.hashed;
    }

    expect(asked((all) => all.insert(15000, const _Thing(-1))), lessThan(300));
    expect(asked((all) => all.removeAt(14000)), lessThan(300));
    expect(
      asked((all) => all.insert(12001, all.removeAt(12000))),
      lessThan(300),
    );
    expect(asked((all) => all.insert(0, const _Thing(-2))), lessThan(300));
    expect(asked((all) => all.add(const _Thing(-3))), lessThan(300));
  });

  test('counts what stands before a place', () {
    const places = [0, 1, 4, 9, 9, 12];
    for (var place = 0; place < 15; place++) {
      expect(
        countBefore(places, place),
        places.where((at) => at < place).length,
      );
    }
    expect(countBefore(const [], 3), 0);
  });

  test('an order asks for nothing until a place is asked for', () {
    final now = _things(30000);
    _Thing.hashed = 0;
    final order = ListOrder<_Thing>()..take(now);
    expect(order.take([...now]), isFalse);
    now[20] = const _Thing(-1);
    expect(order.take([...now]..removeAt(30)), isTrue);
    expect(_Thing.hashed, 0);
    expect(order.before(const _Thing(40)), 40);
    expect(order[const _Thing(40)], 39);
    expect(order.isNew(const _Thing(-1)), isTrue);
    expect(order.gone, const [_Thing(20), _Thing(30)]);
  });

  test('takes things that are equal and say something else', () {
    final order = ListOrder<_Thing>()..take(_things(3));
    final next = [for (var i = 0; i < 3; i++) _Thing(i, name: 'new')];
    expect(order.take(next), isFalse);
    expect(order.things.map((thing) => thing.name), ['new', 'new', 'new']);
    final more = [
      const _Thing(0, name: 'more'),
      const _Thing(7),
      for (var i = 1; i < 3; i++) _Thing(i, name: 'more'),
    ];
    expect(order.take(more), isTrue);
    expect(order.things.map((thing) => thing.name), [
      'more',
      '',
      'more',
      'more',
    ]);
  });
}
