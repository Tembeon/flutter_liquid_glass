import 'dart:math' as math;
import 'dart:ui';

import 'package:apple_liquid_glass/src/motion/animation/animation.dart';
import 'package:apple_liquid_glass/src/motion/animation/converter.dart';
import 'package:apple_liquid_glass/src/motion/animation/motion.dart';
import 'package:apple_liquid_glass/src/motion/animation/pose.dart';
import 'package:apple_liquid_glass/src/motion/animation/rect.dart';
import 'package:apple_liquid_glass/src/motion/animation/rest.dart';
import 'package:apple_liquid_glass/src/motion/animation/value.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Alignment;

/// The motion of a keyed layout, pure: feed it layouts at explicit times
/// and read where each item is drawn.
///
/// `MotionLayout` is its screen host; a bar, a list or a test drives it
/// directly. Each item is a rect on an animation per axis (its center,
/// width and height) and a presence from 0 to 1 that takes it from the pose
/// its plan gives it while absent to its own look. [layout] plans every
/// change through [planner]: items that moved head to their new rects,
/// items that arrived enter and items that left stay drawn while they
/// leave, then go. Each item's rect rests within its plan's
/// [LayoutPlan.restDistance] ([MotionRest.length] by default) and its
/// presence within [MotionRest.opacity].
///
/// See also:
///
///  * `MotionLayout`, its host for the children of a widget.
///  * `SliverMotionList`, its host for a lazy list.
///  * [LayoutPlanner], which says how each change animates.
final class LayoutMotion({
  /// Plans each change of layout.
  var LayoutPlanner planner = const LayoutPlanner.flip(),
  super.clock,
}) extends Motion {
  /// Creates a layout motion that plans its changes with [planner], on
  /// [clock] (`MotionClock.instance` when null).
  this;

  final Map<Object, _Slot> _slots = {};
  bool _laidOut = false;

  // How far from the end of the layout its end is drawn, and how far the scroll
  // over the items stands from where it goes, each as the center of a rect that
  // moves as theirs do. Held, they wait for the next [layout] to say how they
  // go there.
  ({MotionRect drawn, MotionRect scrolled})? _end;
  bool _endHeld = false;

  int _dropped = 0;

  @override
  String toString() => '${describeIdentity(this)}(planner: $planner)';

  // The items whose leave a host holds: once they leave they stay until the
  // host ends the leave, however long their own takes.
  final Set<Object> _heldLeaves = {};

  // Debug only: ids asked for before they were laid out, checked at the
  // next layout, and every id ever laid out, so that an id that has gone
  // is not taken for one that never was.
  final Set<Object> _debugAsked = {};
  final Set<Object> _debugSeen = {};

  void _debugAsk(Object id) {
    if (!_slots.containsKey(id)) _debugAsked.add(id);
  }

  void _debugCheckAsked() {
    final unknown = _debugAsked.where((id) => !_debugSeen.contains(id));
    for (final id in unknown) {
      final key = _debugSeen
          .whereType<ValueKey<Object?>>()
          .where((key) => key.value == id)
          .firstOrNull;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: FlutterError.fromParts([
            ErrorSummary(
              'LayoutMotion was asked for $id, which it never laid out.',
            ),
            ErrorDescription(
              'A layout knows its items by the ids its host gives them; '
              "MotionLayout's documentation says which ids it gives its "
              'children.',
            ),
            if (key != null)
              ErrorHint('It lays out $key: ask for the key, not its value.')
            else
              ErrorHint('It lays out ${_slots.keys.take(3).join(', ')}.'),
          ]),
          library: 'apple_liquid_glass',
          context: ErrorDescription('while checking a LayoutMotion'),
        ),
      );
    }
    _debugAsked.clear();
  }

  // The item [id] for someone who asks about it: a selection that asks follows
  // the motion ([now]), or it would miss a layout that moves where the item
  // belongs while the item is still drawn where it was.
  _Slot? _asked(Object id) {
    final _ = now;
    return _slots[id];
  }

  /// The keys of the items drawn, those leaving included.
  Iterable<Object> get ids {
    final _ = now;
    return _slots.keys;
  }

  /// Whether [id] is drawn.
  bool contains(Object id) => _asked(id) != null;

  /// Whether [id] left the layout and is drawn until its leave ends.
  bool isLeaving(Object id) => _asked(id)?.leaving ?? false;

  /// Where layout put [id], or null before its first layout.
  ///
  /// In debug mode an [id] the next [layout] does not have either, and
  /// never had, is reported as an error: `MotionLayout` knows its children
  /// by their keys, not by the values in them.
  Rect? laidOut(Object id) {
    if (kDebugMode) _debugAsk(id);
    return hostLaidOut(id);
  }

  /// Where [id] is drawn now: its animated rect and the pose its presence
  /// gives it; a rect of zero before its first layout.
  ///
  /// An unknown [id] is reported as for [laidOut].
  LayoutItem item(Object id) {
    if (kDebugMode) _debugAsk(id);
    return hostItem(id);
  }

  /// How present [id] is as its animation has it, overshoot included: 0 for
  /// an item that enters or has gone, 1 for one that is there.
  double presence(Object id) => _asked(id)?.presence.valueAt(now) ?? 0;

  /// Whether [id]'s presence rests where it heads, within
  /// [MotionRest.opacity].
  bool presenceRests(Object id) {
    final presence = _asked(id)?.presence;
    return presence == null || presence.settledAt(now);
  }

  /// Moves [id]'s drawn frame to [rect] at [t]: with [snap] it rests there
  /// for the next [layout] to move on, otherwise it keeps its target and
  /// springs back with its current velocity.
  void placeItem(double t, Object id, Rect rect, {bool snap = false}) {
    advance(t);
    final slot = _slots[id];
    if (slot == null || slot.leaving) return;
    if (snap) {
      slot.placed = true;
      slot.frame.snap(t, rect);
    } else {
      slot.frame.setPresentation(
        t,
        rect,
        velocity: slot.frame.velocityAt(t),
      );
    }
    changed();
  }

  /// Moves [id] by [offset] at [t], where layout put it and its whole course
  /// with it ([MotionRect.shift]), keeping its velocity and the time its
  /// motion has left: for an item whose place follows something that moves
  /// frame after frame, as a field kept above the keyboard. An item that left
  /// goes on leaving from there.
  void shiftItem(double t, Object id, Offset offset) {
    advance(t);
    final slot = _slots[id];
    if (slot == null || offset == Offset.zero) return;
    final at = slot.frame.valueAt(t);
    slot.frame.shift(at, at.shift(offset));
    slot.model = slot.model?.shift(offset);
    changed();
  }

  /// Puts [id] at [rect] in the layout at [t], its whole course with it, sizes
  /// included, keeping its velocity and the time its motion has left: for an
  /// item whose box follows one that changes its size frame after frame, as a
  /// field in a column that gets narrower, or that its host moved by itself.
  /// One that rests stands at [rect] at once.
  ///
  /// The next [layout] moves the item from there, also as it leaves or comes
  /// back. Does nothing for an [id] the layout does not have.
  void refitItem(double t, Object id, Rect rect) {
    final slot = _slots[id];
    final from = slot?.model;
    if (slot == null || from == null || rect == from) return;
    advance(t);
    slot.frame.refit(t, from, rect);
    slot.model = rect;
    changed();
  }

  /// Draws [id] at [rect] from [t] until [releaseItem], whatever the layouts in
  /// between do: they move where it belongs, not where it is drawn, as a row
  /// held under a finger while the rows around it make room.
  ///
  /// Call it again to move the held item.
  void holdItem(double t, Object id, Rect rect) {
    advance(t);
    final slot = _slots[id];
    if (slot == null || slot.leaving) return;
    slot.held = true;
    slot.frame.snap(t, rect);
    changed();
  }

  /// Whether [id] is held by [holdItem].
  bool isHeld(Object id) => _asked(id)?.held ?? false;

  /// Lets go of [id] at [t]: it moves from where it is drawn to where the
  /// layout put it on [animation], or jumps there when [animation] is null.
  void releaseItem(double t, Object id, {MotionAnimation? animation}) {
    advance(t);
    final slot = _slots[id];
    if (slot == null || !slot.held) return;
    slot.held = false;
    final to = slot.model;
    if (to != null) {
      if (animation == null) {
        slot.frame.snap(t, to);
      } else {
        slot.frame.retarget(t, to, animation: RectAnimation.all(animation));
      }
    }
    changed();
  }

  /// Drops [id] at once, without a leave: for a host whose item went out
  /// of view, as a lazy list's row scrolls away.
  void forget(Object id) {
    if (!_slots.containsKey(id)) return;
    _drop(id);
    changed();
  }

  /// Whether [id] rests where it is drawn.
  bool itemRests(Object id) {
    final slot = _asked(id);
    if (slot == null) return true;
    return slot.frame.settledAt(now) && slot.presence.settledAt(now);
  }

  /// The union of the rects where the items that do not leave are drawn.
  Rect get bounds {
    final t = now;
    Rect? union;
    for (final slot in _slots.values) {
      if (slot.leaving) continue;
      final rect = slot.frame.valueAt(t);
      union = union == null ? rect : union.expandToInclude(rect);
    }
    return union ?? Rect.zero;
  }

  /// Shows the items at [rects], by key, from time [t], and returns the
  /// change it planned, or null when nothing changed.
  ///
  /// The change moves on [animation] unless [planner]
  /// has an animation of its own; with neither it jumps, except that an
  /// item in flight keeps its course, moved by its change of layout. An
  /// immediate [animation], such as `withoutAnimation`'s, makes every item
  /// jump whatever the planner's; the first layout puts every item in
  /// place, unless [planner] has it appear ([LayoutPlanner.appears]). An item
  /// missing
  /// from [rects] leaves on its plan, or goes at once when the change jumps
  /// or it was never laid out; one that comes back while it leaves enters
  /// again from where it is drawn. With [arrived], an entering item not in
  /// it came into view, not into the data, and is put in place at once, as is
  /// every item of [still].
  /// Under Reduce Motion an item enters and leaves with its absent pose's
  /// opacity alone. With a [delay] in seconds every item that moves keeps
  /// its course that long first, on top of its plan's own delay.
  LayoutChange? layout(
    double t,
    Map<Object, Rect> rects, {
    MotionAnimation? animation,
    Set<Object>? arrived,
    Set<Object> still = const {},
    double delay = 0,
  }) {
    final change = _layout(
      t,
      rects,
      animation: animation,
      arrived: arrived,
      still: still,
      delay: delay,
    );
    if (kDebugMode) _debugCheckAsked();
    return change;
  }

  LayoutChange? _layout(
    double t,
    Map<Object, Rect> rects, {
    required MotionAnimation? animation,
    required Set<Object>? arrived,
    required Set<Object> still,
    required double delay,
  }) {
    advance(t);
    final jumps = _jumps(animation);
    final carry = animation == null && !jumps;
    final moving = _movingOn(animation);
    _laidOut = true;
    final entries = <Object, LayoutEntry>{};
    var changed = false;
    for (final MapEntry(key: id, value: to) in rects.entries) {
      final slot = _slots[id];
      if (slot == null) {
        entries[id] = LayoutEntering(to: to);
        changed = true;
        continue;
      }
      final returning = slot.leaving || slot.presence.target != 1;
      if (returning || slot.placed || slot.model != to) changed = true;
      final shown = slot.frame.valueAt(t);
      entries[id] = returning
          ? LayoutEntering(to: to, shown: shown)
          : LayoutStaying(from: slot.model!, to: to, shown: shown);
    }
    for (final MapEntry(key: id, value: slot) in _slots.entries.toList()) {
      if (rects.containsKey(id)) continue;
      if (slot.leaving && !jumps) continue;
      changed = true;
      if (!_keepsLeaving(slot, moving)) {
        _drop(id);
        continue;
      }
      entries[id] = LayoutLeaving(
        from: slot.model!,
        shown: slot.frame.valueAt(t),
      );
    }
    if (!changed) {
      _endTo(t, animation: moving, delay: delay);
      return null;
    }
    final leaving = {
      if (!jumps)
        for (final MapEntry(key: id, value: slot) in _slots.entries)
          if (!entries.containsKey(id)) id: slot.frame.target,
    };
    final change = LayoutChange(
      time: t,
      entries: entries,
      leaving: leaving,
      animation: moving,
    );
    final plans = planner.plan(change);
    LayoutPlan? endPlan;
    var end = double.negativeInfinity;
    for (final MapEntry(key: id, value: entry) in entries.entries) {
      final scrolledIn =
          arrived != null && entry is LayoutEntering && !arrived.contains(id);
      final plan = scrolledIn || still.contains(id)
          ? const LayoutPlan()
          : plans[id] ?? LayoutPlan(animation: moving);
      _place(
        id,
        entry,
        plan,
        t,
        jumps: jumps,
        carry: carry,
        wait: delay,
        cornerOf: (id) => (rects[id] ?? _slots[id]?.model)?.topLeft,
      );
      if (plan.animation == null) continue;
      // The end goes with the last item that is there, the furthest from
      // where the layout starts, or with those that leave where none is.
      final at = switch (entry) {
        LayoutStaying(:final to) || LayoutEntering(:final to) =>
          math.max(to.right, -to.left) + math.max(to.bottom, -to.top),
        LayoutLeaving() => double.negativeInfinity,
      };
      if (endPlan != null && at < end) continue;
      endPlan = plan;
      end = at;
    }
    for (final id in leaving.keys) {
      if (plans[id] case LayoutPlan(
        :final animation?,
        :final destination?,
        :final rectAnimation,
        delay: final wait,
      )) {
        _slots[id]!.frame.retarget(
          t,
          destination,
          animation: rectAnimation ?? RectAnimation.all(animation),
          delay: wait + delay,
        );
      }
    }
    _endTo(
      t,
      animation: endPlan?.animation ?? moving,
      rectAnimation: endPlan?.rectAnimation,
      delay: delay + (endPlan?.delay ?? 0),
    );
    return change;
  }

  void _holdEnd(double t, Offset by) {
    advance(t);
    final (:drawn, scrolled: _) = _end ??= (
      drawn: own(MotionRect(Rect.zero)),
      scrolled: own(MotionRect(Rect.zero)),
    );
    drawn.shift(Rect.zero, Rect.zero.shift(by));
    _endHeld = true;
  }

  void _aimScroll(double t, Offset by) {
    advance(t);
    final scrolled = _end?.scrolled;
    if (scrolled == null) return;
    scrolled.shift(Rect.zero, Rect.zero.shift(by));
    if (!_endHeld) scrolled.aim(t, Rect.zero);
  }

  void _endTo(
    double t, {
    required MotionAnimation? animation,
    required double delay,
    RectAnimation? rectAnimation,
  }) {
    final end = _end;
    if (end == null || !_endHeld) return;
    _endHeld = false;
    for (final lag in [end.drawn, end.scrolled]) {
      if (animation == null) {
        lag.snap(t, Rect.zero);
        continue;
      }
      lag.retarget(
        t,
        Rect.zero,
        animation: rectAnimation ?? RectAnimation.all(animation),
        delay: delay,
      );
    }
  }

  // Whether the items of the next layout come into an empty one and the
  // planner shows them come.
  bool get _appearing => planner.appears && _slots.isEmpty;

  bool _jumps(MotionAnimation? animation) =>
      (!_laidOut && !_appearing) ||
      (animation?.resolve(reduceMotion: traits.reduceMotion).isImmediate ??
          false);

  MotionAnimation? _movingOn(MotionAnimation? animation) => _jumps(animation)
      ? null
      : planner.animation ?? animation ?? (_appearing ? Spring.smooth : null);

  static bool _keepsLeaving(_Slot slot, MotionAnimation? moving) =>
      moving != null && slot.model != null;

  void _place(
    Object id,
    LayoutEntry entry,
    LayoutPlan plan,
    double t, {
    required bool jumps,
    required bool carry,
    required double wait,
    required Offset? Function(Object id) cornerOf,
  }) {
    final animation = jumps ? null : plan.animation;
    final moves = animation != null;
    final delay = plan.delay + wait;
    void frameTo(_Slot slot, Rect to) => slot.frame.retarget(
      t,
      to,
      animation: plan.rectAnimation ?? RectAnimation.all(animation!),
      delay: delay,
    );
    void presenceTo(_Slot slot, double presence) => slot.presence.animate(
      t,
      presence,
      animation: animation!,
      delay: delay,
    );
    void maskOf(_Slot slot) {
      final LayoutPlan(:mask, :maskAlong) = plan;
      if (!moves || mask == null) {
        slot.mask = null;
        return;
      }
      final corner = maskAlong == null ? null : cornerOf(maskAlong);
      slot.mask = _Mask(
        mask,
        along: corner == null ? null : (id: maskAlong!, from: corner),
      );
    }

    switch (entry) {
      case LayoutEntering(:final to):
        final existing = _slots[id];
        final slot = existing ?? _own(id, plan.origin ?? to);
        slot
          ..leaving = false
          ..leave = null
          ..placed = false
          ..restDistance = plan.restDistance
          ..model = to;
        slot.absent = plan.absent.wornUnder(traits);
        maskOf(slot);
        if (!moves) {
          slot.frame.snap(t, to);
          slot.presence.snap(t, 1);
          return;
        }
        if (existing == null) {
          slot.presence.snap(t, 0);
        }
        if (existing != null || plan.origin != null) frameTo(slot, to);
        presenceTo(slot, 1);
      case LayoutStaying(:final from, :final to):
        final slot = _slots[id]!;
        slot.restDistance = plan.restDistance;
        // What hides the rest of it on its way in goes along to its new place,
        // and shows it at the old one until it has left that; one that has come
        // to rest has none left.
        final mask = _masked(slot, t) ? slot.mask : null;
        slot.mask = moves
            ? mask?.movedOn(to.topLeft - from.topLeft, cornerOf)
            : null;
        final origin = plan.origin ?? from;
        if (from == to && origin == from && !slot.placed) return;
        slot
          ..placed = false
          ..model = to;
        if (slot.held) return;
        if (moves) {
          slot.frame.shift(from, origin);
          frameTo(slot, to);
        } else if (!carry || slot.frame.settledAt(t)) {
          slot.frame.snap(t, to);
        } else {
          slot.frame.refit(t, from, to);
        }
      case LayoutLeaving():
        final slot = _slots[id]!;
        slot
          ..leaving = true
          ..leave = moves ? (animation: animation, delay: delay) : null;
        slot.restDistance = plan.restDistance;
        slot.absent = plan.absent.wornUnder(traits);
        maskOf(slot);
        final destination = plan.destination;
        if (!moves) {
          slot.presence.snap(t, 0);
        } else {
          if (destination != null) frameTo(slot, destination);
          presenceTo(slot, 0);
        }
    }
  }

  _Slot _own(Object id, Rect rect) {
    final slot = _Slot(rect);
    own(slot.frame);
    own(slot.presence);
    _slots[id] = slot;
    if (kDebugMode) _debugSeen.add(id);
    return slot;
  }

  // Whether [slot] still hides under its mask at [t]: while it is on its way,
  // or what the mask goes along with is.
  bool _masked(_Slot slot, double t) {
    final mask = slot.mask;
    if (mask == null) return false;
    if (!slot.frame.settledAt(t)) return true;
    final along = _slots[mask.along?.id];
    return along != null && !along.frame.settledAt(t);
  }

  void _endHeldLeave(Object id) {
    if (!(_slots[id]?.leaving ?? false)) return;
    _drop(id);
    changed();
  }

  void _drop(Object id) {
    final slot = _slots.remove(id);
    if (slot == null) return;
    _dropped++;
    disown(slot.frame);
    disown(slot.presence);
  }

  @override
  void didAdvance(double t) {
    // What took the mask along may move again, with nothing left to hide.
    for (final slot in _slots.values) {
      if (slot.mask != null && !_masked(slot, t)) slot.mask = null;
    }
    final gone = [
      for (final MapEntry(:key, :value) in _slots.entries)
        if (value.leaving &&
            !_heldLeaves.contains(key) &&
            value.presence.target == 0 &&
            value.presence.settledAt(t) &&
            value.frame.settledAt(t))
          key,
    ];
    gone.forEach(_drop);
  }
}

