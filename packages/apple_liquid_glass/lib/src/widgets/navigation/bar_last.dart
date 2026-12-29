part of 'bar.dart';

/// The bars that a page on its way out has to stay for: what lies under it is
/// not a glass page, which shows none and covers the slot of the page below, so
/// only the slot of the one that leaves draws them.
///
/// A page that a finger threw off is out well before a toolbar has faded, which
/// goes on over a glass page in the slot of that one. It is over here as well
/// once nothing of the bars shows any more or, where they are on their way to
/// the page below, once what covered that one has gone.
final class _LastBars(final GlassBarHost _host) {
  // The column's bar stands in no page's slot.
  bool _inSight() => const [
    GlassBarKind.navigation,
    GlassBarKind.toolbar,
  ].any((kind) => _host._bars[kind]!.shows(MotionRest.opacity));

  // What covered the page the bars come to, until it has gone off it.
  final _cover = ValueNotifier<OverlayEntry?>(null);

  /// [cover], which is not a glass page, goes off the page the bars come to.
  void uncoveredBy(Route<Object?>? cover) => _setCover(
    (_host._pages.top?._leaves ?? false)
        ? cover?.overlayEntries.lastOrNull
        : null,
  );

  void _setCover(OverlayEntry? entry) {
    _cover.value?.removeListener(_mounted);
    _cover.value = switch (entry) {
      OverlayEntry(mounted: true) => entry..addListener(_mounted),
      _ => null,
    };
  }

  // It has gone, or is mounted elsewhere in the overlay.
  void _mounted() => _setCover(_cover.value);

  /// Whether they still are in the slot of [page].
  bool standIn(GlassPageBarLink page) =>
      identical(_host._painter.value, page) &&
      (_cover.value != null || _host._pages.heir == null && _inSight());

  /// What [standIn] tells from.
  late final List<Listenable> sources = [
    _host._painter,
    _host._stand.shift,
    _host._stand.opacity,
    MotionSelection<bool>(_inSight, clock: _host._clock),
    _cover,
  ];

  void dispose() {
    _setCover(null);
    _cover.dispose();
  }
}

/// Whether [_page], on its way out, has to stay for the bars.
final class _StaysForBars(final GlassPageBarLink _page)
    extends HeardThrough
    implements ValueListenable<bool> {
  _LastBars get _bars => _page.host._last;

  @override
  Iterable<Listenable> get sources => _bars.sources;

  @override
  bool get value => _bars.standIn(_page);
}
