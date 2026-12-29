import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_frames.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_layout.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_transition.dart';
import 'package:apple_liquid_glass/src/motion_laws/followed.dart';
import 'package:apple_liquid_glass/src/motion_laws/lost_lift.dart';
import 'package:flutter/painting.dart';
import 'package:meta/meta.dart';

// How a capsule takes its items along.
enum _Part() {
  // It rides with the others of its bar, and its items show on their own.
  rides,

  // It comes or goes where it stands, by its own presence, and its items by
  // theirs as well.
  fades,

  // It comes or goes where it stands and its items with it, at its presence
  // alone: items born in place already show.
  carries,
}

// A capsule's identity across layouts: the key of its item in the
// capsules' layout motion.
final class _Capsule(
  var Object id,
  final Object? segment, {
  required final bool anonymous,
}) {
  _Part part = _Part.rides;

  bool get apart => part != _Part.rides;

  // The spec of the change it comes or goes apart in, whose looks it has to the
  // end of that way.
  BarTransition look = BarTransition.standard;

  // Its box where it ends as it leaves: its items may outlast it, as one that
  // had barely come goes at once.
  Rect? left;
}

// An item both layouts of a cross-fade have, in two places: it fades out where
// it was drawn, [at] and as present as that, then in where it goes, as its new
// capsule comes on [from] how present that was. It is one, so it cannot fade
// out with the old capsule and in with the new one at once.
typedef _Dip = ({Offset at, double presence, double from});

// What an item was drawn with over what its new course gave it as the last
// change came: it wears it as [left] runs out, so that no change moves anything
// at once, whatever of its own way and its capsule's was under way.
typedef _Rest = ({
  double presence,
  double scale,
  double blur,
  Offset by,
  // Whether it stays drawn as far away to the end, as what fades out where it
  // was drawn does.
  bool still,
  MotionValue<double> left,
});

// An item of the bar, coming, staying or going.
final class _Item(var _Capsule capsule) {
  // The spec of the change it comes or goes in, whose looks it has to the end
  // of that way; null once it shows whole.
  BarTransition? look;

  // Whether that way is its coming, though it may have turned back on it.
  bool comes = true;

  _Dip? dip;
  _Rest? rest;

  // Its box where it ends as it leaves: what it wears ([rest]) may outlast that
  // way, as of one that had barely come and goes again.
  Rect? left;
}

// What a change makes of a capsule, which its items go by.
sealed class const _Way();

// It goes on, from a box whose center was [from].
final class const _Stays(final Offset from) extends _Way;

// It grows out of the capsule beside it, from [at].
final class const _Grows(final Offset at) extends _Way;

// It comes where it stands.
final class const _Comes() extends _Way;

// It shrinks into the capsule beside it, at [into].
final class const _Shrinks(final Offset into) extends _Way;

// It goes where it stands, or on its way to where it was laid out.
final class const _Goes() extends _Way;

// One change of the layout, whole: what was paired for it, and what its items
// do by the capsules they stand in.
final class const _Pass({
  // Each capsule of the layout as it is laid out.
  required final Map<_Capsule, GlassBarCapsuleLayout> layoutOf,

  // The capsule each item of the layout stands in.
  required final Map<Object, _Capsule> capsuleOf,

  // Where the items that change in place meet ([BarItemMotion._swaps]).
  required final Map<Object, Offset> swaps,

  // The boxes that what comes in place comes from, by the ids of capsules and
  // items.
  required final Map<Object, Rect> froms,

  // What becomes of each capsule.
  required final Map<_Capsule, _Way> ways,
}) {
  _Pass withWays(Map<_Capsule, _Way> ways) => _Pass(
    layoutOf: layoutOf,
    capsuleOf: capsuleOf,
    swaps: swaps,
    froms: froms,
    ways: ways,
  );
}

final class _Planner(
  final Map<Object, LayoutPlan> Function(LayoutChange change) _plan,
) extends LayoutPlanner {
  @override
  Map<Object, LayoutPlan> plan(LayoutChange change) => _plan(change);
}

