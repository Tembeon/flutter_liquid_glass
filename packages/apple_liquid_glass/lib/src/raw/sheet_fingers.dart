part of 'sheet.dart';

/// What drags the sheet: a drag of its own, one that came to it from the page
/// above, or one the scroll view inside it hands on.
enum _SheetPull() {
  sheet,
  exterior,
  content,
}

/// The touches that may move a sheet, and which of them does.
///
/// Three things hear them: a drag on the sheet itself, the page above a sheet
/// that leaves it live, and the scroll view inside. Whichever drags first has
/// the sheet ([_pulledBy]) until it lets go: a second finger waits for that.
/// The sheet's motion says whether anything drags it; a drag that the motion
/// dropped, as for a detent the app set or for Android's back gesture, moves
/// nothing more.
///
/// To add another way to drag a sheet, give it a [_SheetPull] and go through
/// [_begin], [_drag], [_release] and [_cancel].
final class _SheetFingers(final _SheetViewState _sheet) {
  /// What the scroll views inside ask, whatever their controllers.
  ///
  /// Their region stands around the sheet's own, which stamps an event
  /// ([_stamp]) before the content's pull answers it.
  late final handoff = _SheetHandoff(this);
  late final scroll = ScrollHandoffController(handoff);

  late final _own = DragInteraction(
    axis: Axis.vertical,
    contendsWithControls: true,
    global: true,
    onStart: _ownStarted,
    onUpdate: _ownMoved,
    // A finger that held still before it lifted releases at the speed of
    // its last moves, as UIKit's sheet pan reads it.
    onEnd: (details) =>
        _release(_SheetPull.sheet, details.time, details.velocity.dy),
    onCancel: (_) => _cancel(_SheetPull.sheet, _sheet._frameTime),
  );

  /// What the sheet's region hears.
  late final List<Interaction> interactions = [_SheetTouch(this), _own];

  // The page's touches above the sheet, which pick the sheet up as they
  // cross its top edge.
  InputCapture? _exterior;

  /// Hears the touches of the page around [context].
  void arm(BuildContext context) => (_exterior ??= InputCapture(
    context: context,
    interactions: [_ExteriorPan(this)],
  )).arm();

  void dispose() {
    _exterior?.dispose();
    scroll.dispose();
  }

  SheetMotion? get _motion => _sheet._motion;

  // What drags the sheet, or did last: read it by [_pulledBy].
  _SheetPull _pull = _SheetPull.sheet;

  // Whether the finger on the sheet waits for another one's pull to end.
  bool _ownWaits = false;

  // How far down the content's pull has taken the sheet, in its container's
  // points, and the scale the sheet stood at as the pull began: the content
  // measures the finger in its own points, which a floating sheet scales.
  double _scrolled = 0;
  double _scrollScale = 1;

  // How far down the finger went past the pan's slop before the scroll view's
  // first move, which leaves that out where the sheet's pan catches up with it.
  double _missed = 0;

  // The stamp of the latest event of a touch on the sheet, which a drag
  // the content's scrollable hands on happens at.
  double _stamp = 0;

  // The speed down of the finger whose lift is being heard, or null.
  double? _lifted;

  // The first touch on the sheet, while it lasts.
  _Touch? _touch;

  // --- who has the sheet ----------------------------------------------------

  bool _pulledBy(_SheetPull pull) =>
      _pull == pull && (_motion?.isDragging ?? false);

  // Whether another finger drags the sheet than the one that scrolls.
  bool get _heldBeside =>
      _pulledBy(_SheetPull.sheet) || _pulledBy(_SheetPull.exterior);

  // [pull] takes the sheet, which its finger holds at [y] as it counts.
  void _begin(
    _SheetPull pull,
    SheetMotion motion,
    double t,
    double y, {
    Offset? at,
  }) {
    // Asked as the finger takes the sheet, and again as it lets go: what may
    // dismiss it can change under the finger.
    motion.dismissible = _sheet._dismissAllowed;
    _pull = pull;
    motion.dragStart(t, y, at: at);
  }

  void _drag(_SheetPull pull, double t, double y) {
    if (_pulledBy(pull)) _motion?.dragUpdate(t, y);
  }

