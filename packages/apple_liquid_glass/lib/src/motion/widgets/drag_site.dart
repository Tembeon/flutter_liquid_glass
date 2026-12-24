import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:apple_liquid_glass/src/motion/widgets/follow.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// What every place that takes drops of a [T] keeps the same way: who it is in
/// its view, what it takes, its phase and what it tells the app.
@internal
mixin DropSiteState<T extends Object, W extends StatefulWidget> on State<W>
    implements DropSite {
  /// The app's callback, or null for a place that takes nothing.
  ValueChanged<MotionDrop<T>>? get onDrop;

  /// Whether the app lets these things in, or null for all.
  bool Function(List<T> items)? get accepts;

  /// Where the things go among those the place has.
  int get dropIndex;

  /// The places of its view.
  late DragPlaces places;
  bool _joined = false;

  /// The render box of a [DropArea] around the place.
  RenderBox? _area;

  @override
  EdgeInsets get reach => EdgeInsets.zero;

  @override
  VoidCallback? get opens => null;

  @override
  bool get receives => onDrop != null;

  @override
  RenderBox? get area => _area;

  @override
  Rect? get bounds => switch (_area) {
    final area? when area.attached && area.hasSize => MatrixUtils.transformRect(
      area.getTransformTo(null),
      Offset.zero & area.size,
    ),
    _ => null,
  };

  MotionDropPhase _phase = .idle;

  @override
  MotionDropPhase get phase => _phase;

  @override
  set phase(MotionDropPhase value) {
    if (value == _phase || !mounted) return;
    setState(() => _phase = value);
  }

  bool _reachable = true;

  @override
  bool get isReachable => mounted && _reachable;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reachable =
        (ModalRoute.isCurrentOf(context) ?? true) && followsMotion(context);
    if (reachable != _reachable) {
      _reachable = reachable;
      if (_joined) this.places.changed();
    }
    final places = DragPlaces.of(View.of(context));
    if (_joined && identical(places, this.places)) return;
    if (_joined) this.places.remove(this);
    _joined = true;
    this.places = places..add(this);
  }

  // As it leaves the tree: the frame it goes in still sends things to places.
  @override
  void deactivate() {
    places.remove(this);
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    places.add(this);
  }

  @override
  bool answers(DragSession session) =>
      session.items.every((item) => item is T) &&
      (opens != null || receives) &&
      takes(session.items, session.operation, session.source);

  @override
  bool takes(
    List<Object> items,
    MotionDragOperation operation,
    DragSource source,
  ) {
    if (!items.every((item) => item is T)) return false;
    final accepts = this.accepts;
    return accepts == null ||
        askApp(() => accepts(items.cast<T>().toList()), otherwise: false);
  }

  @override
  void tell(DragSession session) {
    final drop = MotionDrop<T>(
      items: List.unmodifiable(session.items.cast<T>()),
      index: dropIndex,
      operation: session.operation,
    );
    tellApp(() => onDrop?.call(drop));
  }
}

/// The box a [DropSite] is found by.
@internal
class const DropArea({
  /// The place.
  required final DropSiteState<Object, StatefulWidget> site,
  required super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      site._area = _RenderDropArea();

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    site._area = renderObject as RenderBox;
  }
}

// All of its box takes a drop, a gap in what it holds too; a touch goes through
// what it holds as if it was not there.
class _RenderDropArea() extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    final hit = hitTestChildren(result, position: position);
    result.add(BoxHitTestEntry(this, position));
    return hit;
  }
}
