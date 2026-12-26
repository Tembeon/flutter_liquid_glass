import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/motion_laws.dart' show TextLoupeMotion;
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A loupe over content of an app's own: a chart, a map, a photo, a line of
/// small print. It shows the spot [at] in [child] enlarged, under the loupe's
/// glass and clear of the finger.
///
/// It grows out of the spot as [open] goes from 0 to 1 and follows [at], in
/// [child]'s coordinates, wherever the page has scrolled to; none of it builds
/// [child]. While [open] is 0 or less there is no loupe and it costs nothing.
///
/// ```dart
/// final _spot = MotionValue(Offset.zero);
/// final _open = MotionValue<double>(0);
///
/// late final _interactions = [
///   FollowInteraction.callbacks(
///     onMoved: (t, position) {
///       _spot.target = position;
///       withSpring(Spring.snappy, () => _open.target = 1);
///     },
///     onLeft: (t) => withSpring(Spring.snappy, () => _open.target = 0),
///   ),
/// ];
///
/// Widget chart() => InputRegion(
///   interactions: _interactions,
///   child: GlassLoupe(at: _spot, open: _open, child: const WeekChart()),
/// );
/// ```
///
/// The loupe stands over [child] and past its edges, on top of what was
/// painted before it, and shows that too. It stays inside the window. A clip
/// around [child] cuts it, and what is painted after [child] covers it. It
/// takes no touch, and screen readers do not find it: what it shows is there to
/// read below it.
///
/// Under Reduce Motion it fades in where it stands.
///
/// UIKit: the loupe of a text field, which is no view an app can use. SwiftUI:
/// none. Flutter: [RawMagnifier].
///
/// NEAR, ours: the size, the place above the finger and the glass are the text
/// loupe's (measured); that it opens out of the spot by [open] is ours.
///
/// See also:
///
///  * [GlassMagnifier], the enlarged picture alone, for a look of your own.
///  * `GlassTextLoupe`, the loupe of the text fields.
class const GlassLoupe({
  /// The spot it enlarges, in [child]'s coordinates.
  required final ValueListenable<Offset> at,

  /// How far it is open: 0 gone, 1 open.
  required final ValueListenable<double> open,

  /// The content the spot is in.
  required final Widget child,

  /// How many times larger it shows the spot.
  ///
  /// NEAR, ours: a text loupe's, [TextLoupeMotion.zoom], is too little for
  /// anything but text.
  final double zoom = 1.8,

  /// The size of the open loupe.
  final Size size = TextLoupeMotion.size,

  /// How far above the spot the middle of the open loupe stands; 0 lays it over
  /// the spot, as a reading glass.
  final double lift = TextLoupeMotion.lift,

  /// The loupe's shape: a capsule when null.
  final LiquidShape? shape,

  super.key,
}) extends StatefulWidget {
  /// Creates a loupe that shows [at] over [child].
  this
    : assert(
        zoom > 0,
        'GlassLoupe.zoom is above 0, not $zoom: 2 is twice as large.',
      );

  @override
  State<GlassLoupe> createState() => _GlassLoupeState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<ValueListenable<Offset>>('at', at))
      ..add(DiagnosticsProperty<ValueListenable<double>>('open', open))
      ..add(DoubleProperty('zoom', zoom, defaultValue: 1.8))
      ..add(
        DiagnosticsProperty<Size>(
          'size',
          size,
          defaultValue: TextLoupeMotion.size,
        ),
      )
      ..add(DoubleProperty('lift', lift, defaultValue: TextLoupeMotion.lift))
      ..add(
        DiagnosticsProperty<LiquidShape>('shape', shape, defaultValue: null),
      );
  }
}

class _GlassLoupeState() extends State<GlassLoupe> {
  late final _clock = MotionClockScope.of(context);

  // Where the child's corner lies in the view, as the last frame laid it out.
  late final _origin = MotionSignal(Offset.zero, clock: _clock);

  // Counts the changes no selection hears by itself: those of a listenable
  // that is no motion value, and of the widget.
  late final _changes = MotionSignal(0, clock: _clock);

  late final _isOpen = MotionSelection(
    clock: _clock,
    () => _changes.value >= 0 && widget.open.value > 0,
  );

  late final _frame = MotionSelection(clock: _clock, _bodyNow);
  late final _lens = MotionSelection(clock: _clock, _lensNow);

  // Where a loupe may stand, in the view.
  Rect _room = Rect.largest;
  bool _calm = false;

  void _changed() => _changes.write(_clock.now, _changes.value + 1);

  bool _shows = false;

  // There is a loupe, or none, or the page scrolled under it: the magnifier
  // takes the place it reads around as it is built. The child stays.
  void _openedOrMoved() => setState(() => _shows = _isOpen.value);