/// The motion of a glass bar's items as they change: iOS 27's toolbar and
/// navigation bar item transition. The bar's glass is drawn by its
/// `GlassContainer`; this law moves what stands on it.
///
/// Feed it layouts with [setLayout]. Items that stay travel to their new
/// place with the capsule they stand in; new items appear at the old center of
/// their capsule, at a fifth of their size, blurred and transparent, and grow
/// into place; leaving items shrink, blur and fade into the new center of their
/// capsule. An item that takes the place of another, in a capsule whose other
/// items stay where they stand, changes with it in place instead: each blurs,
/// shrinks and fades where the other stands. Every value retargets from its
/// current state, so a change in the middle of another change is continuous.
///
/// Those centers come from the capsules the items stand in, paired across a
/// change within their [GlassBarCapsuleLayout.segment] by id, or the
/// nearest anonymous one: a new capsule grows out of the nearest capsule of
/// its segment that stays, its items appearing at the fitted box's center,
/// and a capsule that goes shrinks into it, its items with it. A capsule
/// with no survivor on its side appears or leaves in place
/// ([BarCapsuleFrame.apart]), carrying its items' presence and swell. The
/// items swell with their capsule as its items change. Where a bar cross-fades
/// with its page ([BarTransition.crossFade]) every capsule goes or comes in
/// place but one nothing changes in, which stays as it is.
///
/// [setDrift] leans the items part of the way toward another layout without
/// changing the layout itself, as a navigation bar does during an
/// interactive pop; the next [setLayout] starts from where the drift put
/// them.
///
/// Times are seconds, positions logical pixels in the bar's own space.
///
/// Measured on an iPhone 16 Pro: the birth and death law (bars passport,
/// "Spec - the birth and death law"); the values are [BarTransition]'s.
@internal
final class BarItemMotion({
  /// The tuning of the latest change.
  var BarTransition spec = BarTransition.standard,
  super.clock,
}) extends Motion {
  /// Creates the motion with [spec].
  this;

  /// Whether what comes and goes wears a look of the app's own
  /// ([BarItemFrame.wearing]): it then comes where it is laid out and goes from
  /// where it is drawn, not by way of its capsule's center.
  bool inOwnLook = false;

  // The spec the latest change runs on: [spec], or its reduced form where it
  // came under Reduce Motion.
  BarTransition _spec = BarTransition.standard;

  late final LayoutMotion _capsules = own(
    LayoutMotion(planner: _Planner(_planCapsules)),
  );
  late final LayoutMotion _items = own(
    LayoutMotion(planner: _Planner(_planItems)),
  );
  final Map<Object, _Item> _known = {};

  /// The lift of a press in the items the latest change took out of the capsule
  /// it lifts.
  late final LostLift lostLift = own(LostLift());

  // How much of an item that changes hands the bar still draws, or draws by now
  // ([handOver]).
  final Map<Object, MotionValue<double>> _handed = {};

  // How much of what an item shows now has come in the place of what it showed
  // before ([turn]).
  final Map<Object, MotionValue<double>> _turned = {};

  // Those of them that keep what they showed while they fade out where they
  // were, and have turned once nothing of them shows.
  final Set<Object> _unseen = {};

  final Map<_Capsule, ({MotionValue<double> w, MotionValue<double> h})>
  _pulses = {};
  bool _hasLayout = false;

  // The layout the capsules lean toward ([setDrift]), the box in it of each
  // that has one there, and how much of the way they lean.
  List<GlassBarCapsuleLayout>? _toward;
  Map<_Capsule, Rect> _driftTo = const {};
  double _drift = 0;

  // The change under way: the planners run inside its two layout calls, and
  // outside of them there is none to read.
  _Pass? _pass;

  Iterable<_Capsule> get _all => _capsules.ids.cast<_Capsule>();

  // The items the bar draws: those of its layouts, and those whose way out of
  // them is over while they still wear some of what they were drawn with, or
  // while their capsule still carries them out.
  Iterable<Object> get _drawnIds => _items.ids.followedBy(
    _known.keys.where((id) => !_items.contains(id) && _stands(id)),
  );

  bool _stands(Object id) =>
      _items.contains(id) ||
      switch (_known[id]) {
        _Item(:final rest?, left: _?) when !rest.left.settledAt(now) => true,
        _Item(:final capsule, left: _?) =>
          capsule.part == _Part.carries && _capsules.contains(capsule),
        _ => false,
      };

  bool _goes(Object id) => !_items.contains(id) || _items.isLeaving(id);

  Rect _boxOf(Object id) =>
      _items.contains(id) ? _items.item(id).rect : _known[id]!.left!;

  @override
  void didAdvance(double t) {
    // Before a dip that is over is forgotten: what it hid has turned by then.
    _turned.removeWhere((id, shown) {
      if (_stands(id) &&
          (_unseen.contains(id) ? _fadesOut(id) : !shown.settledAt(t))) {
        return false;
      }
      _unseen.remove(id);
      disown(shown);
      return true;
    });
    for (final c in _all) {
      if (c.apart && !_capsules.isLeaving(c) && _capsules.presenceRests(c)) {
        c.part = _Part.rides;
      }
    }
    for (final MapEntry(key: id, value: item) in _known.entries) {
      final there = _items.contains(id);
      if (!there || !item.capsule.apart) item.dip = null;
      if (item.rest case final rest?
          when (!there || !rest.still) && rest.left.settledAt(t)) {
        _dropRest(item);
      }
    }
    _dropHanded((id, share) => !_stands(id) || share.settledAt(t));
    final gone = [
      for (final c in _pulses.keys)
        if (!_capsules.contains(c)) c,
    ];
    for (final c in gone) {
      final pulse = _pulses.remove(c)!;
      disown(pulse.w);
      disown(pulse.h);
      unschedule((#swell, c));
      unschedule((#swellW, c));
      unschedule((#swellH, c));
    }
  }

  /// Pairs the capsules of [layout] (all but [skip]) with the [candidates]
  /// that continue into them: a capsule with an id continues the
  /// candidate of its segment with that id, an anonymous one the anonymous
  /// candidate of its segment whose place ([from]) lies nearest, nearest
  /// pairs first. One still on its way in or out in place goes on with its
  /// item instead, wherever that goes: the item shows at its presence.
  Map<int, _Capsule> _pair(
    List<GlassBarCapsuleLayout> layout,
    List<_Capsule> candidates,
    Rect Function(_Capsule c) from, {
    Set<int> skip = const {},
  }) {
    final out = <int, _Capsule>{};
    final taken = <_Capsule>{};
    for (var k = 0; k < layout.length; k++) {
      final c = layout[k];
      if (c.anonymous || skip.contains(k)) continue;
      for (final candidate in candidates) {
        if (!candidate.anonymous &&
            candidate.id == c.id &&
            candidate.segment == c.segment &&
            !taken.contains(candidate)) {
          out[k] = candidate;
          taken.add(candidate);
          break;
        }
      }
    }
    for (var k = 0; k < layout.length; k++) {
      final c = layout[k];
      if (!c.anonymous || skip.contains(k)) continue;
      for (final item in c.items) {
        final candidate = _known[item.id]?.capsule;
        if (candidate == null ||
            !candidate.apart ||
            !candidate.anonymous ||
            candidate.segment != c.segment ||
            taken.contains(candidate) ||
            !candidates.contains(candidate)) {
          continue;
        }
        out[k] = candidate;
        taken.add(candidate);
        break;
      }
    }
    final pairs = <(double, int, int)>[];
    for (var k = 0; k < layout.length; k++) {
      final c = layout[k];
      if (!c.anonymous || skip.contains(k) || out.containsKey(k)) continue;
      for (var n = 0; n < candidates.length; n++) {
        final candidate = candidates[n];
        if (!candidate.anonymous || candidate.segment != c.segment) continue;
        pairs.add(((from(candidate).center - c.rect.center).distance, k, n));
      }
    }
    pairs.sort(
      (a, b) => switch (a.$1.compareTo(b.$1)) {
        0 => a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$3.compareTo(b.$3),
        final order => order,
      },
    );
    for (final (_, k, n) in pairs) {
      final candidate = candidates[n];
      if (out.containsKey(k) || taken.contains(candidate)) continue;
      out[k] = candidate;
      taken.add(candidate);
    }
    return out;
  }

  // The live capsules a cross-fade to [layout] leaves as they are, with every
  // item where it stands: neither out nor in fades what does not change.
  Map<int, _Capsule> _standing(
    List<GlassBarCapsuleLayout> layout,
    List<_Capsule> live,
  ) => {
    for (final MapEntry(key: k, value: c) in _pair(
      layout,
      live,
      (c) => _capsules.laidOut(c)!,
    ).entries)
      if (_same(_capsules.laidOut(c)!, layout[k].rect) &&
          !_itemsChanged(c, layout[k].items) &&
          layout[k].items.every(
            (item) => _same(_items.laidOut(item.id)!, item.rect),
          ))
        k: c,
  };

  static bool _same(Rect a, Rect b) =>
      (a.topLeft - b.topLeft).distance < MotionRest.length &&
      (a.bottomRight - b.bottomRight).distance < MotionRest.length;

  /// The items of the capsules the latest change left as they stood, where it
  /// was one that fades every other in place ([BarTransition.inPlace]).
  Set<Object> get standing => followed(_stood);
  Set<Object> _stood = const {};

  /// The box of [size] at [center] moved and cut to lie inside [into]:
  /// each axis at most as long as [into]'s, as near [center] as it fits.
  static Rect _inside(Size size, Offset center, Rect into) {
    final w = math.min(size.width, into.width);
    final h = math.min(size.height, into.height);
    double fit(double v, double lo, double hi) =>
        math.min(math.max(v, lo), math.max(lo, hi));
    return Rect.fromCenter(
      center: Offset(
        fit(center.dx, into.left + w / 2, into.right - w / 2),
        fit(center.dy, into.top + h / 2, into.bottom - h / 2),
      ),
      width: w,
      height: h,
    );
  }

  // Whether the capsules of [segment] are those of a toolbar that another one
  // takes the place of ([BarTransition.toolbar]).
  bool _replaces(Object? segment) =>
      _spec.toolbar != null && segment == GlassBarSegment.trailing;

  // The spec the capsules of [segment], and what stands in them, change on.
  BarTransition _specOf(Object? segment) =>
      _replaces(segment) ? _spec.toolbar! : _spec;

  /// The groups the latest change brought in where the toolbar it replaced had
  /// none ([BarTransition.toolbar]), by their ids, each with the box it came
  /// from: its own for the first of them.
  Map<Object, Rect> get replacing => followed(_replacing);
  Map<Object, Rect> _replacing = const {};

  // The items that stand or have gone at once in the latest change, whatever
  // was under way in them.
  final Set<Object> _cut = {};

  // Where the groups of [layout] that a replaced toolbar has none for come
  // from: the one next to the tabs from its own place, any other from the
  // nearest one that stands before it.
  Map<Object, Rect> _origins(
    List<GlassBarCapsuleLayout> layout,
    Map<int, _Capsule> paired,
  ) {
    final sources = <Rect>[];
    final born = <GlassBarCapsuleLayout>[];
    for (final (k, capsule) in layout.indexed) {
      if (!_replaces(capsule.segment)) continue;
      paired.containsKey(k) ? sources.add(capsule.rect) : born.add(capsule);
    }
    if (born.isEmpty) return const {};
    if (sources.isEmpty) {
      sources.add(
        born
            .map((capsule) => capsule.rect)
            .reduce(
              (a, b) => a.bottom >= b.bottom ? a : b,
            ),
      );
    }
    return {
      for (final GlassBarCapsuleLayout(:id, :rect) in born)
        id: sources.reduce(
          (a, b) =>
              (a.center - rect.center).distance <=
                  (b.center - rect.center).distance
              ? a
              : b,
        ),
    };
  }

  // [rect] inside [from] as [from] stands [at] another place and size.
  static Rect _within(Rect rect, Rect from, Rect at) => Rect.fromCenter(
    center:
        at.center +
        (rect.center - from.center).scale(
          at.width / from.width,
          at.height / from.height,
        ),
    width: rect.width,
    height: rect.height,
  );

  /// Whether a capsule of [size] grows out of (or shrinks into) a survivor
  /// whose box is [into] rather than appearing (or leaving) in place.
  bool _fits(Size size, Rect into) =>
      _spec.grows &&
      !_spec.inPlace &&
      (!_spec.oversizedInPlace ||
          (size.width <= into.width + 1e-6 &&
              size.height <= into.height + 1e-6));

  Rect _shrunk(Rect box) => Rect.fromCenter(
    center: box.center,
    width: box.width * _spec.appearScale,
    height: box.height * _spec.appearScale,
  );

  void _startPulse(_Capsule c, Size size, double t) {
    final pulse = _pulses[c] ??= (
      w: own(
        MotionValue<double>(
          1,
          restDistance: () =>
              MotionRest.scale(_capsules.laidOut(c)?.width ?? 1),
        ),
      ),
      h: own(
        MotionValue<double>(
          1,
          restDistance: () =>
              MotionRest.scale(_capsules.laidOut(c)?.height ?? 1),
        ),
      ),
    );
    unschedule((#swellH, c));
    unschedule((#swellW, c));
    final scaleW = _spec.pulseScaleFor(size.width);
    final scaleH = _spec.pulseScaleFor(size.height);
    at(t + _spec.pulseDelay, (t) {
      pulse.w.retarget(t, scaleW, spring: _spec.pulseUpSpring);
      pulse.h.retarget(t, scaleH, spring: _spec.pulseUpSpring);
      at(
        t + _spec.pulseHeightDownDelay,
        (t) => pulse.h.retarget(t, 1, spring: _spec.pulseHeightDownSpring),
        slot: (#swellH, c),
      );
      at(
        t + _spec.pulseWidthDownDelay,
        (t) => pulse.w.retarget(t, 1, spring: _spec.pulseWidthDownSpring),
        slot: (#swellW, c),
      );
    }, slot: (#swell, c));
  }

  Size _pulseAt(_Capsule c) {
    final pulse = _pulses[c];
    if (pulse == null) return const Size(1, 1);
    return Size(pulse.w.valueAt(now), pulse.h.valueAt(now));
  }

  Offset _driftOf(_Capsule c) {
    final toward = _driftTo[c];
    if (toward == null || _capsules.isLeaving(c) || _drift == 0) {
      return Offset.zero;
    }
    return (toward.center - _capsules.item(c).rect.center) * _drift;
  }

  /// Leans every capsule that [toward] also has (paired as [setLayout]
  /// pairs them) [amount] of the way from where it is toward its box there,
  /// its items riding along; null removes the lean at once.
  ///
  /// The lean is drawn on top of the motion, a pure function of [amount];
  /// a [setLayout] while leaning starts from the leaning capsules. The
  /// pairing is kept while [toward] is the same list, so a lean that follows a
  /// gesture pairs once. Another list while they lean, as of a page whose bar
  /// changes under the one a finger drags, moves them on from where they are
  /// drawn at [t], on the spring they last moved on. Returns whether it moves
  /// any.
  bool setDrift(
    double t,
    List<GlassBarCapsuleLayout>? toward,
    double amount,
  ) {
    assert(amount < 1, 'A bar leans part of the way: $amount.');
    if (toward == null) {
      _dropDrift();
      return false;
    }
    var moves = false;
    if (!identical(toward, _toward)) {
      final rests = {
        for (final c in _all)
          if (!_capsules.isLeaving(c)) c: _capsules.laidOut(c)!,
      };
      if (_toward == null) {
        _driftTo = _boxesIn(toward, rests);
      } else {
        advance(t);
        moves = _leanOn(t, toward, rests, {
          for (final id in _items.ids)
            if (_known[id]?.capsule case final c?) id: c,
        }, commit: false);
      }
      _toward = toward;
    }
    _drift = amount;
    changed();
    return moves;
  }

  void _dropDrift() {
    _toward = null;
    _driftTo = const {};
    _drift = 0;
    changed();
  }

  // The box in [toward] of each capsule of [rests] that has one there.
  Map<_Capsule, Rect> _boxesIn(
    List<GlassBarCapsuleLayout> toward,
    Map<_Capsule, Rect> rests,
  ) => {
    for (final MapEntry(key: k, value: c) in _pair(
      toward,
      [...rests.keys],
      (c) => rests[c]!,
    ).entries)
      c: toward[k].rect,
  };

  // Leans the capsules of [rests] toward their boxes in [toward] instead, and
  // the items of [capsuleOf] with them: each goes on from where it is drawn at
  // [t]. Returns whether any of them has another way to go.
  bool _leanOn(
    double t,
    List<GlassBarCapsuleLayout> toward,
    Map<_Capsule, Rect> rests,
    Map<Object, _Capsule> capsuleOf, {
    required bool commit,
  }) {
    bool stays(LayoutMotion motion, Object id) =>
        motion.contains(id) && !motion.isLeaving(id);
    final leans = {
      for (final MapEntry(key: id, value: c) in capsuleOf.entries)
        if (stays(_items, id) && stays(_capsules, c))
          if (_known[id]?.capsule case final was?) id: _driftOf(was),
    };
    final before = _driftTo;
    final after = _driftTo = _boxesIn(toward, rests);
    var moves = false;
    for (final c in rests.keys) {
      final (was, to) = (before[c], after[c]);
      if (was == to || !stays(_capsules, c)) continue;
      final rect = _capsules.item(c).rect;
      final leaned = was == null ? rect : Rect.lerp(rect, was, _drift)!;
      _capsules.placeItem(
        t,
        c,
        to == null ? leaned : Rect.lerp(to, leaned, 1 / (1 - _drift))!,
        snap: commit,
      );
      moves = true;
    }
    for (final MapEntry(key: id, value: lean) in leans.entries) {
      final by = lean - _driftOf(capsuleOf[id]!);
      if (by == Offset.zero) continue;
      _items.placeItem(t, id, _items.item(id).rect.shift(by), snap: commit);
      moves = true;
    }
    return moves;
  }

  /// Whether capsules lean toward a [setDrift] layout.
  bool get isDrifting => followed(_drift != 0 && _driftTo.isNotEmpty);

  /// The box [rest] of the capsule [item] stands in leans to under
  /// [setDrift]: [rest] itself while that capsule does not lean.
  Rect leaning(Object item, Rect rest) {
    final _ = now;
    final c = _known[item]?.capsule;
    final toward = _driftTo[c];
    if (c == null || toward == null || _capsules.isLeaving(c) || _drift == 0) {
      return rest;
    }
    return Rect.lerp(rest, toward, _drift)!;
  }

  /// Ends a [setDrift] lean at time [t] without a jump: the capsules spring
  /// home from where they lean, on the spring they last moved on.
  void endDrift(double t) {
    advance(t);
    _keepDrift(t, commit: false);
    _dropDrift();
  }

  // Has what leans go on from where it is drawn; of [staying] items and
  // capsules, which lean on, none.
  void _keepDrift(
    double t, {
    required bool commit,
    Set<Object> staying = const {},
  }) {
    if (!isDrifting) return;
    final riding = <Object, Rect>{
      for (final id in _items.ids)
        if (!_items.isLeaving(id) && !staying.contains(id))
          if (_known[id]?.capsule case final c?)
            if (_driftOf(c) case final d when d != Offset.zero)
              id: _items.item(id).rect.shift(d),
    };
    for (final MapEntry(key: id, value: rect) in riding.entries) {
      _items.placeItem(t, id, rect, snap: commit);
    }
    for (final MapEntry(key: c, value: to) in _driftTo.entries) {
      if (!_capsules.contains(c) || _capsules.isLeaving(c)) continue;
      if (staying.contains(c)) continue;
      final drawn = Rect.lerp(_capsules.item(c).rect, to, _drift)!;
      _capsules.placeItem(t, c, drawn, snap: commit);
    }
  }

  /// Moves [items] and the capsules they stand in by [offset] at [t], each
  /// on its course ([LayoutMotion.shiftItem]): a field and its close button
  /// kept above a keyboard that moves after their change started. Leaving
  /// items stay where they are.
  void shiftItems(double t, Iterable<Object> items, Offset offset) {
    advance(t);
    final capsules = <_Capsule>{};
    for (final id in items) {
      if (!_items.contains(id) || _items.isLeaving(id)) continue;
      _items.shiftItem(t, id, offset);
      if (_known[id]?.capsule case final c? when !_capsules.isLeaving(c)) {
        capsules.add(c);
      }
    }
    for (final c in capsules) {
      _capsules.shiftItem(t, c, offset);
    }
    changed();
  }

  /// The bar stands in [layout] from [t] on, of the capsules and items it had:
  /// a bar of another width, which moves nothing by itself. What is on its way
  /// goes on, its place and its size with it, as far from the new ones as it
  /// was from the old. A capsule that leaves goes with its end of the bar, by
  /// what [offsetOf] gives its segment.
  void refit(
    double t,
    List<GlassBarCapsuleLayout> layout,
    Offset Function(Object? segment) offsetOf,
  ) {
    advance(t);
    final placeOf = {for (final capsule in layout) capsule.id: capsule};
    final itemsAt = <Object, Rect>{};
    for (final c in _all.toList()) {
      if (_capsules.isLeaving(c)) {
        _capsules.shiftItem(t, c, offsetOf(c.segment));
      } else if (placeOf[c.id] case GlassBarCapsuleLayout(
        :final rect,
        :final items,
      )) {
        _capsules.refitItem(t, c, rect);
        for (final item in items) {
          if (!_items.isLeaving(item.id)) itemsAt[item.id] = item.rect;
        }
      }
    }
    for (final id in _items.ids.toList()) {
      if (itemsAt[id] case final rect?) {
        _items.refitItem(t, id, rect);
      } else if (_known[id]?.capsule case final c?) {
        _items.shiftItem(t, id, offsetOf(c.segment));
      }
    }
    for (final c in {for (final item in _known.values) item.capsule}) {
      c.left = c.left?.shift(offsetOf(c.segment));
    }
    for (final item in _known.values) {
      final by = offsetOf(item.capsule.segment);
      item.left = item.left?.shift(by);
      if (item.dip case (:final at, :final presence, :final from)?) {
        item.dip = (at: at + by, presence: presence, from: from);
      }
    }
    changed();
  }

  /// Shows [layout] from time [t], under [transition] when given; with
  /// [animated] false (and on the first layout) everything snaps; under
  /// Reduce Motion the change runs on [BarTransition.reduced].
  ///
  /// A capsule that comes in place travels in from its box in [from], the
  /// capsule of the same id there, its items from theirs, when [from] has
  /// it.
  ///
  /// What leans ([setDrift]) sets out from where it is drawn. Where it leans on
  /// [toward] a layout, as under a finger that still holds the page, what stays
  /// has its lean there on top of its new way. Returns whether anything leans
  /// to another place now.
  bool setLayout(
    double t,
    List<GlassBarCapsuleLayout> layout, {
    bool animated = true,
    BarTransition? transition,
    List<GlassBarCapsuleLayout> from = const [],
    List<GlassBarCapsuleLayout>? toward,
  }) {
    if (transition != null) spec = transition;
    _spec = traits.reduceMotion ? spec.reduced : spec;
    advance(t);
    _known.removeWhere((id, item) {
      if (_stands(id)) return false;
      _dropRest(item);
      return true;
    });
    for (final MapEntry(key: id, value: item) in _known.entries) {
      if (_items.presence(id) == 0 || _there(_items, id)) item.look = null;
    }
    if (!_hasLayout || !animated) {
      _hasLayout = true;
      _snap(t, layout);
      return false;
    }
    if (toward == null) {
      _keepDrift(t, commit: true);
      _dropDrift();
    }
    final live = [
      for (final c in _all)
        if (!_capsules.isLeaving(c)) c,
    ];
    // A bar that crossfades in place continues only a capsule that nothing
    // changes in: every other goes and comes anew.
    final replaced = {
      for (final (k, capsule) in layout.indexed)
        if (_replaces(capsule.segment)) k,
    };
    final paired = _spec.inPlace
        ? _standing(layout, live)
        : _pair(layout, live, (c) => _capsules.laidOut(c)!, skip: replaced);
    for (final k in replaced) {
      final there = live.where(
        (c) =>
            c.segment == layout[k].segment &&
            _same(_capsules.laidOut(c)!, layout[k].rect),
      );
      if (there.firstOrNull case final c?) paired[k] = c;
    }
    final origins = _replacing = _origins(layout, paired);
    _cut.clear();
    _stood = {
      if (_spec.inPlace)
        for (final k in paired.keys)
          for (final item in layout[k].items) item.id,
    };
    final drawn = {
      for (final id in _drawnIds) id: ?_frameOf(id),
    };
    final leaving = [
      for (final c in _all)
        if (_capsules.isLeaving(c)) c,
    ];
    if (!_spec.inPlace) {
      paired.addAll(
        _pair(
          layout,
          leaving,
          (c) => _capsules.item(c).rect,
          skip: {...paired.keys, ...replaced},
        ),
      );
    }
    final resolved = [
      for (var k = 0; k < layout.length; k++)
        if (paired[k] case final existing?)
          existing
        else
          _Capsule(
            layout[k].id,
            layout[k].segment,
            anonymous: layout[k].anonymous,
          ),
    ];
    for (var k = 0; k < layout.length; k++) {
      if (resolved[k].anonymous) resolved[k].id = layout[k].id;
      // One that comes back carries nothing: its items fade on their own.
      // Nor does one that stands with other items than it came with: a new one
      // would show whole with it, and fade in only once it rests.
      if (resolved[k].part == _Part.carries &&
              paired.containsKey(k) &&
              _itemsChanged(resolved[k], layout[k].items) ||
          _capsules.isLeaving(resolved[k]) && resolved[k].apart) {
        resolved[k].part = _Part.fades;
      }
    }
    final liveIds = {for (final c in resolved) c.id};
    for (final c in _all) {
      if (!resolved.contains(c) && liveIds.contains(c.id)) {
        c.id = GlassBarDepartedId(c.id);
      }
    }
    final capsuleOf = {
      for (var k = 0; k < layout.length; k++)
        for (final item in layout[k].items) item.id: resolved[k],
    };
    var turns = false;
    if (toward != null) {
      _keepDrift(t, commit: true, staying: {...resolved, ...capsuleOf.keys});
      turns = _leanOn(
        t,
        toward,
        {
          for (var k = 0; k < layout.length; k++) resolved[k]: layout[k].rect,
        },
        capsuleOf,
        commit: true,
      );
      _toward = toward;
    }
    for (final c in {..._all, ...resolved}) {
      if (!_capsules.contains(c) || _there(_capsules, c)) {
        c.look = _specOf(c.segment);
      }
    }
    _pass = _Pass(
      layoutOf: {
        for (var k = 0; k < layout.length; k++) resolved[k]: layout[k],
      },
      capsuleOf: capsuleOf,
      swaps: _swaps(layout, paired),
      froms: {
        for (final capsule in from) ...{
          capsule.id: capsule.rect,
          for (final item in capsule.items) item.id: item.rect,
        },
        for (final capsule in layout)
          if (origins[capsule.id] case final from?) ...{
            capsule.id: from,
            for (final item in capsule.items)
              item.id: _within(item.rect, capsule.rect, from),
          },
      },
      // Where no capsule moves none is planned, and the items change in those
      // that stand.
      ways: {
        for (final c in resolved)
          if (_capsules.contains(c)) c: _Stays(_capsules.item(c).rect.center),
      },
    );
    _capsules.layout(t, {
      for (var k = 0; k < layout.length; k++) resolved[k]: layout[k].rect,
    }, animation: _spec.frameAnimation);
    _items.layout(t, {
      for (final c in layout)
        for (final item in c.items) item.id: item.rect,
    }, animation: _spec.contentAnimation);
    for (final MapEntry(key: id, value: c) in capsuleOf.entries) {
      (_known[id] ??= _Item(c)).capsule = c;
    }
    _pass = null;
    for (final id in _items.ids) {
      final item = _known[id];
      if (item == null || item.look != null) continue;
      item
        ..look = _specOf(item.capsule.segment)
        ..comes = !_items.isLeaving(id);
    }
    _goOn(t, drawn);
    return turns;
  }

  // Whether [id] shows whole, so that another look of its coming or going
  // changes nothing.
  static bool _there(LayoutMotion layout, Object id) =>
      (layout.presence(id) - 1).abs() < MotionRest.opacity;

  // Has every item go on from how it was [drawn].
  void _goOn(double t, Map<Object, BarItemFrame> drawn) {
    _itemsGoOn(t, drawn);
    for (final id in _turned.keys) {
      if (_unseen.contains(id) != _fadesOut(id)) _turnOn(t, id);
    }
  }

  void _itemsGoOn(double t, Map<Object, BarItemFrame> drawn) {
    for (final MapEntry(key: id, value: was) in drawn.entries) {
      if (_stood.contains(id) || _cut.contains(id)) continue;
      final item = _known[id];
      if (item == null) continue;
      final still = item.rest?.still ?? false;
      final dipped = item.dip != null || still;
      item.dip = null;
      // One that goes in a place of its own takes it along when it turns back.
      if (_frameOf(id) case final now?
          when _alike(was, now) && !(still && !now.leaving)) {
        continue;
      }
      _dropRest(item);
      final gone = !_items.contains(id);
      if (gone && item.left == null) continue;
      final capsule = item.capsule;
      final now = _frameOf(id)!;
      final leaving = _goes(id);
      // Whether it comes or goes as its capsule does, where that stands.
      final along =
          capsule.apart &&
          (!leaving ||
              !_capsules.contains(capsule) ||
              _capsules.isLeaving(capsule));
      var by = was.center - now.center;
      if (by.distance < MotionRest.length) by = Offset.zero;
      final dips = _spec.inPlace && by != Offset.zero && !leaving && along;
      if (dips) {
        item.dip = (
          at: was.center,
          presence: was.presence,
          from: _capsules.presence(capsule).clamp(0.0, 1.0),
        );
        by = Offset.zero;
      }
      if (!dips && _alike(was, now)) continue;
      item.rest = (
        presence: dips ? 0 : was.presence - now.presence,
        scale: was.scale - now.scale,
        blur: was.blur - now.blur,
        by: by,
        still: by != Offset.zero && leaving && (dipped || _spec.inPlace),
        left: own(MotionValue<double>(1, converter: MotionConverter.opacity))
          ..animate(
            t,
            0,
            animation: along ? _spec.frameAnimation : _spec.contentAnimation,
            // One that was going already does not wait anew.
            delay: was.leaving && leaving
                ? 0
                : along
                ? _spec.segmentDelay
                : _spec.contentDelay,
          ),
      );
    }
  }

  /// Has [item] go over to what draws its new capsule after the change at [t]:
  /// to the bar, or to a menu that holds the capsule and fades its look of it.
  /// It fades out of the one and into the other as glass goes in place, so that
  /// no part of it goes at once, however far the menu's look has faded.
  void handOver(double t, Object item, {required bool toBar}) {
    final share = _handed[item] ??= own(
      MotionValue<double>(
        toBar ? 0 : 1,
        converter: MotionConverter.opacity,
      ),
    );
    share.animate(
      t,
      toBar ? 1 : 0,
      animation: _spec.frameAnimation,
      delay: _spec.segmentDelay,
    );
  }

  /// How much of [item] the bar draws while it changes hands ([handOver]), a
  /// menu's look the rest, or null where one of the two draws all of it.
  double? handedOf(Object item) {
    final t = now;
    return _handed[item]?.valueAt(t).clamp(0.0, 1.0);
  }

  /// The items that change hands now ([handOver]).
  Iterable<Object> get handed => followed(_handed.keys);

  /// The menu let go of what it held, or took hold of it: nothing changes hands
  /// any longer.
  void endHandOver() => _dropHanded((_, _) => true);

  void _dropHanded(
    bool Function(Object item, MotionValue<double> share) drops,
  ) => _handed.removeWhere((item, share) {
    if (!drops(item, share)) return false;
    disown(share);
    return true;
  });

  /// Has [item] dissolve, with the change at [t], into what another page shows
  /// in it: that comes in as the items of the change do, and what the item
  /// showed goes by the rest. An item that fades out where it was and in where
  /// it goes takes the one along and brings the other.
  void turn(double t, Object item) {
    if (_turned.remove(item) case final shown?) disown(shown);
    _turned[item] = own(
      MotionValue<double>(0, converter: MotionConverter.opacity),
    );
    _turnOn(t, item);
  }

  // Has [item] go over from as far as it is ([turn]) with the change at [t].
  // One that fades out where it was keeps that until nothing of it shows, and
  // goes on from there with a change that has it stay.
  void _turnOn(double t, Object item) {
    final shown = _turned[item]!;
    if (_fadesOut(item)) {
      _unseen.add(item);
      shown.snap(t, shown.valueAt(t));
      return;
    }
    _unseen.remove(item);
    shown.animate(
      t,
      1,
      animation: _spec.contentAnimation,
      delay: _spec.contentDelay,
    );
  }

  /// How much of what [item] shows now has come in ([turn]), or null once all
  /// of it has.
  double? turnOf(Object item) {
    final t = now;
    final shown = _turned[item];
    if (shown == null) return null;
    return _unseen.contains(item) && !_fadesOut(item)
        ? 1
        : shown.valueAt(t).clamp(0.0, 1.0);
  }

  /// Whether [item] still fades out where it was, to fade in where it goes from
  /// the half of the change on ([BarTransition.inPlace]).
  bool fadesOut(Object item) => followed(_fadesOut(item));

  static bool _alike(BarItemFrame a, BarItemFrame b) =>
      (a.center - b.center).distance < MotionRest.length &&
      (a.presence - b.presence).abs() < 1e-3 &&
      (a.scale - b.scale).abs() < 1e-3 &&
      (a.blur - b.blur).abs() < 1e-3;

  void _dropRest(_Item item) {
    if (item.rest?.left case final left?) disown(left);
    item.rest = null;
  }

  // Which of two items comes first along their capsule, across a bar's row or
  // down a column.
  static int _along((Object, Rect) a, (Object, Rect) b) {
    final across = a.$2.left.compareTo(b.$2.left);
    return across != 0 ? across : a.$2.top.compareTo(b.$2.top);
  }

  /// Where the items that change in place meet: in a capsule that
  /// continues with as many items as before, of which some stay where
  /// they stand in its row, an item that takes the place of one that
  /// leaves appears where that one stood, and the one that leaves fades
  /// where the new one stands - a button whose icon changed, beside
  /// buttons that did not. Keyed by both items' ids.
  Map<Object, Offset> _swaps(
    List<GlassBarCapsuleLayout> layout,
    Map<int, _Capsule> paired,
  ) {
    final out = <Object, Offset>{};
    for (final MapEntry(key: k, value: capsule) in paired.entries) {
      final before = [
        for (final MapEntry(key: id, value: item) in _known.entries)
          if (item.capsule == capsule && !_goes(id)) (id, _items.laidOut(id)!),
      ]..sort(_along);
      final after = [
        for (final item in layout[k].items) (item.id, item.rect),
      ]..sort(_along);
      if (before.length != after.length) continue;
      final was = {for (final (id, _) in before) id};
      final now = {for (final (id, _) in after) id};
      final swaps = <Object, Offset>{};
      var stays = false;
      var inOrder = true;
      for (var i = 0; i < before.length; i++) {
        final (old, from) = before[i];
        final (next, to) = after[i];
        if (old == next) {
          stays = true;
        } else if (now.contains(old) || was.contains(next)) {
          inOrder = false;
        } else {
          swaps[next] = from.center;
          swaps[old] = to.center;
        }
      }
      if (stays && inOrder) out.addAll(swaps);
    }
    return out;
  }

  Map<Object, LayoutPlan> _planCapsules(LayoutChange change) {
    final pass = _pass;
    if (change.animation == null || pass == null) return const {};
    final animation = _spec.frameAnimation;
    final entries = change.entries;
    final survivors = {
      for (final MapEntry(:key, :value) in entries.entries)
        if (value case final LayoutStaying staying) key as _Capsule: staying,
    };
    (_Capsule, Rect)? nearestSurvivor(
      Object? segment,
      Offset from, {
      required bool after,
    }) {
      (_Capsule, Rect)? best;
      var distance = double.infinity;
      for (final MapEntry(key: c, value: entry) in survivors.entries) {
        if (c.segment != segment) continue;
        final d = (entry.to.center - from).distance;
        if (d < distance) {
          distance = d;
          best = (c, after ? entry.to : entry.shown);
        }
      }
      return best;
    }

    final plans = <Object, LayoutPlan>{};
    final ways = <_Capsule, _Way>{
      for (final MapEntry(key: c, value: entry) in survivors.entries)
        c: _Stays(entry.shown.center),
    };
    final hosts = <_Capsule>{};
    final birthSegments = <Object?>{};
    final pulses = <_Capsule, Size>{};
    for (final MapEntry(:key, value: entry) in entries.entries) {
      if (entry is! LayoutEntering || entry.shown != null) continue;
      final c = key as _Capsule;
      final to = entry.to;
      if (_replaces(c.segment)) {
        final BarTransition(:frameAnimation, :segmentDelay, :appearsAtOnce) =
            _spec.toolbar!;
        if (appearsAtOnce) {
          ways[c] = _Stays(to.center);
          plans[c] = const LayoutPlan();
        } else {
          c.part = _Part.carries;
          ways[c] = const _Comes();
          plans[c] = LayoutPlan(
            animation: frameAnimation,
            delay: segmentDelay,
            origin: pass.froms[pass.layoutOf[c]!.id],
          );
        }
        continue;
      }
      final (host, source) =
          nearestSurvivor(c.segment, to.center, after: false) ??
          (null, Rect.zero);
      if (host != null && _fits(to.size, source)) {
        final box = _inside(to.size, to.center, source);
        ways[c] = _Grows(box.center);
        hosts.add(host);
        birthSegments.add(c.segment);
        plans[c] = LayoutPlan(
          animation: animation,
          delay: _spec.frameDelay,
          origin: _shrunk(box),
        );
        pulses[c] = to.size;
      } else {
        c.part = _spec.grows ? _Part.fades : _Part.carries;
        ways[c] = const _Comes();
        plans[c] = _spec.appearsAtOnce
            ? const LayoutPlan()
            : LayoutPlan(
                animation: animation,
                delay: _spec.segmentDelay,
                origin: pass.froms[pass.layoutOf[c]?.id],
              );
      }
    }
    for (final MapEntry(:key, value: entry) in entries.entries) {
      if (entry is! LayoutLeaving) continue;
      final c = key as _Capsule;
      if (_replaces(c.segment)) {
        c.left = null;
        ways[c] = const _Goes();
        plans[c] = const LayoutPlan();
        continue;
      }
      final here = entry.shown.center;
      final size = entry.from.size;
      final (host, sink) =
          nearestSurvivor(c.segment, here, after: true) ?? (null, Rect.zero);
      if (host == null || !_fits(size, sink)) {
        c
          ..part = _spec.inPlace || !_spec.grows ? _Part.carries : _Part.fades
          ..left = entry.from;
        ways[c] = const _Goes();
        plans[c] = LayoutPlan(animation: animation, delay: _spec.segmentDelay);
        continue;
      }
      final box = _inside(size, here, sink);
      c.left = Rect.fromCenter(
        center: box.center,
        width: size.width,
        height: size.height,
      );
      ways[c] = _Shrinks(box.center);
      hosts.add(host);
      plans[c] = LayoutPlan(
        animation: animation,
        delay: _spec.frameDelay,
        destination: _shrunk(box),
        restDistance: () => _landing,
      );
    }
    for (final MapEntry(:key, value: entry) in entries.entries) {
      if (entry is LayoutLeaving || plans.containsKey(key)) {
        continue;
      }
      final c = key as _Capsule;
      final target = pass.layoutOf[c]!;
      final moves = _capsules.laidOut(c) != target.rect;
      if (_replaces(c.segment)) {
        plans[c] = LayoutPlan(
          animation: _spec.toolbar!.frameAnimation,
          delay: _spec.toolbar!.frameDelay,
        );
        continue;
      }
      final changed = hosts.contains(c) || _itemsChanged(c, target.items);
      plans[c] = LayoutPlan(
        animation: animation,
        delay: entry is LayoutEntering && c.apart
            ? _spec.segmentDelay
            : birthSegments.contains(c.segment) && moves
            ? _spec.birthStaggerDelay
            : _spec.frameDelay,
      );
      if (changed) pulses[c] = target.rect.size;
    }
    for (final MapEntry(key: c, value: size) in pulses.entries) {
      _startPulse(c, size, change.time);
    }
    _pass = pass.withWays(ways);
    return plans;
  }

  // Finer than the visible rest: the device replacement replay keeps the
  // remaining capsules' centers within 1.2 pt rms only when a shrunk
  // capsule is dropped at a 0.05 pt landing or later (0.1 pt gives 1.31).
  static const double _landing = 0.05;

  bool _itemsChanged(_Capsule capsule, List<GlassBarItemLayout> items) {
    final next = {for (final i in items) i.id};
    final before = [
      for (final id in _items.ids)
        if (identical(_known[id]?.capsule, capsule) &&
            (!_items.isLeaving(id) || next.contains(id)))
          id,
    ];
    if (before.length != items.length) return true;
    for (var k = 0; k < items.length; k++) {
      if (before[k] != items[k].id) return true;
    }
    return false;
  }

  Map<Object, LayoutPlan> _planItems(LayoutChange change) {
    final pass = _pass;
    if (change.animation == null || pass == null) return const {};
    final plans = <Object, LayoutPlan>{};
    for (final MapEntry(key: id, value: entry) in change.entries.entries) {
      final segment = (pass.capsuleOf[id] ?? _known[id]?.capsule)?.segment;
      final BarTransition(
        contentAnimation: animation,
        contentDelay: delay,
        :frameDelay,
      ) = _specOf(
        segment,
      );
      switch (entry) {
        case LayoutLeaving() when _replaces(segment):
          _known[id]?.left = null;
          _cut.add(id);
          plans[id] = const LayoutPlan();
        case LayoutLeaving(:final from, :final shown):
          final c = _known[id]?.capsule;
          if (pass.ways[c] is _Goes) {
            // Its glass keeps its course as it goes, so what stands on it does.
            _known[id]?.left = from;
            plans[id] = LayoutPlan(animation: animation, delay: delay);
            continue;
          }
          final end = inOwnLook
              ? shown.center
              : pass.swaps[id] ??
                    switch (pass.ways[c]) {
                      _Shrinks(:final into) => into,
                      _ => pass.layoutOf[c]?.rect.center,
                    } ??
                    shown.center;
          final left = Rect.fromCenter(
            center: end,
            width: from.width,
            height: from.height,
          );
          _known[id]?.left = left;
          plans[id] = LayoutPlan(
            animation: animation,
            delay: delay,
            destination: left,
          );
        case LayoutEntering(:final to, shown: null):
          final way = pass.ways[pass.capsuleOf[id]];
          if (way is _Comes) {
            plans[id] = switch (pass.froms[id]) {
              final from? => LayoutPlan(
                animation: animation,
                delay: delay,
                origin: from,
              ),
              null => const LayoutPlan(),
            };
            continue;
          }
          final start = inOwnLook || _replaces(segment)
              ? to.center
              : pass.swaps[id] ??
                    switch (way) {
                      _Stays(:final from) => from,
                      _Grows(:final at) => at,
                      _ => to.center,
                    };
          plans[id] = LayoutPlan(
            animation: animation,
            delay: delay,
            origin: Rect.fromCenter(
              center: start,
              width: to.width,
              height: to.height,
            ),
          );
        case LayoutEntering() || LayoutStaying()
            when _replacing.containsKey(pass.capsuleOf[id]?.id):
          _cut.add(id);
          plans[id] = pass.ways[pass.capsuleOf[id]] is _Comes
              ? LayoutPlan(
                  animation: animation,
                  delay: delay,
                  origin: pass.froms[id],
                )
              : const LayoutPlan();
        case LayoutEntering() || LayoutStaying():
          plans[id] = _spec.inPlace
              ? const LayoutPlan()
              : LayoutPlan(animation: animation, delay: frameDelay);
      }
    }
    return plans;
  }

  void _snap(double t, List<GlassBarCapsuleLayout> layout) {
    _dropDrift();
    for (final MapEntry(key: c, value: pulse) in _pulses.entries) {
      disown(pulse.w);
      disown(pulse.h);
      unschedule((#swell, c));
      unschedule((#swellW, c));
      unschedule((#swellH, c));
    }
    _pulses.clear();
    _known.values.forEach(_dropRest);
    final capsules = [
      for (final c in layout) _Capsule(c.id, c.segment, anonymous: c.anonymous),
    ];
    _capsules.layout(t, {
      for (var k = 0; k < layout.length; k++) capsules[k]: layout[k].rect,
    }, animation: Spring.immediate);
    _items.layout(t, {
      for (final c in layout)
        for (final item in c.items) item.id: item.rect,
    }, animation: Spring.immediate);
    _known.clear();
    for (var k = 0; k < layout.length; k++) {
      for (final item in layout[k].items) {
        _known[item.id] = _Item(capsules[k]);
      }
    }
    _turned.removeWhere((id, shown) {
      if (_known.containsKey(id)) return false;
      disown(shown);
      return true;
    });
  }

  /// The capsules at the current time, leaving ones included.
  List<BarCapsuleFrame> get capsules => [
    for (final c in _all) _capsuleFrame(c),
  ];

  /// The capsule [item] stands in at the current time, or null when it stands
  /// in none.
  BarCapsuleFrame? capsuleOf(Object item) {
    final _ = now;
    final capsule = _known[item]?.capsule;
    return capsule != null && _capsules.contains(capsule)
        ? _capsuleFrame(capsule)
        : null;
  }

  BarCapsuleFrame _capsuleFrame(_Capsule c) {
    final drawn = _drawn(c);
    return BarCapsuleFrame(
      c.id,
      drawn,
      laidOutSize: (_capsules.laidOut(c) ?? c.left ?? drawn).size,
      leaving: _capsules.isLeaving(c),
      segment: c.segment,
      opacity: c.apart ? _capsules.presence(c).clamp(0.0, 1.0) : 1,
      apart: c.apart,
    );
  }

  /// The swell of a capsule that appears or leaves in place, per axis.
  Offset _apartScale(_Capsule c) {
    if (!c.apart) return const Offset(1, 1);
    final rest = 1 - _capsules.presence(c);
    final target = _capsules.laidOut(c) ?? c.left;
    if (target == null) return const Offset(1, 1);
    return Offset(
      1 + (c.look.pulseScaleFor(target.width) - 1) * rest,
      1 + (c.look.pulseScaleFor(target.height) - 1) * rest,
    );
  }

  Rect _drawn(_Capsule c) {
    var rect = _capsules.item(c).rect;
    final model = _capsules.laidOut(c);
    final pulse = _pulses[c];
    if (pulse != null && model != null) {
      rect = Rect.fromCenter(
        center: rect.center,
        width: rect.width + (pulse.w.valueAt(now) - 1) * model.width,
        height: rect.height + (pulse.h.valueAt(now) - 1) * model.height,
      );
    }
    final toward = _driftTo[c];
    if (toward != null && !_capsules.isLeaving(c) && _drift != 0) {
      rect = Rect.lerp(rect, toward, _drift)!;
    }
    final apart = _apartScale(c);
    return Rect.fromCenter(
      center: rect.center,
      width: math.max(0, rect.width * apart.dx),
      height: math.max(0, rect.height * apart.dy),
    );
  }

  /// The items at the current time, leaving ones included.
  List<BarItemFrame> get items => [
    for (final id in _drawnIds)
      if (itemFrame(id) case final frame?) frame,
  ];

  BarItemFrame? _frameOf(Object id) {
    final item = _known[id];
    if (item == null) return null;
    final capsule = item.capsule;
    final present = _capsules.contains(capsule);
    final rest = item.rest;
    final leaving = _goes(id);
    final box = _boxOf(id);
    final riding = present && !_capsules.isLeaving(capsule);
    final p = _items.presence(id);
    final look = item.look ?? _spec;
    var center =
        box.center + (riding && !leaving ? _driftOf(capsule) : Offset.zero);
    var scale =
        lerpDouble(look.appearScale, 1, p)! *
        (present ? _pulseAt(capsule).height : 1);
    var presence = p.clamp(0.0, 1.0);
    var blur = math.max<double>(0, look.appearBlur * (1 - p));
    if (capsule.apart) {
      final q = _capsules.presence(capsule);
      final f = _apartScale(capsule);
      final origin =
          (present ? _capsules.item(capsule).rect : capsule.left)?.center ??
          center;
      center =
          origin +
          Offset(
            (center.dx - origin.dx) * f.dx,
            (center.dy - origin.dy) * f.dy,
          );
      // A capsule that carries its items shows them at its own presence,
      // swell and blur alone; one that goes out of a capsule that comes shows
      // at its own alone.
      if (capsule.part == _Part.carries) {
        scale = f.dy;
        presence = q.clamp(0.0, 1.0);
        blur = capsule.look.appearBlur * (1 - q).clamp(0.0, 1.0);
      } else {
        scale *= f.dy;
        if (!leaving || !riding) presence *= q.clamp(0.0, 1.0);
        blur = math.max(blur, capsule.look.appearBlur * (1 - q));
      }
      if (item.dip case (:final at, presence: final before, from: _)?) {
        final way = _dipOf(item)!;
        if (way < 0.5) center = at;
        presence = way < 0.5 ? before * (1 - 2 * way) : 2 * way - 1;
      }
    }
    final frame = BarItemFrame(
      id,
      center: center,
      size: (_items.laidOut(id) ?? box).size,
      drawn: box.size,
      scale: math.max(0, scale),
      presence: presence,
      blur: blur,
      leaving: leaving,
      way: _wayOf(item, id),
    );
    return rest == null ? frame : _wearing(frame, rest);
  }

  // How far [item] is on its way out of where it was and into where it goes,
  // gone at the half, or null where it does not change its place so.
  double? _dipOf(_Item item) {
    final _Item(:capsule, :dip) = item;
    if (dip == null || !capsule.apart) return null;
    if (dip.from >= 1) return 1;
    final presence = _capsules.presence(capsule).clamp(0.0, 1.0);
    return ((presence - dip.from) / (1 - dip.from)).clamp(0.0, 1.0);
  }

  // Whether [id] still fades out where it was.
  bool _fadesOut(Object id) => switch (_known[id]) {
    final item? => (_dipOf(item) ?? 1) < 0.5,
    null => false,
  };

  BarItemFrame _wearing(BarItemFrame frame, _Rest rest) {
    final left = rest.left.valueAt(now);
    return BarItemFrame(
      frame.id,
      center: frame.center + rest.by * (rest.still ? 1 : left),
      size: frame.size,
      drawn: frame.drawn,
      scale: math.max(0, frame.scale + rest.scale * left),
      presence: (frame.presence + rest.presence * math.max(0, left)).clamp(
        0.0,
        1.0,
      ),
      blur: math.max(0, frame.blur + rest.blur * left),
      leaving: frame.leaving,
      way: frame.way,
      aside: frame.aside,
    );
  }

  BarItemWay? _wayOf(_Item item, Object id) {
    final _Item(:capsule, :comes) = item;
    if (capsule.part == _Part.carries) return null;
    final progress = math.min(
      _items.presence(id),
      capsule.apart ? _capsules.presence(capsule) : 1.0,
    );
    if (progress == 1 && !_goes(id)) return null;
    final present = _capsules.contains(capsule);
    return (
      progress: progress,
      comes: comes,
      place:
          _boxOf(id).center +
          (present && !_goes(id) ? _driftOf(capsule) : Offset.zero),
      swell: present ? _pulseAt(capsule).height : 1,
    );
  }

  /// The middle of the box the item [id] comes to rest in, or null where it
  /// goes to none.
  Offset? restOf(Object id) {
    final _ = now;
    return _items.laidOut(id)?.center;
  }

  /// The frame of the item [id], or null when it is not in the bar.
  BarItemFrame? itemFrame(Object id) {
    if (!_stands(id)) return null;
    final item = _known[id];
    // One that has gone with its capsule is no longer in the bar.
    if (item == null ||
        item.rest == null &&
            item.capsule.apart &&
            !_capsules.contains(item.capsule)) {
      return null;
    }
    return _frameOf(id);
  }

  /// The frame of the capsule [id], or null when it is not in the bar.
  BarCapsuleFrame? capsuleFrame(Object id) {
    for (final c in _all) {
      if (c.id == id) return _capsuleFrame(c);
    }
    return null;
  }
}