final class _Slot(Rect rect) {
  this {
    frame = MotionRect(
      rect,
      restDistance: () => restDistance?.call() ?? MotionRest.length,
    );
  }

  late final MotionRect frame;
  final MotionValue<double> presence = MotionValue<double>(
    1,
    converter: MotionConverter.opacity,
  );
  MotionPose absent = MotionPose.identity;
  _Mask? mask;
  Rect? model;
  ValueGetter<double>? restDistance;
  bool leaving = false;
  LayoutLeave? leave;
  bool held = false;

  /// Whether the frame rests where [LayoutMotion.placeItem] put it, for the
  /// next layout to move on, also one that has the item where it was.
  bool placed = false;
}

// Where an item shows while it is on its way, and the item that takes this
// [along], with the corner layout put that one at then.
final class const _Mask(
  final Rect rect, {
  required final ({Object id, Offset from})? along,
}) {
  _Mask shift(Offset by) => _Mask(
    rect.shift(by),
    along: switch (along) {
      null => null,
      (:final id, :final from) => (id: id, from: from + by),
    },
  );

  // The mask of an item that layout sends [by] on: it shows at its old place
  // until it has left that. What takes the mask along may go another way.
  _Mask movedOn(Offset by, Offset? Function(Object id) cornerOf) {
    final along = this.along;
    final corner = along == null ? null : cornerOf(along.id);
    if (along == null || corner == null) {
      return _Mask(rect.expandToInclude(rect.shift(by)), along: null);
    }
    final gone = corner - along.from;
    return _Mask(
      rect.shift(gone).expandToInclude(rect.shift(by)),
      along: (id: along.id, from: corner),
    );
  }

  Rect at(Offset? Function(Object id) drawnCornerOf) => switch (along) {
    null => rect,
    (:final id, :final from) => rect.shift((drawnCornerOf(id) ?? from) - from),
  };
}

