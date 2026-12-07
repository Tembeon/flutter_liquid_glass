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
    GlassBarButton(:final icon, :final label) ||
    GlassBarProminentButton(:final icon, :final label) => switch ((
      icon,
      label,
    )) {
      (Icon(icon: final image?), _) => _Image(image),
      (_, Text(data: final title?)) => _Title(title),
      _ => const _Place(),
    },
    GlassBarCustomItem(:final child) => _CustomView(child.runtimeType),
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

// An identity that does not cross pages, held to its page.
@immutable
final class const _PageId(
  final GlassPageBarLink page,
  final _ItemIdentity identity,
) {
  @override
  bool operator ==(Object other) =>
      other is _PageId &&
      identical(other.page, page) &&
      other.identity == identity;

  @override
  int get hashCode => Object.hash(identityHashCode(page), identity);
}

/// Whether [widget] is what a bar draws the item of [key] ([GlassBarItem.key])
/// with, the first item of that key on its bar: how a test finds a bar
/// item, as `find.glassBarItem` of `apple_liquid_glass_test` does.
///
/// False in release builds, as Flutter's members for tests answer nothing
/// there.
bool debugIsGlassBarItem(Widget widget, LocalKey key) {
  if (kReleaseMode || widget is! _BarItem) return false;
  final id = widget.id;
  final identity = id is _PageId ? id.identity : id;
  return identity is _Explicit && identity.key == key;
}

// The key an item carries, when the app gave it one.
LocalKey? _explicitKeyOf(Object id) {
  final identity = id is _PageId ? id.identity : id;
  return identity is _Explicit ? identity.key : null;
}

/// A capsule that holds one keyed item, as a participant of the identity of
/// that key in its host's namespace: glass of the page under the same id
/// flies into it and out of it, while the bar's own law moves capsules
/// between its pages (one hand-over group per host).
final class _CapsuleParticipant(
  final _Bar bar,
  final LocalKey key,
  var GlassBarCapsuleFrame capsule,
) extends MatchParticipant {
  late final MatchMembership membership;

  @override
  MotionNamespace get namespace => bar.host.namespace;

  @override
  Object get id {
    final key = this.key;
    return key is ValueKey<Object?> ? key.value ?? key : key;
  }

  @override
  MatchPolicy get policy => glassBarMatchPolicy;

  @override
  MotionClock get clock => bar.host._clock;

  @override
  MotionTraits get traits => bar.motion.traits;

  @override
  bool get isLaidOut {
    final items = bar.items;
    return items != null && items.attached && items.hasSize;
  }

  @override
  bool get shows => isLaidOut && !capsule.leaving;

  @override
  Object get handOverGroup => bar.host;

  @override
  RenderObject? get carrier => bar.items;

  Matrix4 _toGlobal() => bar.items!.getTransformTo(null);

  SourceGeometry _global(Rect rect) => SourceGeometry(
    rect: rect,
    borderRadius: BorderRadius.circular(rect.shortestSide / 2),
  ).transformed(_toGlobal());

  @override
  SourceGeometry restGeometry() => _global(capsule.rect);

  @override
  SourceGeometry? lastPresented() {
    final drawn = bar.drawnCapsules[capsule.id];
    return drawn == null || !isLaidOut ? null : _global(drawn);
  }

  @override
  void ownerChanged() => bar.items?.scheduleResolve();

  @override
  void scheduleDecision() => bar.items?.scheduleResolve();
}
