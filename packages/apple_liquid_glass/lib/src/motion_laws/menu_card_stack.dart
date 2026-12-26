part of 'menu_motion.dart';

/// The submenu cards stacked over a menu's root list, oldest first: what
/// they show, how far each has grown out of its row, and where each
/// stands in the menu's frame, which the law gives as a value.
///
/// The law owns one stack. The stack reads the law's root list, its cap
/// and its root height, owns its cards' parts through the law, and writes
/// only its cards.
final class _CardStack(final MenuMotion _motion) {
  final List<_Card> _cards = [];

  // The cards still on their way back into their rows where another has opened
  // since beside them: no longer in the stack, they are only drawn until they
  // are back, one before those out of it.
  final List<_Card> _leaving = [];

  /// The cards that left the stack for another and are not back in their rows,
  /// as they are by now.
  late final List<_Card> leaving = UnmodifiableListView(_leaving);

  // The answers of [sourcesOn], which a menu's layer asks for in every frame,
  // until a card comes, goes or is laid out again.
  final Map<_Card?, Set<int>> _sources = {};

  MenuTuning get _tuning => _motion._tuning;

  /// The open cards, oldest first.
  List<_Card> get all => _cards;

  /// How many cards are open.
  int get length => _cards.length;

  /// Whether no card is open or on its way back.
  bool get isEmpty => _cards.isEmpty && _leaving.isEmpty;

  bool get isNotEmpty => !isEmpty;

  /// The index in the menu's cards (the root list 0) of the card that
  /// takes the highlight and the choice: the newest one not on its way
  /// back.
  int get top {
    var top = _cards.length;
    while (top > 0 && _cards[top - 1].backing) {
      top--;
    }
    return top;
  }

  /// The newest card not on its way back, or null.
  _Card? get focus {
    _Card? card;
    for (final open in _cards) {
      if (!open.backing) card = open;
    }
    return card;
  }

  /// The content of card [card] of the menu's cards; the root list for 0
  /// and for a card that is gone.
  MenuLayout layoutOf(int card) => card == 0 || card > _cards.length
      ? _motion._root
      : _cards[card - 1].layout;

  /// The height the cards add at time [t] below the root list, as tall as it
  /// is then: one still on its way to another height takes no more with it.
  ///
  /// A card adds to what the one it grew out of adds; of cards beside each
  /// other the one that adds the most counts.
  double extra(double t) {
    final root = (extra: 0.0, reach: _motion._rootHeight.valueAt(t));
    final added = <_Card, ({double extra, double reach})>{};
    var most = 0.0;
    for (final card in _cards.followedBy(_leaving)) {
      final (:extra, :reach) = added[card.parent] ?? root;
      final bottom = frame(card, Rect.zero, t).bottom;
      final grown = bottom > reach
          ? (
              extra: extra + (bottom - reach) * card.progress.valueAt(t),
              reach: bottom,
            )
          : (extra: extra, reach: reach);
      added[card] = grown;
      most = math.max(most, grown.extra);
    }
    return most;
  }

  /// The scale of card [card] of the menu's cards under the cards above
  /// it at time [t].
  double scaleUnder(int card, double t) =>
      _scaleUnder(card == 0 ? null : _cards[card - 1], t);

  // [but] leaves out a card and what grew out of it: what is left covers that
  // card as it does [below], whose row it takes over and gives back.
  double _scaleUnder(_Card? below, double t, {_Card? but}) {
    var scale = 1.0;
    for (final card in _leaving.followedBy(_cards)) {
      if (!_isOver(card, below)) continue;
      if (but != null && (card == but || _isOver(card, but))) continue;
      scale *= 1 - (1 - _tuning.parentScale) * card.progress.valueAt(t);
    }
    return scale;
  }

  // Whether [card] grew out of [below], or out of one that did; every card did
  // out of the root list, null.
  static bool _isOver(_Card card, _Card? below) {
    _Card? at = card;
    do {
      at = at?.parent;
      if (identical(at, below)) return true;
    } while (at != null);
    return false;
  }

  // How much of the rows of [below], null for the root list, shows under the
  // cards grown out of them, but for [but].
  double _rowsUnder(_Card? below, double t, {_Card? but}) {
    var opacity = 1.0;
    for (final card in _leaving.followedBy(_cards)) {
      if (!identical(card.parent, below) || identical(card, but)) continue;
      final q = card.progress.valueAt(t);
      opacity *= (1 - (1 - _tuning.parentRowOpacity) * q).clamp(0.0, 1.0);
    }
    return opacity;
  }

  double _clampTop(double top, double height) {
    final cap = _motion._cap;
    final reach = math.max(cap, _motion._rootHeight.target);
    return math.max(0, math.min(top, reach - math.min(height, cap)));
  }

