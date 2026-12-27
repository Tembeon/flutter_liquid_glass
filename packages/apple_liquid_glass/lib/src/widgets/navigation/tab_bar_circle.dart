part of 'tab_bar.dart';

/// The search tab's circle on its way into the field: its glass, the
/// magnifier travelling from the circle's center to the field's glyph and
/// the placeholder fading in over the morph's last 60 percent (matched to
/// a simulator film by eye).
class const _SearchCircle({
  required final ValueListenable<double> q,
  required final ValueListenable<double> placeholder,
  required final ValueListenable<double> placeholderScale,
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
        child: details.label,
      ),
      child: CustomMultiChildLayout(
        delegate: _CircleLayout(
          q: q,
          textScale: placeholderScale,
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
              scale: placeholderScale,
              alignment: rtl ? Alignment.centerRight : Alignment.centerLeft,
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
                      scale: GlassTextScale.of(
                        context,
                        min: _restingTextScale.min,
                        max: _restingTextScale.max,
                        role: GlassTextRole.body,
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
  // How much larger the field's text is than the circle's.
  double _fieldText = 1;
  double _circle = 0;

  /// How much wider the field comes to rest than it is laid out.
  double ofField() => _rest - _field;

  /// How much wider the text in the circle would stand in the field at rest, in
  /// the circle's text size, than in the room it is laid out with.
  double ofCircle() =>
      (_rest - SearchFieldTuning.textInset - SearchFieldTuning.endInset) /
          _fieldText -
      _circle;
}

class _CircleLayout({
  required final ValueListenable<double> q,
  required final ValueListenable<double> textScale,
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
    // The text grows from its start, into the room it has at its scale.
    final width =
        math.max<double>(
          0,
          size.width - SearchFieldTuning.textInset - SearchFieldTuning.endInset,
        ) /
        textScale.value;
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
      !identical(textScale, oldDelegate.textScale) ||
      !identical(room, oldDelegate.room);
}

/// The text sizes the search circle's field keeps while it has no focus:
/// Large to Extra Extra Large, as the field UIKit hosts in the tab bar.
const _restingTextScale = (min: 1.0, max: 21 / 17);

/// How much larger the open field's text is at [context] than the circle's.
double _fieldTextOver(BuildContext context) {
  double at({required double max, double? min}) => GlassTextScale.of(
    context,
    min: min,
    max: max,
    role: GlassTextRole.body,
  ).inRow.scaler.scale(GlassTextRole.body.size);
  return at(max: SearchFieldTuning.maxTextScale) /
      at(min: _restingTextScale.min, max: _restingTextScale.max);
}