/// What a layout host asks its motion: whether an item that left stays
/// drawn while it leaves, and [LayoutMotion.laidOut] and
/// [LayoutMotion.item] without the debug check.
@internal
extension LayoutMotionHosting on LayoutMotion {
  /// Whether a layout given [animation] that leaves [id] out keeps it
  /// drawn while it leaves, as [layout] decides.
  bool keepsLeaving(Object id, MotionAnimation? animation) {
    final slot = _slots[id];
    return slot != null &&
        LayoutMotion._keepsLeaving(slot, _movingOn(animation));
  }

  /// How many items have gone since the motion was made: what tells a host
  /// that one did.
  int get dropped {
    final _ = now;
    return _dropped;
  }

  /// Whether a layout given [animation] moves what it changes.
  bool moves(MotionAnimation? animation) => _movingOn(animation) != null;

  /// How far from where layout puts it the end of the items is drawn: what a
  /// host whose length follows its items adds to it.
  Offset get endLag {
    final _ = now;
    return _end?.drawn.valueAt(now).center ?? Offset.zero;
  }

  /// How far the scroll over the items stands from where it goes, since they
  /// have become too few for it to stay: their host scrolls back by it.
  Offset get scrollLag {
    final _ = now;
    return _end?.scrolled.valueAt(now).center ?? Offset.zero;
  }

