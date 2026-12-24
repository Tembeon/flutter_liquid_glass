import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_carrier.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_home.dart';
import 'package:apple_liquid_glass/src/motion/widgets/edge_scroll.dart';
import 'package:apple_liquid_glass/src/motion/widgets/follow.dart';
import 'package:apple_liquid_glass/src/motion/widgets/haptics.dart';
import 'package:apple_liquid_glass/src/motion/widgets/input_target.dart';
import 'package:apple_liquid_glass/src/motion/widgets/mouse_target.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The springs of a drag, each at its one place.
///
/// Not measured, but for [giveWay], which is the table's of a reorder
/// (`ListReorder`).
@internal
abstract final class DragSprings() {
  /// Items that make room for what is held over them, and close up behind it.
  static const Spring giveWay = Spring.response(0.3);

  /// A thing that leaves its place for the hand.
  static const Spring lift = Spring(duration: 0.3, bounce: 0.2);

  /// The flight to a new place, or back home.
  static const Spring land = Spring(duration: 0.4, bounce: 0.12);

  /// The things under the top one as they gather there.
  static const Spring gather = Spring(duration: 0.35, bounce: 0.1);
}

/// Whether a person can get to what is at [context]: neither a page or an alert
/// over its own nor a tab that does not show keeps it from them.
@internal
bool isReachableAt(BuildContext context) =>
    (ModalRoute.isCurrentOf(context) ?? true) && followsMotion(context);

/// Who gives the things of a drag: a single draggable, or a list of them.
@internal
abstract interface class DragSource() {
  /// Whether it is in the tree.
  bool get mounted;

  /// What is carried when [item] is picked up, [item] among it.
  List<Object> carries(Object item);

  /// What a drag from here may do; the first is what it does by itself.
  Set<MotionDragOperation> get operations;

  /// Draws what is carried instead of [item] as it lay, or null.
  Widget? preview(BuildContext context, Object item);

  /// The corners of [item], or null where the app does not say them.
  BorderRadius? cornersOf(BuildContext context, Object item);

  /// What stands at [item]'s place in it now, if it is built.
  DragHomeState? homeOf(Object item);

  /// The place that takes drops this source is itself, or null.
  DropSite? get site;

  /// A drag from here began, moved on to landing or going home, or ended.
  void dragChanged();
}

/// A place that takes drops.
@internal
abstract interface class DropSite() {
  /// Whether it is in the tree.
  bool get mounted;

  /// Its place in the tree.
  BuildContext get context;

  /// Its name, for the actions of a screen reader; null for none.
  String? get label;

  /// Whether it answers [session] at all: takes what it carries, or opens
  /// under it.
  bool answers(DragSession session);

  /// Whether it lets [items] in from [source] by [operation].
  bool takes(
    List<Object> items,
    MotionDragOperation operation,
    DragSource source,
  );

  /// Whether a person can get to it now: neither on a page below another nor in
  /// a tab that does not show.
  bool get isReachable;

  /// Whether a release over it is a drop.
  bool get receives;

  /// What a thing held over it opens, or null.
  VoidCallback? get opens;

  /// The box whose place in a hit test is its own: itself, or the scroll view
  /// it fills.
  RenderBox? get area;

  /// Where it shows, in global coordinates.
  Rect? get bounds;

  /// Around how much it reaches past its box.
  EdgeInsets get reach;

  /// How it stands to the drag that runs, which it shows.
  MotionDropPhase get phase;
  set phase(MotionDropPhase phase);

  /// What [session] carries is held over it, its middle at [at].
  void hover(DragSession session, Offset at);

  /// Whether [at] lies in the quarter of a row at [row] that is before its
  /// middle (false) or after it (true), as the items follow each other; null in
  /// the middle.
  bool? sideOf(Rect row, Offset at);

  /// What [session] carries is held at an edge of [row], a place in it: it goes
  /// before the row, or [after] it.
  void hoverBeside(DragSession session, DropSite row, {required bool after});

  /// The keyboard sends what [session] carries [way]; false where no place in
  /// it lies there.
  bool step(DragSession session, Offset way);

  /// [session] went elsewhere.
  void leave(DragSession session);

  /// [session] let go here: whether that changes anything.
  bool drop(DragSession session);

  /// The end of its items, for a drop with no finger.
  void hoverEnd(DragSession session);

  /// Tells the app of the drop.
  void tell(DragSession session);

  /// Where [item] stands now that it was dropped here, or null where it only
  /// goes in.
  DragHomeState? placeOf(Object item);

  /// Whether it is a list of the things it takes.
  bool get keepsPlaces;

  /// Where in it [session] has its things, counted from 1, and of how many
  /// positions; null in a place with none.
  (int, int)? positionOf(DragSession session);

  /// Whether the app has [item] here since the drop.
  bool holds(Object item);

  /// What was dropped here has landed, or the app did not take it.
  void landed(DragSession session);
}

/// Whether what a drag carries opens the controls below.
@internal
class const SpringScope({
  /// Whether these things do.
  required final bool Function(List<Object> items) opens,
  required super.child,
  super.key,
}) extends InheritedWidget {
  // It is read as something is held over a control.
  @override
  bool updateShouldNotify(SpringScope oldWidget) => false;
}

/// Everything of one view that is lifted from or dropped on, and the drags
/// that run in it.
@internal
final class DragPlaces._(final FlutterView view) {
  /// The places of [view].
  factory DragPlaces.of(FlutterView view) => _of[view] ??= DragPlaces._(view);

  static final Expando<DragPlaces> _of = Expando();

  /// The places that take drops, in the order they came.
  final Set<DropSite> sites = {};

  /// The things that can be lifted.
  final Set<DragHomeState> homes = {};

  /// What stands at the place of [item], whatever it is in.
  DragHomeState? homeOf(Object item) =>
      homes.where((home) => home.item == item).firstOrNull;

