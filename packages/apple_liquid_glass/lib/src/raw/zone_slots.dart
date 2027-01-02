import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/row_actions.dart';
import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Where the zones of a control lie whose builder lays them out itself, such as
/// the rows of a sidebar or the buttons of an alert: each in a [slot] anywhere
/// in the control's [host], in a scroll view or a layout that moves too.
///
/// The zones lie over what the builder gives (`InputZones`) and not in it, so
/// this finds the box of each ([frameOf]), hears where it moves ([moves]) and
/// scrolls it into view ([reveal]).
@internal
final class ZoneSlots<T extends Object>() {
  /// Creates the slots of a control that has laid none out yet.
  this;

  final _host = GlobalKey(debugLabel: 'zones');
  final _stood = <T, InputZoneFrame>{};
  final _moves = ValueNotifier<int>(0);
  final _offers = ValueNotifier<int>(0);
  bool _disposed = false;

  /// Notifies where a slot may lie elsewhere: what `InputZones.frames` hears.
  Listenable get moves => _moves;

  /// Notifies as what the widgets around a slot's child offer it changes
  /// ([offersOf]).
  Listenable get offers => _offers;

  /// Forgets where every zone but those of [zones] stood.
  void keep(Set<T> zones) =>
      _stood.removeWhere((zone, _) => !zones.contains(zone));

  /// Ends the notifications of a control that goes.
  void dispose() {
    _disposed = true;
    _moves.dispose();
    _offers.dispose();
  }

  /// Makes [child] what the slots stand in, in whose coordinates [frameOf]
  /// answers.
  ///
  /// With [holdsScrolls] what scrolls in it tells nobody above it.
  Widget host({required Widget child, bool holdsScrolls = false}) =>
      KeyedSubtree(
        key: _host,
        child: NotificationListener<Notification>(
          onNotification: (notification) {
            final scrolls =
                notification is ScrollNotification ||
                notification is ScrollMetricsNotification;
            if (scrolls) _scrolled();
            return scrolls && holdsScrolls;
          },
          child: child,
        ),
      );

  /// Puts [child] in the place of [zone], which keeps its state wherever the
  /// builder stands it next.
  Widget slot(T zone, {required Widget child}) =>
      _ZoneSlot<T>(place: _SlotKey(this, zone), child: child);

  /// What the semantics of [zone] name as their `traversalChildIdentifier`, to
  /// be read where the slot stands, among what stands between the slots.
  Object identifierOf(T zone) => _SlotKey(this, zone);

  /// What the widgets around the child of [zone] offer it, or null while the
  /// slot is not built.
  ZoneActions? offersOf(T zone) => _slotOf(zone)?.offers;

  /// Where [zone] lies now, or null while its slot is not laid out.
  InputZoneFrame? frameOf(T zone) {
    final shown = _slotOf(zone);
    final host = _host.currentContext?.findRenderObject();
    final slot = shown?.context.findRenderObject();
    if (shown == null ||
        host is! RenderBox ||
        slot is! RenderBox ||
        !host.hasSize ||
        !slot.hasSize ||
        !slot.attached) {
      return null;
    }
    if (!_isLaidOut(slot, host)) return _stood[zone];
    final toHost = transformBetween(slot, host);
    if (toHost.isZero()) return null;
    var clip = Offset.zero & host.size;
    if (RenderAbstractViewport.maybeOf(slot) case final RenderBox view?
        when view.hasSize) {
      clip = clip.intersect(
        MatrixUtils.transformRect(
          transformBetween(view, host),
          Offset.zero & view.size,
        ),
      );
    }
    return _stood[zone] = InputZoneFrame(
      // It takes input where it will stand, as UIKit has the rows of a list
      // that moves.
      MatrixUtils.transformRect(
        toHost,
        Offset.zero & slot.size,
      ).shift(MotionLayout.wayLeftOf(shown.context)),
      borderRadius: BorderRadius.circular(slot.size.height / 2),
      clip: clip,
    );
  }

