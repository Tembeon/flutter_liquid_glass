part of 'bar.dart';

/// How a page has its navigation bar out of the way while one of its searches
/// is open, or its content has taken it away: one value, that of the page's
/// bar, so that what one bar gives and another takes back is never a half of
/// it.
@internal
final class const GlassBarAside({
  /// The opacity the bar fades by.
  required final ValueListenable<double> opacity,

  /// How far the bar stands above its place, in points, up negative.
  required final ValueListenable<double> rise,

  /// How much of the bar a scroll leaves of [opacity], told in the frame that
  /// tells [rise].
  required final ValueListenable<double> shown,
}) {
  /// Creates the value a page's bar gives.
  this;

  double get _opacity => opacity.value * shown.value;
}

/// How far the navigation bar is drawn from its place: widths of it toward the
/// leading side, and points down.
typedef _BarShift = ({double slide, double rise});

/// What a frame drew of the navigation bar: none, that of a page, or the last
/// one on its way out where it stood, as the page the bars went to has none.
enum _Drawn() {
  none,
  stands,
  leaves,
}

/// Where the navigation bar the pages share is drawn, out of its place or in
/// it: the one writer of its opacity and its shift.
///
/// Two things have it out of its place. A page with a search open, or with its
/// row scrolled away, has it out of the way ([GlassPageBarLink._aside]). And
/// while the topmost page moves over a page that differs from it in having a
/// navigation bar, as one that is not a glass page does, or leaves it, the bar
/// of the one that has a bar rides with it, a width aside where the other has
/// come all the way in, as iOS slides the bar a page hides. Where the page
/// cross-fades instead, its bar stands and fades with it
/// ([BarTransition.crossFade]).
///
/// Where the bars go to another page on a change, the bar goes from where it is
/// drawn to where that page has it: a page with its search open has its bar out
/// of the way, the one pushed from it has it in place. Where pages come or go
/// so fast that another of them rules how far aside it is, or a page gives its
/// bar up on the way, it slides on from there too: with that page, as far as
/// both have the same way to go, and by itself for what is left. NEAR, ours:
/// iOS's own way is not measured. A bar that goes leaves from where it is
/// drawn.
final class _BarStand(final GlassBarHost _host) {
  ValueListenable<double> get opacity => _opacity;
  final _opacity = ValueNotifier<double>(1);

  ValueListenable<_BarShift> get shift => _shift;
  final _shift = ValueNotifier<_BarShift>((slide: 0, rise: 0));

  // Which one the last frame drew, and how: what is new in the pages goes on
  // from there, however many of its parts are told one after another in a
  // frame.
  ({_Drawn bar, double opacity, _BarShift shift}) _drawn = (
    bar: .none,
    opacity: 1,
    shift: (slide: 0, rise: 0),
  );

  // How far the bar is on its way from [_from] to where its page has it.
  late final _way = MotionValue<double>(
    1,
    converter: MotionConverter.opacity,
    clock: _host._clock,
  )..addListener(_moved);
  ({double opacity, double rise}) _from = (opacity: 1, rise: 0);

  // The change that brings the bars to their page in this frame, or none that
  // puts them there at once, until it is laid out: the page may tell how it has
  // its bar only as it builds. A bar that comes afresh goes on from none: from
  // aside where it slides with a page, however far that page is by then, else
  // it fades in.
  ({BarTransition? on, bool afresh})? _change;

  // How much of its way the bar goes with the page that rules its slide: less
  // than all of that where the bar had less to go as the page set out.
  double _share = 1;

  // Where that way ends, as [_share] has it.
  double? _end;

  // How far aside of there the bar still is.
  late final _late = MotionValue<double>(
    0,
    restDistance: () => MotionRest.scale(_bar.width),
    clock: _host._clock,
  )..addListener(_moved);

  // What it hears of the page whose bar is drawn, and how present the topmost
  // page is.
  GlassBarAside? _aside;
  ValueListenable<double>? _presence;
  GlassPageBarLink? _slides;
  bool _follows = false;

  _Bar get _bar => _host._bars[GlassBarKind.navigation]!;

  /// The page whose navigation bar shows and how far aside, while the bar
  /// slides, and where its slide ends; null while it does not. A page on its
  /// way out uncovers the page the bars went to, which is not the one it lies
  /// on where the pages between them leave with it. A page that is not a glass
  /// page has no bar here.
  ({GlassPageBarLink shows, double slide, double end})? get rule {
    final top = _host._painter.value;
    if (top == null || !top._slides || (top._crossFades?.call() ?? false)) {
      return null;
    }
    final stands = identical(top, _host._shown);
    final below = stands ? top._below : _host._shown;
    final overForeign = below == null && top._previous != null;
    if (below == null && !overForeign) return null;
    final bare = top._declaration == null;
    if (bare == (below?._declaration == null)) return null;
    final p = top._presence?.value ?? 1;
    if (p >= 1 && stands) return null;
    return bare
        ? (shows: below!, slide: -p, end: stands ? -1 : 0)
        : (shows: top, slide: 1 - p, end: stands ? 0 : 1);
  }

  /// The page whose bar is drawn: the one that slides, else the one that has
  /// the bars.
  GlassPageBarLink? get page => rule?.shows ?? _host._shown;

  /// Whether the last frame drew a bar in the window, which goes on from
  /// there.
  bool get seen => _drawn.bar != .none && _drawn.shift.slide.abs() < 1 - 1e-3;