  /// The end of the items stands [by] further from where it was drawn at
  /// [t], where it stays until the next [LayoutMotion.layout] sends it after
  /// the last of them.
  void holdEnd(double t, Offset by) => _holdEnd(t, by);

  /// The end of the items is reckoned to stand [by] further from where it is
  /// drawn at [t] than before: it goes there from where it is, on the springs
  /// it moves on.
  void aimEnd(double t, Offset by) {
    advance(t);
    _end?.drawn
      ?..shift(Rect.zero, Rect.zero.shift(by))
      ..aim(t, Rect.zero);
  }

  /// The scroll over the items goes [by] further back from where it stands at
  /// [t], with their end: held as [holdEnd] holds that, or on the springs it
  /// moves on.
  void aimScroll(double t, Offset by) => _aimScroll(t, by);

  /// The scroll over the items stays where it stands at [t], whatever is left
  /// of its way back.
  void stopScroll(double t) {
    advance(t);
    _end?.scrolled.snap(t, Rect.zero);
  }

  /// Moves every item by [by] at [t], where layout put it and its whole
  /// course with it, as [LayoutMotion.shiftItem] moves one: for a host whose
  /// coordinates move under its items, as a list's do when rows come or go
  /// before those in view.
  void shiftAll(double t, Offset by) {
    advance(t);
    for (final slot in _slots.values) {
      final at = slot.frame.valueAt(t);
      slot.frame.shift(at, at.shift(by));
      slot.model = slot.model?.shift(by);
      slot.mask = slot.mask?.shift(by);
    }
  }