  /// Scrolls [zone], with [padding] around it, into view in the scroll views it
  /// stands in up to the host.
  ///
  /// The zones lie over those scroll views, so the focus and a screen reader do
  /// not scroll to one by themselves.
  void reveal(T zone, {EdgeInsets padding = EdgeInsets.zero}) {
    final context = _slotOf(zone)?.context;
    final box = context?.findRenderObject();
    final host = _host.currentContext;
    if (context == null || box is! RenderBox || host == null) return;
    for (
      var scrollable = Scrollable.maybeOf(context);
      scrollable != null && _stands(scrollable.context, host);
      scrollable = Scrollable.maybeOf(scrollable.context)
    ) {
      final position = scrollable.position;
      final offset = revealOffsetOf(
        position,
        box,
        rect: padding.inflateRect(Offset.zero & box.size),
      );
      if (offset != position.pixels) position.jumpTo(offset);
    }
  }

  static bool _stands(BuildContext below, BuildContext above) {
    var stands = false;
    below.visitAncestorElements((element) {
      stands = identical(element, above);
      return !stands;
    });
    return stands;
  }

  _ZoneSlotState<T>? _slotOf(T zone) => _SlotKey(this, zone).currentState;

  // A build reads a slot where it stood while a lazy list has taken it to
  // another index and not laid it out there yet.
  static bool _isLaidOut(RenderObject slot, RenderObject host) {
    for (
      RenderObject? at = slot;
      at != null && !identical(at, host);
      at = at.parent
    ) {
      if (at.parentData case SliverMultiBoxAdaptorParentData(
        layoutOffset: null,
      )) {
        return false;
      }
    }
    return true;
  }

  void _offered() => _offers.value++;

  bool _told = false;
  bool _tells = false;

  void _scrolled() {
    _moves.value++;
    if (_told) return;
    _told = true;
    // After the frame: a flag reset, what the frame paints is where the scroll
    // put it.
    SchedulerBinding.instance.addPostFrameCallback((_) => _told = false);
  }

  // A slot was laid out to another size, or painted in another place, which a
  // scroll has told of.
  void _slotMoved({required bool resized}) {
    if (_tells || _told && !resized) return;
    _tells = true;
    // After the frame: a report. Who asks where a slot is gets it as it is
    // then, and the zones only look at their slots again.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _tells = false;
      if (!_disposed) _moves.value++;
    });
  }
}

class const _SlotKey<T extends Object>(
  final ZoneSlots<T> slots,
  final T zone,
) extends GlobalKey<_ZoneSlotState<T>> {
  this : super.constructor();

  @override
  bool operator ==(Object other) =>
      other is _SlotKey<T> &&
      identical(other.slots, slots) &&
      other.zone == zone;

  @override
  int get hashCode => Object.hash(identityHashCode(slots), zone);

  @override
  String toString() => '[$zone of ${describeIdentity(slots)}]';
}

class const _ZoneSlot<T extends Object>({
  required final _SlotKey<T> place,
  required final Widget child,
}) extends StatefulWidget {
  this : super(key: place);

  @override
  State<_ZoneSlot<T>> createState() => _ZoneSlotState<T>();
}

class _ZoneSlotState<T extends Object>() extends State<_ZoneSlot<T>> {
  late final ZoneActions offers = ZoneActions()
    ..addListener(widget.place.slots._offered);

  @override
  void dispose() {
    offers.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _SlotPlace(
    onMoved: widget.place.slots._slotMoved,
    child: Semantics(
      container: true,
      traversalParentIdentifier: widget.place,
      child: ZoneActionsScope(zone: offers, child: widget.child),
    ),
  );
}

// Tells [onMoved] as the slot is laid out to another size or painted in another
// place.
class const _SlotPlace({
  required final void Function({required bool resized}) onMoved,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderSlotPlace createRenderObject(BuildContext context) =>
      _RenderSlotPlace(onMoved);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSlotPlace renderObject,
  ) => renderObject.onMoved = onMoved;
}

class _RenderSlotPlace(
  var void Function({required bool resized}) onMoved,
) extends RenderProxyBox {
  Size? _laidOut;
  Offset? _painted;

  @override
  void performLayout() {
    super.performLayout();
    if (size == _laidOut) return;
    _laidOut = size;
    onMoved(resized: true);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_painted != null && _painted != offset) onMoved(resized: false);
    _painted = offset;
    super.paint(context, offset);
  }
}