  /// The bar is laid out for the frame.
  void laidOut() {
    _change = null;
    _draws(
      page?._declaration != null
          ? .stands
          : _bar.inSight
          ? .leaves
          : .none,
    );
  }

  /// A page that is not a glass page lies over the bar as another one comes in
  /// over it: that one's bar goes on from none.
  void covered() => _draws(.none);

  void _draws(_Drawn bar) =>
      _drawn = (bar: bar, opacity: _opacity.value, shift: _shift.value);

  /// The bars went to another page, on the change [on], or at once with none;
  /// [afresh] where the last bar is out of sight by now, wherever it stands.
  void went({BarTransition? on, bool afresh = false}) {
    if (_drawn.bar == .leaves && !_bar.inSight) covered();
    _change = (on: on, afresh: afresh);
    if (on == null) _way.snap(_host._now, 1);
    follow();
  }

  /// Hears the page whose bar is drawn and the topmost one, as they are now:
  /// the pages, their order or their bars changed.
  void follow() {
    _follows = true;
    final another = _hearAside();
    final presence = _host._painter.value?._presence;
    if (!identical(presence, _presence)) {
      _presence?.removeListener(_moved);
      _presence = presence?..addListener(_moved);
    }
    switch (_change) {
      case (on: final change?, :final afresh):
        _turn(change, fades: afresh && rule == null);
      // The page put another bar in the place of its own.
      case null when another && _aside != null:
        _turn(BarTransition.standard);
      case _:
    }
    _slideOn();
    _follows = false;
    _resolve();
  }

  // On the change that brings the bars to their page, the bar goes from where
  // it was drawn to where that page has it, or [fades] in there.
  void _turn(BarTransition change, {bool fades = false}) {
    final to = (
      opacity: _aside?._opacity ?? 1,
      rise: _aside?.rise.value ?? 0,
    );
    final from = fades
        ? (opacity: 0.0, rise: to.rise)
        : (opacity: _drawn.opacity, rise: _drawn.shift.rise);
    if (!fades && _drawn.bar == .none || from == to) {
      if (_way.value < 1) _way.snap(_host._now, 1);
      return;
    }
    _from = from;
    _way
      ..snap(_host._now, 0)
      ..animate(
        _host._now,
        1,
        animation: _animationOf(change),
        delay: change.contentDelay,
      );
  }

  // How far aside the bar is now.
  double get _slide {
    final rule = this.rule;
    if (rule == null) return _late.value;
    return rule.end + _share * (rule.slide - rule.end) + _late.value;
  }

  // A bar in the window slides on from there, whichever page rules it now.
  void _slideOn() {
    final rule = this.rule;
    final from = switch (_change) {
      (afresh: true, on: _)
          when rule != null && identical(rule.shows, _host._shown) =>
        rule.slide.sign,
      _ => seen ? _drawn.shift.slide : null,
    };
    if (from == _slide && rule?.end == _end) return;
    _end = rule?.end;
    final way = rule == null ? 0.0 : rule.slide - rule.end;
    final left = from == null ? way : from - (rule?.end ?? 0);
    _share = way == 0 ? 1 : clampDouble(left / way, 0, 1);
    final late = left - _share * way;
    if (late == 0) {
      _late.snap(_host._now, 0);
      return;
    }
    _late
      ..shift(0, late - _late.value)
      ..animate(_host._now, 0, animation: _animationOf(_bar.pushSpec));
  }

  MotionAnimation _animationOf(BarTransition change) => change.contentAnimation
      .resolve(reduceMotion: _bar.motion.traits.reduceMotion);

  // Hears how the page whose bar is drawn has it stand; tells whether that is
  // another one's word than before.
  bool _hearAside() {
    final aside = page?._aside;
    if (identical(aside, _aside)) return false;
    _hear(aside);
    return true;
  }

  void _hear(GlassBarAside? aside) {
    _aside?.opacity.removeListener(_moved);
    _aside?.rise.removeListener(_moved);
    _aside?.shown.removeListener(_moved);
    _aside = aside
      ?..opacity.addListener(_moved)
      ..rise.addListener(_moved)
      ..shown.addListener(_moved);
  }

  // The bar moves by itself, with a search or with the page over the others.
  void _moved() {
    if (_follows) return;
    // The bar may begin or cease to slide.
    _hearAside();
    _resolve();
    if (_change == null) _draws(_drawn.bar);
  }

  void _resolve() {
    final rule = this.rule;
    if (rule == null) _share = 1;
    if (!identical(rule?.shows, _slides)) {
      _slides = rule?.shows;
      _bar.rebuild();
    }
    if (page?._declaration == null) return;
    final toOpacity = _aside?._opacity ?? 1;
    final toRise = _aside?.rise.value ?? 0;
    final p = _way.value;
    _shift.value = (
      slide: _slide,
      // On its way, a bar that comes in does so in its place, and one that goes
      // leaves from where it stands.
      rise: p >= 1 || _from.opacity <= 0
          ? toRise
          : toOpacity <= 0
          ? _from.rise
          : lerpDouble(_from.rise, toRise, p)!,
    );
    final opacity = p >= 1
        ? toOpacity
        : lerpDouble(_from.opacity, toOpacity, p.clamp(0.0, 1.0))!;
    if (opacity == _opacity.value) return;
    _opacity.value = opacity;
    if (_bar.items != null) _bar.publish();
  }

  void dispose() {
    _hear(null);
    _presence?.removeListener(_moved);
    _late.removeListener(_moved);
    _way.removeListener(_moved);
    _opacity.dispose();
    _shift.dispose();
  }
}
