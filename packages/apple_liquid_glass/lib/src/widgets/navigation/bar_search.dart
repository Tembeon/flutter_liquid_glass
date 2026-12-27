part of 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';

// Where a page's toolbar search has the page's bar.
sealed class const _SearchStand();

// The field stands in its run, among the page's items.
final class const _SearchAtRest() extends _SearchStand;

// The bar lays the page out focused: the field and its close button above the
// keyboard, [keyboard] high, the other items gone.
final class const _SearchFocused(final double keyboard) extends _SearchStand;

// The bar is laid out at rest, and the field still on its way back there.
final class const _SearchReturning() extends _SearchStand;

// A page's toolbar search as its bar lays it out.
final class _PageSearch() {
  _SearchStand stand = const _SearchAtRest();

  bool get focused => stand is _SearchFocused;

  // The page's lift its navigation bar rises out of the search's way by
  // (PageLift.searchingOf), or null.
  ValueNotifier<double>? searching;

  // How far the search has the navigation bar out of its way, 0 to 1. The page
  // is laid out by it, before its bars: what one of them learns as it builds or
  // lays out waits for its resolve phase ([_Bar.runInResolve]), which lays the
  // page out again in the same frame.
  double get lift => searching?.value ?? 0;
  set lift(double value) => searching?.value = value;

  // What assistive technology reads for the close button, or null for the
  // localized "Close".
  String? closeLabel;

  // Ends the search, as the close button does; the field's slot sets it.
  VoidCallback? end;

  // The search item's controller, which says whether the search is open
  // while no slot hosts the field.
  GlassSearchController? controller;

  // The State of the field's slot while one is built: its motion then says
  // where the search stands.
  State? slot;
}

// A toolbar's search field on its capsule. It hosts the field's search: as
// the search turns to the focus or back, the bar heads to the other
// configuration on the search's spring ([_Bar.searchTurned]), and between
// the turns the field rides on the keyboard ([_Bar.searchKeyboard]). The
// bar draws the field's glass, and a touch on the field lifts its capsule.
class const _SearchSlot({
  required final _Bar bar,
  required final Object id,
  required final GlassBarSearchItem item,
}) extends StatefulWidget {
  @override
  State<_SearchSlot> createState() => _SearchSlotState();
}

class _SearchSlotState() extends State<_SearchSlot> with SearchLaw {
  late final MotionClock _clock = widget.bar.motion.clock;
  late final _motion = SearchMotion(clock: _clock);
  late final _turned = _motion.select((m) => m.isTurnedToFocus);
  @override
  late final ValueListenable<bool> returned = _motion.select(
    (m) => m.progress == 0,
  );

  // How far the field has come into focus for the navigation bar, which
  // rises out of the way with the page as the field takes the focus and
  // stands back at once when it lets it go.
  late final _rise = MotionValue<double>(
    0,
    spring: SearchMotionInternal.toolbarBarSpring,
    converter: MotionConverter.opacity,
    clock: _clock,
  );

  // The field draws no glass of its own: its capsule is the bar's.
  final _glass = MotionSelection<double>(() => 0);

  ValueListenable<double>? _keyboard;
  VoidCallback? _end;

  GlassPageBarLink? get _page => _pageOf(widget.id);

  double _growth() => widget.bar.growthOf(widget.id);

  @override
  void initState() {
    super.initState();
    _rise.addListener(_rose);
    _turned.addListener(_turn);
    returned.addListener(_back);
    if (_page?._search case final search?) {
      search.slot = this;
      if (search.focused) {
        final t = _clock.now;
        _motion.snap(t, focused: true);
        _rise.snap(t, 1);
      }
    }
  }

  @override
  void didUpdateWidget(_SearchSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _attach();
  }

  @override
  void dispose() {
    _rise.removeListener(_rose);
    _turned.removeListener(_turn);
    returned.removeListener(_back);
    _keyboard?.removeListener(_keyboardMoved);
    final page = _page;
    if (page?._search case final search? when identical(search.slot, this)) {
      search
        ..slot = null
        ..end = null;
      if (!widget.item.controller.isOpen) {
        search.lift = 0;
        widget.bar.searchGone(page!);
      }
    }
    super.dispose();
  }

  // Gives the page's search what the bar asks of the field's: how far the
  // navigation bar rises, and the end its close button calls. An open
  // search outlives its field: built again, the field starts where it
  // stands ([_Bar.standAsControlled]).
  void _attach() {
    _page?._search
      ?..slot = this
      ..end = _end;
    _rose();
  }

  // The page's search holds its lift only while the page lives
  // ([GlassBarClient.dispose]): the field may leave after it.
  void _rose() {
    void lift() => _page?._search?.lift = _rise.value;
    if (SchedulerBinding.instance.schedulerPhase !=
        SchedulerPhase.persistentCallbacks) {
      return lift();
    }
    widget.bar.runInResolve(() {
      if (mounted) lift();
    });
  }

  void _turn() {
    final page = _page;
    if (page == null || _motion.turnedAt == null) return;
    widget.bar.searchTurned(
      page,
      focused: _turned.value,
      keyboard: _keyboard?.value ?? 0,
    );
  }

  void _back() {
    final page = _page;
    if (page != null && returned.value) widget.bar.searchReturned(page);
  }

  void _keyboardMoved() {
    final page = _page;
    if (page != null && _turned.value) {
      widget.bar.searchKeyboard(page, _keyboard!.value);
    }
  }

  @override
  void begin(double t, {required double keyboard}) {
    _rise.retarget(t, 1);
    if (_motion.isFocused) return;
    if (keyboard > 0) {
      _motion.focus(t);
    } else {
      _motion.focusAfterKeyboard(t);
    }
  }

  @override
  void end(double t) {
    _rise.snap(t, 0);
    _motion.unfocus(t);
  }

  @override
  void keyboardRose(double t) =>
      _motion.keyboardRose(t, lag: SearchMotion.keyboardLag);

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final field = item.field;
    assert(
      field is! GlassSearchField ||
          identical(field.controller, item.controller),
      'The GlassSearchField of a search item has another controller than '
      'the item: give both the same GlassSearchController.',
    );
    return MotionScope(
      motion: _motion,
      child: SearchHost(
        law: this,
        field: field ?? GlassSearchField(controller: item.controller),
        controller: item.controller,
        fieldHeight: widget.bar.metrics.capsuleHeight,
        fieldGlass: _glass,
        fieldPress: widget.bar.inputOf(widget.id).island.press,
        builder: (context, parts) {
          if (!identical(parts.keyboard, _keyboard)) {
            _keyboard?.removeListener(_keyboardMoved);
            _keyboard = parts.keyboard..addListener(_keyboardMoved);
          }
          _end = parts.end;
          _attach();
          return SearchFieldGrowth(growth: _growth, child: parts.field);
        },
      ),
    );
  }
}