  void _release(_SheetPull pull, double t, double velocity) {
    if (!_pulledBy(pull)) return;
    final motion = _sheet.widget.sheet.motion;
    motion.dismissible = _sheet._dismissAllowed;
    motion.dragEnd(math.max(t, _sheet._frameTime), velocity);
    _sheet._deliver();
  }

  void _cancel(_SheetPull pull, double t) {
    if (_pulledBy(pull)) _motion?.dragCancel(t);
  }

  // Where the touch holds the sheet, in its container's coordinates.
  Offset? _grip(SheetMotion motion) => switch (_touch) {
    null => null,
    final touch => touch.at - motion.origin,
  };

  // --- a touch on the sheet -------------------------------------------------

  void _down(PointerDownInput input) {
    _stamp = input.time;
    _lifted = null;
    final motion = _motion;
    if (motion == null || _sheet._dismissing || _touch != null) return;
    _touch = _Touch(
      pointer: input.pointer,
      from: input.position,
      at: input.globalPosition,
      onControl: _sheet._controlAt(input.globalPosition),
    );
    motion.press(_stamp);
  }

  void _move(PointerMoveInput input) {
    _stamp = input.time;
    _lifted = null;
    final touch = _touch;
    if (touch == null || touch.pointer != input.pointer) return;
    touch.travel = input.globalPosition - touch.at;
    if (touch.travel.distance > _own.slop) touch.dragged = true;
  }

  // The finger is gone, lifted at [speed] down or, with none, cancelled.
  void _up(int pointer, double t, {required double? speed}) {
    _stamp = t;
    _lifted = speed;
    final lifted = speed != null;
    final touch = _touch;
    if (touch == null || touch.pointer != pointer) return;
    _touch = null;
    final motion = _motion;
    if (motion == null) return;
    if (!motion.isDragging) motion.unpress(_stamp);
    if (lifted && touch.isTapOnHandle) motion.tapDragHandle(_stamp);
    // The scroll view ends a cancelled drag as a finger that lifts at rest,
    // which the sheet would settle by: it returns before that.
    if (!lifted) {
      _cancel(_SheetPull.content, math.max(_stamp, _sheet._frameTime));
    }
    _sheet._deliver();
  }

  // --- the sheet's own drag -------------------------------------------------

  void _ownStarted(DragInteractionDetails details) {
    _touch?.dragged = true;
    _ownWaits = _motion?.isDragging ?? false;
    // The translation has the slop taken out, so the sheet catches up to
    // the finger less the slop at once, as UIKit's pan does when it begins.
    if (!_ownWaits) _takeOwn(details, from: 0);
  }

  void _ownMoved(DragInteractionDetails details) {
    if (_ownWaits && !(_motion?.isDragging ?? false)) {
      _ownWaits = false;
      _takeOwn(details, from: details.translation.dy);
      return;
    }
    _drag(_SheetPull.sheet, details.time, details.translation.dy);
  }

  void _takeOwn(DragInteractionDetails details, {required double from}) {
    final motion = _motion;
    if (motion == null || _sheet._dismissing) return;
    _begin(
      _SheetPull.sheet,
      motion,
      details.time,
      from,
      at: _grip(motion),
    );
    motion.dragUpdate(details.time, details.translation.dy);
  }

  // --- the page above -------------------------------------------------------

