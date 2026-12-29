part of 'bar.dart';

/// What a bar knows an item by: UIKit's semantic id of a bar button item,
/// in its order (an explicit identifier, then the image, then the title,
/// then the object), without its system items, which this library has
/// none of.
///
/// Items match across changes of the bar by their identity and the order
/// among items of the same identity ([GlassBarItemId]). An identity that
/// [crossesPages] matches items of another page too, so on a push or a pop
/// an item both pages have stays, or travels to its new place; the others
/// belong to their page, as UIKit tells such items apart by the object.
@immutable
sealed class const _ItemIdentity() {
  factory _ItemIdentity.of(GlassBarItem item) => switch (item) {
    GlassBarItem(key: final key?) => _Explicit(key),
    GlassBarButton(:final icon, :final label) => switch ((
      icon,
      label,
    )) {
      (Icon(icon: final image?), _) => _Image(image),
      (_, Text(data: final title?)) => _Title(title),
      _ => const _Place(),
    },
    GlassBarCustomItem(:final child) => _CustomView(child.runtimeType),
    GlassBarSearchItem() => const _CustomView(GlassBarSearchItem),
  };

  /// Whether the identity matches items of another page.
  bool get crossesPages;
}

final class const _Explicit(final LocalKey key) extends _ItemIdentity {
  @override
  bool get crossesPages => true;

  @override
  bool operator ==(Object other) => other is _Explicit && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

final class const _Image(final IconData icon) extends _ItemIdentity {
  @override
  bool get crossesPages => true;

  @override
  bool operator ==(Object other) => other is _Image && other.icon == icon;

  @override
  int get hashCode => icon.hashCode;
}

final class const _Title(final String text) extends _ItemIdentity {
  @override
  bool get crossesPages => true;

  @override
  bool operator ==(Object other) => other is _Title && other.text == text;

  @override
  int get hashCode => text.hashCode;
}

// A custom view is its object in UIKit; a widget is rebuilt, so the kind of
// its child stands for it within its page.
final class const _CustomView(final Type kind) extends _ItemIdentity {
  @override
  bool get crossesPages => false;

  @override
  bool operator ==(Object other) => other is _CustomView && other.kind == kind;

  @override
  int get hashCode => kind.hashCode;
}

// An item with neither an icon nor a title to know it by: its order among
// such items of its page.
final class const _Place() extends _ItemIdentity {
  @override
  bool get crossesPages => false;

  @override
  bool operator ==(Object other) => other is _Place;

  @override
  int get hashCode => (_Place).hashCode;
}

// An identity that does not cross pages, held to its page and to the bar of the
// page that declares it: a column has the items of both, and as one bar's come
// and go the other's stay what they are.
@immutable
final class const _PageId(
  final GlassPageBarLink page,
  final GlassBarKind declaredBy,
  final _ItemIdentity identity,
) {
  @override
  bool operator ==(Object other) =>
      other is _PageId &&
      identical(other.page, page) &&
      other.declaredBy == declaredBy &&
      other.identity == identity;

  @override
  int get hashCode => Object.hash(identityHashCode(page), declaredBy, identity);
}

/// The key and the title of the bar item that [widget] draws, or null for a
/// widget that draws none: how a test finds a bar item, as `find.glassBarItem`
/// of `apple_liquid_glass_test` does. An item the bar has no room for is none.
///
/// The key is the item's [GlassBarItem.key], where it is the first of that key
/// on its bar; the title is what a screen reader reads for it, its label as a
/// rule.
///
/// Null in release builds, as Flutter's members for tests answer nothing
/// there.
({LocalKey? key, String? title})? debugGlassBarItemOf(Widget widget) {
  if (kReleaseMode || widget is! _BarItem) return null;
  if (!widget.bar.itemFrames.containsKey(widget.id)) return null;
  return (
    key: _explicitKeyOf(widget.id),
    title: switch (widget.button.item) {
      final GlassBarItem shown => _BandState._labelOf(shown),
      _ => null,
    },
  );
}

// The key an item carries, when the app gave it one.
LocalKey? _explicitKeyOf(Object id) {
  final identity = id is _PageId ? id.identity : id;
  return identity is _Explicit ? identity.key : null;
}
