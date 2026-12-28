part of 'tab_bar.dart';

/// The search tab's circle on its way into the field: its glass, the
/// magnifier travelling from the circle's center to the field's glyph and
/// the placeholder fading in over the morph's last 60 percent (matched to
/// a simulator film by eye).
class const _SearchCircle({
  required final ValueListenable<double> q,
  required final ValueListenable<double> placeholder,
  required final _SearchRoom room,
  required final Color glyph,
  // The field the circle turns into, or null for a plain one. A tab bar without
  // a search compiles this too: a field made here would put the text input in
  // every app with a tab bar.
  required final GlassSearchField? field,
  required final bool rtl,
  required final VoidCallback onTap,
  required final WidgetStatesController? statesController,
  required final FocusNode? focusNode,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassLargeContentViewer(
    title: GlassLocalizations.of(context).searchLabel,
    icon: const GlassSearchIcon(),
    child: RawGlassButton(
      onPressed: onTap,
      semanticLabel: GlassLocalizations.of(context).searchLabel,
      statesController: statesController,
      focusNode: focusNode,
      builder: (context, details) => GlassIsland.live(
        id: _BarIsland.circle,
        role: GlassRole.bar,
        frame: details.body,
        statesListenable: details.statesListenable,
        child: TabContentShown.around(context, details.label),
      ),
      child: CustomMultiChildLayout(
        delegate: _CircleLayout(
          q: q,
          room: room,
          rtl: rtl,
        ),
        children: [
          LayoutId(
            id: 0,
            child: GlassSearchIcon(color: glyph),
          ),
          LayoutId(
            id: 1,
            child: MotionTransition(
              opacity: placeholder,
              child: ClipRect(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Builder(
                    builder: (context) => SearchPlaceholder(
                      look: searchFieldLookOf(
                        context,
                        field?.style,
                      ),
                      states: const {},
                      scale: glassBarTextScaleOf(
                        context,
                        GlassTextRole.body,
                      ).inRow,
                      text: field?.placeholder,
                      growth: room.ofCircle,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The room of the search field's text while the bar turns into the field, as
/// the layout of the bar's parts finds it, before it lays the parts out.
final class _SearchRoom() {
  // The widths the field comes to rest at and is laid out at.
  double _rest = 0;
  double _field = 0;
  double _circle = 0;

  /// How much wider the field comes to rest than it is laid out.
  double ofField() => _rest - _field;

  /// How much wider the text in the circle would stand in the field at rest
  /// than in the room it is laid out with.
  double ofCircle() =>
      _rest -
      SearchFieldTuning.textInset -
      SearchFieldTuning.endInset -
      _circle;
}

class _CircleLayout({
  required final ValueListenable<double> q,
  required final _SearchRoom room,
  required final bool rtl,
}) extends MultiChildLayoutDelegate {
  this : super(relayout: q.inFrame);

  @override
  void performLayout(Size size) {
    const glyph = GlassSearchIcon.defaultSize;
    final t = q.value.clamp(0.0, 1.0);
    final grown = 1 + 0.15 * (1 - t);
    final box = Size(glyph.width * grown, glyph.height * grown);
    final start = Offset(
      rtl
          ? size.width - SearchFieldTuning.glyphInset - glyph.width / 2
          : SearchFieldTuning.glyphInset + glyph.width / 2,
      size.height / 2,
    );
    final center = Offset.lerp(size.center(Offset.zero), start, t)!;
    layoutChild(0, BoxConstraints.tight(box));
    positionChild(0, center - Offset(box.width / 2, box.height / 2));
    final width = math.max<double>(
      0,
      size.width - SearchFieldTuning.textInset - SearchFieldTuning.endInset,
    );
    room._circle = width;
    layoutChild(1, BoxConstraints.tight(Size(width, size.height)));
    positionChild(
      1,
      Offset(
        rtl
            ? size.width - SearchFieldTuning.textInset - width
            : SearchFieldTuning.textInset,
        0,
      ),
    );
  }

  @override
  bool shouldRelayout(_CircleLayout oldDelegate) =>
      rtl != oldDelegate.rtl ||
      !identical(q, oldDelegate.q) ||
      !identical(room, oldDelegate.room);
}
