import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/surfaces.dart' show debugPaintFlatGlassApart;
import 'package:apple_liquid_glass/widgets.dart' show GlassSegmentedControl;
import 'package:apple_liquid_glass_test/src/tester.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/rendering.dart'
    show LiquidGlassGroundLayer;

part 'continuity_cuts.dart';
part 'continuity_draws.dart';

/// Reads what each frame of a test draws, and names what jumped: what stands,
/// fades, blurs or is colored far from where the frame before had it while the
/// frames around it do not move it as fast.
///
/// ```dart
/// final probe = GlassContinuityProbe(tester);
/// await probe.pump(2);
/// await tester.tap(find.text('Show more'));
/// await probe.pump(60);
/// expect(probe.takeJumps(), isEmpty);
/// ```
///
/// Speed is no jump: a step counts against the two frames before it and the two
/// after it. Nor is what the package changes in one frame on purpose and
/// documents, such as a page control's dots or a badge. What the app cuts on
/// purpose the test states: a frame that may change anything at once, as one
/// that swaps the page's content, is pumped with `cut: true`, and what always
/// cuts, such as a price that is replaced, goes in [cuts].
///
/// It paints the render tree once more a frame, into a canvas that writes down
/// each draw with the transforms, clips, opacities and blurs over it. What a
/// frame moves without painting it again, as a `CustomPainter` that hears of
/// its place too late, it reads as it was painted last. It sees what Flutter's
/// widgets and the package's draw, not the pixels of a shader or a platform
/// view. A keyboard hides what lies under it, as on a device:
/// `raiseGlassKeyboard` raises one, or the bottom of the view's insets.
///
/// UIKit has none: one films the screen and steps through it.
///
/// See also:
///
///  * [GlassTester.settleMotion], which waits for the motion to end.
///  * `GlassFrameWorkTester.watchFrameWork`, what the frames cost.
final class GlassContinuityProbe(
  /// The tester whose view it reads.
  final WidgetTester tester,
) {
  /// Creates a probe that has read no frame yet.
  this;

  final _draws = _Draws();
  final List<_Frame> _frames = [];
  final List<GlassJump> _jumps = [];
  int _reducedUntil = -1;

  /// How far a draw moves in one frame before the step is looked at, in
  /// points.
  static const double _still = 6;

  /// How many times faster than the frames around it a step is a jump.
  static const double _faster = 2.5;

  static const _searchField = '_SearchFieldLook';

  /// How far content scrolls while the text of a search field under a bar's
  /// titles fades, in points.
  static const double _folds = 8.8;

  /// Whether the app makes a jump on purpose: [takeJumps] leaves it out.
  bool Function(GlassJump jump)? cuts;

  /// Pumps [count] frames, [step] apart, and reads each.
  ///
  /// With [cut] the first of them may change anything at once, as it draws what
  /// the test did before it: the steps into it are not held, those after are.
  Future<void> pump(
    int count, {
    Duration step = glassPumpStep,
    bool cut = false,
  }) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(step);
      sample(step: step, cut: cut && i == 0);
    }
  }

  /// Reads the frame a test has just pumped itself, [step] after the last one.
  ///
  /// The frame of a [cut] may change anything at once. [driven] is how far a
  /// finger went in it, in points, and with it what it holds.
  void sample({
    Duration step = glassPumpStep,
    bool cut = false,
    double driven = 0,
  }) {
    final ratio = tester.view.devicePixelRatio;
    final keyboard = tester.view.viewInsets.bottom / ratio;
    final window = tester.view.physicalSize / ratio;
    final root = tester.binding.renderViews.firstWhere(
      (view) => view.flutterView == tester.view,
    );
    final items = _draws.frame(
      root.child,
      window: window,
      keyboard: keyboard,
    );
    final frame = _Frame(
      _frames.isEmpty ? 0 : _frames.last.index + 1,
      step.inMicroseconds / 16000,
      items,
      _draws.scrolled,
      cut: cut,
      driven: driven,
      window: window,
      keyboard: keyboard,
    );
    // What was under way as Reduce Motion went off ends as it began.
    if (_reduced) _reducedUntil = frame.index + 60;
    if (_frames.isNotEmpty) frame.follow(_frames.last);
    _frames.add(frame);
    if (_frames.length >= 4) _judge(_frames.length - 3);
    if (_frames.length > 6) _frames.removeAt(0);
  }

  bool get _reduced {
    if (tester.platformDispatcher.accessibilityFeatures.disableAnimations) {
      return true;
    }
    for (final element in find.byType(Navigator).evaluate()) {
      final media = element.getInheritedWidgetOfExactType<MediaQuery>();
      if (media?.data.disableAnimations ?? false) return true;
    }
    return false;
  }

  /// What the last frame sampled drew, a line a draw, to look into a jump.
  Iterable<String> get drawn => _frames.isEmpty
      ? const []
      : _frames.last.items.map((item) {
          final color = item.values.skip(8).map((v) => v.toStringAsFixed(2));
          return '${item.name}: ${item.look} color ${color.join(' ')}';
        });

  /// The number of the last frame sampled.
  int get frame => _frames.isEmpty ? -1 : _frames.last.index;

  /// Judges the frames that waited for those after them, and returns every
  /// jump so far, forgetting them.
  List<GlassJump> takeJumps() {
    for (final back in [2, 1]) {
      final at = _frames.length - back;
      if (at > 0) _judge(at);
    }
    final jumps = [..._jumps];
    _jumps.clear();
    if (_frames.length > 1) _frames.removeRange(0, _frames.length - 1);
    return jumps;
  }

  bool _cutAfter(int at) => at + 1 < _frames.length && _frames[at + 1].cut;

  // Whether the clip over [item] in frame [at] went far more than in the frames
  // around it.
  bool _clipJumps(_Item item, int at) {
    if (_cutUnseen(item, at)) return false;
    double speed(_Item? item) =>
        item?.was == null ? 0 : item!.clipped / math.max(item.time, 1);
    final (was, next) = (item.was, item.next);
    var around = math.max(speed(was), speed(was?.was));
    if (at + 1 < _frames.length) around = math.max(around, speed(next));
    if (at + 2 < _frames.length && !_frames[at + 2].cut) {
      around = math.max(around, speed(next?.next));
    }
    // An edge that a finger holds goes as far as the finger.
    final frame = _frames[at];
    final step = item.was == null ? 0.0 : item.clipped - frame.driven;
    return step / math.max(frame.time, 1) > math.max(around * _faster, _still);
  }

  // Whether what the clip of [item] showed or hid in frame [at] lay under
  // something solid, in the frame that shows it. What it showed goes along with
  // it, as in a list that moves.
  bool _cutUnseen(_Item item, int at) {
    final was = item.was;
    if (was == null) return false;
    bool under(_Item item, _Item other, List<_Item> frame) => _beside(
      item.shown,
      other.shown.shift(item.bounds.topLeft - other.bounds.topLeft),
    ).every((part) => frame.any((over) => over.covers(item, part)));
    return under(item, was, _frames[at].items) &&
        under(was, item, _frames[at - 1].items);
  }

  // What of [rect] is not in [of], in up to four parts, but for slivers.
  static Iterable<Rect> _beside(Rect rect, Rect of) {
    final both = rect.intersect(of);
    return [
      if (both.isEmpty)
        rect
      else ...[
        Rect.fromLTRB(rect.left, rect.top, both.left, rect.bottom),
        Rect.fromLTRB(both.right, rect.top, rect.right, rect.bottom),
        Rect.fromLTRB(both.left, rect.top, both.right, both.top),
        Rect.fromLTRB(both.left, both.bottom, both.right, rect.bottom),
      ],
    ].where((part) => part.width > _still && part.height > _still);
  }

  void _judge(int at) {
    final frame = _frames[at];
    final last = _frames[at - 1];
    if (frame.cut) return;

    final keyboard = (frame.keyboard - last.keyboard).abs();
    final (gone, replaced) = (frame.gone(last), frame.replaced(last));
    final barItems = frame.barItems.intersection(last.barItems);
    final menuBars = {...frame.menuBars, ...last.menuBars};

    void jump(_Item item, String what, String how, double from, double to) {
      final found = GlassJump._(frame.index, item.name, what, from, to, how);
      if (_packageCuts(
        found,
        reduced: found.frame < _reducedUntil,
        ends: item.ends,
        fades: item.alpha < (item.was?.alpha ?? 0),
        scaled: item.scaledIn(frame.window),
        time: frame.time,
        seen: item.seen,
        menu: frame.menu || last.menu,
        inGlass: frame.items.any(
          (other) => other.was != null && other.isGlassAround(item),
        ),
        replaced: item.zooms.any(replaced.contains),
        landed: item.zooms.any(gone.contains) && item.moved < 1,
        inBarItem: barItems.contains(item.barItem),
        besideMenu: menuBars.contains(item.bar),
      )) {
        return;
      }
      if (!(cuts?.call(found) ?? false)) _jumps.add(found);
    }

    for (final item in frame.items) {
      final was = item.was;
      if (was == null) {
        // The first step of a fade is no longer than those after it, but for a
        // long frame's.
        final next = item.next;
        if (!item.taken &&
            item.cutIn(frame.items, last.items, (item) => item.was) &&
            !item.passes(
              (next?.went ?? Offset.zero) * -_faster,
              frame.driven,
            ) &&
            !item.uncovered &&
            (next == null ||
                item.weight / math.max(frame.time / 2, 1) >
                        (next.weight - item.weight).abs() * _faster &&
                    // Or brings it most of the way, and it goes on.
                    !(frame.time > 2 && next.weight - item.weight > 0.02))) {
          jump(item, 'appears', 'at ${item.look}', 0, item.alpha);
        }
        continue;
      }
      if (!item.shows && !was.shows) continue;
      // The start of a spring looks like a jump until its next frames are read.
      if (_cutAfter(at)) continue;
      for (final (i, (name, sharp)) in _Item.channels.indexed) {
        // Through a blur that leaves nothing to see, what counts is how much of
        // it comes to show.
        final comes =
            i == _Item._blur &&
            (item.values[i] - was.values[i]).abs() > sharp &&
            math.min(item.clear, was.clear) < 0.3;
        double valueOf(_Item item) => comes ? item.clear : item.values[i];
        final still = comes ? 0.3 : sharp;
        final (from, to) = (valueOf(was), valueOf(item));
        // A path does not say its corners.
        if (name == 'radius' && (from == 0 || to == 0)) continue;
        var step = (to - from).abs();
        // What moves past the edge of its clip shows more of itself.
        // So does what lies in a scroll view that is resized.
        if (name == 'reveal') {
          step -= item.moved + item.scrolls;
          // So does what a keyboard uncovers, however fast it goes.
          step -= keyboard;
          // The edge of its clip passes a small thing in a frame or two: what
          // counts is how that edge goes.
          if (step > still && !_clipJumps(item, at)) continue;
        }
        if (i < 4) step -= frame.driven;
        // A search field folds away with the content under its bar, its text
        // over the first points of that, which a quick scroll takes in a frame.
        if (name == 'opacity' && item.name.contains(_searchField)) {
          step -= frame.scrolled.values.fold(frame.driven, math.max) / _folds;
        }
        // What stands on a keyboard goes up and down with it, as a list does
        // that it leaves more room than its rows take.
        if (name == 'top' || name == 'bottom') step -= keyboard;
        if (!(step > still)) continue;
        // What fades within more of the same is not seen to.
        if (name == 'opacity' &&
            item.inLike(
              frame.items,
              math.max(from, to),
              (item) => item.was,
            )) {
          continue;
        }
        // A far step of a finger takes a fade that had set off to its end.
        if (name == 'opacity' &&
            to < from &&
            frame.driven > _still &&
            (was.was?.alpha ?? from) - from > 0.05) {
          continue;
        }
        // One of two draws of an object that was drawn once goes out of the
        // other.
        if (name == 'opacity' && to < from && was.copied) continue;
        // One text that fades into the same in another look is all there.
        if (name == 'opacity' &&
            (item.withTwins(frame.items) - was.withTwins(last.items)).abs() <
                still) {
          continue;
        }
        // An edge past the clip, or the window's, in both frames is not seen.
        if (i < 4 && item.past(i) && was.past(i)) continue;
        // What it gives up or takes stays filled by the body it was one with.
        if (i < 4 &&
            math.min(item.shown.shortestSide, was.shown.shortestSide) >
                2 * GlassContinuityProbe._still &&
            GlassContinuityProbe._beside(
              was.shown,
              item.shown,
            ).every((part) => was.filledIn(frame.items, part)) &&
            GlassContinuityProbe._beside(
              item.shown,
              was.shown,
            ).every((part) => item.filledIn(last.items, part))) {
          continue;
        }
        // Where nearly nothing shows on one side, its fade says it all, unless
        // it is only out of sight there.
        if (i < 4 &&
            !(item.shows && was.shows) &&
            math.min(item.alpha, was.alpha) < 0.3) {
          continue;
        }
        // Nor is it seen to move under a page all but opaque.
        if (i < 4 && !(item.comesThrough || was.comesThrough)) continue;
        final speed = step / math.max(frame.time, 1);
        var (around, known) = (0.0, false);
        final way = valueOf(item) - valueOf(was);
        void near(_Item? a, _Item? b) {
          if (a == null || b == null) return;
          // What goes there and back in two frames is a flash of both, and
          // neither step says how the other moves.
          final next = valueOf(b) - valueOf(a);
          if (next * way < 0 && next.abs() > still) {
            known = true;
            return;
          }
          // A long frame says how fast it went on the whole, not at its start.
          final d =
              (valueOf(b) - valueOf(a)).abs() /
              (b.time > 2 ? b.time / 2 : math.max(b.time, 1));
          known = true;
          if (d > around) around = d;
        }

        // A row that has just come in went as its scroll view did.
        if (last.scrolled[item.scroller] case final by? when i < 4) {
          around = by / math.max(last.time, 1);
        }
        // One that has just come in went there as what goes along with it.
        if (i < 4 && was.was == null) {
          for (final other in frame.items) {
            if (other.was case final start? when start.was != null) {
              if (other.goesAlong(item, i, to - from)) {
                near(start.was, start);
              }
            }
          }
        }
        // What came in a long frame came as fast as that took it.
        if (name == 'opacity' && was.was == null && last.time > 2) {
          around = was.alpha / (last.time / 2);
          known = true;
        }
        // A page on its way back into a photo rides on what the photo scrolls
        // with, and is jolted as that is: Flutter's scroll stands still for a
        // frame as a finger lets go of it. The content itself is held.
        if (i < 4 && item.name.contains('_ZoomBox')) {
          for (final MapEntry(key: view, value: by) in frame.scrolled.entries) {
            around = math.max(
              around,
              (by - (last.scrolled[view] ?? by)).abs() /
                  math.max(frame.time, 1),
            );
          }
        }
        near(was.was, was);
        near(was.was?.was, was.was);
        final next = item.next;
        // A body that sets off as it grows may move one edge once: the others
        // say how it goes on. It lay still, or its scroll view carried it.
        final carried = last.scrolled[was.was?.scroller] ?? 0;
        final setsOff =
            i < 4 &&
            was.was != null &&
            (was.moved < 1 || (was.moved - carried).abs() < 1);
        void goesOn(_Item? a, _Item? b) {
          near(a, b);
          if (!setsOff || a == null || b == null || b.grown < _still) return;
          around = math.max(around, b.moved / math.max(b.time, 1));
        }

        if (at + 1 < _frames.length) {
          goesOn(item, next);
          // One that goes out of view next goes there as its scroll view does.
          final after = _frames[at + 1];
          if (after.scrolled[item.scroller] case final by?
              when i < 4 && next == null) {
            around = math.max(around, by / math.max(after.time, 1));
          }
          if (at + 2 < _frames.length && !_frames[at + 2].cut) {
            goesOn(next, next?.next);
          }
          // One that sets off past an edge and is gone goes on as what set off
          // with it.
          if (i < 4 && next == null) {
            for (final other in frame.items) {
              if (other.next != null && other.goesAlong(item, i, to - from)) {
                near(other, other.next);
              }
              // The look of a source that its page has covered by then goes on
              // as that page does.
              if (other.next != null && other.comesOver(item)) {
                goesOn(other, other.next);
              }
            }
          }
        }
        // Of what has just come or goes only half of the course is known, and
        // of what sets off in a long frame only its end: a spring is at its
        // fastest within that frame.
        final before = was.was;
        final half =
            before == null ||
            next == null ||
            frame.time > 2 &&
                (valueOf(was) - valueOf(before)).abs() < still / 6;
        final faster = half ? 2 * _faster : _faster;
        if (known && speed > still && speed > around * faster) {
          final course = [was.was, was, item, next]
              .map((at) => at == null ? '-' : valueOf(at).toStringAsFixed(2))
              .join(' ');
          jump(item, name, '$course at ${item.look}', from, to);
        }
      }
    }
    for (final item in last.items) {
      final before = item.was;
      if (item.next == null &&
          !item.given &&
          item.cutIn(last.items, frame.items, (item) => item.next) &&
          !item.passes(item.went * _faster, frame.driven) &&
          (before == null ||
              item.weight > (before.weight - item.weight).abs() * _faster) &&
          !item.scrolledOut(frame.scrolled[item.scroller] ?? 0) &&
          !item.carriedOut(last.items) &&
          // A long frame, or a far step of a finger, ends any fade that had set
          // off before it.
          !((frame.time > 2 || frame.driven > _still) &&
              before != null &&
              before.weight - item.weight > 0.05)) {
        jump(item, 'vanishes', 'at ${item.look}', item.alpha, 0);
      }
    }
  }
}

