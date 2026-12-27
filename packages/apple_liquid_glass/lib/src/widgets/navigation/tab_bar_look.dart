part of 'tab_bar.dart';

class const _TabContent({
  required final GlassTabDestination destination,
  required final GlassTabBarMetrics metrics,
  required final GlassTabBarStyle look,
  required final Set<WidgetState> states,

  /// Whether this is the copy that travels to the minimized bar's circle.
  required final bool circled,
  required final MotionSelection<double>? morph,

  /// Whether the tab's title shows.
  final bool titled = true,

  /// See [_TabItem.narrow].
  final bool narrow = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final color = StateColors(context, states)(look.foregroundColor);
    final selected = states.contains(WidgetState.selected);
    final badge = destination.badge;
    final scale = GlassTextScale.fixed(context, followsBoldText: false).inRow;
    final content = scale.apply(
      _TabItem(
        morph: morph,
        titleGoneAt: circled ? TabBarMinimizeMotion.lensGoneAt : null,
        circleBadge: circled,
        metrics: metrics,
        narrow: narrow,
        children: [
          IconTheme.merge(
            data: IconThemeData(color: color, size: metrics.glyphSize),
            child: destination.glyphOf(selected: selected),
          ),
          if (titled)
            DefaultTextStyle.merge(
              style: scale.resolve(
                look.textStyle!.resolve(states)!.copyWith(color: color),
              ),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              child: _TabTitle(scale: scale, child: destination.label),
            )
          else
            const SizedBox.shrink(),
          ?badge,
        ],
      ),
    );
    return GlassHighlightPaint.held(
      heldStates: states,
      focusColor: look.focusColor,
      hoverColor: look.hoverColor,
      inside: true,
      wash: true,
      child: destination.dropped(
        SizedBox.expand(child: Center(child: content)),
        borderRadius: const BorderRadius.all(Radius.circular(1000)),
      ),
    );
  }
}
