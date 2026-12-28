part of 'tab_bar.dart';

enum _SearchSlot() {
  bar,
  circle,
  field,
  close,
}

/// Where the parts of a search tab's search stand.
typedef _SearchRects = ({
  /// The search tab's circle at rest.
  Rect circle,

  /// The field while the search is open and its field has no focus.
  Rect field,

  /// The field over the keyboard.
  Rect focusedField,

  /// The close button beside the field over the keyboard.
  Rect close,
});

/// Where a bar has the parts of its search tab's search.
@immutable
abstract class const _SearchPlaces() {
  /// Tells when the parts move by themselves, or null where they do not.
  Listenable? get changes => null;

  /// The parts in a box of [size] whose keyboard stands [keyboard] above its
  /// bottom.
  _SearchRects at(Size size, {required double keyboard});
}

/// The search tab's search of a bar: its motion, which turns the circle into
/// the field and has it rise over the keyboard, the field's focus, and the
/// query, which goes with the search. The bar lays the parts out where its
/// [_SearchPlaces] have them.
mixin _SearchTabLaw<T extends StatefulWidget> on State<T>, SearchLaw {
  /// The search tab.
  GlassTabBarSearch get _search;

  late final _motion = SearchTabMotion(
    open: _search.controller.isOpen,
    clock: MotionClockScope.of(context),
  );
  late final _activated = _motion.select((m) => m.activated);
  // The group around the field, the app's or the bar's, whose first
  // focusable widget the search gives the focus to.
  final _field = FocusNode(debugLabel: 'GlassTabBar search');
  late final _q = _motion.select((m) => m.morph);
  late final _p = _motion.select((m) => m.focus.progress);
  late final _rises = _motion.select((m) => m.focus.isTurnedToFocus);
  late final _placeholder = _motion.select((m) => m.placeholder);
  final _room = _SearchRoom();
  late final _closeScale = _motion.select(
    (m) => SearchMotion.appearScaleFor(m.focus.progress),
  );
  late final _resting = _motion.select((m) => m.resting);
  late final _settled = _motion.select((m) => m.settled);
  late final _travelling = _motion.select((m) => !m.settled);
  late final _closeShown = _motion.select((m) => m.closeShown);
  late final _returned = _motion.select((m) => m.focus.progress == 0);
  late GlassSearchController _heard;

  double get _now => _motion.clock.now;

  @override
  bool get blurEnds => true;

  @override
  ValueListenable<bool> get returned => _returned;

  @override
  void initState() {
    super.initState();
    _heard = _search.controller..addListener(_changed);
    _activated.addListener(_activate);
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(_heard, _search.controller)) return;
    _heard.removeListener(_changed);
    _heard = _search.controller..addListener(_changed);
    _changed();
  }

  @override
  void dispose() {
    _heard.removeListener(_changed);
    _activated.removeListener(_activate);
    _cancelClear?.call();
    _field.dispose();
    super.dispose();
  }

  void _activate() {
    if (mounted && _motion.activated && !_field.hasFocus) {
      _field.traversalDescendants.firstOrNull?.requestFocus();
    }
  }

  VoidCallback? _cancelClear;

  void _changed() {
    final open = _heard.isOpen;
    if (open == _motion.isOpen) return;
    _cancelClear?.call();
    _cancelClear = null;
    setState(() => _motion.turn(_now, open: open));
    if (!open) {
      _field.unfocus();
      // The query clears after the frame that closed the search, as the
      // field turns back. On the clock, which goes on under a page, where the
      // motion stands still.
      _cancelClear = _motion.clock.schedule(_now + 1e-6, (_) {
        _cancelClear = null;
        _heard.clear();
      });
    }
  }

  @override
  void begin(double t, {required double keyboard}) {
    _motion.focused(t, keyboard: keyboard);
  }

  @override
  void end(double t) {
    _motion.unfocused(t);
  }

  @override
  void keyboardRose(double t) => _motion.keyboardRose(t);

  // The search's host, whose parts [builder] lays out.
  Widget _hosted({
    required double fieldHeight,
    required Widget Function(BuildContext context, SearchParts parts) builder,
    VoidCallback? onClose,
  }) {
    final controller = _search.controller;
    assert(
      _search.field is! GlassSearchField ||
          identical(
            (_search.field! as GlassSearchField).controller,
            controller,
          ),
      'The GlassSearchField of a GlassTabBarSearch has another '
      'controller than the search: give both the same '
      'GlassSearchController.',
    );
    return MotionScope(
      motion: _motion,
      child: SearchHost(
        law: this,
        fieldGroup: _field,
        closedBy: controller,
        onClose: onClose,
        fieldHeight: fieldHeight,
        field: _search.field ?? GlassSearchField(controller: controller),
        builder: builder,
      ),
    );
  }

  Widget _overlay(
    _SearchPlaces places,
    SearchParts parts,
    List<Widget> children,
  ) => CustomMultiChildLayout(
    delegate: _SearchOverlayLayout(
      q: _q,
      p: _p,
      keyboard: parts.keyboard,
      rises: _rises,
      room: _room,
      places: places,
    ),
    children: children,
  );

  // The search tab's circle on its way into the field and back, which takes a
  // tap at rest.
  Widget _circleIn(
    BuildContext context,
    _SearchPlaces places,
    SearchParts parts,
  ) => _overlay(places, parts, [
    LayoutId(
      id: _SearchSlot.circle,
      child: MotionVisibility(
        visible: _travelling,
        child: MotionVisibility(
          visible: _resting,
          maintainPaint: true,
          maintainSemantics: true,
          child: ExcludeFocus(
            excluding: _motion.isOpen,
            child: _SearchCircle(
              q: _q,
              placeholder: _placeholder,
              room: _room,
              glyph: GlassTheme.colorsOf(context).label,
              field: switch (_search.field) {
                final GlassSearchField field => field,
                _ => null,
              },
              rtl: context.isRightToLeft,
              onTap: _search.controller.openView,
              statesController: _search.statesController,
              focusNode: _search.focusNode,
            ),
          ),
        ),
      ),
    ),
  ]);

  // The open search's field, once the circle has turned into it, and its close
  // button.
  Widget _fieldIn(_SearchPlaces places, SearchParts parts) =>
      _overlay(places, parts, [
        LayoutId(
          id: _SearchSlot.field,
          child: MotionVisibility(
            visible: _settled,
            maintainSemantics: true,
            child: SearchFieldGrowth(
              growth: _room.ofField,
              child: parts.field,
            ),
          ),
        ),
        LayoutId(
          id: _SearchSlot.close,
          child: MotionVisibility(
            visible: _closeShown,
            child: MotionTransition(
              opacity: _p,
              scale: _closeScale,
              child: parts.close,
            ),
          ),
        ),
      ]);
}

