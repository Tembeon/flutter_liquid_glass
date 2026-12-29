part of 'interaction.dart';

/// Package-internal questions an [Interaction] is asked.
@internal
extension InteractionInternal on Interaction {
  /// Whether the interaction hears the touch that starts with [down]: it
  /// takes that kind of touch and [Interaction.accepts] this one.
  bool hears(PointerDownInput down) => takesKind(down) && accepts(down);

  /// Whether the interaction hears [scroll]: it takes the wheel and
  /// [Interaction.acceptsScroll] this turn of it.
  bool hearsScroll(PointerScrollInput scroll) =>
      takes.contains(InputKind.wheel) && acceptsScroll(scroll);

  /// Whether the interaction hears every finger on the region.
  bool get takesSeveral => takes.contains(InputKind.fingers) || takesPinch;

  /// Whether the interaction hears the pinch of a trackpad and a wheel.
  bool get takesPinch => takes.contains(InputKind.pinch);

  /// Whether the interaction takes the kind of touch [down] starts: a
  /// trackpad's pan if it takes those, and a mouse's press on text it selects
  /// ([PointerDownInput.selectsText]) unless it wants the drag itself.
  bool takesKind(PointerDownInput down) =>
      (!down.isTrackpadPan || takes.contains(InputKind.trackpadPan)) &&
      !(_drags && down.selectsText);

  /// The axes along which the interaction may take the touch from the controls
  /// inside its region, once the finger makes [move] where that is given: none
  /// for one that only holds it back from them, and null for one that does not
  /// contend with them, or gives the touch up on that move.
  Set<Axis>? contests([PointerMoveInput? move]) =>
      contendsWithControls && (move == null || contendsAt(move))
      ? contestedAxes
      : null;

  // Whether a drag brings the interaction its touch, from the controls in the
  // region too.
  bool get _drags => switch (this) {
    // Each of the two is asked for itself.
    _Exclusive() || _Sequenced() => false,
    _ => role == InteractionRole.gesture && dragAxes.isNotEmpty,
  };
}

/// What several may take one touch along together, of what each of them answers
/// ([InteractionInternal.contests]): null where none of them contends.
@internal
Set<Axis>? contestOfAll(Iterable<Set<Axis>?> contests) {
  Set<Axis>? axes;
  for (final contest in contests) {
    if (contest != null) (axes ??= {}).addAll(contest);
  }
  return axes;
}

/// The earlier of two due times, either of which may be none.
@internal
double? earliestDue(double? a, double? b) =>
    a == null ? b : (b == null ? a : math.min(a, b));

final class _Exclusive(final Interaction a, final Interaction b)
    extends Interaction {
  this : super(role: a.role);

  @override
  late final Set<InputKind> takes = {...a.takes, ...b.takes};

  @override
  bool get contendsWithControls =>
      a.contendsWithControls || b.contendsWithControls;

  @override
  bool contendsAt(PointerMoveInput move) =>
      !_aFailed && a.contendsAt(move) || b.contendsAt(move);

  @override
  Set<Axis> get contestedAxes => {
    if (!_aFailed) ...?a.contests(),
    ...?b.contests(),
  };

  @override
  bool get goesBeforeDrags => a.goesBeforeDrags || b.goesBeforeDrags;

  @override
  bool goesBeforeScrolls(Axis axis) =>
      a.goesBeforeScrolls(axis) || b.goesBeforeScrolls(axis);

  @override
  bool get waitsForScrolls => a.waitsForScrolls;

  @override
  Set<Axis> get dragAxes => {...a.dragAxes, ...b.dragAxes};

  @override
  bool get pressed => a.pressed || b.pressed;

  @override
  bool get dragged => a.dragged || b.dragged;

  @override
  bool accepts(PointerDownInput down) => a.hears(down) || b.hears(down);

  @override
  bool acceptsScroll(PointerScrollInput scroll) =>
      a.hearsScroll(scroll) || b.hearsScroll(scroll);

  final List<InteractionInput> _waiting = [];
  bool _recognized = false;
  bool _aFailed = false;

  // Whether [a] does not take the touch, which is [b]'s from its down: [a]
  // did not fail, and input without a touch is still its own.
  bool _passed = false;

  // Whether [b] takes the kind of touch it is handed.
  bool _bTakes = true;

  InteractionUpdate _toB(InteractionInput input) {
    if (input is PointerDownInput) _bTakes = b.takesKind(input);
    if (input is TouchInput && !_bTakes) {
      return const InteractionUpdate(fails: true);
    }
    return b.handle(input);
  }

  bool get _decided => _recognized || _aFailed;

  // Takes the touches before the one under way out of the waiting ones.
  List<InteractionInput> _takeEarlier() {
    final last = _waiting.lastIndexWhere((i) => i is PointerDownInput);
    if (last <= 0) return const [];
    final earlier = _waiting.sublist(0, last);
    _waiting.removeRange(0, last);
    return earlier;
  }

  // Hands [b] the touches before the one under way: what they come to neither
  // claims this one nor gives it up. When [a] goes on with this one, nothing
  // [b] still waits for after them can come.
  InteractionUpdate _replayEarlier({required bool aGoesOn}) {
    final earlier = _takeEarlier();
    if (earlier.isEmpty) return InteractionUpdate.none;
    var update = InteractionUpdate.none;
    for (final input in earlier) {
      update = update.then(_toB(input));
    }
    while (aGoesOn) {
      final due = b.nextDue;
      if (due == null) break;
      update = update.then(b.advance(due));
      if (b.nextDue == due) break;
    }
    return aGoesOn || update.recognizes || update.fails
        ? InteractionRestart(
            recognized: update.recognizes,
            events: update.events,
          )
        : InteractionUpdate(events: update.events);
  }

  InteractionUpdate _fromA(InteractionUpdate answer) {
    var update = answer;
    if (answer is InteractionRestart) {
      if (answer.recognized) {
        _takeEarlier();
      } else {
        update = _replayEarlier(aGoesOn: true).then(
          InteractionUpdate(
            verdict: answer.verdict,
            fails: answer.fails,
            events: answer.events,
          ),
        );
      }
    }
    if (update.recognizes) {
      _recognized = true;
      _waiting.clear();
      return update;
    }
    if (!update.fails) return update;
    _aFailed = true;
    var replayed = InteractionUpdate(
      verdict: update.verdict,
    ).then(_replayEarlier(aGoesOn: false));
    for (final input in _waiting) {
      replayed = replayed.then(_toB(input));
    }
    _waiting.clear();
    return replayed;
  }

  @override
  InteractionUpdate handle(InteractionInput input) {
    if (input is PointerDownInput && _decided) {
      _recognized = false;
      _aFailed = false;
      _passed = false;
      _waiting.clear();
    }
    // No turn of the wheel fails [a], so [b] would wait for it for ever.
    if (input is PointerScrollInput) {
      return (a.hearsScroll(input) ? a : b).handle(input);
    }
    if (_passed && input is! TouchInput) return a.handle(input);
    if (_aFailed) return _toB(input);
    if (!_recognized && input is TouchInput) {
      _waiting.add(input);
    }
    // Nothing [a] waits for can come of a touch it does not take.
    if (input is PointerDownInput && !a.hears(input) && a.nextDue == null) {
      _passed = true;
      return _fromA(const InteractionUpdate(fails: true));
    }
    return _fromA(a.handle(input));
  }

  @override
  double? get nextDue => switch (_aFailed) {
    _ when _passed => earliestDue(a.nextDue, b.nextDue),
    true => b.nextDue,
    false => a.nextDue,
  };

  @override
  InteractionUpdate advance(double time) {
    if (_passed) return a.advance(time).then(b.advance(time));
    if (_aFailed) return b.advance(time);
    final update = _fromA(a.advance(time));
    if (!_aFailed) return update;
    return update.then(b.advance(time));
  }
}