  /// Where [card] stands open at time [t] in a menu whose frame is [menu].
  Rect frame(_Card card, Rect menu, double t) {
    final height = card.height.valueAt(t);
    return Rect.fromLTWH(
      menu.left,
      menu.top + _clampTop(card.top, height),
      _motion.menuWidth,
      height,
    );
  }

  /// How far card [card] of the menu's cards is scrolled.
  double scrollOf(int card) =>
      card > _cards.length ? 0 : _scrollOf(card == 0 ? null : _cards[card - 1]);

  double _scrollOf(_Card? card) =>
      card?.scroll ?? _motion.scrollOffset + _motion._rootShift;

  /// How far a card of [layout] scrolls at the most.
  double _scrollRoom(MenuLayout layout) =>
      math.max(0, layout.height - _motion._cap);

  /// The targets of [below], null for the root list, that cards grew out of.
  Set<int> sourcesOn(_Card? below) => _sources[below] ??= {
    for (final card in _leaving.followedBy(_cards))
      if (identical(card.parent, below)) card.source,
  };

  /// The bottom of the header of card [card] of the menu's cards, which stands
  /// still over the rows that scroll; 0 for the root list, which has none.
  double headerOf(int card) => card == 0 || card > _cards.length
      ? 0
      : _header(_cards[card - 1].layout)?.bottom ?? 0;

  /// [position] on card [card] of the menu's cards, from the card's top left
  /// corner, in its content: past the header, through its scroll.
  Offset contentAt(int card, Offset position) => position.dy < headerOf(card)
      ? position
      : position + Offset(0, scrollOf(card));

  /// The flex of card [index] of the menu's cards at time [t] in a menu
  /// whose frame is [menu]; none for the root list or a card that is gone.
  MenuFlexShape flex(int index, Rect menu, double t) {
    if (index == 0 || index > _cards.length) return noMenuFlex;
    return flexOf(_cards[index - 1], menu, t);
  }

  /// The flex of [card] at time [t] in a menu whose frame is [menu].
  MenuFlexShape flexOf(_Card card, Rect menu, double t) => menuFlexOf(
    card.flex.valuesAt(t),
    frame(card, menu, t),
    _motion._side,
  );

  /// The menu's cards at time [t], the root list first.
  List<MenuCard> at(double t) {
    final root = _motion._root;
    final result = [
      MenuCard(
        layout: root,
        rect: Rect.fromLTWH(0, 0, _motion.menuWidth, root.height),
        scale: _scaleUnder(null, t),
        rowOpacity: _rowsUnder(null, t),
        progress: 1,
      ),
    ];
    for (final card in _cards) {
      result.add(
        _shown(
          card,
          result.last,
          t,
          closeOpacity: identical(card, _cards.last)
              ? _closeOpacity(card, t)
              : 1,
        ),
      );
    }
    return result;
  }

  /// Each of [leaving] at time [t] and the card it goes back into, where the
  /// menu's cards are [cards] then.
  Map<_Card, ({MenuCard card, MenuCard parent})> leavingAt(
    double t,
    List<MenuCard> cards,
  ) {
    final result = <_Card, ({MenuCard card, MenuCard parent})>{};
    for (final card in _leaving) {
      final below = card.parent;
      final parent =
          result[below]?.card ??
          cards[below == null ? 0 : _cards.indexOf(below) + 1];
      result[card] = (card: _shown(card, parent, t), parent: parent);
    }
    return result;
  }

  // [card] at time [t], grown out of a row of [parent].
  MenuCard _shown(
    _Card card,
    MenuCard parent,
    double t, {
    double closeOpacity = 1,
  }) {
    final below = card.parent;
    final scale = _scaleUnder(card, t) * _scaleUnder(below, t, but: card);
    final q = card.progress.valueAt(t);
    final rect = Rect.lerp(card.from, frame(card, Rect.zero, t), q)!;
    final targets = parent.layout.targets;
    final row = card.source < targets.length
        ? parent.rect.top +
              targets[card.source].rect.center.dy -
              _scrollOf(below)
        : card.from.center.dy;
    final ratio = scale == 0 ? 1.0 : parent.scale / scale;
    final onRow = ratio * row - _headerCenter(card.layout);
    final top = _clampTop(card.top, card.height.valueAt(t));
    final contentTop = onRow + (top - onRow) * q;
    final c = q.clamp(0.0, 1.0);
    final look = _lookOf(card, c);
    return MenuCard(
      layout: card.layout,
      rect: rect,
      scale: scale,
      rowOpacity: _rowsUnder(card, t) * _rowsUnder(below, t, but: card),
      progress: q,
      contentTop: contentTop - rect.top,
      rowsOpacity: look.rows,
      platterOpacity: math.sqrt(
        Ramp.fraction(c, 0, _tuning.cardPlatterFade),
      ),
      headerBold: look.bold,
      chevronTurn: look.chevron,
      closeOpacity: closeOpacity,
      backing: card.backing,
      source: card.source,
    );
  }