  static bool _tracked(Listenable listenable) =>
      listenable is MotionValue ||
      listenable is MotionSelection ||
      listenable is MotionSignal;

  void _hear(GlassLoupe widget) {
    if (!_tracked(widget.at)) widget.at.addListener(_changed);
    if (!_tracked(widget.open)) widget.open.addListener(_changed);
  }

  void _unhear(GlassLoupe widget) {
    widget.at.removeListener(_changed);
    widget.open.removeListener(_changed);
  }

  @override
  void initState() {
    super.initState();
    _hear(widget);
    _shows = _isOpen.value;
    _isOpen.addListener(_openedOrMoved);
    _origin.addListener(_openedOrMoved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final window = MediaQuery.maybeOf(context);
    _room = window == null
        ? Rect.largest
        : Rect.fromLTRB(
            window.padding.left + TextLoupeMotion.leftMargin,
            window.padding.top,
            window.size.width -
                window.padding.right -
                TextLoupeMotion.rightMargin,
            window.size.height - window.padding.bottom,
          );
    _calm = MotionTraitsOverride.of(context).reduceMotion;
  }

  @override
  void didUpdateWidget(GlassLoupe oldWidget) {
    super.didUpdateWidget(oldWidget);
    _unhear(oldWidget);
    _hear(widget);
    if (oldWidget.at != widget.at ||
        oldWidget.open != widget.open ||
        oldWidget.zoom != widget.zoom ||
        oldWidget.size != widget.size ||
        oldWidget.lift != widget.lift ||
        oldWidget.shape != widget.shape) {
      _changed();
    }
  }

  @override
  void dispose() {
    _unhear(widget);
    _isOpen.removeListener(_openedOrMoved);
    _origin.removeListener(_openedOrMoved);
    super.dispose();
  }

  // How far it has grown out of its spot.
  double get _grown => _calm ? 1 : widget.open.value;

  GlassFrame _bodyNow() {
    _changes.value;
    final open = widget.open.value;
    if (open <= 0) return const GlassFrame(rect: Rect.zero, opacity: 0);
    final grown = _grown;
    final size = widget.size * grown;
    final origin = _origin.value;
    final middle = widget.at.value - Offset(0, widget.lift * grown) + origin;
    double within(double at, double extent, double from, double to) =>
        to - from < extent
        ? (from + to) / 2
        : at.clamp(from + extent / 2, to - extent / 2);
    final frame = GlassFrame(
      rect: Rect.fromCenter(
        center:
            Offset(
              within(middle.dx, size.width, _room.left, _room.right),
              within(middle.dy, size.height, _room.top, _room.bottom),
            ) -
            origin,
        width: size.width,
        height: size.height,
      ),
      lift: 1,
      opacity: open.clamp(0, 1),
    );
    return switch (widget.shape) {
      final shape? => frame.copyWith(shape: shape),
      null => frame,
    };
  }

  Matrix4 _lensNow() {
    final rect = _frame.value.rect!;
    if (rect.isEmpty) return Matrix4.identity();
    final origin = _origin.value;
    final glass = rect.center + origin;
    final spot = widget.at.value + origin;
    final zoom = 1 + (widget.zoom - 1) * _grown;
    return Matrix4.translationValues(glass.dx, glass.dy, 0)
      ..scaleByDouble(zoom, zoom, 1, 1)
      ..translateByDouble(-spot.dx, -spot.dy, 0, 1);
  }

  @override
  Widget build(BuildContext context) => _Placed(
    isOpen: _isOpen,
    onPlaced: (origin) => _origin.write(_clock.now, origin),
    child: Stack(
      clipBehavior: Clip.none,
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: _shows
                ? Stack(
                    clipBehavior: Clip.none,
                    fit: StackFit.expand,
                    children: [
                      GlassMagnifier(
                        frame: _frame,
                        lens: _lens,
                        origin: _origin.value,
                      ),
                      GlassSurface.live(
                        role: GlassRole.lens,
                        glass: const Glass.clear(),
                        lens: const GlassLens.loupe(),
                        frame: _frame,
                        child: const SizedBox.expand(),
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ],
    ),
  );
}

/// Tells [onPlaced] where its corner lies in the view, in the resolve phase of
/// each frame in which that changed while [isOpen].
class const _Placed({
  required final ValueListenable<bool> isOpen,
  required final ValueSetter<Offset> onPlaced,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPlaced(isOpen, onPlaced);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderPlaced).onPlaced = onPlaced;
  }
}

class _RenderPlaced(
  final ValueListenable<bool> isOpen,
  var ValueSetter<Offset> onPlaced,
) extends RenderProxyBox with MotionResolveHost {
  Offset? _told;

  @override
  bool get resolvesEveryFrame =>
      isOpen.value && hasSize && localToGlobal(Offset.zero) != _told;

  @override
  void resolve() => onPlaced(_told = localToGlobal(Offset.zero));
}
