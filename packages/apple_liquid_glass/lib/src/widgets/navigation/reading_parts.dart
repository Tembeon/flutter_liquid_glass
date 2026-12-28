import 'package:apple_liquid_glass/src/foundation/steady_reading_order.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart' show OrdinalSortKey;
import 'package:flutter/widgets.dart';

/// A part of the window that a screen reader and Tab go through before they go
/// on to the next, not row by row across both.
///
/// Its semantics container also keeps a modal route in it from blocking the
/// semantics painted before it, which may be those of the part beside it. That
/// Tab goes the way a screen reader does is NEAR: no keyboard was recorded.
@internal
class const ReadingPart({
  /// The part.
  required final Widget child,

  /// Its place among the parts of the [TabbedParts] around it, for parts that
  /// lie over one another. Null for one that comes by where it stands.
  final double? order,
  super.key,
}) extends StatelessWidget {
  /// Reads [child] as one part.
  this;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    sortKey: switch (order) {
      final order? => OrdinalSortKey(order),
      null => null,
    },
    child: TabbedPart(order: order, child: child),
  );
}

/// Sends Tab through the [TabbedPart]s in [child] by their places: parts that
/// lie over one another have none by where they stand, and one as high as the
/// others together has Flutter's reading order go down the columns of what
/// stands beside it.
@internal
class const TabbedParts({required final Widget child, super.key})
    extends StatefulWidget {
  /// Orders the parts in [child].
  this;

  @override
  State<TabbedParts> createState() => _TabbedPartsState();
}

class _TabbedPartsState() extends State<TabbedParts> {
  var _order = _PartOrder(null);

  @override
  Widget build(BuildContext context) {
    final around = FocusTraversalGroup.maybeOf(context);
    if (!identical(around, _order.around)) _order = _PartOrder(around);
    return FocusTraversalGroup(policy: _order, child: widget.child);
  }
}

/// A part Tab finishes before it goes on to the next. Within it Tab goes by the
/// policy around the parts, a [SteadyReadingOrder] for Flutter's own.
@internal
class const TabbedPart({
  /// The part.
  required final Widget child,

  /// See [ReadingPart.order].
  final double? order,
  super.key,
}) extends StatelessWidget {
  /// Has Tab go through [child] as one part.
  this;

  @override
  Widget build(BuildContext context) {
    final part = FocusTraversalGroup(
      policy: SteadyReadingOrder.inPlaceOf(
        switch (FocusTraversalGroup.maybeOf(context)) {
          _PartOrder(:final around) => around,
          final policy => policy,
        },
      ),
      child: child,
    );
    return switch (order) {
      final order? => _PartPlace(order: order, child: part),
      null => part,
    };
  }
}

// Each part is one group, so no two nodes here have one place.
class _PartOrder(
  // The policy around the parts, by which Tab goes within each.
  final FocusTraversalPolicy? around,
) extends ReadingOrderTraversalPolicy {
  double _placeOf(FocusNode node) =>
      node.context!.getInheritedWidgetOfExactType<_PartPlace>()!.order;

  @override
  Iterable<FocusNode> sortDescendants(
    Iterable<FocusNode> descendants,
    FocusNode currentNode,
  ) => [...descendants]..sort((a, b) => _placeOf(a).compareTo(_placeOf(b)));
}

// The place of a part, which is no [FocusTraversalOrder]: that would give a
// place to everything in the part that has none in an order of the app's own.
class const _PartPlace({
  required final double order,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_PartPlace oldWidget) => false;
}
