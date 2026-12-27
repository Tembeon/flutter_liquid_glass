part of 'bar.dart';

/// What a bar shows in a custom item: a subtree that its [key] moves between
/// the item and [_CoveredContents], which keeps it while its page is covered.
final class const _Content(final GlobalKey key, final Widget child) {
  Widget get subtree => GlassMovableSubtree(key: key, child: child);
}

/// The contents of the custom items of a bar's pages, which live as long as
/// their page has them, covered by another page too, as the page's own do.
///
/// Items of two pages under one key show one content where both give it the
/// same kind of widget, as Flutter tells it ([Widget.canUpdate]): its State
/// goes on from page to page, as the item does. Otherwise each page has its
/// own.
///
/// UIKit: a `customView`, a view its item holds, on the screen or not.
final class _Contents(final _Bar _bar) {
  Map<(GlassPageBarLink, Object), _Content> _of = {};
  Map<Object, _Content> _shown = const {};

  /// The contents no item shows now, of the pages that are covered.
  List<_Content> covered = const [];

  /// What the item [id] shows.
  _Content? operator [](Object id) => _shown[id];

  /// Follows what the bar shows, [roster], and what its pages have.
  void follow(Map<Object, _Button> roster) {
    final before = _shown;
    final kept = <(GlassPageBarLink, Object), _Content>{};
    _shown = {};
    for (final MapEntry(key: id, value: button) in roster.entries) {
      final item = button.item;
      final page = _bar.pageOf[id];
      if (item is! GlassBarCustomItem || page == null) continue;
      final from = _of[(page, id)] ?? before[id];
      final goesOn = from != null && Widget.canUpdate(from.child, item.child);
      _shown[id] = kept[(page, id)] = _Content(
        goesOn ? from.key : GlobalKey(),
        item.child,
      );
    }
    final shown = {for (final content in _shown.values) content.key};
    final out = <GlobalKey, _Content>{};
    final covers = <GlassPageBarLink>{};
    for (final page in _bar.host._pages) {
      for (final (id, child) in _bar.customContents(page)) {
        if (kept.containsKey((page, id))) continue;
        final from = _of[(page, id)];
        if (from == null || !Widget.canUpdate(from.child, child)) continue;
        final content = kept[(page, id)] = _Content(from.key, child);
        if (shown.contains(content.key)) continue;
        out[content.key] = content;
        covers.add(page);
      }
    }
    _of = kept;
    covered = [...out.values];
    _bar.coveredPages = covers;
  }
}

/// The [contents] of covered pages, as a navigator keeps the pages themselves:
/// under an opaque entry of an [Overlay], which neither lays out, paints nor
/// reads what is under it, stops its tickers, and does the same to what that
/// opened in the overlay.
class const _CoveredContents(final List<_Content> contents)
    extends StatefulWidget {
  @override
  State<_CoveredContents> createState() => _CoveredContentsState();
}

class _CoveredContentsState() extends State<_CoveredContents> {
  late final _under = OverlayEntry(
    maintainState: true,
    builder: (_) => ExcludeFocus(
      child: Stack(
        children: [for (final content in widget.contents) content.subtree],
      ),
    ),
  );
  final _cover = OverlayEntry(
    opaque: true,
    builder: (_) => const SizedBox.shrink(),
  );

  @override
  void didUpdateWidget(_CoveredContents oldWidget) {
    super.didUpdateWidget(oldWidget);
    _under.markNeedsBuild();
  }

  @override
  void dispose() {
    for (final entry in [_under, _cover]) {
      entry
        ..remove()
        ..dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Overlay(clipBehavior: Clip.none, initialEntries: [_under, _cover]);
}
