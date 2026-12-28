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
  required final GlassBarGift<GlassBarItem>? trailing,

  /// The way back of the first page of [child], which gets a back button
  /// for it, such as a tab scaffold pushed as a page gives the first pages
  /// of its tabs; null for none.
  required final GlassBarGift<GlassWayBack>? back,

  /// The item at the leading end of every page's bar, before its back
  /// button or its own leading items, as UIKit's split view keeps its
  /// sidebar button there at every depth of the secondary column while the
  /// primary column is hidden (split view passport); null for none.
  required final GlassBarGift<GlassBarItem>? beforeBack,

  /// Where the bars of [child] stand in the rows around them, the outermost
  /// first.
  required final List<GlassBarPlace> places,
  super.key,
}) extends InheritedWidget {
  /// Adds [trailing] and the button of [back] to the bar of the first page of
  /// [child], and [beforeBack] to the bar of every page of it.
  this;

  /// The supplement around [context], or null for none.
  static GlassBarSupplement? maybeOf(BuildContext context) =>
      ofSamePresentation<GlassBarSupplement>(context);

  /// What a container at [context] that gives its content bars of their own has
  /// to give them: what the containers around it gave, for the first page of
  /// their content alone the trailing item, and the way back of the page the
  /// container is on, once that has one below it and nothing on that page gave
  /// it already.
  ///
  /// The bars themselves know nothing of the page under the container's.
  static GlassBarGifts giftsOf(BuildContext context) {
    // A page put under this one gives it a back button.
    ModalRoute.canPopOf(context);
    final around = maybeOf(context);
    final page = GlassPageBarLink.maybeOf(context);
    final pops =
        page != null &&
        page.hasPageBelow &&
        !identical(around?.back?.value.from, page);
    return (
      trailing: pops ? null : around?.trailing,
      beforeBack: around?.beforeBack,
      back: pops ? GlassBarGift(GlassWayBack.of(page)) : around?.back,
      places: around?.places ?? const [],
    );
  }

  @override
  bool updateShouldNotify(GlassBarSupplement oldWidget) =>
      trailing != oldWidget.trailing ||
      back != oldWidget.back ||
      beforeBack != oldWidget.beforeBack ||
      !listEquals(places, oldWidget.places);
}

/// What a container has to give the bars inside it
/// ([GlassBarSupplement.giftsOf]).
@internal
typedef GlassBarGifts = ({
  GlassBarGift<GlassBarItem>? trailing,
  GlassBarGift<GlassBarItem>? beforeBack,
  GlassBarGift<GlassWayBack>? back,
  List<GlassBarPlace> places,
});

/// A thing a container gives the bars inside it: all of them, or in each row it
/// came [past] the one that leads there, whatever other rows are around them.
@internal
@immutable
final class const GlassBarGift<T extends Object>(
  /// The thing.
  final T value, {

  /// The places it came past on its way to the bars.
  final List<GlassBarPlace> past = const [],
}) {
  /// Gives [value] to the bars it reaches [past] every place.
  this;

  /// This gift, handed on to the bars at [place].
  GlassBarGift<T> at(GlassBarPlace place) =>
      GlassBarGift(value, past: [...past, place]);

  /// What [bar] has of it at its leading end: [value], or null.
  T? leadingIn(Object bar) =>
      past.every((place) => place.leads(bar)) ? value : null;

  /// What [bar] has of it at its trailing end: of bars one over the other the
  /// first has both ends, and of bars side by side the one that was given it.
  T? trailingIn(Object bar) =>
      past.every((place) => !place.stacked || place.leads(bar)) ? value : null;

  @override
  bool operator ==(Object other) =>
      other is GlassBarGift<T> &&
      other.value == value &&
      listEquals(other.past, past);

  @override
  int get hashCode => Object.hash(value, Object.hashAll(past));
}

/// The bars of the parts of one page, in their order from its leading end: of
/// those that stand side by side the first has what a container gives the
/// leading end of a page's bar, and the page's back button.
///
/// A bar keeps its place while its part is hidden or alone, so the first is
/// known in the frame they stand side by side again.
@internal
final class GlassBarRow({
  /// Has the next frame call what it is given, unless what it returns is called
  /// before.
  required final VoidCallback Function(VoidCallback callback) schedule,

  /// Builds the bars again, for another one leads than was told so.
  required final VoidCallback onTurned,
}) {
  /// A row with no bar in it yet.
  this;

  /// The place of the bar of the page itself, which leads whatever parts it
  /// has.
  static const int page = -1;

  final Map<Object, int> _places = {};

  // When each part that asked for a place came, from 1.
  final Map<Object, int> _parts = {};
  int _came = 0;

  // Whether each bar was told that it leads.
  final Map<Object, bool> _told = {};

  // Whether every part had a frame to build its bar in. Until then only the
  // part at the leading end leads: others build before it where it takes a
  // LayoutBuilder, or draws over them.
  bool _knowsAll = false;
  int _turn = 0;
  VoidCallback? _cancel;

  /// How often another bar has come to lead than was told so.
  int get turn => _turn;

  int? get _first => _places.isEmpty ? null : _places.values.reduce(math.min);

  /// The place of [part], which an app puts where it likes: 0 [atLeadingTop],
  /// and else after those that came before it, as they come from the leading
  /// top of a row or a column.
  int placeOf(Object part, {required bool atLeadingTop}) {
    final came = _parts[part] ??= ++_came;
    return atLeadingTop ? 0 : came;
  }

  /// [part] is there no more.
  void forget(Object part) => _parts.remove(part);

  /// [bar] has [place], from the leading end.
  void stand(Object bar, int place) {
    _places[bar] = place;
    _told[bar] = place == _first && (place <= 0 || _knowsAll);
    _review();
  }

  /// Whether [bar], which stands in the row, is the first in it.
  bool leads(Object bar) => _told[bar] ?? false;

  /// [bar] stands in the row no more.
  void leaves(Object bar) {
    _places.remove(bar);
    _told.remove(bar);
    _review();
  }

  // A bar that comes, goes or waits as the parts build leaves others with an
  // answer that no longer holds: they hear in the next frame.
  void _review() {
    final first = _first;
    if (_told.entries.every((e) => e.value == (_places[e.key] == first))) {
      _cancel?.call();
      _cancel = null;
      return;
    }
    _cancel ??= schedule(() {
      _cancel = null;
      _knowsAll = true;
      _turn++;
      onTurned();
    });
  }
}