  // What [card] shows of its content at progress [c]: each part goes on from
  // what it was where the card last turned, over the stretch of progress it
  // takes on that way.
  _CardLook _lookOf(_Card card, double c) {
    final tuning = _tuning;
    final (:at, :look) = card.turned;
    if (card.backing) {
      final from = math.max(at, 1e-6);
      return (
        rows: look.rows * Ramp.fraction(c, tuning.cardRowsFadeOut * from, from),
        bold:
            look.bold *
            Ramp.fraction(c, tuning.cardHeaderBoldBack * from, from),
        chevron:
            look.chevron *
            Ramp.fraction(c, tuning.cardChevronBack * from, from),
      );
    }
    double grown(double shown, double start, double end) {
      final from = math.max(start, at);
      final to = math.min<double>(1, from + end - start);
      return to <= from
          ? shown
          : shown + (1 - shown) * Ramp.fraction(c, from, to);
    }

    return (
      rows: grown(look.rows, 0, tuning.cardRowsFadeIn),
      bold: grown(
        look.bold,
        tuning.cardHeaderBoldStart,
        tuning.cardHeaderBoldEnd,
      ),
      chevron: grown(look.chevron, 0, tuning.cardChevronTurn),
    );
  }

  // Turns [card] round at time [t], [backing] into its row or out of it.
  void _turn(_Card card, double t, {required bool backing}) {
    final c = card.progress.valueAt(t).clamp(0.0, 1.0);
    card
      ..turned = (at: c, look: _lookOf(card, c))
      ..backing = backing;
  }

  // How much of the top [card] shows at [t] as the menu closes. One on its way
  // back into its row comes to what the row shows by then, which takes its
  // title over.
  double _closeOpacity(_Card card, double t) {
    final fade = _motion._cardFade.at(_motion._cardFadeProgress(t));
    if (!card.backing || _motion._phase != _Phase.closing) return fade;
    final row = _motion._contentOpacityAt(t);
    return row + (fade - row) * card.progress.valueAt(t).clamp(0.0, 1.0);
  }

  static Rect? _header(MenuLayout layout) {
    for (final element in layout.elements) {
      if (element.kind == MenuPlacedKind.cardHeader) return element.rect;
    }
    return null;
  }

  static double _headerCenter(MenuLayout layout) =>
      _header(layout)?.center.dy ?? 0;

  /// Opens a card at time [t] out of target [index] of card [card], the
  /// submenu target [source]: brings back the card on its way back into
  /// that row, or grows a new one laid out by the law's `submenuLayout`. One on
  /// its way back into another row goes on beside it ([leaving]). Answers
  /// whether a card opened.
  bool open(double t, int card, int index, MenuTarget source) {
    final tuning = _tuning;
    final spring = card == 0
        ? tuning.submenuSpring
        : tuning.deeperSubmenuSpring;
    while (_cards.length > card && _cards.last.backing) {
      final last = _cards.removeLast();
      // Under those out of it: one that left earlier may still be on its way.
      final over = _leaving.indexWhere((each) => _isOver(each, last));
      _leaving.insert(over < 0 ? _leaving.length : over, last);
      _motion._frameMemo = null;
    }
    if (_cards.length != card) return false;
    final parent = card == 0 ? null : _cards.last;
    for (final last in _leaving) {
      if (last.source != index || !identical(last.parent, parent)) continue;
      _leaving.remove(last);
      _cards.add(last);
      _turn(last, t, backing: false);
      last.progress.retarget(t, 1, spring: spring);
      return true;
    }
    final layout = _motion.submenuLayout?.call(source);
    if (layout == null) return false;
    final shown = _motion.cards[card];
    final rowLocal = source.rect.center.dy - scrollOf(card);
    final rowCenter = shown.rect.top + rowLocal;
    final progress = _motion._ownCardProgress(spring);
    progress.retarget(t, 1);
    final opened = _Card(
      parent: parent,
      layout: layout,
      source: index,
      target: source,
      among: _motion._stack.layoutOf(card).targets.length,
      from: _fromRow(source, rowCenter),
      top: _clampTop(
        shown.rect.top +
            (rowLocal - tuning.cardLead) * (card == 0 ? 1 : tuning.parentScale),
        layout.height,
      ),
      progress: progress,
      height: _motion._ownCardHeight(math.min(layout.height, _motion._cap)),
    );
    opened.flex = _motion._flexOf(
      () => frame(opened, _motion.menuRect, _motion.now),
    );
    _cards.add(opened);
    _sources.clear();
    return true;
  }