  /// [id], which the last layout had no place for, stood at [rect] in it: for a
  /// host that lays out only what shows, as an item comes into view that was
  /// there all along. The next [LayoutMotion.layout] moves it from there as one
  /// that stayed. With [beside], an item that moves, it is on its way as that
  /// one is, and keeps to [edge] of it, or has only a [share] of its way to go.
  void stood(
    double t,
    Object id,
    Rect rect, {
    Object? beside,
    Alignment edge = Alignment.center,
    double share = 1,
  }) {
    advance(t);
    final slot = _own(id, rect)..model = rect;
    final other = _slots[beside];
    if (other == null || share == 0 || other.frame.settledAt(t)) return;
    slot.restDistance = other.restDistance;
    slot.frame.goAlong(t, other.frame, to: rect, edge: edge, share: share);
  }

  /// [id] turns to [rect] at [t] on the springs it moves on, as one whose place
  /// was reckoned and is laid out now.
  void aim(double t, Object id, Rect rect) {
    final slot = _slots[id];
    if (slot == null || slot.model == rect) return;
    advance(t);
    slot
      ..frame.aim(t, rect)
      ..model = rect;
  }

  /// [laidOut] without the check, for a host that asks about children its
  /// layouts may leave out, such as rows scrolled out of a sliver.
  Rect? hostLaidOut(Object id) => _asked(id)?.model;