/// Places the search circle, the field and the close button from [q], [p] and
/// [keyboard] where [places] have them, without laying out what lies around
/// them.
class _SearchOverlayLayout({
  required final ValueListenable<double> q,
  required final ValueListenable<double> p,
  required final ValueListenable<double> keyboard,
  // Whether the field stands over the keyboard or is on its way there.
  required final ValueListenable<bool> rises,
  required final _SearchRoom room,
  required final _SearchPlaces places,
}) extends MultiChildLayoutDelegate {
  this
    : super(
        relayout: Listenable.merge([
          q.inFrame,
          p.inFrame,
          places.changes,
          keyboard.inFrame,
        ]),
      );

  @override
  void performLayout(Size size) {
    final at = places.at(size, keyboard: keyboard.value);
    void place(_SearchSlot slot, Rect rect) {
      if (!hasChild(slot)) return;
      final box = Rect.fromLTWH(
        rect.left,
        rect.top,
        math.max(0, rect.width),
        math.max(0, rect.height),
      );
      layoutChild(slot, BoxConstraints.tight(box.size));
      positionChild(slot, box.topLeft);
    }

    final focus = p.value;
    // One shape: the circle morphs into the field where the field rises
    // to, glass and text together, from the morph's first frame.
    final risen = lerpRect(at.field, at.focusedField, focus);
    room
      .._rest = (rises.value ? at.focusedField : at.field).width
      .._field = risen.width;
    place(_SearchSlot.circle, Rect.lerp(at.circle, risen, q.value)!);
    place(_SearchSlot.field, risen);
    final h = at.field.height;
    final closeFrom = Rect.fromLTWH(
      at.close.left < at.focusedField.left ? at.field.left : at.field.right - h,
      at.field.top,
      h,
      h,
    );
    place(_SearchSlot.close, Rect.lerp(closeFrom, at.close, focus)!);
  }

  @override
  bool shouldRelayout(_SearchOverlayLayout oldDelegate) =>
      places != oldDelegate.places ||
      !identical(q, oldDelegate.q) ||
      !identical(p, oldDelegate.p) ||
      !identical(rises, oldDelegate.rises) ||
      !identical(room, oldDelegate.room) ||
      !identical(keyboard, oldDelegate.keyboard);
}