  // The sheet's top on the screen as drawn, or null before its first
  // layout.
  double? get _drawnTop {
    final box = _sheet._body.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero).dy;
  }

  // Whether [global] is over the page beside a sheet that stands in from the
  // window's sides.
  bool _beside(Offset global) {
    final box = _sheet._container.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    final x = box.globalToLocal(global).dx;
    return x < 0 || x > box.size.width;
  }

  // Whether a touch at [global] lands on the page above a sheet that leaves
  // the page live: undimmed, floating, at rest under no other finger. What
  // comes over the sheet, as another page, a menu or a sheet, keeps its own.
  bool _mayPickUpFrom(Offset global) {
    final motion = _motion;
    if (motion == null ||
        !_sheet._spec.pageDragsMoveSheet ||
        _sheet._dismissing ||
        _sheet._fullScreen ||
        !_sheet._stance.edgeAttached) {
      return false;
    }
    if (_touch != null || motion.isDragging) return false;
    if (motion.dimming > 0 || motion.dock >= 1) return false;
    final top = _drawnTop;
    if (top == null || global.dy >= top) return false;
    final sheet = _sheet._container.currentContext
        ?.findAncestorRenderObjectOfType<_RenderSheetMeasure>();
    return sheet != null && sheet.isReachedAt(global);
  }

  // Picks the sheet up at its [top] edge, which the finger at [y] has just
  // crossed: the top goes to the finger at once.
  bool _pickUp(double t, double top, double y) {
    final motion = _motion;
    if (motion == null ||
        _sheet._dismissing ||
        _touch != null ||
        motion.isDragging) {
      return false;
    }
    _begin(_SheetPull.exterior, motion, t, top);
    motion.dragUpdate(t, y);
    _sheet._deliver();
    return true;
  }

  // --- the content's scroll view --------------------------------------------

  void _scrolledBy(double delta) {
    final motion = _motion;
    if (motion == null || _sheet._dismissing) return;
    final t = math.max(_stamp, _sheet._frameTime);
    if (!motion.isDragging) {
      _scrollScale = _drawnScale;
      _scrolled = _missed;
      _begin(_SheetPull.content, motion, t, 0, at: _grip(motion));
    }
    if (_pull != _SheetPull.content) return;
    motion.dragUpdate(t, _scrolled += delta * _scrollScale);
  }

  // [_missed] of a scroll view that first moves by [down], in its own points:
  // up no more than takes the sheet to its largest detent.
  double _missedBefore(double down) {
    final travel = _touch?.travel.dy ?? 0;
    if (travel * down <= 0) return 0;
    final missed = math.max<double>(
      0,
      travel.abs() - _own.slop - down.abs() * _drawnScale,
    );
    return travel > 0 ? missed : -math.min(missed, _motion?.toLargest ?? 0);
  }

  // The content's pull ended at [speed] down as the scroll view tells it: a
  // finger that lifts lets the sheet go at the speed of its pan, whatever it
  // pulled the sheet by.
  void _releaseContent(double speed) =>
      _release(_SheetPull.content, _stamp, _lifted ?? speed);

  // The scroll view that pulled the sheet is gone under the finger.
  void _scrollLost() {
    if (!_pulledBy(_SheetPull.content)) return;
    _sheet.widget.sheet.motion.dragLost(
      math.max(_stamp, _sheet._frameTime),
    );
    _sheet._deliver();
  }

  bool get _canExpand {
    final motion = _motion;
    if (motion == null) return false;
    return motion.height < motion.heights.last - 0.5;
  }

  // How far up the content's pull takes the sheet to its largest detent, in the
  // content's points.
  double get _toLargest {
    final left = _motion?.toLargest ?? 0;
    return _pulledBy(_SheetPull.content)
        ? left / _scrollScale
        : (left + math.min(0, _missed)) / _drawnScale;
  }

  double get _drawnScale => _sheet._frame.value.transform.entry(1, 1);
}

/// A touch on the sheet.
final class _Touch({
  required final int pointer,

  /// Where it went down, in the sheet.
  required final Offset from,

  /// Where it went down on the screen.
  required final Offset at,

  /// Whether it landed on a control of the content, a bar button say, whose tap
  /// is its own and no tap on the drag handle band.
  required final bool onControl,
}) {
  /// Whether it has travelled past the drag slop, whatever drags with it, the
  /// sheet's own drag or a scroll view that hands its drags to the sheet.
  bool dragged = false;

  /// How far it is from where it went down, on the screen.
  Offset travel = Offset.zero;

  /// Whether, lifted now, it tapped the drag handle band.
  bool get isTapOnHandle =>
      !dragged && !onControl && from.dy < SheetMotion.dragHandleHitHeight;
}

/// A touch on the sheet as it reaches the sheet, before any gesture in it:
/// the press that swells the sheet, a tap on its top band, and the stamp a
/// drag the content's scrollable hands on happens at.
final class _SheetTouch(final _SheetFingers fingers) extends Interaction {
  this : super(role: InteractionRole.observer);

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput():
        fingers._down(input);
      case PointerMoveInput():
        fingers._move(input);
      case PointerUpInput(:final pointer, :final time, :final globalVelocity):
        fingers._up(pointer, time, speed: globalVelocity.dy);
      case PointerCancelInput(:final pointer, :final time):
        fingers._up(pointer, time, speed: null);
      default:
        break;
    }
    return InteractionUpdate.none;
  }
}