  /// The drag that is carried now.
  DragSession? held;

  /// The drags that land.
  final Set<DragSession> landing = {};

  /// Every drag that runs.
  Iterable<DragSession> get running => [?held, ...landing];

  /// What a drag has of [item] lifted from [source], or null.
  CarriedItem? carriedFrom(DragSource source, Object item) {
    for (final session in running) {
      for (final carried in session.carried) {
        if (identical(carried.source, source) && carried.value == item) {
          return carried;
        }
      }
    }
    return null;
  }

  /// [source] comes, with the things [has] says it has: a carried thing whose
  /// own source has left the tree goes home to the one that shows it again, as
  /// a list on a tab that comes back does.
  void adopt(DragSource source, bool Function(Object item) has) {
    for (final session in running) {
      for (final carried in session.carried) {
        if (!carried.source.mounted && has(carried.value)) {
          carried.source = source;
        }
      }
    }
  }

  /// A place comes.
  void add(DropSite site) {
    sites.add(site);
    if (held case final held? when held.answeredBy(site)) {
      _afterFrame(() {
        if (sites.contains(site) && identical(held, this.held)) {
          if (site.phase == .idle) site.phase = .offered;
          held.look();
        }
      });
    }
    changed();
  }

  /// A place goes.
  void remove(DropSite site) {
    sites.remove(site);
    for (final session in running.toList()) {
      session.siteGone(site);
    }
    changed();
  }

  /// A thing comes.
  void lay(DragHomeState home) {
    if (homes.isEmpty) {
      SemanticsBinding.instance.addSemanticsEnabledListener(changed);
    }
    homes.add(home);
  }

  /// A thing goes.
  void take(DragHomeState home) {
    homes.remove(home);
    if (homes.isEmpty) {
      SemanticsBinding.instance.removeSemanticsEnabledListener(changed);
    }
  }

  bool _telling = false;

  /// What the things can be sent to has changed: each offers a screen reader
  /// its actions anew.
  void changed() {
    if (_telling || homes.isEmpty) return;
    if (!SemanticsBinding.instance.semanticsEnabled) return;
    _telling = true;
    _afterFrame(() {
      _telling = false;
      for (final home in homes.toList()) {
        home.actionsChanged();
      }
    });
  }

  static void _afterFrame(VoidCallback then) {
    SchedulerBinding.instance
      // After the frame: what comes and goes in it shows by then, and a hit
      // test finds it.
      ..addPostFrameCallback((_) => then())
      ..ensureVisualUpdate();
  }
}

/// How a carried thing moves: its rect, how lifted it is, how much of it is
/// there, and how far it has turned into what stands at its new place.
@internal
final class CarriedMotion(Rect from, {super.clock}) extends Motion {
  /// A thing that lies at [from], in global coordinates.
  this {
    frame = own(MotionRect(from));
  }

  /// Where it is drawn, in global coordinates.
  late final MotionRect frame;

  /// How far it is lifted.
  late final MotionValue<double> lift = own(
    MotionValue(0, converter: MotionConverter.opacity),
  );

  /// How much of it is there.
  late final MotionValue<double> presence = own(
    MotionValue(1, converter: MotionConverter.opacity),
  );

  /// How far it shows what stands at its new place instead of itself.
  late final MotionValue<double> turned = own(
    MotionValue(0, converter: MotionConverter.opacity),
  );
}

/// Where a carried thing goes.
@internal
enum CarriedWay() {
  /// Nowhere: the hand has it.
  held,

  /// To its new place.
  place,

  /// Into a place that has none for it.
  into,

  /// Back where it was lifted.
  home,

  /// Away: there is nowhere to go.
  gone,
}

/// One thing of a drag.
@internal
final class CarriedItem({
  /// The thing, as its source has it now.
  required var Object value,

  /// Where it came from.
  required var DragSource source,

  /// Its size where it lay.
  required final Size size,

  /// Its corners where it lay.
  required final BorderRadius? corners,

  /// How it moves.
  required final CarriedMotion motion,
  required final DragHomeState _firstHome,
}) {
  /// Where it was lifted, while that is built.
  late DragHomeState? home = _firstHome;

  /// What stands at its new place, while that is built.
  DragHomeState? get place => _place;
  DragHomeState? _place;
  set place(DragHomeState? value) {
    if (identical(value, _place)) return;
    _place = value;
    value?.holdLeave();
  }

  /// How it was drawn last at the place it was lifted from, once that has left
  /// the tree.
  final LayerHandle<OffsetLayer> remains = LayerHandle<OffsetLayer>();

  /// What draws it in the hand.
  RenderCarriedPictures? carrier;

  /// Where it goes.
  CarriedWay way = .held;

  /// Where its flight ends, and that place in the coordinates of what lays it
  /// out, once it flies.
  Rect? target;
  Rect? _laidOut;

  /// Whether it has come to where it goes.
  bool done = false;

  /// How it stands to the thing on top, in points.
  Offset under = Offset.zero;
}

