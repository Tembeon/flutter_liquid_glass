part of 'page_route.dart';

/// The finger that pulls open what [GlassZoomSource.onOpen] makes: once it
/// leans the way of the pull past UIKit's slop, as the drag that closes the
/// page does ([ZoomPageTuning.leans]), the route is pushed and follows it,
/// and the touch goes on until it lifts.
final class _ZoomPull(final _GlassZoomSourceState _source) extends Interaction {
  this : super(role: InteractionRole.gesture);

  int? _pointer;
  AxisDirection _direction = AxisDirection.up;
  Offset _start = Offset.zero;
  double _arenaSlop = 0;
  bool _accepted = false;
  // What the finger pulls open, null until it leans the way of the pull.
  _Pulled? _pulled;

  static Axis _axisOf(AxisDirection direction) =>
      axisDirectionToAxis(direction);

  AxisDirection? get _asked =>
      _source.widget.onOpen == null ? null : _source.widget.pullToOpen;

  @override
  Set<InputKind> get takes => const {InputKind.pointer, InputKind.trackpadPan};

  @override
  Set<Axis> get dragAxes => {if (_asked case final way?) _axisOf(way)};

  @override
  bool get dragged => _pulled != null;

  // The buttons on a mini player leave a pull to it, and a tap to them.
  @override
  bool get contendsWithControls => true;

  double _along(Offset v) {
    final way = ZoomPull.alongOf(_direction);
    return v.dx * way.dx + v.dy * way.dy;
  }

  InteractionUpdate _fail() {
    _pointer = null;
    return const InteractionUpdate(fails: true);
  }

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput() when _pointer == null && accepts(input):
        final way = _asked;
        if (way == null) break;
        final axis = _axisOf(way);
        // A scroll view that scrolls along the pull keeps its swipes, around
        // the source and in it.
        if (input.scrollAxes.contains(axis) ||
            input.innerScrollAxes.contains(axis)) {
          return const InteractionUpdate(fails: true);
        }
        _pointer = input.pointer;
        _direction = way;
        _start = input.globalPosition;
        _arenaSlop = input.arenaSlop;
        _accepted = false;
      case PointerAcceptedInput() when input.pointer == _pointer:
        _accepted = true;
      case PointerMoveInput() when input.pointer == _pointer:
        final travel = input.globalPosition - _start;
        if (_pulled case final pulled?) {
          pulled.moved(input.time, _along(travel) - ZoomPageTuning.panSlop);
          break;
        }
        final leans = ZoomPageTuning.leans(
          travel,
          (least) => _along(travel) >= least,
        );
        if (leans == null) break;
        if (!leans) return _fail();
        // While another gesture competes for the touch, as a button's press
        // under the finger, the pull waits for the arena's slop.
        if (!_accepted && travel.distance <= _arenaSlop) break;
        final pulled = _pulled = _source._pull(input.pointer, _direction);
        if (pulled == null) return _fail();
        pulled.moved(input.time, _along(travel) - ZoomPageTuning.panSlop);
        return const InteractionUpdate(verdict: .recognized);
      case PointerUpInput() when input.pointer == _pointer:
        final pulled = _pulled;
        if (pulled == null) return _fail();
        _pointer = null;
        _pulled = null;
        final travel = input.globalPosition - _start;
        pulled
          ..moved(input.time, _along(travel) - ZoomPageTuning.panSlop)
          ..released(
            input.time,
            // UIKit's pan reports the speed of the last moves of a finger that
            // rested too, and going nowhere it chose where it stands.
            input.heldStill ? 0 : _along(input.globalVelocity),
          );
      case PointerCancelInput() when input.pointer == _pointer:
        final pulled = _pulled;
        _pulled = null;
        pulled?.cancelled();
        return _fail();
      default:
    }
    return InteractionUpdate.none;
  }
}

/// The route a finger pulls open, and the motion that follows it; none for a
/// route that opens by itself, such as one that does not grow out of the
/// source pulled.
final class _Pulled(final Route<Object?> _route, final PulledOpen? _motion) {
  PulledOpen? get _held {
    final motion = _motion;
    return motion != null && motion.isPulled ? motion : null;
  }

  void moved(double t, double travel) => _held?.pullMoved(t, travel);

  void released(double t, double velocity) {
    final motion = _held;
    if (motion == null) return;
    motion.pullOpens(velocity) ? _opens(t) : _closes();
  }

  // A cancelled touch chose nothing: the page goes back where it came from, as
  // a page that a cancelled drag held does.
  void cancelled() {
    if (_held == null) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      // After the frame: the source leaves the tree under the finger, and the
      // navigator takes no pop while the tree is locked.
      WidgetsBinding.instance.addPostFrameCallback((_) => _closes());
      return;
    }
    _closes();
  }

  void _opens(double t) {
    _motion?.pullEnded(t);
    if (_route case final GlassPageRoute<Object?> page) page._pulledOpen();
  }

  void _closes() {
    final motion = _held;
    if (motion == null || !_route.isActive) return;
    // A page pushed over this one under the finger keeps it below. A page the
    // finger never opened asks no PopScope.
    if (_route case final PresentationRouteMixin<Object?> route
        when route.isCurrent) {
      route.dismiss(DismissTrigger.programmatic);
    }
    // One that did not go, as with a history entry of its own to pop, opens.
    if (motion.isPulled) _opens(motion.clock.now);
  }
}
