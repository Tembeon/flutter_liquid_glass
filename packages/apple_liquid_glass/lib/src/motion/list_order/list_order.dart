import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// The things of a list in order, and where each of them stands, taken from one
/// order to the next ([take]) at the price of what changed between the two.
///
/// A list of thousands changes a row at a time: one is put in, one leaves, and
/// under a finger one changes places with its neighbour, several times a
/// second. Where each row stands was a table of all of them, made anew for each
/// such change, dearer than the frame. Here a change writes the places of the
/// things it moved and, where the length differs, one number for each few dozen
/// of those after them. What is left for every row is to be compared with what
/// it was.
///
/// The things are unique by `==`. The order keeps a copy, so a list that an app
/// changes in place is taken as a new one is.
@internal
final class ListOrder<T extends Object>({
  /// Whether the places are written with the first order, and not as one is
  /// first asked for: the frame that shows a list pays for its table then, and
  /// not one that moves it.
  final bool indexed = false,
}) {
  /// Every thing, in order. Changes as the next order is taken.
  List<T> get things => _things;
  final List<T> _things = [];

  // Null until a place is asked for.
  Map<Object, _Place>? _places;
  final List<_Run> _runs = [];

  int _start = 0;
  int _until = 0;
  int _came = 0;
  List<T> _last = const [];
  Map<Object, int>? _wasAt;

  /// How many things there are.
  int get length => _things.length;

  /// Where [thing] stands, or null for one that is not here.
  int? operator [](Object? thing) {
    final place = (_places ?? _index())[thing];
    return place == null ? null : place.run.start + place.at;
  }

  /// Whether [thing] is here.
  bool has(Object? thing) => (_places ?? _index()).containsKey(thing);

  /// Takes the order of [next], and answers whether it is another one. A thing
  /// that is equal to one here is taken in its stead all the same, as it may
  /// say something else.
  bool take(List<T> next) {
    final things = _things;
    final most = math.min(length, next.length);
    var start = 0;
    while (start < most && _stays(start, next[start])) {
      start++;
    }
    var (until, to) = (length, next.length);
    if (start == until && start == to) return false;
    while (until > start && to > start && _stays(until - 1, next[to - 1])) {
      until--;
      to--;
    }
    _start = start;
    _until = until;
    _came = to - until;
    _last = things.sublist(start, until);
    _wasAt = null;
    things.replaceRange(start, until, next.getRange(start, to));
    if (_places != null) {
      _put();
    } else if (indexed) {
      _index();
    }
    return true;
  }

  // Whether the thing at [at] is [now], which is taken in its stead.
  @pragma('vm:prefer-inline')
  bool _stays(int at, T now) {
    final last = _things[at];
    if (identical(last, now)) return true;
    if (last != now) return false;
    _things[at] = now;
    return true;
  }

  /// Those that left with the last change, in the order they stood in.
  Iterable<T> get gone => _last.where((thing) => !has(thing));

  /// Whether [thing], which is here, came with the last change.
  bool isNew(Object thing) => before(thing) == null;

  /// Where [thing] stood before the last change, or null for one that was not
  /// here.
  int? before(Object thing) {
    if (_before[thing] case final at?) return at;
    final at = this[thing];
    if (at == null || at < _start) return at;
    return at < _until + _came ? null : at - _came;
  }

  Map<Object, int> get _before => _wasAt ??= {
    for (final (i, thing) in _last.indexed) thing: _start + i,
  };

  /// Where what stood after as many things as [places] says, in rising order,
  /// stands since the last change: after the nearest of them that is still
  /// here.
  List<int> since(Iterable<int> places) {
    var (seen, last) = (_start, _start);
    int now(int place) {
      if (place <= _start) return place;
      if (place > _until) return place + _came;
      for (var i = place - 1; i >= seen; i--) {
        if (this[_last[i - _start]] case final at?) {
          last = at + 1;
          break;
        }
      }
      seen = place;
      return last;
    }

    return [for (final place in places) now(place)];
  }

  Map<Object, _Place> _index() {
    final places = _places = {};
    _runs
      ..clear()
      ..addAll(_cut(places, 0, _things.length));
    return places;
  }

  // The things from [from] to [to] in runs of their own, each told its place.
  Iterable<_Run> _cut(Map<Object, _Place> places, int from, int to) {
    final count = math.max(1, (to - from) ~/ _Run.few);
    return [
      for (var i = 0; i < count && from < to; i++)
        _runOf(
          places,
          from + (to - from) * i ~/ count,
          from + (to - from) * (i + 1) ~/ count,
        ),
    ];
  }

  _Run _runOf(Map<Object, _Place> places, int from, int to) {
    final run = _Run(from);
    for (var i = from; i < to; i++) {
      places[_things[i]] = _Place(run, i - from);
    }
    return run;
  }

  // The runs of the last change's things made anew, those before them left as
  // they are, and those after them moved on as they stand.
  void _put() {
    final places = _places!;
    final first = _runAt(_start);
    var last = first;
    while (last < _runs.length && _runs[last].start < _until) {
      last++;
    }
    last = math.min(math.max(last, first + 1), _runs.length);
    final from = first < _runs.length ? _runs[first].start : 0;
    final to = last < _runs.length ? _runs[last].start + _came : length;
    for (final run in _runs.getRange(first, last)) {
      run.isOver = true;
    }
    final cut = _cut(places, from, to);
    _runs.replaceRange(first, last, cut);
    if (_came != 0) {
      for (var i = first + cut.length; i < _runs.length; i++) {
        _runs[i].start += _came;
      }
    }
    for (final thing in _last) {
      if (places[thing]?.run.isOver ?? false) places.remove(thing);
    }
  }

  // The run that [place] is in, or the last one.
  int _runAt(int place) {
    var (low, high) = (0, _runs.length);
    while (high - low > 1) {
      final middle = (low + high) >> 1;
      if (_runs[middle].start <= place) {
        low = middle;
      } else {
        high = middle;
      }
    }
    return low;
  }
}