final class _Sequenced(final Interaction a, final Interaction b)
    extends Interaction {
  this : super(role: a.role);

  PointerDownInput? _down;
  Offset _latest = Offset.zero;
  Offset _latestGlobal = Offset.zero;
  bool _handedOn = false;

  @override
  Set<InputKind> get takes => a.takes;

  @override
  bool get contendsWithControls =>
      a.contendsWithControls || b.contendsWithControls;

  @override
  bool contendsAt(PointerMoveInput move) => _handedOn || !a.contendsWithControls
      ? contendsWithControls
      : a.contendsAt(move);

  @override
  Set<Axis> get contestedAxes =>
      (_handedOn || !a.contendsWithControls ? b : a).contestedAxes;

  @override
  bool get goesBeforeDrags => a.goesBeforeDrags || b.goesBeforeDrags;

  @override
  bool goesBeforeScrolls(Axis axis) =>
      a.goesBeforeScrolls(axis) || b.goesBeforeScrolls(axis);

  @override
  bool get waitsForScrolls => a.waitsForScrolls;

  @override
  Set<Axis> get dragAxes => a.dragAxes;

  @override
  bool get pressed => a.pressed || b.pressed;

  @override
  bool get dragged => a.dragged || b.dragged;

  @override
  bool accepts(PointerDownInput down) => a.hears(down);

  @override
  bool acceptsScroll(PointerScrollInput scroll) => a.hearsScroll(scroll);

  InteractionUpdate _fromA(InteractionUpdate update, double time) {
    final down = _down;
    if (!update.recognizes || _handedOn || down == null) return update;
    if (!b.takesKind(down)) return update;
    _handedOn = true;
    return update.then(
      b.handle(
        down.continued(
          time: time,
          position: _latest,
          globalPosition: _latestGlobal,
        ),
      ),
    );
  }

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput():
        _down = input;
        _latest = input.position;
        _latestGlobal = input.globalPosition;
        _handedOn = false;
        return _fromA(a.handle(input), input.time);
      case PointerMoveInput(:final position, :final globalPosition) ||
          PointerUpInput(:final position, :final globalPosition):
        _latest = position;
        _latestGlobal = globalPosition;
      default:
    }
    final fromA = _fromA(a.handle(input), input.time);
    if (!_handedOn || input is! TouchInput) {
      return fromA;
    }
    final handed = fromA.then(b.handle(input));
    if (input is PointerUpInput || input is PointerCancelInput) {
      _down = null;
      _handedOn = false;
    }
    return handed;
  }

  @override
  double? get nextDue =>
      _handedOn ? earliestDue(a.nextDue, b.nextDue) : a.nextDue;

  // The first interaction runs its reactions one due at a time, so the
  // hand-off carries the time of the reaction that recognized, not of an
  // earlier one overdue in the same advance.
  @override
  InteractionUpdate advance(double time) {
    var fromA = InteractionUpdate.none;
    var due = a.nextDue;
    while (due != null && due <= time) {
      fromA = fromA.then(_fromA(a.advance(due), due));
      final next = a.nextDue;
      if (next != null && next <= due) break;
      due = next;
    }
    if (!_handedOn) return fromA;
    final dueB = b.nextDue;
    if (dueB == null || dueB > time) return fromA;
    return fromA.then(b.advance(time));
  }
}