/// A place in a [GlassBarRow], which the bars of one part have.
@internal
@immutable
final class const GlassBarPlace(
  /// The row the bars are in.
  final GlassBarRow row, {

  /// Their place in it, from the leading end.
  required final int at,

  /// Whether they stand beside no others now, and so lead at any place.
  required final bool alone,

  /// The [GlassBarRow.turn] it was given at: its bars build again at another.
  required final int turn,

  /// Whether the bar that leads has the trailing end of the row as well, as of
  /// bars one over the other, each as wide as the row.
  final bool stacked = false,
}) {
  /// The place [at] in [row].
  this;

  /// [bar] stands here, as every bar that is given a place does before it asks
  /// what else it was given.
  void stand(Object bar) => row.stand(bar, at);

  /// Whether [bar], which stands here, is the one that leads.
  bool leads(Object bar) => alone || row.leads(bar);

  @override
  bool operator ==(Object other) =>
      other is GlassBarPlace &&
      identical(other.row, row) &&
      other.at == at &&
      other.alone == alone &&
      other.stacked == stacked &&
      other.turn == turn;

  @override
  int get hashCode => Object.hash(row, at, alone, stacked, turn);
}

/// Why a container's search was asked for ([GlassSearchAsks]).
@internal
enum GlassSearchAsk() {
  /// It opened.
  open,

  /// It was asked for with its page in sight, as a tap on the search tab does
  /// there.
  again,
}

/// How a container tells the field it gives its pages ([GlassSearchSupplement])
/// that its search was asked for, which is when the field may take the focus.
@internal
final class GlassSearchAsks() extends ChangeNotifier {
  GlassSearchAsk? _fresh;

  /// What was asked for in this frame, for a field that comes in it, or null.
  GlassSearchAsk? get fresh => _fresh;

  /// Tells the field that the search was asked for: [ask], or null as the
  /// search closes.
  void tell(GlassSearchAsk? ask) {
    _fresh = ask;
    if (ask != null) {
      // After the frame: a field that comes in a later one was not there to be
      // asked.
      WidgetsBinding.instance.addPostFrameCallback((_) => _fresh = null);
    }
    notifyListeners();
  }
}

/// A search field a container gives the pages of [child]: a tab scaffold's
/// search page beside its tab sidebar or iPhone Duo's column of bars, where
/// UIKit's search tab leaves the field to the page's navigation bar (search tab
/// bar passport, iPad; fold passport, "Search tab"). A page's
/// [GlassNavigationBar] with no field of its own stacks it, and beside the
/// column has it in its row. The container keeps the supplement in place with a
/// null [field] where its own bar holds the field, so its pages keep their
/// state.
@internal
class const GlassSearchSupplement({
  /// The field, usually a [GlassSearchField], or null for none.
  required final Widget? field,
  required super.child,

  /// Tells the field that the container's search was asked for, or null.
  final GlassSearchAsks? asks,
  super.key,
}) extends InheritedWidget {
  /// Gives [field] to the pages of [child].
  this;

  /// The supplement around [context], or null for none.
  static GlassSearchSupplement? maybeOf(BuildContext context) =>
      ofSamePresentation<GlassSearchSupplement>(context);

  /// Whether the page of [context] is on a navigator of its own under the
  /// supplement around it, so that a page below it is the container's too.
  static bool holdsNavigatorOf(BuildContext context) {
    final supplement = context
        .getElementForInheritedWidgetOfExactType<GlassSearchSupplement>();
    return supplement != null &&
        !identical(Navigator.maybeOf(context), Navigator.maybeOf(supplement));
  }

  /// Whether [bar], which stands at [places] around [context], may have the
  /// field in its row: of bars one over the other on a page of the container
  /// the first has it.
  static bool reaches(
    Object bar,
    BuildContext context,
    List<GlassBarPlace> places,
  ) {
    final container = context
        .getElementForInheritedWidgetOfExactType<GlassSearchSupplement>()
        ?.getElementForInheritedWidgetOfExactType<GlassBarSupplement>()
        ?.widget;
    final outside = container is GlassBarSupplement
        ? container.places.length
        : 0;
    return places
        .skip(outside)
        .every((place) => !place.stacked || place.leads(bar));
  }

  @override
  bool updateShouldNotify(GlassSearchSupplement oldWidget) =>
      field != oldWidget.field || !identical(asks, oldWidget.asks);
}