/// One step a [GlassContinuityProbe] found no motion for.
final class const GlassJump._(
  /// The number of the frame that drew it first, from 0 for the first sampled.
  final int frame,

  /// What jumped: the text it draws or the kind of draw, such as a fill, and in
  /// brackets the render object and the widgets it is in, the nearest first.
  final String widget,

  /// What of it jumped: a side (`left`, `top`, `right`, `bottom`), its
  /// `opacity`, its `blur`, the `radius` of its corners, a channel of its color
  /// (`red`, `green`, `blue`), how much of it its clips let through (`reveal`),
  /// or all of it, where it `appears` or `vanishes`.
  final String value,

  /// The [value] in the frame before, in points, or from 0 to 1 for an opacity
  /// or a color.
  final double from,

  /// The [value] in the frame that jumps.
  final double to,
  final String _course,
) {
  /// How far it jumped, in the unit of [from] and [to].
  double get size => (to - from).abs();

  @override
  String toString() => 'frame $frame: $value: $widget: $_course';
}

class _Frame(
  final int index,
  final double time,
  final List<_Item> items,

  /// How far each viewport scrolled in it, in points.
  final Map<Object, double> scrolled, {
  required final bool cut,
  required final double driven,
  required final Size window,

  /// How much of the window's bottom the keyboard is over.
  required final double keyboard,
}) {
  /// Whether a menu draws its glass in it.
  late final bool menu = items.any(
    (item) => item.kind == 'fill' && item.name.contains('MenuBackground'),
  );

  late final Set<RenderObject> _zooms = {
    for (final item in items) ...item.zooms,
  };

  /// The items of bars that show something in it.
  late final Set<RenderObject> barItems = {
    for (final item in items) ?item.barItem,
  };

  /// The bars that a menu it draws comes out of.
  late final Set<RenderObject> menuBars = {
    for (final item in items) ?_Item._menuBarOf[item.owner],
  };

  /// The pages and sheets that [last] drew and it does not.
  Set<RenderObject> gone(_Frame last) => last._zooms.difference(_zooms);

  /// The pages and sheets that come out of their source in it while others go,
  /// and those.
  Set<RenderObject> replaced(_Frame last) {
    final went = gone(last);
    final came = _zooms.difference(last._zooms);
    return went.isNotEmpty &&
            items.any(
              (item) =>
                  item.zooms.any(came.contains) &&
                  item.name.contains('_LookPicture'),
            )
        ? {...came, ...went}
        : const {};
  }

  /// Finds each draw of this frame in [last].
  void follow(_Frame last) {
    for (final item in items) {
      item
        ..time = time
        ..ahead = math.min(1, time / last.time);
    }
    final before = <(Object, String, Object?), List<_Item>>{};
    for (final item in last.items) {
      (before[(item.owner, item.kind, item.picture)] ??= []).add(item);
    }
    final now = <(Object, String, Object?), List<_Item>>{};
    for (final item in items) {
      (now[(item.owner, item.kind, item.picture)] ??= []).add(item);
    }
    // A box that dissolves what it shows goes on with all of it as one image
    // from this frame on, and what draws the new look starts under that.
    for (final image in items) {
      if (image.kind != 'image' ||
          before.containsKey((image.owner, image.kind, image.picture))) {
        continue;
      }
      for (final item in last.items) {
        if (item.within(image.owner) &&
            image.bounds.inflate(1).contains(item.bounds.center)) {
          image.taken = true;
          item
            ..given = true
            ..kept = image.alpha;
        }
      }
    }
    for (final MapEntry(:key, value: made) in now.entries) {
      final had = before[key];
      if (had == null) continue;
      if (had.length == made.length) {
        for (var i = 0; i < made.length; i++) {
          if (made[i].startsUnder(had[i])) continue;
          // An image that waits unseen for its content goes on from that.
          if (made[i].kind == 'image' &&
              had[i].alpha == 0 &&
              made[i].alpha > 0) {
            continue;
          }
          // Other words are no motion of the ones that stood there.
          if (made[i].text != had[i].text) {
            made[i].reworded = had[i].reworded = true;
            continue;
          }
          // Another object may go on from where this one was: a body of glass
          // that leaves in a slot of its own as one comes in its place.
          if (made[i].apart(had[i]) < 8 + 0.05 * had[i].bounds.longestSide ||
              !_takenOver(had[i], made[i], before) &&
                  !_takesOver(made[i], last, now)) {
            made[i].follow(had[i]);
          }
        }
      } else {
        _pair(made, had, 1000000);
        // One object drawn once more, as under a lens and beside it, comes out
        // of where it was drawn.
        for (final item in made) {
          if (item.was != null) continue;
          final from = had.reduce(
            (a, b) => item.apart(a) <= item.apart(b) ? a : b,
          );
          if (item.text != from.text || !item.likeIn(from)) continue;
          // It comes in past the edge of a clip of its own, as the row that
          // enters the band of a wheel does.
          if (item.shown.height < item.bounds.height / 2 ||
              item.shown.width < item.bounds.width / 2) {
            continue;
          }
          item
            ..was = from
            ..seen = from.seen + 1;
          from.copied = true;
        }
      }
    }
    // One body parts into several beside each other, or several into one.
    for (final (wholes, parts) in [
      (last.items.where((item) => item.next == null), items),
      (items.where((item) => item.was == null), last.items),
    ]) {
      for (final whole in wholes) {
        // As far as it went last, one on its way parts further on, and one that
        // fades into parts as strong as it would be.
        final room = whole.bounds.inflate(4 + whole.moved);
        final into = [
          for (final part in parts)
            if ((identical(parts, items) ? part.was : part.next) == null &&
                part.kind == whole.kind &&
                part.text == whole.text &&
                (part.alpha - whole.alpha).abs() <
                    0.05 + math.max(part.faded, whole.faded) &&
                room.expandToInclude(part.bounds) == room)
              part,
        ];
        // One that another draws on as it is, or a little larger as it goes on
        // growing, beside what lay beside it, does not part.
        bool goesOn(_Item part) {
          final (one, other) = (part.bounds.size, whole.bounds.size);
          return (one.width - other.width).abs() < 0.1 + 0.05 * other.width &&
              (one.height - other.height).abs() < 0.1 + 0.05 * other.height &&
              part.apart(whole) < 4 + 8 * whole.moved;
        }

        if (into.length < 2 || into.any(goesOn)) {
          continue;
        }
        final all = into
            .map((part) => part.bounds)
            .reduce((all, part) => all.expandToInclude(part));
        final area = into.fold<double>(
          0,
          (sum, part) => sum + part.bounds.width * part.bounds.height,
        );
        // As large as it was, or, where they fill it side by side, as it would
        // be had it grown on.
        final size = whole.bounds.size;
        final last = whole.was?.bounds.size ?? size;
        final tiles = (area / (all.width * all.height) - 1).abs() < 0.1;
        bool asLarge(double now, double was, double before) =>
            (now - was).abs() <= 12 ||
            tiles && (now - 2 * was + before).abs() <= 12;
        if (!asLarge(all.width, size.width, last.width) ||
            !asLarge(all.height, size.height, last.height) ||
            area < 0.9 * whole.bounds.width * whole.bounds.height) {
          continue;
        }
        for (final item in [whole, ...into]) {
          if (identical(parts, items) == identical(item, whole)) {
            item.given = true;
          } else {
            item.taken = true;
          }
        }
      }
    }
    // One object takes over what another drew.
    _pair(
      [
        for (final item in items)
          if (item.was == null && !item.taken) item,
      ],
      [
        for (final item in last.items)
          if (item.next == null && !item.given) item,
      ],
      8,
      // One that is gone in a body and one that comes out of it are two.
      apart: (item, old) =>
          item.inLike(items, item.alpha, (item) => item.was) &&
          old.inLike(last.items, old.alpha, (item) => item.next),
    );
    // However far it went at that, where what lies on it went along.
    for (final item in items) {
      if (item.was != null || item.taken || item.text != null) continue;
      final from = last.items.where(
        (old) =>
            old.next == null &&
            !old.given &&
            old.kind == item.kind &&
            old.text == null &&
            item.sameSize(old) &&
            item.likeIn(old) &&
            !item.startsUnder(old) &&
            _carries(item, item.bounds.center - old.bounds.center),
      );
      if (from.firstOrNull case final old?) item.follow(old);
    }
    // Content that leaves goes on as an image of itself, and comes back so.
    for (final (images, content) in [
      (items, last.items),
      (last.items, items),
    ]) {
      for (final image in images) {
        if (image.kind != 'image') continue;
        // An island turned to leave while it still comes leaves from its full
        // state (`GlassContainer`).
        final snaps =
            identical(images, items) &&
            image.name.contains('_Bodies') &&
            !image.name.contains('_BarIslands');
        for (final item in content) {
          if (image.bounds
                  .inflate(8 + item.moved)
                  .contains(item.bounds.center) &&
              ((image.alpha - item.alpha).abs() < 0.2 ||
                  snaps && image.alpha > item.alpha)) {
            final came = identical(images, items);
            (came ? image : item).taken = true;
            (came ? item : image).given = true;
          }
        }
        // One of content that drew nothing shows nothing.
        if (identical(images, items) &&
            image.name.contains('_Bodies') &&
            !content.any(
              (item) => item.next == null && item.kind != 'fill' && item.shows,
            )) {
          image.taken = true;
        }
      }
    }
    // A text the same words of which stand elsewhere has jumped there.
    for (final item in items) {
      if (item.was != null || item.text == null || !item.shows) continue;
      final had = [
        for (final old in last.items)
          if (old.next == null &&
              !old.given &&
              old.shows &&
              old.text == item.text)
            old,
      ];
      if (had.length == 1) item.follow(had.single);
    }
  }

  // Whether something else that lies on [item] went [by] in this frame.
  bool _carries(_Item item, Offset by) => items.any((on) {
    final start = on.was;
    return start != null &&
        on.owner != item.owner &&
        on.shows &&
        on.sameSize(start) &&
        item.bounds.contains(on.bounds.topLeft) &&
        item.bounds.contains(on.bounds.bottomRight) &&
        (on.bounds.center - start.bounds.center - by).distance < 0.5;
  });

  // Whether another object goes on from where [old] was, and not from where it
  // was itself: of two that stood at one place, a hair apart, each goes on from
  // its own.
  bool _takenOver(
    _Item old,
    _Item made,
    Map<(Object, String, Object?), List<_Item>> before,
  ) => items.any(
    (item) =>
        item.owner != made.owner &&
        item.kind == old.kind &&
        item.text == old.text &&
        item.kind == 'fill' &&
        item.apart(old) < 8 &&
        !_alongWith(made, old, item, before) &&
        !_behind(old, item, before) &&
        !(before[(item.owner, item.kind, item.picture)] ?? const []).any(
          (own) => item.apart(own) <= item.apart(old) + 1,
        ),
  );

  // Whether [item] was itself where [old] had been a frame before, or comes a
  // frame after it: of two that set out one after the other on one way, as a
  // popover opened twice, the last stands in each frame where the first did,
  // and takes nothing over.
  static bool _behind(
    _Item old,
    _Item item,
    Map<(Object, String, Object?), List<_Item>> before,
  ) {
    final own = before[(item.owner, item.kind, item.picture)] ?? const [];
    final start = old.was;
    return start == null
        ? own.isEmpty
        : own.any((own) => own.apart(start) < 1 && own.sameSize(start));
  }

  // Whether [item] went as far from where it was itself as [made] would from
  // [old], and grew by as much: of a row that slides by as much as its pitch,
  // or flies over and draws together, each comes to stand where the next one
  // was, and none takes over from another.
  static bool _alongWith(
    _Item made,
    _Item old,
    _Item item,
    Map<(Object, String, Object?), List<_Item>> before,
  ) {
    final step = made.bounds.center - old.bounds.center;
    final growth = made.bounds.size - old.bounds.size as Offset;
    return (before[(item.owner, item.kind, item.picture)] ?? const []).any(
      (own) =>
          (item.bounds.center - own.bounds.center - step).distance <
              math.max(1, 0.1 * step.distance) &&
          ((item.bounds.size - own.bounds.size as Offset) - growth).distance <
              1,
    );
  }

  // Whether [made] goes on from where another object was that draws no more in
  // [now], and not from where it was itself: the one that stays of two copies,
  // which fades out as the other shows.
  bool _takesOver(
    _Item made,
    _Frame last,
    Map<(Object, String, Object?), List<_Item>> now,
  ) => last.items.any(
    (item) =>
        item.owner != made.owner &&
        item.kind == made.kind &&
        item.text == made.text &&
        made.likeIn(item) &&
        made.apart(item) < 2 &&
        !now.containsKey((item.owner, item.kind, item.picture)),
  );

  static void _pair(
    List<_Item> made,
    List<_Item> had,
    double within, {
    bool Function(_Item item, _Item old)? apart,
  }) {
    final pairs = [
      for (final item in made)
        for (final old in had)
          if (old.kind == item.kind &&
              old.text == item.text &&
              !item.startsUnder(old) &&
              !(apart?.call(item, old) ?? false))
            if (old.owner == item.owner ||
                item.likeIn(old) && !item.lightsRow(old))
              if (item.apart(old) case final apart
                  when apart <
                      within +
                          // As large as the one it goes on from.
                          (item.sameSize(old) ? 4 : 0) +
                          8 * old.moved +
                          0.05 * old.bounds.longestSide)
                (apart, item, old),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, item, old) in pairs) {
      if (item.was == null && old.next == null) item.follow(old);
    }
  }
}