// A touch that lands on the page above the sheet, heard through the
// sheet's capture: it picks the sheet up once the finger crosses the
// sheet's top edge, from where the top follows the finger and lets go as a
// drag on the sheet does. An edge that comes over the finger, as that of a
// sheet still coming in, picks nothing up.
final class _ExteriorPan(final _SheetFingers fingers) extends Interaction {
  this : super(role: InteractionRole.observer);

  int? _pointer;
  bool _picked = false;
  // Where the finger was before the event.
  double _from = 0;

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput(:final pointer, :final globalPosition):
        if (_pointer == null && fingers._mayPickUpFrom(globalPosition)) {
          _pointer = pointer;
          _picked = false;
          _from = globalPosition.dy;
        }
      case PointerMoveInput(:final pointer, :final time, :final globalPosition)
          when pointer == _pointer:
        if (!_picked) {
          final top = fingers._drawnTop;
          final from = _from;
          _from = globalPosition.dy;
          if (top == null || globalPosition.dy < top) break;
          _picked =
              from < top &&
              !fingers._beside(globalPosition) &&
              fingers._pickUp(time, top, globalPosition.dy);
          if (!_picked) _pointer = null;
        } else {
          fingers._drag(_SheetPull.exterior, time, globalPosition.dy);
        }
      case PointerUpInput(
            :final pointer,
            :final time,
            :final globalVelocity,
          )
          when pointer == _pointer:
        _pointer = null;
        if (_picked) {
          fingers._release(_SheetPull.exterior, time, globalVelocity.dy);
        }
      case PointerCancelInput(:final pointer, :final time)
          when pointer == _pointer:
        _pointer = null;
        if (_picked) fingers._cancel(_SheetPull.exterior, time);
      default:
        break;
    }
    return InteractionUpdate.none;
  }
}

/// What the sheet does with the drags of the scroll view inside it: a drag
/// down on content at its top moves the sheet, and a drag up expands it
/// first when it may; the content scrolls once the sheet has nowhere to go.
/// A form sheet's card does not follow a finger, through its content
/// either: the content scrolls and bounces as in any page, and content too
/// short to scroll leaves a swipe to the card, which it may dismiss.
///
/// Content that a pull refreshes keeps its drags, as on iOS.
final class _SheetHandoff(final _SheetFingers fingers) extends ScrollHandoff {
  // 1 where a finger that goes down moves the scroll view by a positive delta,
  // and -1 over a list that grows from the bottom.
  double _down = 1;

  @override
  bool get takesShortContent => fingers._sheet._stance is! FormSheetStance;

  @override
  double takes(ScrollPosition position, double delta, {required bool begins}) {
    if (fingers._sheet._stance is FormSheetStance ||
        fingers._heldBeside ||
        hasRefreshControl(position)) {
      return 0;
    }
    _down = position.downward(1);
    final down = delta * _down;
    fingers._missed = begins ? fingers._missedBefore(down) : 0;
    if (down > 0) {
      return math.max<double>(0, down - math.max(0, position.fromTop)) * _down;
    }
    return fingers._sheet._spec.scrollingExpandsSheet && fingers._canExpand
        ? _up(down)
        : 0;
  }

  // A finger that turns back takes the sheet up again to where its pull
  // began, at the largest detent too, before the content scrolls.
  @override
  double keeps(double delta) {
    if (fingers._heldBeside) return 0;
    final down = delta * _down;
    return down < 0 ? _up(down) : delta;
  }

  double _up(double down) => math.max(down, -fingers._toLargest) * _down;

  @override
  bool dragBy(double delta) {
    fingers._scrolledBy(delta * _down);
    return fingers._pulledBy(_SheetPull.content);
  }

  @override
  void release(double velocity) =>
      fingers._releaseContent(-velocity * _down * fingers._scrollScale);

  @override
  void cancel() {
    if (fingers._sheet.mounted) fingers._scrollLost();
  }
}
