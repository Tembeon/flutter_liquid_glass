part of 'tab_bar.dart';

/// The search tab's circle on its way into the field: its glass, the
/// magnifier travelling from the circle's center to the field's glyph and
/// the placeholder fading in over the morph's last 60 percent (matched to
/// a simulator film by eye).
class const _SearchCircle({
  required final ValueListenable<double> q,
  required final ValueListenable<double> placeholder,
  required final ValueListenable<double> placeholderScale,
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
    child: Semantics(
      container: true,
      button: true,
      label: GlassLocalizations.of(context).searchLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: RawGlassButton(
        onPressed: onTap,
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
          delegate: _CircleLayout(q: q, rtl: rtl),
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
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _CircleLayout({
  required final ValueListenable<double> q,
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
    final text = Rect.fromLTRB(
      rtl ? 8 : SearchFieldTuning.textInset,
      0,
      rtl ? size.width - SearchFieldTuning.textInset : size.width - 8,
      size.height,
    );
    layoutChild(
      1,
      BoxConstraints.tight(
        Size(math.max(0, text.width), math.max(0, text.height)),
      ),
    );
    positionChild(1, text.topLeft);
  }

  @override
  bool shouldRelayout(_CircleLayout oldDelegate) =>
      rtl != oldDelegate.rtl || !identical(q, oldDelegate.q);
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