/// One draw of a frame.
class _Item({
  required final RenderObject owner,
  required final String kind,
  required final String? text,
  required final List<double> values,
  required final Rect bounds,
  required final Rect shown,
  required final Rect clip,
  required final double alpha,
  required final bool solid,

  /// Whether it hides what lies under it as far as it is opaque itself.
  required final bool veils,

  /// Whether a shader alone knows how much of it shows.
  required final bool shaded,
  required final double scrolls,
  required final Object? scroller,

  /// The pages and sheets it is drawn in, each the whole of one that zooms.
  required final List<RenderObject> zooms,

  /// The bar it is drawn in, and the item of that.
  required final RenderObject? bar,
  required final RenderObject? barItem,

  /// The image it draws: another one is no motion of it.
  required final Object? picture,
}) {
  /// What is held of a draw, and how much of it a frame may change without
  /// being looked at.
  static const List<(String, double)> channels = [
    ('left', GlassContinuityProbe._still),
    ('top', GlassContinuityProbe._still),
    ('right', GlassContinuityProbe._still),
    ('bottom', GlassContinuityProbe._still),
    ('reveal', 24),
    ('opacity', 0.16),
    ('blur', 6),
    ('radius', GlassContinuityProbe._still),
    ('red', 0.2),
    ('green', 0.2),
    ('blue', 0.2),
  ];

  _Item? was;
  _Item? next;
  bool covered = false;

  /// Whether the layer it is drawn in was painted again in its frame, and lies
  /// where that put it.
  bool lifted = false;

  /// How much of it comes through what lies over all of it.
  double through = 1;

  /// Whether what draws it draws other words in the frame beside.
  bool reworded = false;

  /// Whether what draws it draws more of it in the next frame.
  bool copied = false;

  /// Whether it takes over from others of another make in the frame before,
  /// and whether such others take over from it in the next.
  bool taken = false;
  bool given = false;

  /// How opaque the image is that the box over it keeps of it in the next
  /// frame.
  double kept = 0;

  /// In how many frames one after another it has been drawn.
  int seen = 1;

  void follow(_Item old) {
    was = old;
    seen = old.seen + 1;
    old.next = this;
  }

  /// Whether [box] draws it, itself or through what it holds.
  bool within(RenderObject box) {
    for (RenderObject? at = owner; at != null; at = at.parent) {
      if (identical(at, box)) return true;
    }
    return false;
  }

  /// Whether it is the new look of [old], of which an image goes on: it shows
  /// as much as that leaves it.
  bool startsUnder(_Item old) =>
      old.kept > 0 && alpha < old.alpha && alpha + old.kept < 1.05;

  /// How much of it an eye would miss: a blur wider than a draw leaves
  /// little of it, whatever its opacity.
  double get weight {
    final side = math.min(shown.width, shown.height);
    // A line of text pressed flat, as at the edge of a wheel, is a thin stripe.
    final reads = text == null
        ? 1.0
        : ((bounds.height - 1) / 3).clamp(0.0, 1.0);
    return covered || side < 1 ? 0 : alpha * clear * reads;
  }

  /// How much of it its blur leaves.
  double get clear {
    final height = math.min(bounds.width, bounds.height);
    return height / (height + 3 * values[_blur]);
  }

  static const int _blur = 6;

  /// How far it went from the frame before.
  double get moved => was == null
      ? 0
      : [for (var i = 0; i < 4; i++) (values[i] - was!.values[i]).abs()].reduce(
          math.max,
        );

  /// Whether its side [i], of [channels], went as that of [item], which went
  /// [by].
  bool goesAlong(_Item item, int i, double by) {
    if (was case final start? when !identical(item, this)) {
      return (values[i] - start.values[i] - by).abs() < 0.1 * by.abs();
    }
    return false;
  }

  /// Whether it comes in with the page or sheet that zooms out over [item], the
  /// look of its source.
  bool comesOver(_Item item) =>
      was == null &&
      item.zooms.isNotEmpty &&
      zooms.contains(item.zooms.last) &&
      item.name.contains('_LookPicture');

  /// How much it lit up or faded from the frame before.
  double get faded => was == null ? 0 : (alpha - was!.alpha).abs();

  /// How much longer or shorter a side of it is than in the frame before.
  double get grown => was == null
      ? 0
      : math.max(
          (bounds.width - was!.bounds.width).abs(),
          (bounds.height - was!.bounds.height).abs(),
        );

  /// Whether it is drawn at another scale than in the frame before: as much
  /// wider as it is taller, about a point of the [window]. One of another size
  /// in another place may be of the same shape.
  bool scaledIn(Size window) {
    final before = was?.bounds;
    if (before == null || before.isEmpty) return false;
    final wider = bounds.width / before.width;
    final taller = bounds.height / before.height;
    if ((wider - 1).abs() <= 0.02 || (wider / taller - 1).abs() >= 0.02) {
      return false;
    }
    final about = (bounds.center - before.center * wider) / (1 - wider);
    return (Offset.zero & window)
        .inflate(window.longestSide / 4)
        .contains(about);
  }

  /// How far the farthest edge of its clip went from the frame before.
  double get clipped {
    final (now, before) = (clip, was?.clip ?? clip);
    return [
      now.left - before.left,
      now.top - before.top,
      now.right - before.right,
      now.bottom - before.bottom,
    ].map((by) => by.abs()).reduce(math.max);
  }

  bool get shows => weight > 0.3;

  /// Whether enough of it to see comes through what lies over it.
  bool get comesThrough => weight * through > 0.1;

  /// Whether its side [i], of [channels], lies past its clip.
  bool past(int i) => switch (i) {
    0 => values[0] <= clip.left,
    1 => values[1] <= clip.top,
    2 => values[2] >= clip.right,
    _ => values[3] >= clip.bottom,
  };

  /// Whether a scroll by [by] points takes it past an edge of its clip.
  bool scrolledOut(double by) =>
      by > 0 &&
      [
        bounds.right - clip.left,
        bounds.bottom - clip.top,
        clip.right - bounds.left,
        clip.bottom - bounds.top,
      ].any((room) => room <= by);

  /// Whether its scroll view went over an edge with it, as a sheet that sets
  /// off down takes its lowest row out of the window: the others of [frame] say
  /// how far that went, along with what clips them.
  bool carriedOut(List<_Item> frame) =>
      scroller != null &&
      frame.any((other) {
        final next = other.next;
        if (next == null || !identical(other.scroller, scroller)) return false;
        final by = next.clip.topLeft - other.clip.topLeft;
        return (by - next.went).distance < GlassContinuityProbe._still &&
            passes(by, 0);
      });

  /// Which way its middle went from the frame before.
  Offset get went =>
      was == null ? Offset.zero : bounds.center - was!.bounds.center;

  /// Whether a step of [by], or one of [any] points whichever way, takes all of
  /// it over an edge of its clip, or of the window: what is carried or slides
  /// out of view, or into it.
  bool passes(Offset by, double any) =>
      clip.right - shown.left < math.max(by.dx, any) ||
      shown.right - clip.left < math.max(-by.dx, any) ||
      clip.bottom - shown.top < math.max(by.dy, any) ||
      shown.bottom - clip.top < math.max(-by.dy, any);

  /// Whether the clip over it opens onto it: an edge that goes on in the next
  /// frame had little of it in view a step before.
  bool get uncovered {
    final then = next?.clip;
    if (then == null) return false;
    double back(double now, double next) =>
        now - (next - now) * GlassContinuityProbe._faster;
    final before = Rect.fromLTRB(
      math.max(clip.left, back(clip.left, then.left)),
      math.max(clip.top, back(clip.top, then.top)),
      math.min(clip.right, back(clip.right, then.right)),
      math.min(clip.bottom, back(clip.bottom, then.bottom)),
    );
    return _part(before) < 0.3;
  }

  /// The side the words it draws end at.
  String get ends => switch (owner) {
    RenderParagraph(textDirection: TextDirection.rtl) => 'left',
    _ => 'right',
  };

  /// Whether something came to it or left it at once: not the edge of a
  /// scroll view, others that draw it in its place, one that draws the same
  /// there beside it or under it, or a cover that takes most of it in its
  /// [frame] or took it in the [other] one. Nothing here reads how strong a
  /// shader draws it.
  bool cutIn(
    List<_Item> frame,
    List<_Item> other,
    _Item? Function(_Item) linked,
  ) =>
      shows &&
      !shaded &&
      comesThrough &&
      scrolls == 0 &&
      _in > 0.3 &&
      !reworded &&
      !_hiddenBy(
        other.where(
          (cover) =>
              cover.solid &&
              // One that lies under it in its own frame hid nothing of it.
              ![cover.was, cover.next].any(
                (there) =>
                    there != null &&
                    there.order < order &&
                    frame.contains(there) &&
                    _part(there.shown) > 0.6,
              ),
        ),
      ) &&
      !_hiddenBy(
        frame.where((other) => other.solid && other.order > order),
      ) &&
      !inLike(frame, alpha, linked) &&
      !_partOf(other) &&
      !(text != null && withTwins(other) > alpha - 0.16) &&
      !frame.any(
        (other) =>
            !identical(other, this) &&
            !(other.solid && other.order > order) &&
            linked(other) != null &&
            (other.shows || other.covered) &&
            other.text == text &&
            other.kind == kind &&
            other._beside(this) < 8,
      );

  /// Whether it lies in a fill of its color as strong as [alpha] that was
  /// there: glass that comes out of glass, or goes into it, is one body with
  /// it.
  bool inLike(
    List<_Item> frame,
    double alpha,
    _Item? Function(_Item) linked,
  ) =>
      kind == 'fill' &&
      frame.any(
        (other) =>
            other.owner != owner &&
            other.kind == kind &&
            linked(other) != null &&
            (other.alpha - alpha).abs() < 0.05 &&
            other.sameColor(this) &&
            _part(other.shown.inflate(1)) > 0.99,
      );

  /// Its opacity and that of the same words in the same place in [frame], or
  /// of those that went on from there or came there.
  double withTwins(List<_Item> frame) => text == null
      ? alpha
      : frame
            .where(
              (other) =>
                  other.text == text &&
                  [other, other.was, other.next].any(
                    (at) => at != null && at._beside(this) < 8,
                  ),
            )
            .fold(0, (all, other) => all + other.alpha);

  // Whether fills of its color and strength lay there in the [other] frame: one
  // body that parts in two side by side, pieces of a card that become one.
  bool _partOf(List<_Item> other) => filledIn(other, shown);

  /// Whether fills like it cover [rect] in [frame], those on their way as far
  /// as they went last.
  bool filledIn(List<_Item> frame, Rect rect) {
    if (kind != 'fill') return false;
    final like = [
      for (final part in frame)
        if (part.owner != owner &&
            part.kind == kind &&
            (part.alpha - alpha).abs() < 0.05 &&
            part.sameColor(this))
          part.shown
              .inflate(math.min(part.moved, part.was?.moved ?? 0))
              .intersect(rect),
    ].where((part) => !part.isEmpty).toList();
    final whole = rect.width * rect.height;
    return whole - _areaOf(like) < math.max(0.02 * whole, 3 * rect.longestSide);
  }

  // Whether [covers] take most of it between them, as two rows do that meet
  // over a title.
  bool _hiddenBy(Iterable<_Item> covers) {
    final parts = [
      for (final cover in covers)
        if (cover.shown.overlaps(shown)) cover.shown.intersect(shown),
    ];
    return _areaOf(parts) > 0.6 * shown.width * shown.height;
  }

  // How much [rects] take together, what several lie over counted once.
  static double _areaOf(List<Rect> rects) {
    // The strips that no edge of a rect crosses.
    List<double> edges(
      double Function(Rect) near,
      double Function(Rect) far,
    ) => {
      for (final rect in rects) ...[near(rect), far(rect)],
    }.toList()..sort();
    final xs = edges((r) => r.left, (r) => r.right);
    final ys = edges((r) => r.top, (r) => r.bottom);
    var area = 0.0;
    for (var x = 1; x < xs.length; x++) {
      for (var y = 1; y < ys.length; y++) {
        final strip = Rect.fromLTRB(xs[x - 1], ys[y - 1], xs[x], ys[y]);
        if (rects.any((rect) => rect.contains(strip.center))) {
          area += strip.width * strip.height;
        }
      }
    }
    return area;
  }

  bool sameColor(_Item other) => [
    for (var i = values.length - 3; i < values.length; i++)
      (values[i] - other.values[i]).abs(),
  ].every((apart) => apart < 0.02);

  // Whether its color goes on from that of [old] as that was mixing.
  bool _mixesOn(_Item old) {
    final last = old.was;
    if (last == null) return false;
    return [
      for (var i = values.length - 3; i < values.length; i++)
        values[i] - old.values[i] - (old.values[i] - last.values[i]) * ahead,
    ].every((off) => off.abs() < 0.05);
  }

  double _beside(_Item other) =>
      (bounds.topLeft - other.bounds.topLeft).distance +
      (bounds.bottomRight - other.bounds.bottomRight).distance;

  /// Whether it hides [part] of [other], but for its corners.
  bool covers(_Item other, Rect part) {
    if (!solid || order <= other.order) return false;
    final both = shown.intersect(part);
    return !both.isEmpty &&
        both.width * both.height > 0.8 * part.width * part.height;
  }

  /// Whether it is glass and [other] lies inside it.
  bool isGlassAround(_Item other) {
    if (kind != 'fill' || !name.contains('RenderFlatGlass')) return false;
    final reach = shown.inflate(GlassContinuityProbe._still);
    return reach.expandToInclude(other.shown) == reach;
  }

  // How much of it its clips let through, 1 for what is large all the same:
  // what comes past the edge of a clip shows a little at first.
  double get _in => shown.shortestSide > 24
      ? 1
      : shown.width * shown.height / math.max(1, bounds.width * bounds.height);

  double _part(Rect cover) {
    final both = cover.intersect(shown);
    if (both.isEmpty) return 0;
    return both.width * both.height / (shown.width * shown.height);
  }

  late final int order;

  /// Whether it may be what [old] was, which another object drew: a line is not
  /// what the row over it was, nor a ground the highlight that lay there.
  bool likeIn(_Item old) =>
      // Nothing goes on from what does not show.
      (alpha == 0) == (old.alpha == 0) &&
      _near(bounds.width, old.bounds.width) &&
      _near(bounds.height, old.bounds.height) &&
      (kind != 'fill' || sameColor(old) || _mixesOn(old));

  /// Whether it is the highlight of a list row and [old] that of another: it
  /// shows on the row under a pointer at once, and goes with it from no row to
  /// the next.
  bool lightsRow(_Item old) =>
      name.contains(_rowHighlight) && old.name.contains(_rowHighlight);

  static const _rowHighlight = 'GlassHighlightPaint < GlassListRowBody';

  /// Whether it is as large as [other].
  bool sameSize(_Item other) =>
      (bounds.width - other.bounds.width).abs() < 0.1 &&
      (bounds.height - other.bounds.height).abs() < 0.1;

  static bool _near(double a, double b) =>
      math.max(a, b) < 3 * math.min(a, b) + 8;

  /// How long its frame was, in those of 16 ms, for as long as others look
  /// back at it: that frame may be judged and forgotten.
  double time = 1;

  /// How much of the step before it a draw goes on by in its frame: less of
  /// that of a long frame.
  double ahead = 1;

  /// How far it draws from where [old], a frame before it, was going.
  double apart(_Item old) {
    final last = old.was?.bounds ?? old.bounds;
    double off(double at, double was, double before) =>
        (at - was - (was - before) * ahead).abs();
    return off(bounds.left, old.bounds.left, last.left) +
        off(bounds.top, old.bounds.top, last.top) +
        off(bounds.right, old.bounds.right, last.right) +
        off(bounds.bottom, old.bounds.bottom, last.bottom) +
        (alpha - old.alpha).abs() * 20;
  }

  String get look =>
      '${bounds.left.toStringAsFixed(1)}, ${bounds.top.toStringAsFixed(1)}, '
      '${bounds.width.toStringAsFixed(1)} x ${bounds.height.toStringAsFixed(1)}'
      ' opacity ${alpha.toStringAsFixed(2)}'
      ' blur ${values[_blur].toStringAsFixed(1)}';

  String get name => '${text == null ? kind : '"$text"'} (${_ownerOf[owner]})';

  // What sets themes and traits says how all in it looks, and not what that is:
  // the copy of a view that a zoom draws stands in those around the view too.
  // Nor does the part of a zoom, of which the zoom's own box tells.
  static const _carriers = {
    '_CarriedTraits',
    '_MaterialScope',
    '_Placed',
    '_ZoomPartScope',
    'GlassMaterialScope',
    'GlassSolidBackdrop',
    'GlassTintAdjustment',
    'GlassTraitsOverride',
    'GlassTraitsPlace',
  };

  // By render object, read while it is in the tree: a jump is judged after.
  static final _ownerOf = Expando<String>();

  // The bar an item of which has the menu whose glass a render object draws.
  static final _menuBarOf = Expando<RenderObject>();

  static void see(RenderObject owner) {
    if (_ownerOf[owner] != null) return;
    final names = <String>['${owner.runtimeType}'];
    if (owner.debugCreator case DebugCreator(:final element)) {
      void add(Element element) {
        final widget = element.widget;
        final name = '${widget.runtimeType}'.replaceFirst(RegExp('<.*'), '');
        if (widget is InheritedTheme || _carriers.contains(name)) return;
        final key = widget.key is ValueKey ? '${widget.key}' : '';
        // They join bodies and are not what these are of.
        if (name.startsWith('_FlatGroup')) return;
        if (key.isNotEmpty ||
            name.contains('Glass') ||
            name == 'MenuBackground' ||
            name.startsWith('_') ||
            names.length == 1) {
          names.add('$name$key');
        }
      }

      add(element);
      element.visitAncestorElements((ancestor) {
        // A lens that switches is told from one that slides.
        final segments = ancestor.widget is GlassSegmentedControl;
        if (names.length < 10 || segments) add(ancestor);
        return names.length < 10 ||
            !segments &&
                (names.contains('GlassSelectorLens') ||
                    names.contains('RawGlassSelector'));
      });
      if (names.contains('MenuBackground')) {
        element.visitAncestorElements((ancestor) {
          if (ancestor.renderObject case final bar? when _Draws._isBar(bar)) {
            _menuBarOf[owner] = bar;
            return false;
          }
          return true;
        });
      }
    }
    _ownerOf[owner] = names.join(' < ');
  }
}
