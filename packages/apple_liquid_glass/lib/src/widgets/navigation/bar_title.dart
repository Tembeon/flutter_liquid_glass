part of 'bar.dart';

/// Where a page's inline title may sit in the bar's row, from the page's
/// final layout.
@internal
typedef GlassTitleRoom = ({double start, double end});

// The change [on] which a title goes where its new room has it. One that only
// [follows] a bar whose width moves by itself goes with that at once, but for
// where it leaves the middle of the bar, comes back to it or drops out.
typedef _TitleMove = ({BarTransition on, bool follows});

// Where the line of a title starts: [at] in a bar of [width], on the side its
// words are read [from], in the middle of the bar ([centered]) or beside its
// items, as laid out at [frame].
typedef _TitleStand = ({
  double at,
  TextDirection from,
  bool centered,
  double width,
  double frame,
});

/// A page's inline title in its navigator's shared bar: the one owner of the
/// room the bar leaves it, of its way there and of where it is read.
///
/// The page draws the title and the bar its items, so the two meet here: the
/// bar gives the room in the frame's resolve phase ([_give]), the title's
/// layout tells where its line then starts ([stands]), and the bar's next
/// resolve phase, in the same frame still, sends it on its way ([_go]).
@internal
final class GlassInlineTitle._(final GlassPageBarLink _link) {
  /// The room of the title in its page's final layout.
  ValueListenable<GlassTitleRoom?> get room => _room;
  final _room = ValueNotifier<GlassTitleRoom?>(null);

  /// How far to the side of its place in [room] the title draws: where a
  /// change of the bar's items gives it another place, it goes there as their
  /// capsules do. A title that says something else stands in its place at
  /// once. NEAR, ours: iOS's own way of the title is not measured.
  ValueListenable<double> get shift => _shift;
  late final _shift = MotionValue<double>(0, clock: _bar.motion.clock);

  /// How much of the title shows: all of it where its room takes it, and none
  /// where that is too narrow for it. It goes and comes on the change of the
  /// bar's items that takes or gives the room, and at once where no change
  /// does. NEAR, ours: iOS's own way of it is not measured.
  ValueListenable<double> get shown => _shown;
  late final _shown = MotionValue<double>(1, clock: _bar.motion.clock);

  /// Whether a title that no longer fits still fades.
  bool get isGoing => _goes && _shown.value > 0;
  bool _goes = false;

  // Whether its room took it in the last layout: what [shown] is or goes to,
  // whichever box of the page draws the title.
  bool _fits = true;

  // Whether it is to show or not from the next resolve phase on, and on which
  // change.
  ({bool shown, BarTransition? on})? _turn;

  /// The title as the bar's row lays it out, which the bar asks for its width
  /// with room to spare; null while none is attached.
  RenderBox? box;

  // Where its line was last laid out, and where the frame before that left it.
  _TitleStand? _line;
  _TitleStand? _stood;

  // What it says, and since when.
  ({String? text, double at})? _says;

  // The change that gave it its room and when: it moves the title in that
  // frame alone.
  ({_TitleMove? move, double at})? _given;

  // How far it is to go on its way, and on which change.
  ({double by, BarTransition on})? _away;

  // Where the bar reads it, among its own items, while it draws the page's; and
  // its node, which is told as that changes.
  RenderObject? _place;
  RenderObject? _node;

  _Bar get _bar => _link._navigationBar;

  /// The title's line starts [at] in the bar's row of [width], in its layout:
  /// its left side, or its right where it is read [from] there, as a title cut
  /// to its room or whole again keeps the side it starts at. It is [centered]
  /// where it fits in the middle of the bar.
  void stands(
    double at, {
    required TextDirection from,
    required bool centered,
    required double width,
  }) {
    final now = _link.host._now;
    final was = _line;
    if (was?.frame != now) _stood = was;
    _line = (
      at: at,
      from: from,
      centered: centered,
      width: width,
      frame: now,
    );
    // Its words change in a layout before the one that gives it the new room.
    final text = _link._declaration?.title;
    if (_says?.text != text) _says = (text: text, at: now);
    final move = _given?.at == now ? _given?.move : null;
    final stood = _stood;
    if (stood == null || stood.from != from || move == null) return;
    if (_says?.at == now) return;
    _away = null;
    if (move.follows && stood.centered == centered) return;
    final wider = width - stood.width;
    final carried = switch (from) {
      _ when stood.centered => wider / 2,
      TextDirection.ltr => 0,
      TextDirection.rtl => wider,
    };
    final by = stood.at + carried - at;
    if (by.abs() <= precisionErrorTolerance) return;
    // Beside the items before it, it stands in the middle just as it comes to
    // fit there: the width alone takes it on.
    if (move.follows && by.abs() <= wider.abs()) return;
    _away = (by: by, on: move.on);
    _bar._items?.scheduleResolve();
  }

  /// Its layout tells whether its room takes the title.
  void fits({required bool fits}) {
    if (fits == _fits) return;
    _fits = fits;
    final now = _link.host._now;
    // One that says something else now was not there to go.
    final said = _says?.text == _link._declaration?.title && _says?.at != now;
    final on = said && _given?.at == now ? _given?.move?.on : null;
    _goes = !fits && on != null;
    _turn = (shown: fits, on: on);
    _bar._items?.scheduleResolve();
  }

  /// Tells the navigation bar that [box] may have changed its width, so it
  /// lays the page's bar out again in this frame.
  void changed() => _link.host._titleChanged(_link);

  // The bar leaves the title [room], to go to on [move] or at once.
  void _give(GlassTitleRoom room, _TitleMove? move) {
    _given = (move: move, at: _link.host._now);
    _room.value = room;
    _place?.markNeedsSemanticsUpdate();
  }

  void _go() {
    final (away, turn) = (_away, _turn);
    if (away == null && turn == null) return;
    _away = null;
    _turn = null;
    _given = null;
    if (away != null) {
      _shift.shift(0, away.by);
      _send(_shift, 0, away.on);
    }
    if (turn == null) return;
    final shown = turn.shown ? 1.0 : 0.0;
    if (turn.on case final on?) {
      _send(_shown, shown, on);
    } else {
      _shown.snap(_link.host._now, shown);
    }
  }

  void _send(MotionValue<double> value, double to, BarTransition on) =>
      value.animate(
        _link.host._now,
        to,
        animation: on.frameAnimation.resolve(
          reduceMotion: _bar.motion.traits.reduceMotion,
        ),
        delay: on.frameDelay,
      );

  // Its page draws the title no more at [node]: where it draws one again, that
  // was not there to go anywhere.
  void _leave(RenderObject node) {
    if (!identical(node, _node)) return;
    _node = null;
    _says = null;
  }

  // [place] takes the title into the bar's reading order, or lets it go with
  // null.
  void _placeAt(RenderObject? place) {
    if (identical(place, _place)) return;
    _place = place;
    _node?.markNeedsSemanticsUpdate();
  }
}
