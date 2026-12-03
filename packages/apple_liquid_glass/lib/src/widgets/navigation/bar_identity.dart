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
sealed class _ItemIdentity {
  const _ItemIdentity();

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

final class _Explicit extends _ItemIdentity {
  const _Explicit(this.key);

  final LocalKey key;

  @override
  bool get crossesPages => true;

  @override
  bool operator ==(Object other) => other is _Explicit && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

final class _Image extends _ItemIdentity {
  const _Image(this.icon);

  final IconData icon;

  @override
  bool get crossesPages => true;

  @override
  bool operator ==(Object other) => other is _Image && other.icon == icon;

  @override
  int get hashCode => icon.hashCode;
}

final class _Title extends _ItemIdentity {
  const _Title(this.text);

  final String text;

  @override
  bool get crossesPages => true;

  @override
  bool operator ==(Object other) => other is _Title && other.text == text;

  @override
  int get hashCode => text.hashCode;
}

// A custom view is its object in UIKit; a widget is rebuilt, so the kind of
// its child stands for it within its page.
final class _CustomView extends _ItemIdentity {
  const _CustomView(this.kind);

  final Type kind;

  @override
  bool get crossesPages => false;

  @override
  bool operator ==(Object other) => other is _CustomView && other.kind == kind;

  @override
  int get hashCode => kind.hashCode;
}

// An item with neither an icon nor a title to know it by: its order among
// such items of its page.
final class _Place extends _ItemIdentity {
  const _Place();

  @override
  bool get crossesPages => false;

  @override
  bool operator ==(Object other) => other is _Place;

  @override
  int get hashCode => (_Place).hashCode;
}

// An identity that does not cross pages, held to its page.
@immutable
final class _PageId {
  const _PageId(this.page, this.identity);

  final GlassPageBarLink page;
  final _ItemIdentity identity;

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
bool debugIsGlassBarItem(Widget widget, LocalKey key) {
  if (widget is! _BarItem) return false;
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
final class _CapsuleParticipant extends MatchParticipant {
  _CapsuleParticipant(this.bar, this.key, this.capsule);

  final _Bar bar;
  final LocalKey key;
  GlassBarCapsuleFrame capsule;
  late final MatchMembership membership;

  @override
  (MotionNamespace, Object) get identity {
    final key = this.key;
    return (
      bar.host.namespace,
      key is ValueKey<Object?> ? key.value ?? key : key,
    );
  }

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
    rect: MatrixUtils.transformRect(_toGlobal(), rect),
    borderRadius: BorderRadius.circular(rect.shortestSide / 2),
  );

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