  /// Whether [id], once it leaves, stays until its host ends the leave
  /// rather than when its own leave ends: from [holds] true until false.
  /// Ended while [id] leaves, it goes at once. A change that jumps still
  /// takes it out at once.
  void holdLeave(Object id, {required bool holds}) {
    if (holds) {
      _heldLeaves.add(id);
    } else if (_heldLeaves.remove(id)) {
      _endHeldLeave(id);
    }
  }

  /// [item] without the check, as [hostLaidOut].
  LayoutItem hostItem(Object id) {
    final slot = _asked(id);
    if (slot == null) return const LayoutItem(rect: Rect.zero);
    final rect = slot.frame.valueAt(now);
    final mask = _masked(slot, now)
        ? slot.mask!.at((id) => _slots[id]?.frame.valueAt(now).topLeft)
        : null;
    final absent = slot.absent;
    final p = absent.isIdentity
        ? 1.0
        : slot.presence.valueAt(now).clamp(0.0, 1.0);
    if (p == 1) return LayoutItem(rect: rect, mask: mask, leave: slot.leave);
    return LayoutItem(
      rect: rect,
      pose: MotionPose.lerp(absent, MotionPose.identity, p)!,
      mask: mask,
      leave: slot.leave,
    );
  }
}

/// Plans how a change of layout animates.
///
/// A planner is pure.
///
/// See also:
///
///  * [LayoutMotion], which asks it about every change.
///  * [LayoutChange], what it is asked about.
///  * [LayoutPlan], what it answers for an item.
abstract base class const LayoutPlanner() {
  /// Creates a planner.
  this;

  /// Moves each item from where it was drawn to where layout puts it, an
  /// entering item from the pose [insert] and a leaving one into the pose
  /// [remove] (fading in and out by default, as SwiftUI does), on
  /// [animation] or on the change's when [animation] is null.
  ///
  /// With a [stagger] in seconds the items that enter in one change set out
  /// that long after one another, in layout order; many of them share 0.6 s,
  /// so that the last one never waits longer. The others move and leave at
  /// once. With [appears] the items of the first layout enter too
  /// ([LayoutPlanner.appears]):
  ///
  /// ```dart
  /// MotionLayout(
  ///   planner: const LayoutPlanner.flip(
  ///     appears: true,
  ///     stagger: 0.05,
  ///     insert: MotionPose(offset: Offset(0, 24), opacity: 0),
  ///   ),
  ///   layoutBuilder: (context, children) => Column(children: children),
  ///   children: cards,
  /// )
  /// ```
  const factory LayoutPlanner.flip({
    MotionAnimation? animation,
    MotionPose insert,
    MotionPose remove,
    double stagger,
    bool appears,
  }) = _FlipPlanner;

  /// The animation every change moves on, or null to move on the change's
  /// own (a transaction's).
  MotionAnimation? get animation => null;

  /// Whether items that come into an empty layout enter as [plan] says: those
  /// of its first layout, and those that arrive once data has loaded or a
  /// filter lets some through again.
  ///
  /// False by default: the first layout puts every item in place, and a later
  /// one follows its transaction. When true the items enter on [animation],
  /// else on the change's animation, else on [Spring.smooth], so they come in
  /// without a `withSpring` around the build. `withoutAnimation` still puts
  /// them in place.
  ///
  /// SwiftUI: a `transition` started from `onAppear`.
  bool get appears => false;

  /// The plan of each item of [change], by key.
  ///
  /// An item without a plan moves on the change's animation and wears no
  /// pose while absent.
  Map<Object, LayoutPlan> plan(LayoutChange change);
}