/// The things that differ between two orders: those of [last] and of [now]
/// between what is the same at both ends.
@internal
(Set<T> last, Set<T> now) changedBetween<T extends Object>(
  List<T> last,
  List<T> now,
) {
  final most = math.min(last.length, now.length);
  var start = 0;
  while (start < most && last[start] == now[start]) {
    start++;
  }
  var end = 0;
  while (end < most - start &&
      last[last.length - 1 - end] == now[now.length - 1 - end]) {
    end++;
  }
  return (
    last.sublist(start, last.length - end).toSet(),
    now.sublist(start, now.length - end).toSet(),
  );
}

/// Where [thing] is in [things], looked for from [near] on to both ends, or
/// null where it is not.
@internal
int? indexNear(List<Object> things, Object thing, int near) {
  var up = near.clamp(0, things.length);
  var down = up - 1;
  while (up < things.length || down >= 0) {
    if (up < things.length && things[up] == thing) return up;
    if (down >= 0 && things[down] == thing) return down;
    up++;
    down--;
  }
  return null;
}

/// How many of [places], in rising order, are before [place].
@internal
int countBefore(List<int> places, int place) {
  var (low, high) = (0, places.length);
  while (low < high) {
    final middle = (low + high) >> 1;
    if (places[middle] < place) {
      low = middle + 1;
    } else {
      high = middle;
    }
  }
  return low;
}

/// Where a thing stands: its run, and how far on in it.
final class const _Place(final _Run run, final int at);

/// A few things that stand one after the other.
final class _Run(var int start) {
  /// How many are in one at the least, where there are as many: half as many as
  /// at the most.
  static const int few = 64;

  /// Whether its things have been given to other runs.
  bool isOver = false;
}
