import 'dart:math' as math;

import 'package:apple_liquid_glass/src/foundation/presentation_stack.dart'
    show ofSamePresentation;
import 'package:apple_liquid_glass/src/widgets/controls/search_field.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_entry.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// What a container adds to the navigation bar of the first page of its
/// content, the page with no glass page below it: an item at the trailing
/// end, such as a split view's sidebar button in its primary column, in a
/// capsule of its own beside the page's items, and a back button. An item
/// [beforeBack] stands on every page's bar.
@internal
class const GlassBarSupplement({
  required super.child,

  /// The item at the trailing end, or null for none.
  final GlassBarItem? trailing,

  /// The way back of the first page of [child], which gets a back button
  /// for it, such as a tab scaffold pushed as a page gives the first pages
  /// of its tabs; null for none.
  final GlassWayBack? back,

  /// Whether the back button of [back] stands beside the page's own leading
  /// items, where one a page below gives goes for them: a page written for a
  /// column beside another has no button of its own back to that one.
  final bool backStays = false,

  /// The item at the leading end of every page's bar, before its back
  /// button or its own leading items, as UIKit's split view keeps its
  /// sidebar button there at every depth of the secondary column while the
  /// primary column is hidden (split view passport); null for none.
  final GlassBarItem? beforeBack,
  super.key,
}) extends InheritedWidget {
  /// Adds [trailing] and the button of [back] to the bar of the first page of
  /// [child], and [beforeBack] to the bar of every page of it.
  this;

  /// The supplement around [context], or null for none.
  static GlassBarSupplement? maybeOf(BuildContext context) =>
      ofSamePresentation<GlassBarSupplement>(context);

  @override
  bool updateShouldNotify(GlassBarSupplement oldWidget) =>
      trailing != oldWidget.trailing ||
      back != oldWidget.back ||
      backStays != oldWidget.backStays ||
      beforeBack != oldWidget.beforeBack;
}

/// The bars of the parts of one page, in their order from its leading end: of
/// those that stand side by side the first has what a container gives the
/// leading end of a page's bar, and the page's back button.
///
/// A bar keeps its place while its part is hidden or alone, so the first is
/// known in the frame they stand side by side again.
@internal
final class GlassBarRow(
  /// Called as another bar comes to be the first, which the bars built before
  /// it have not heard.
  final VoidCallback onChanged,
) {
  /// A row with no bar in it yet.
  this;

  final Map<Object, int> _places = {};

  int? get _first => _places.isEmpty ? null : _places.values.reduce(math.min);

  /// [bar] has [place], from the leading end; whether it is the first.
  bool stands(Object bar, int place) {
    _change(() => _places[bar] = place);
    return place == _first;
  }

  /// [bar] stands in the row no more.
  void leaves(Object bar) => _change(() => _places.remove(bar));

  void _change(VoidCallback change) {
    final first = _first;
    change();
    final now = _first;
    if (first != null && now != null && first != now) onChanged();
  }
}

/// The place of the bars of [child] in a [GlassBarRow].
@internal
class const GlassBarPlace({
  /// The row the bars are in.
  required final GlassBarRow row,

  /// Their place in it, from the leading end.
  required final int at,

  /// Whether they stand beside no others now, and so lead at any place.
  required final bool alone,

  /// Whether they stand one over the other, each as wide as the row.
  required final bool stacked,

  /// How often the row has changed: its bars build again as it does.
  required final int turn,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Places the bars of [child].
  this;

  /// The place around [context].
  static GlassBarPlace? maybeOf(BuildContext context) =>
      ofSamePresentation<GlassBarPlace>(context);

  /// [bar] stands here; whether it is the one that leads.
  bool leads(Object bar) => row.stands(bar, at) || alone;

  /// Whether a bar that [leads] or not has what a container gives the trailing
  /// end: of bars one over the other the first has both ends, and of bars side
  /// by side the one that was given it.
  bool trails({required bool leads}) => leads || !stacked;

  @override
  bool updateShouldNotify(GlassBarPlace oldWidget) =>
      row != oldWidget.row ||
      at != oldWidget.at ||
      alone != oldWidget.alone ||
      stacked != oldWidget.stacked ||
      turn != oldWidget.turn;
}

/// A search field a container gives the pages of [child]: a tab scaffold's
/// search page beside its tab sidebar, where UIKit's search tab leaves the
/// field to the page's navigation bar (search tab bar passport, iPad).
/// A page's [GlassNavigationBar] with no field of its own stacks it. The
/// container keeps the supplement in place with a null [field] where its
/// own bar holds the field, so its pages keep their state.
@internal
class const GlassSearchSupplement({
  /// The field, usually a [GlassSearchField], or null for none.
  required final Widget? field,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Gives [field] to the pages of [child].
  this;

  /// The field around [context], or null for none.
  static Widget? fieldOf(BuildContext context) =>
      ofSamePresentation<GlassSearchSupplement>(context)?.field;

  @override
  bool updateShouldNotify(GlassSearchSupplement oldWidget) =>
      field != oldWidget.field;
}