final class const _FlipPlanner({
  @override final MotionAnimation? animation,
  final MotionPose insert = _fade,
  final MotionPose remove = _fade,
  final double stagger = 0,
  @override final bool appears = false,
}) extends LayoutPlanner {
  this
    : assert(
        stagger >= 0,
        'LayoutPlanner.flip: stagger is the seconds between two children, 0 or '
        'more, not $stagger.',
      );

  static const _fade = MotionPose(opacity: 0);

  // The longest an entering item waits for those before it, however many
  // there are. Chosen, not measured.
  static const double _longestWait = 0.6;

  @override
  Map<Object, LayoutPlan> plan(LayoutChange change) {
    final last = change.entries.values.whereType<LayoutEntering>().length - 1;
    final step = last > 0 ? math.min(stagger, _longestWait / last) : 0.0;
    var entered = 0;
    return {
      for (final MapEntry(:key, :value) in change.entries.entries)
        key: switch (value) {
          LayoutEntering() => LayoutPlan(
            animation: change.animation,
            delay: step * entered++,
            absent: insert,
          ),
          LayoutLeaving() => LayoutPlan(
            animation: change.animation,
            absent: remove,
          ),
          LayoutStaying() => LayoutPlan(animation: change.animation),
        },
    };
  }

  @override
  String toString() =>
      'LayoutPlanner.flip(animation: $animation, insert: $insert, '
      'remove: $remove'
      '${stagger == 0 ? '' : ', stagger: $stagger'}'
      '${appears ? ', appears: true' : ''})';
}

/// One item of a [LayoutChange]: it arrived ([LayoutEntering]), stayed
/// ([LayoutStaying]) or left ([LayoutLeaving]).
///
/// See also:
///
///  * [LayoutChange], which lists the entries of one layout.
///  * [LayoutPlanner], which plans each of them.
@immutable
sealed class const LayoutEntry();

/// An item that arrived in a change, or came back while it left.
///
/// See also:
///
///  * [LayoutStaying], an item that stayed.
///  * [LayoutLeaving], an item that left.
final class const LayoutEntering({
  /// Where layout puts the item now.
  required final Rect to,

  /// Where an item coming back was drawn when the change came, or null for
  /// one that arrived fresh: what a planner pairing items by where they
  /// show reads.
  final Rect? shown,
}) extends LayoutEntry {
  /// Describes an item that arrived.
  this;
}

/// An item that was there before and is still there.
///
/// See also:
///
///  * [LayoutEntering], an item that arrived.
///  * [LayoutLeaving], an item that left.
final class const LayoutStaying({
  /// Where layout put the item before.
  required final Rect from,

  /// Where layout puts the item now.
  required final Rect to,

  /// Where the item was drawn when the change came.
  required final Rect shown,
}) extends LayoutEntry {
  /// Describes an item that stayed.
  this;
}

/// An item that left in a change.
///
/// See also:
///
///  * [LayoutEntering], an item that arrived.
///  * [LayoutStaying], an item that stayed.
final class const LayoutLeaving({
  /// Where layout put the item before.
  required final Rect from,

  /// Where the item was drawn when the change came.
  required final Rect shown,
}) extends LayoutEntry {
  /// Describes an item that left.
  this;
}