/// One drag, from the lift until everything it carried has landed.
///
/// It follows its finger by itself from the lift on: what was lifted, and
/// where it is dropped, may leave the tree meanwhile.
@internal
final class DragSession._({
  /// The view's places.
  required final DragPlaces places,

  /// What it does.
  required final MotionDragOperation operation,

  /// The clock its things move on.
  required final MotionClock clock,
  required final OverlayState _overlay,
  required final BuildContext _from,

  /// Everything carried, the thing picked up first, each as its source has it
  /// now.
  required final List<Object> items,

  /// The things that are drawn, the one picked up first.
  required final List<CarriedItem> carried,

  /// The finger that carries, or null for the keyboard and a screen reader.
  required final int? pointer,
}) {
  /// How many things are drawn under each other in the hand. Not measured.
  static const int pile = 3;

  // How much each thing under the top one stands out below it. Not measured.
  static const Offset _showing = Offset(0, 7);

  // How long a thing is held over a place until it opens. Not measured.
  static const double _dwell = 0.8;

  /// Lifts [home]'s thing, and what its source carries with it, for the finger
  /// [pointer] at [at] or for the keyboard; null where nothing can be lifted
  /// now.
  ///
  /// It sets out from where it is drawn: [drawn], for a thing a copy of which
  /// is shown elsewhere, such as a menu's preview. One that goes [toOnePlace]
  /// at once is told of as it is there.
  static DragSession? lift(
    DragHomeState home, {
    int? pointer,
    Offset? at,
    Rect? drawn,
    bool toOnePlace = false,
  }) {
    final places = home.places;
    if (places.held != null) return null;
    final source = home.source;
    final operations = source.operations;
    final items = {home.item, ...source.carries(home.item)}.toList();
    final overlay = Overlay.maybeOf(home.context, rootOverlay: true);
    if (operations.isEmpty || overlay == null) {
      assert(
        overlay != null,
        'A drag draws what it carries in an Overlay, and there is none above '
        '${home.widget}. A Navigator, a WidgetsApp or a GlassApp has one.',
      );
      return null;
    }
    final clock = home.clock;
    final carried = <CarriedItem>[];
    for (final item in items) {
      final from = item == home.item
          ? home
          : source.homeOf(item) ?? places.homeOf(item);
      final box = from?.box;
      if (from == null || box == null || !box.isLaidOut) continue;
      // One on its way goes on from where it shows.
      final flying = places.landing
          .expand((session) => session.carried)
          .where((c) => identical(c.place ?? c.home, from) && !c.done)
          .firstOrNull;
      final rect =
          (identical(from, home) ? drawn : null) ??
          flying?.motion.frame.valueAt(clock.now) ??
          box.global;
      final motion = CarriedMotion(rect, clock: clock)..traits = home.traits;
      if (flying != null) {
        motion.lift.snap(clock.now, flying.motion.lift.value);
        for (final session in places.landing.toList()) {
          if (session.carried.contains(flying)) session._land(flying);
        }
      }
      carried.add(
        CarriedItem(
          value: item,
          source: from.source,
          size: box.content,
          corners: from.source.cornersOf(from.context, item),
          motion: motion,
          firstHome: from,
        ),
      );
    }
    if (carried.isEmpty) return null;
    final session = DragSession._(
      places: places,
      operation: _operationOf(operations),
      clock: clock,
      overlay: overlay,
      from: home.context,
      items: items,
      carried: carried,
      pointer: pointer,
    );
    places.held = session;
    session._isSilent = toOnePlace;
    session._begin(at);
    return session;
  }

  static MotionDragOperation _operationOf(Set<MotionDragOperation> operations) {
    final keyboard = HardwareKeyboard.instance;
    final copies = switch (defaultTargetPlatform) {
      .iOS || .macOS => keyboard.isAltPressed,
      _ => keyboard.isControlPressed,
    };
    return copies && operations.contains(MotionDragOperation.copy)
        ? .copy
        : operations.first;
  }

  late final OverlayEntry _entry;
  late final MotionFollow _follow = MotionFollow.widget(following: true);
  final PanVelocityTracker _speed = PanVelocityTracker();
  final Map<ScrollableState, MotionEdgeScroll> _scrolls = {};

  /// The focus of a drag the keyboard moves.
  late final FocusNode focus = FocusNode(debugLabel: 'MotionDrag');

  late final Offset _liftedAt;
  Offset _finger = Offset.zero;
  Offset _grab = Offset.zero;
  DropSite? _site;

  // Whether the finger looked where it is since the last frame.
  bool _hasLooked = false;

  // What opens once the finger has rested: a place or a control, and where the
  // finger has rested since.
  Object? _opener;
  Offset _rested = Offset.zero;

  // The control asked about last, and whether the app lets it open.
  InputTarget? _asked;
  bool _askedOpens = false;

  // How far a finger goes on a control and still rests. Not measured.
  static const double _rest = 10;

  // The list that keeps its gap while the hand is over a row of it that takes a
  // drop itself.
  DropSite? _around;
  final Map<DropSite, bool> _answers = {};
  VoidCallback? _cancelDwell;
  bool _isNew = false;
  Offset _velocity = Offset.zero;

  /// Whether the hand has it: neither dropped nor cancelled.
  bool get isHeld => identical(places.held, this);

  /// The place it is over or was dropped on.
  DropSite? get site => _site;

  /// The thing on top.
  CarriedItem get lead => carried.first;

  /// Where the thing on top came from.
  DragSource get source => lead.source;

  // [items], to ask for one of thousands.
  Set<Object>? _all;

  /// Whether it carries [item].
  bool has(Object item) => (_all ??= items.toSet()).contains(item);

  /// Whether something is drawn for [item]: what a list has out of view goes
  /// along unseen.
  bool draws(Object item) => carried.any((c) => c.value == item);

  /// Whether [item] was taken from [source]: a thing none is drawn for, as one
  /// a list has out of view, came from where the one on top did.
  bool isFrom(DragSource source, Object item) =>
      has(item) &&
      identical(
        carried.where((c) => c.value == item).firstOrNull?.source ??
            this.source,
        source,
      );

  void _changed() {
    for (final source in {for (final item in carried) item.source}) {
      source.dragChanged();
    }
  }

  /// Whether it goes back where it came from.
  bool get returns =>
      !isHeld && carried.every((c) => c.way == .home || c.way == .gone);

  /// Where the finger is, in global coordinates.
  Offset get finger => _finger;

  /// Whether the things left their places.
  bool get empties => operation == .move;

  /// Whether [site] answers it, asked once.
  bool answeredBy(DropSite site) =>
      _answers[site] ??= askApp(() => site.answers(this), otherwise: false);

  void _begin(Offset? at) {
    final t = clock.now;
    final rect = lead.motion.frame.valueAt(t);
    _liftedAt = rect.center;
    _isRightToLeft =
        _from.getInheritedWidgetOfExactType<Directionality>()?.textDirection ==
        TextDirection.rtl;
    _finger = at ?? rect.center;
    // Drawn at another size it takes its own in the hand, about the finger.
    final held = rect.width == 0 ? 1.0 : lead.size.width / rect.width;
    _grab = (rect.center - _finger) * held;
    final to = (_finger + _grab - lead.size.center(Offset.zero)) & lead.size;
    for (final (i, item) in carried.indexed) {
      item.under = i < pile ? _showing * i.toDouble() : _showing * (pile - 1.0);
      item.motion.lift.animate(t, 1, animation: DragSprings.lift);
      item.motion.frame.retarget(
        t,
        _piled(item, to),
        animation: const RectAnimation.all(DragSprings.gather),
      );
      if (i >= pile) {
        item.motion.presence.animate(t, 0, animation: DragSprings.gather);
      }
      if (empties) item.home!.lifted = item;
    }
    _follow
      ..hear([
        for (final item in carried)
          (item.motion.select((m) => m.isSettled), () => _settled(item)),
        if (pointer == null) (focus, _focusMoved),
      ])
      ..attach();
    _entry = OverlayEntry(
      builder: DragCarrier.builder(
        this,
        look: MotionDragScope.of(_from),
        from: _from,
        to: _overlay.context,
      ),
    );
    _overlay.insert(_entry);
    if (pointer case final pointer?) {
      GestureBinding.instance.pointerRouter.addRoute(pointer, _event);
      FocusManager.instance.addEarlyKeyEventHandler(_escape);
      _speed.addPosition(t, _finger);
    }
    for (final site in places.sites) {
      if (answeredBy(site)) site.phase = .offered;
    }
    _changed();
    play(MotionHaptic.mediumImpact);
    // It is over the place it lay in, which so keeps its gap: no new place to
    // tell the finger of.
    _isNew = true;
    look();
    _isNew = false;
    tell(.lifted);
  }

  /// The finger that lifted it has gone on to [at].
  void moveTo(Offset at) {
    if (!isHeld) return;
    _finger = at;
    _follows(clock.now);
    look();
  }

  static Rect _piled(CarriedItem item, Rect lead) => Rect.fromCenter(
    center: lead.center + item.under,
    width: item.size.width,
    height: item.size.height,
  );

  // What is said.
  bool _isSilent = false;
  String? _told;

  /// What a screen reader is to say where the system takes no announcement.
  final ValueNotifier<String> spoken = ValueNotifier('');

  /// Tells a screen reader the [news].
  void tell(MotionDragNews news) {
    if (_isSilent || _isNew || !SemanticsBinding.instance.semanticsEnabled) {
      return;
    }
    if (!_overlay.mounted) return;
    final context = _from.mounted ? _from : _overlay.context;
    final site = news == .over || news == .dropped ? _site : null;
    final position = site?.positionOf(this);
    final text = MotionDragScope.lookOf(context).tell(
      context,
      news,
      operation: operation,
      place: site?.label,
      at: position?.$1,
      of: position?.$2,
    );
    if (text == null || text == _told) return;
    _told = text;
    if (!announce(context, text)) spoken.value = text;
  }

  /// Has a screen reader say [text] at [context]: false where the system takes
  /// no announcement.
  static bool announce(BuildContext context, String text) {
    final view = View.of(context);
    if (!view.platformDispatcher.accessibilityFeatures.supportsAnnounce) {
      return false;
    }
    final direction = context
        .getInheritedWidgetOfExactType<Directionality>()
        ?.textDirection;
    unawaited(
      SemanticsService.sendAnnouncement(
        view,
        text,
        direction ?? TextDirection.ltr,
      ),
    );
    return true;
  }

  /// Plays [haptic] for a finger; a key and an assistive action play none.
  void play(MotionHaptic haptic) {
    if (pointer == null || _isNew) return;
    final at = [
      if (_site case final site? when site.mounted) site.context,
      _from,
      _overlay.context,
    ].where((context) => context.mounted).firstOrNull;
    if (at != null) playHaptic(at, haptic, clock: clock);
  }

  void _event(PointerEvent event) {
    final t = clock.stamp(event.timeStamp);
    clock.input(t, () {
      switch (event) {
        // The button that lifted it is up, though another is still down.
        case PointerMoveEvent(kind: PointerDeviceKind.mouse, :final buttons)
            when buttons & kPrimaryButton == 0:
          _dropAt(t);
        case PointerMoveEvent():
          _speed.addPosition(t, event.position);
          _finger = event.position;
          _follows(t);
          look();
          _hasLooked = true;
        case PointerUpEvent():
          _dropAt(t);
        case PointerCancelEvent():
          cancel();
        default:
      }
    });
  }

  void _dropAt(double t) {
    _velocity = _speed.heldStillAt(t) ? Offset.zero : _speed.velocity;
    release();
  }

  // Ahead of what has the focus: Escape ends the drag and closes no sheet
  // around it.
  KeyEventResult _escape(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    cancel();
    return KeyEventResult.handled;
  }

  // The things go with the finger, those that gather still gathering.
  void _follows(double t) {
    final before = lead.motion.frame.target;
    final now = before.shift(_finger + _grab - before.center);
    for (final item in carried) {
      item.motion
        ..advance(t)
        ..frame.shift(before, now);
    }
  }

  /// Finds the place under the finger, which may have come there without a move
  /// of it, and scrolls what the finger is at an end of.
  void look() {
    if (!isHeld || pointer == null) return;
    final hits = HitTestResult();
    WidgetsBinding.instance.hitTestInView(hits, _finger, places.view.viewId);
    final path = Map<Object, int>.identity();
    for (final (i, entry) in hits.path.indexed) {
      path.putIfAbsent(entry.target, () => i);
    }
    DropSite? under;
    var depth = path.length;
    var apart = double.infinity;
    for (final site in places.sites) {
      final area = site.area;
      if (area == null || !area.attached || !answeredBy(site)) continue;
      final at = path[area] ?? _reached(site, area);
      if (at == null || at > depth) continue;
      final bounds = site.bounds;
      if (bounds == null) continue;
      final away = _distance(bounds, _finger);
      if (at == depth && away >= apart) continue;
      (under, depth, apart) = (site, at, away);
    }
    _wait(under, hits);
    _hoverOver(under, path);
    _scroll(path);
  }

  // A row that takes a drop in a list that takes it too has the middle half of
  // itself: past it, the thing goes between the rows.
  void _hoverOver(DropSite? site, Map<Object, int> path) {
    final list = site == null || site.keepsPlaces || !site.receives
        ? null
        : _listAround(site, path);
    if (list != null) {
      if (list.sideOf(site!.bounds!, _finger) case final after?) {
        _enter(list);
        return list.hoverBeside(this, site, after: after);
      }
    }
    _enter(site);
    site?.hover(this, _finger + _grab);
  }

  // A place past whose box it still counts: where the nearest point of the box
  // would hit it.
  int? _reached(DropSite site, RenderBox area) {
    final bounds = site.bounds;
    if (site.reach == EdgeInsets.zero || bounds == null) return null;
    if (!site.reach.inflateRect(bounds).contains(_finger)) return null;
    final at = Offset(
      _finger.dx.clamp(bounds.left, math.max(bounds.left, bounds.right - 1)),
      _finger.dy.clamp(bounds.top, math.max(bounds.top, bounds.bottom - 1)),
    );
    final hits = HitTestResult();
    WidgetsBinding.instance.hitTestInView(hits, at, places.view.viewId);
    for (final (i, entry) in hits.path.indexed) {
      if (identical(entry.target, area)) return i;
    }
    return null;
  }

  // The list a target is a row of, if it takes what is carried too.
  DropSite? _listAround(DropSite inner, Map<Object, int> path) {
    DropSite? around;
    var depth = path.length;
    for (final site in places.sites) {
      if (!site.keepsPlaces || !answeredBy(site)) continue;
      final at = path[site.area];
      if (at == null || at >= depth || !_isInside(inner, site)) continue;
      (around, depth) = (site, at);
    }
    return around;
  }

  static bool _isInside(DropSite inner, DropSite outer) =>
      isUnder(inner.context, outer.context);

  /// Whether [inner] is somewhere below [outer].
  static bool isUnder(BuildContext inner, BuildContext outer) {
    var inside = false;
    inner.visitAncestorElements((element) {
      inside = identical(element, outer);
      return !inside;
    });
    return inside;
  }

  static double _distance(Rect rect, Offset at) => Offset(
    math.max(0, math.max(rect.left - at.dx, at.dx - rect.right)),
    math.max(0, math.max(rect.top - at.dy, at.dy - rect.bottom)),
  ).distance;

  void _enter(DropSite? site) {
    final last = _site;
    if (identical(site, last)) return;
    _site = site;
    // Its gap stays while the hand is over a row of it, which would move from
    // under the hand otherwise.
    final around = _around ?? (last?.keepsPlaces ?? false ? last : null);
    _around =
        site != null &&
            around != null &&
            !identical(site, around) &&
            _isInside(site, around)
        ? around
        : null;
    if (around != null &&
        !identical(around, last) &&
        !identical(around, site) &&
        _around == null) {
      around.leave(this);
    }
    if (last != null) {
      if (!identical(last, _around)) last.leave(this);
      last.phase = .offered;
    }
    if (site == null) return;
    site.phase = .over;
    if (!site.receives) return;
    play(MotionHaptic.selection);
    if (!site.keepsPlaces) tell(.over);
  }

  // Finds what opens once the finger has rested: the place it is over that says
  // so, or a control that a tap opens where the app lets that. A list has its
  // own use for a finger that rests.
  void _wait(DropSite? site, HitTestResult hits) {
    final control = site == null || site.opens == null && !site.keepsPlaces
        ? _controlIn(hits)
        : null;
    final opener = site?.opens != null ? site : control;
    final moved = control != null && (_finger - _rested).distance >= _rest;
    if (identical(opener, _opener) && !moved) return;
    _stopWaiting();
    _opener = opener;
    _rested = _finger;
    if (opener == null || pointer == null) return;
    _cancelDwell = clock.schedule(clock.now + _dwell, (_) {
      _cancelDwell = null;
      if (!isHeld) return;
      play(MotionHaptic.lightImpact);
      control != null ? _press() : tellApp(() => site!.opens?.call());
    });
  }

  void _stopWaiting() {
    _opener = null;
    _cancelDwell?.call();
    _cancelDwell = null;
  }

  InputTarget? _controlIn(HitTestResult hits) {
    for (final entry in hits.path) {
      if (entry.target case MouseTarget(:final mouseTarget?)
          when mouseTarget.acts && mouseTarget.enabled) {
        if (!identical(mouseTarget, _asked)) {
          final scope = mouseTarget.context
              .getInheritedWidgetOfExactType<SpringScope>();
          _asked = mouseTarget;
          _askedOpens =
              scope != null &&
              askApp(() => scope.opens(items), otherwise: false);
        }
        return _askedOpens ? mouseTarget : null;
      }
    }
    return null;
  }

  // The ids of the engine's own touches count up from zero.
  static int _pressed = 0x40000000;

  // Taps what lies under the finger, as another finger would, at the times of
  // the frames it is called in.
  void _press() {
    final binding = GestureBinding.instance;
    final scheduler = SchedulerBinding.instance;
    final hits = HitTestResult();
    binding.hitTestInView(hits, _finger, places.view.viewId);
    final (id, at, t) = (_pressed++, _finger, clock.now);
    binding.dispatchEvent(
      PointerDownEvent(
        viewId: places.view.viewId,
        timeStamp: scheduler.currentSystemFrameTimeStamp,
        pointer: id,
        position: at,
      ),
      hits,
    );
    // Long enough to be seen. Not measured.
    clock.schedule(t + 0.12, (_) {
      binding.dispatchEvent(
        PointerUpEvent(
          viewId: places.view.viewId,
          timeStamp: scheduler.currentSystemFrameTimeStamp,
          pointer: id,
          position: at,
        ),
        hits,
      );
    });
  }

  void _scroll(Map<Object, int> path) {
    final around = <ScrollableState>{};
    final axes = <Axis>{};
    void walk(BuildContext context) {
      var scrollable = context.findAncestorStateOfType<ScrollableState>();
      while (scrollable != null) {
        final axis = axisDirectionToAxis(scrollable.axisDirection);
        final box = scrollable.context.findRenderObject();
        if (path.containsKey(box) &&
            scrollable.position.maxScrollExtent >
                scrollable.position.minScrollExtent &&
            axes.add(axis)) {
          around.add(scrollable);
        }
        scrollable = scrollable.context
            .findAncestorStateOfType<ScrollableState>();
      }
    }

    // The innermost first: that of the place it is over, or of any place whose
    // scroll view it is over.
    if (_site case final site? when site.mounted) walk(site.context);
    for (final site in places.sites) {
      if (answeredBy(site)) walk(site.context);
    }
    if (_from.mounted) walk(_from);
    for (final gone
        in _scrolls.keys.where((s) => !around.contains(s)).toList()) {
      _scrolls.remove(gone)!.dispose();
    }
    // No more of it than a finger's surroundings: a tall card held in the
    // middle of a column scrolls nothing.
    final held = Rect.fromCenter(
      center: _finger,
      width: math.min(lead.size.width, _reachAtEdge),
      height: math.min(lead.size.height, _reachAtEdge),
    );
    for (final scrollable in around) {
      (_scrolls[scrollable] ??= MotionEdgeScroll(
        scrollable: scrollable,
        onScrolled: look,
      )).carry(held);
    }
  }

  // Not measured.
  static const double _reachAtEdge = 88;

  void _stopScrolls() {
    for (final scroll in _scrolls.values) {
      scroll.dispose();
    }
    _scrolls.clear();
  }

  /// Lets go: a drop where a place takes it, the way home otherwise.
  void release() {
    if (!isHeld) return;
    final site = _site;
    // It is asked again: what it has may have changed since the lift.
    if (site == null ||
        !site.mounted ||
        !site.receives ||
        !askApp(() => site.answers(this), otherwise: false) ||
        !site.drop(this)) {
      return cancel();
    }
    _letGo();
    for (final item in carried) {
      if (item.way != .gone) item.way = site.keepsPlaces ? .place : .into;
    }
    _changed();
    play(MotionHaptic.lightImpact);
    _isSilent = false;
    tell(.dropped);
    site.tell(this);
    _moveOn();
  }

  /// Takes everything back where it came from.
  void cancel() {
    if (!isHeld) return;
    final site = _site;
    _letGo();
    _site = null;
    if (site != null && site.mounted) site.leave(this);
    for (final item in carried) {
      if (item.way != .gone) item.way = .home;
    }
    _changed();
    tell(.returned);
    _moveOn();
  }

  void _idle() {
    for (final site in places.sites) {
      if (answeredBy(site)) site.phase = .idle;
    }
  }

  // Hears the finger and the keys no more, and lets go of what it was over.
  void _stopHearing() {
    if (pointer case final pointer?) {
      GestureBinding.instance.pointerRouter.removeRoute(pointer, _event);
      FocusManager.instance.removeEarlyKeyEventHandler(_escape);
    }
    if (_around case final around? when around.mounted) around.leave(this);
    _around = null;
    _stopWaiting();
    _stopScrolls();
  }

  /// Ends it where it is: the overlay it is drawn in has gone.
  void abandon() {
    if (_ended) return;
    if (isHeld) {
      places.held = null;
      _stopHearing();
      _idle();
    }
    for (final item in carried) {
      item.way = .gone;
      _land(item);
    }
  }

  void _letGo() {
    final t = clock.now;
    places.held = null;
    places.landing.add(this);
    _stopHearing();
    _idle();
    for (final item in carried) {
      item.target = null;
    }
    lead.motion
      ..advance(t)
      ..frame.setVelocity(t, RectVelocity(center: _velocity));
  }

  // The flights set out once this frame has laid out where they go.
  void _moveOn() {
    _entry.markNeedsBuild();
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  /// The app has [item] in place of the thing equal to it that was lifted.
  void renew(Object item) {
    final at = items.indexOf(item);
    if (at < 0) return;
    items[at] = item;
    for (final carried in carried) {
      if (carried.value == item) carried.value = item;
    }
  }

  /// [item] is no longer where it was lifted: the app took it away while it was
  /// carried, and it is not brought back.
  void lose(Object item) {
    if (!isHeld) return;
    items.remove(item);
    _all = null;
    final lost = carried.where((c) => c.value == item).firstOrNull;
    final leads = identical(lost, lead);
    // It fades in the hand, and what its list keeps of it goes then.
    lost?.way = .gone;
    if (items.isNotEmpty && !leads) return _moveOn();
    cancel();
  }

  /// [site] left the tree, for good or until its key brings it back in the same
  /// frame, which [_dropGone] finds.
  void siteGone(DropSite site) {
    if (identical(site, _opener)) _stopWaiting();
    if (identical(site, _site) || identical(site, _around)) {
      // After the frame: another place is under the finger then.
      DragPlaces._afterFrame(look);
    }
  }

  // Lets go of the places that this frame left without their place in the
  // view's tree.
  void _dropGone() {
    for (final site in {?_site, ?_around}) {
      if (places.sites.contains(site)) continue;
      if (identical(site, _around)) _around = null;
      if (identical(site, _site)) {
        _site = null;
        for (final item in carried) {
          if (item.way != .place && item.way != .into) continue;
          // It fades where it is on its way there.
          item
            ..way = .gone
            ..target = null;
        }
      }
      // After the frame: one that went to another view closes its gap there.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (site.mounted) site.leave(this);
      });
    }
  }

  /// Sends the things on to where they go, once the frame has laid it out.
  ///
  /// The carrier calls it in the resolve phase of every frame.
  void resolve() {
    _dropGone();
    final t = clock.now;
    if (isHeld) {
      if (pointer == null) return _hoverByKeys(t);
      final scheduler = SchedulerBinding.instance;
      if (_hasLooked) {
        // The finger moves, and looks as it does; once it rests, the frame
        // after its last move looks for it.
        _hasLooked = false;
        // After the frame: it asks for the next one, and shows nothing itself.
        scheduler.addPostFrameCallback((_) => scheduler.ensureVisualUpdate());
      } else {
        // After the frame: the page under a resting finger may have moved in
        // it, and what the finger is over then changes in the next.
        scheduler.addPostFrameCallback((_) => look());
      }
      return;
    }
    for (final item in carried) {
      if (!item.done) _send(item, t);
    }
  }

  void _send(CarriedItem item, double t) {
    final motion = item.motion..advance(t);
    final first = item.target == null;
    final to = _endOf(item);
    if (to == null) {
      if (item.way != .gone || first) _fade(item, t);
      return;
    }
    final (end, laidOut) = to;
    // Under Reduce Motion nothing flies: it fades here as it comes there.
    if (motion.traits.reduceMotion) {
      if (first) {
        item.target = end;
        (item.way == .place ? item.place : item.home)?.appear(item);
        if (item.way == .into) item.home?.appear(item);
        _fade(item, t);
      }
      return;
    }
    if (first || laidOut != item._laidOut) {
      motion.frame.retarget(
        t,
        end,
        animation: const RectAnimation.all(DragSprings.land),
      );
    } else if (end != item.target) {
      // Its place scrolls, or goes with a page: it goes along.
      motion.frame.shift(item.target!, end);
    }
    item
      ..target = end
      .._laidOut = laidOut;
    if (!first) return;
    motion.lift.animate(t, 0, animation: DragSprings.land);
    final presence = item.way == .into ? 0.0 : 1.0;
    motion.presence.animate(t, presence, animation: DragSprings.land);
    if (item.way == .place &&
        item.place != null &&
        !identical(item.place, item.home)) {
      motion.turned.animate(t, 1, animation: DragSprings.land);
    }
    clock.schedulePublish(() => _settled(item));
  }

  // Where [item] goes, in global coordinates, and in those of what lays that
  // place out.
  (Rect, Rect?)? _endOf(CarriedItem item) {
    switch (item.way) {
      case .place:
        item.place ??= _site?.placeOf(item.value);
        if (item.place?.place case final place?) return place;
        // Out of view, as at the end of a long list.
        return _endInto(item);
      case .into:
        return _endInto(item);
      case .home:
        return item.home?.place;
      case .gone || .held:
        return null;
    }
  }

  // Into a place that shows no place of its own for it. Not measured.
  (Rect, Rect?)? _endInto(CarriedItem item) {
    final bounds = _site?.bounds;
    if (bounds == null || !_site!.isReachable) return null;
    final center = Offset(
      item.motion.frame
          .valueAt(clock.now)
          .center
          .dx
          .clamp(bounds.left, bounds.right),
      bounds.center.dy,
    );
    final to = item.way == .into ? bounds.center : center;
    final share = math.min<double>(
      0.4,
      bounds.shortestSide / math.max(1, item.size.longestSide),
    );
    return (
      Rect.fromCenter(
        center: to,
        width: item.size.width * share,
        height: item.size.height * share,
      ),
      Rect.zero,
    );
  }

  void _fade(CarriedItem item, double t) {
    item
      ..way = .gone
      ..target = item.motion.frame.valueAt(t);
    item.motion
      ..frame.retarget(
        t,
        item.target!,
        animation: const RectAnimation.all(DragSprings.land),
      )
      ..presence.animate(t, 0, animation: DragSprings.giveWay);
    clock.schedulePublish(() => _settled(item));
  }

  void _settled(CarriedItem item) {
    if (isHeld ||
        item.done ||
        item.target == null ||
        !item.motion.settledAt(clock.now)) {
      return;
    }
    final site = _site;
    if (item.way == .place && site != null && !site.holds(item.value)) {
      // The app did not take it.
      item
        ..way = .home
        ..target = null;
      site.landed(this);
      item.motion.turned.animate(clock.now, 0, animation: DragSprings.land);
      _changed();
      _moveOn();
      return;
    }
    _land(item);
  }

  void _land(CarriedItem item) {
    if (item.done) return;
    item.done = true;
    if (item.way == .place) item.place ??= _site?.placeOf(item.value);
    item.place?.landed(item);
    item.home?.landed(item);
    if (carried.any((c) => !c.done)) return _entry.markNeedsBuild();
    _end();
  }

  bool _ended = false;

  void _end() {
    _ended = true;
    places.landing.remove(this);
    _follow.detach();
    final site = _site;
    _site = null;
    if (site != null && site.mounted) site.landed(this);
    _changed();
    final focused = pointer == null && focus.hasFocus;
    _entry.remove();
    // After the frame: it takes the entry from the overlay.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (focused) {
        _focusOn();
      } else if (pointer == null) {
        (lead.place ?? lead.home)?.takeReader();
      }
      _entry.dispose();
      spoken.dispose();
      focus.dispose();
      for (final item in carried) {
        item.remains.layer = null;
      }
    });
  }

  // The focus goes with the thing, or, as that has gone into a place that keeps
  // no room for it, to what lies nearest to where it was lifted.
  void _focusOn() {
    final own = lead.place ?? lead.home;
    if (own != null && own.mounted) return own.takeFocus();
    double away(DragHomeState home) =>
        (home.box!.global.center - _liftedAt).distance;
    final others = [
      for (final home in places.homes)
        if (home.box?.isLaidOut ?? false) home,
    ]..sort((a, b) => away(a).compareTo(away(b)));
    others.where((home) => home.place != null).firstOrNull?.takeFocus();
  }

  // --- The keyboard and a screen reader.

  /// Drops everything on [site] at once: what an action of a screen reader
  /// does.
  void sendTo(DropSite site) {
    _enter(site);
    site.hoverEnd(this);
    release();
  }

  // What the keyboard holds stands where it would land.
  void _hoverByKeys(double t) {
    final site = _site;
    final bounds = site?.bounds;
    if (site == null || bounds == null) return;
    final to =
        site.placeOf(lead.value)?.place?.$1 ??
        Rect.fromCenter(
          center: bounds.center,
          width: lead.size.width,
          height: lead.size.height,
        );
    if (to == lead.target) return;
    lead
      ..target = to
      ..motion.advance(t)
      ..motion.frame.retarget(
        t,
        to,
        animation: const RectAnimation.all(DragSprings.giveWay),
      );
    for (final item in carried.skip(1)) {
      item.motion
        ..advance(t)
        ..frame.retarget(
          t,
          _piled(item, to),
          animation: const RectAnimation.all(DragSprings.giveWay),
        );
    }
  }

  /// Starts a drag of the keyboard at the place the thing has now.
  void takeKeys() {
    if (source.site case final site? when answeredBy(site)) {
      _isNew = true;
      _enter(site);
      site.hover(this, lead.motion.frame.valueAt(clock.now).center);
      _isNew = false;
    }
    focus.requestFocus();
  }

  bool _hadFocus = false;

  // The keys go elsewhere, as with a page or an alert that opens: nothing is
  // left to drop it by.
  void _focusMoved() {
    if (focus.hasFocus) {
      _hadFocus = true;
    } else if (_hadFocus) {
      cancel();
    }
  }

  /// Answers a key while the keyboard carries.
  KeyEventResult key(FocusNode node, KeyEvent event) {
    if (!isHeld || pointer != null) return KeyEventResult.ignored;
    if (event is KeyUpEvent) return KeyEventResult.handled;
    final way = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => const Offset(0, -1),
      LogicalKeyboardKey.arrowDown => const Offset(0, 1),
      LogicalKeyboardKey.arrowLeft => const Offset(-1, 0),
      LogicalKeyboardKey.arrowRight => const Offset(1, 0),
      _ => null,
    };
    if (way != null) {
      _step(way);
    } else if (event is KeyDownEvent) {
      switch (event.logicalKey) {
        case LogicalKeyboardKey.space ||
            LogicalKeyboardKey.enter ||
            LogicalKeyboardKey.numpadEnter:
          lead.target = null;
          release();
        case LogicalKeyboardKey.escape:
          lead.target = null;
          cancel();
        case LogicalKeyboardKey.tab:
          _next(HardwareKeyboard.instance.isShiftPressed ? -1 : 1);
        default:
      }
    }
    return KeyEventResult.handled;
  }

  void _step(Offset way) {
    final site = _site;
    if (site != null && site.step(this, way)) return _moveOn();
    final from = lead.motion.frame.target.center;
    DropSite? nearest;
    var least = double.infinity;
    for (final other in _takers) {
      if (identical(other, site)) continue;
      final cost = costOf(other.bounds!, from, way);
      if (cost == null || cost >= least) continue;
      (nearest, least) = (other, cost);
    }
    if (nearest != null) _goTo(nearest, from);
  }

  void _next(int by) {
    final open = _takers;
    if (open.isEmpty) return;
    final at = open.indexWhere((site) => identical(site, _site));
    final to =
        open[(at < 0 && by < 0 ? 0 : at) + by < 0
            ? open.length - 1
            : (at + by) % open.length];
    _goTo(to, lead.motion.frame.target.center);
  }

  void _goTo(DropSite site, Offset from) {
    _enter(site);
    final bounds = site.bounds!;
    site.hover(
      this,
      Offset(
        from.dx.clamp(bounds.left, bounds.right),
        from.dy.clamp(bounds.top, bounds.bottom),
      ),
    );
    site.area?.showOnScreen();
    _moveOn();
  }

  // The direction of the place it was lifted from, which may be gone by now.
  late final bool _isRightToLeft;

  // The places that take it and show, in reading order.
  List<DropSite> get _takers =>
      [
        for (final site in places.sites)
          if (site.receives &&
              site.isReachable &&
              answeredBy(site) &&
              site.bounds != null)
            site,
      ]..sort((a, b) {
        final (one, two) = (a.bounds!, b.bounds!);
        final down = one.top.compareTo(two.top);
        if (down != 0) return down;
        return _isRightToLeft
            ? two.right.compareTo(one.right)
            : one.left.compareTo(two.left);
      });

  /// How far [rect] lies from [from] towards [way], what lies aside counted
  /// twice; null where it does not lie there.
  static double? costOf(Rect rect, Offset from, Offset way) {
    final to = Offset(
      way.dy != 0 ? from.dx.clamp(rect.left, rect.right) : rect.center.dx,
      way.dx != 0 ? from.dy.clamp(rect.top, rect.bottom) : rect.center.dy,
    );
    final delta = to - from;
    final along = delta.dx * way.dx + delta.dy * way.dy;
    final aside = (delta.dx * way.dy + delta.dy * way.dx).abs();
    return along < 1 || aside > along ? null : along + 2 * aside;
  }
}