  // The frame a card out of the row [source] grows from, its row's center
  // [center] down the menu's content.
  Rect _fromRow(MenuTarget source, double center) => Rect.fromCenter(
    center: Offset(_motion.menuWidth / 2, center),
    width: math.max(0, _motion.menuWidth - 2 * _tuning.cardStartInset),
    height: source.rect.height,
  );

  /// Sends the top card back into its row at time [t]; answers the index
  /// of the card that takes over, or null when no card is on top.
  int? back(double t) {
    final top = this.top;
    if (top == 0) return null;
    final card = _cards[top - 1];
    _turn(card, t, backing: true);
    card.progress.retarget(t, 0, spring: _tuning.backSpring);
    return top - 1;
  }

  /// Lays the cards out again from the targets that opened them, the root
  /// list laid out anew; answers the index of the first card whose target
  /// is gone, which closes with every card above it, or null.
  int? relayout(double t, {required bool animate}) {
    int? gone;
    for (var i = 0; i < _cards.length && gone == null; i++) {
      if (!_layAgain(_cards[i], t, animate: animate)) gone = i;
    }
    if (gone != null) _drop(gone);
    for (final card in [..._leaving]) {
      if (_leaving.contains(card) && !_layAgain(card, t, animate: animate)) {
        _leaving.remove(card);
        _forget(card);
      }
    }
    return gone;
  }

  // Lays [card] out again from the target that opened it; false where that is
  // gone.
  bool _layAgain(_Card card, double t, {required bool animate}) {
    final below = card.parent;
    final parent = below?.layout ?? _motion._root;
    final targets = parent.targets;
    // A submenu given another title in its place is the one it was.
    final at =
        _motion._indexOf(parent, card.target, card.source) ??
        (targets.length == card.among ? card.source : null);
    final source = at == null ? null : targets[at];
    final layout = source == null || source.kind != .submenu
        ? null
        : _motion.submenuLayout?.call(source);
    if (layout == null) return false;
    card
      ..layout = layout
      ..source = at!
      ..target = source!
      ..among = targets.length
      ..from = _fromRow(
        source,
        (below == null ? 0 : frame(below, Rect.zero, t).top) +
            source.rect.center.dy -
            _scrollOf(below),
      );
    _sources.clear();
    final height = math.min(layout.height, _motion._cap);
    if (!animate) {
      card.height.snap(t, height);
    } else if (height != card.height.target) {
      card.height.retarget(
        t,
        height,
        spring: height > card.height.target
            ? _tuning.growSpring
            : _tuning.shrinkSpring,
      );
    }
    card.scroll = math.min(card.scroll, _scrollRoom(layout));
    return true;
  }

  void _drop(int from) {
    while (_cards.length > from) {
      _forget(_cards.removeLast());
    }
  }

  // [card] is gone from the menu, and what still goes back into it.
  void _forget(_Card card) {
    _sources.clear();
    _motion._disownCard(card);
    _leaving.removeWhere((over) {
      final goes = _isOver(over, card);
      if (goes) _motion._disownCard(over);
      return goes;
    });
  }

  /// Drops every card.
  void clear() {
    _drop(0);
    _leaving
      ..forEach(_motion._disownCard)
      ..clear();
    _sources.clear();
  }

  /// Drops the cards on their way back that have reached their row by
  /// time [t].
  void dropGone(double t) {
    bool gone(_Card card) =>
        card.backing && card.progress.valueAt(t) < _tuning.cardGone;
    for (final cards in [_cards, _leaving]) {
      for (final card in [...cards.reversed]) {
        if (gone(card) && cards.remove(card)) _forget(card);
      }
    }
  }
}

/// A submenu card stacked over the menu.
class _Card({
  /// The card it grew out of, null for the root list.
  required final _Card? parent,
  required var MenuLayout layout,

  /// The index of the target in the card below that opened this one.
  required var int source,

  /// That target, as the card below was last laid out.
  required var MenuTarget target,

  /// How many targets the card below had then.
  required var int among,

  /// The frame the card grows out of, in content coordinates.
  required var Rect from,

  /// The top of the open card, in content coordinates.
  required var double top,
  required final MotionValue<double> progress,

  /// How tall the open card is. It takes the height of other rows on the
  /// springs of the root list's, at once: not measured.
  required final MotionValue<double> height,
}) {
  /// The card's own flex: UIKit attaches one to each list, and a finger on a
  /// card leaves the list under it where it is.
  late final MenuFlex flex;
  bool backing = false;

  /// How far the rows under the header are scrolled.
  double scroll = 0;

  /// The progress the card had where it last turned, back into its row or out
  /// of it again, and what it showed there; a new card's start until then.
  ({double at, _CardLook look}) turned = (
    at: 0,
    look: (rows: 0, bold: 0, chevron: 0),
  );
}

/// How much of a card's rows shows, how bold its header's title is and how far
/// the header's chevron has turned, 0 to 1 each.
typedef _CardLook = ({double rows, double bold, double chevron});