/// What one layout did to the items of a [LayoutMotion].
///
/// See also:
///
///  * [LayoutEntry], one item of it.
///  * [LayoutPlanner.plan], which reads it.
@immutable
final class const LayoutChange({
  /// The time of the change, in seconds.
  required final double time,

  /// Every item laid out, by key, and the items that left: an item whose
  /// rect did not change stays with [LayoutStaying.from] equal to its
  /// [LayoutStaying.to] and keeps its course.
  required final Map<Object, LayoutEntry> entries,

  /// The items that left in an earlier change and are still on their way out,
  /// by key, and where each is headed.
  ///
  /// One without a plan keeps its course; the [LayoutPlan.destination] of one
  /// that has a plan sends it on, as a row that others slide over goes along
  /// as they are sent further.
  final Map<Object, Rect> leaving = const {},

  /// The animation of the change (the planner's or a transaction's), or
  /// null when it jumps.
  final MotionAnimation? animation,
}) {
  /// Describes a change of layout.
  this;
}

/// How one item of a change animates.
///
/// See also:
///
///  * [LayoutPlanner], which makes the plans.
///  * [MotionPose], what an absent item wears.
@immutable
final class const LayoutPlan({
  /// The animation of the presence and, without [rectAnimation], of the
  /// rect: a spring, or a curve as a UIView animation of a duration moves
  /// its layers; null jumps.
  final MotionAnimation? animation,

  /// The animations of the rect's center, width and height, when they
  /// differ from [animation]; the item jumps without [animation] all the
  /// same.
  final RectAnimation? rectAnimation,

  /// Seconds the item keeps its course before it moves.
  final double delay = 0,

  /// Where an entering item starts, instead of where layout puts it.
  ///
  /// For an item that stays, where its place before the change is now,
  /// instead of [LayoutStaying.from]: the item goes along there at once, with
  /// the course it is on, and moves to its new place from there. Give it
  /// where what holds the items took them along in the frame of the change.
  final Rect? origin,

  /// Where a leaving item goes while it leaves, instead of staying where
  /// it was laid out.
  final Rect? destination,

  /// The pose the item wears while absent: an entering item starts in it
  /// and a leaving one ends in it.
  final MotionPose absent = MotionPose.identity,

  /// The distance, in logical pixels, within which the item's rect rests,
  /// asked each time rest is; [MotionRest.length] when it is null. A leaving
  /// item goes once its presence and its rect both rest, so a finer
  /// [restDistance] keeps an item that shrinks into a [destination] drawn
  /// until it lands.
  final ValueGetter<double>? restDistance,

  /// Where, in the layout's rects, an entering or leaving item shows until
  /// it rests: what lies outside is hidden, as UIKit's hiding mask reveals
  /// rows sliding out from under a row; null shows it all.
  final Rect? mask,

  /// The id of an item that takes the [mask] along: until both rest, the mask
  /// stands as far from its place as that item is drawn from where layout puts
  /// it. So a row slides out from under one that moves itself. Null keeps the
  /// mask in its place.
  final Object? maskAlong,
}) {
  /// Describes how an item animates.
  this;
}

/// What an item leaves a [LayoutMotion] on: the animation its plan gave it and
/// the seconds it waits first.
///
/// See also:
///
///  * [LayoutItem.leave], which tells it.
typedef LayoutLeave = ({MotionAnimation animation, double delay});

/// Where an item of a [LayoutMotion] is drawn: the rect its animations have
/// in the layout's coordinates, and the pose its presence gives it.
///
/// See also:
///
///  * [LayoutMotion.item], which answers one.
///  * [MotionPose], the look it carries.
@immutable
final class const LayoutItem({
  /// Where the item's animations have it, size included.
  required final Rect rect,

  /// The pose the item wears on [rect], about its center; its
  /// `offsetFraction` is of the box that wears it.
  final MotionPose pose = MotionPose.identity,

  /// Where the item shows, in the layout's coordinates, while its plan's
  /// [LayoutPlan.mask] hides the rest; null shows it all.
  final Rect? mask,

  /// What an item that has left the layout goes on, null while it is there: a
  /// child that draws a leave of its own moves on it, as what closes up behind
  /// it does.
  final LayoutLeave? leave,
}) {
  /// Describes where an item is drawn.
  this;

  @override
  bool operator ==(Object other) =>
      other is LayoutItem &&
      other.rect == rect &&
      other.pose == pose &&
      other.mask == mask &&
      other.leave == leave;

  @override
  int get hashCode => Object.hash(rect, pose, mask, leave);

  @override
  String toString() => 'LayoutItem(rect: $rect, pose: $pose, mask: $mask)';
}
