import 'package:apple_liquid_glass/src/foundation/tint_adjustment.dart';
import 'package:apple_liquid_glass/src/foundation/traits.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// What a widget inherits where its app put it, for a second build of it that
/// stands elsewhere, as a zoom and a context menu draw their source: the
/// themes, as [InheritedTheme.capture] takes them, the traits, how the tint
/// shows, the reading direction and the text size.
///
/// Two of them are equal while everything in them is.
@internal
@immutable
class const InheritedPlace._({
  required final List<InheritedTheme> _themes,
  required final GlassTraits _traits,
  required final GlassTintAdjustmentMode _tint,
  required final TextDirection? _direction,
  required final TextScaler? _textScaler,
}) {
  /// The place of [context], which builds again as something in it changes.
  factory of(BuildContext context) {
    final themes = <Type, InheritedTheme>{};
    context.visitAncestorElements((element) {
      if (element case InheritedElement(widget: final InheritedTheme theme)
          when !themes.containsKey(theme.runtimeType)) {
        themes[theme.runtimeType] = theme;
        context.dependOnInheritedElement(element);
      }
      return true;
    });
    return InheritedPlace._(
      themes: [...themes.values],
      traits: GlassTraits.of(context),
      tint: GlassTintAdjustment.of(context),
      direction: Directionality.maybeOf(context),
      textScaler: MediaQuery.maybeTextScalerOf(context),
    );
  }

  /// [child] with what it inherits here, wherever that is drawn.
  Widget wrap(Widget child) => _Placed(place: this, child: child);

  @override
  bool operator ==(Object other) =>
      other is InheritedPlace &&
      other._traits == _traits &&
      other._tint == _tint &&
      other._direction == _direction &&
      other._textScaler == _textScaler &&
      listEquals(other._themes, _themes);

  @override
  int get hashCode => Object.hash(
    _traits,
    _tint,
    _direction,
    _textScaler,
    Object.hashAll(_themes),
  );
}

class const _Placed({
  required final InheritedPlace place,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final placed = GlassTraitsPlace(
      traits: place._traits,
      child: Builder(builder: _themed),
    );
    return switch (place._direction) {
      final direction? => Directionality(
        textDirection: direction,
        child: placed,
      ),
      null => placed,
    };
  }

  // Inside of the traits, which give the text and the icons a color.
  Widget _themed(BuildContext context) {
    Widget themed = GlassTintAdjustment(mode: place._tint, child: child);
    for (final theme in place._themes) {
      themed = theme.wrap(context, themed);
    }
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: place._textScaler),
      child: themed,
    );
  }
}
