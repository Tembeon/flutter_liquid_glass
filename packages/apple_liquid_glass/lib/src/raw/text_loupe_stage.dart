import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/raw/caret_drag.dart';
import 'package:apple_liquid_glass/src/raw/text_loupe.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Raises the loupe of a field where Flutter would show its magnifier, for the
/// text's long press and handle drags and for the field's own press of the
/// caret, and lowers it as the gesture ends.
@internal
final class TextLoupeStage(
  /// The field's state.
  final State _field, {

  /// Whether the field's own press moves the loupe raised now, and says itself
  /// when the finger dropped it.
  required final ValueGetter<bool> pressed,

  /// Has the field build, as the overlay under a raised loupe moved.
  required final VoidCallback onMoved,
}) {
  /// The loupe of the field whose state is given.
  this;

  late final TextLoupeMotion _motion = TextLoupeMotion(
    clock: MotionClockScope.of(_field.context),
  );
  late final MotionSelection<GlassFrame> _frame = _motion.select(
    (m) => GlassFrame(
      shape: LiquidRoundedSuperellipse(radius: m.radiusAt(m.now)),
      rect: m.bodyAt(m.now),
      scaleX: m.scaleXAt(m.now),
      scaleY: m.scaleYAt(m.now),
      lift: 1,
      opacity: m.opacityAt(m.now),
    ),
  );
  late final MotionSelection<Matrix4> _lens = _motion.select((m) {
    final shown = m.zoomCenterShownAt(m.now) + _origin;
    final focus = m.zoomCenter + _origin;
    final zoom = m.zoomAt(m.now);
    return Matrix4.translationValues(
      shown.dx - zoom * focus.dx,
      shown.dy - zoom * focus.dy,
      0,
    )..scaleByDouble(zoom, zoom, 1, 1);
  });
  // Whether the loupe shows, heard from the first one on.
  MotionSelection<bool>? _shown;
  final _portal = OverlayPortalController();
  Offset _origin = Offset.zero;
  _RaisedLoupe? _raised;

  /// Whether a gesture holds a loupe up.
  bool get isRaised => _raised != null;

  /// The look of the loupe, or null for none; the field says it in its build.
  GlassTextLoupeBuilder? look;

  /// What `EditableText` shows as its magnifier.
  TextMagnifierConfiguration get magnifier =>
      look == null ? TextMagnifierConfiguration.disabled : _magnifier;
  late final _magnifier = TextMagnifierConfiguration(magnifierBuilder: _raise);

  // Flutter shows its magnifier from the text's long press and handle drags
  // and moves it through [info]; the relay it puts in its place leaves when
  // the gesture ends.
  Widget? _raise(
    BuildContext context,
    MagnifierController controller,
    ValueNotifier<MagnifierInfo> info,
  ) {
    if (look == null) return null;
    final place = _placeOf(info.value);
    if (place == null) return null;
    _raised?.info.removeListener(_move);
    final raised = _raised = _RaisedLoupe(
      info..addListener(_move),
      drag: pressed() ? null : CaretDrag(start: place.point),
    );
    _shown ??= _hearShown();
    _origin = place.origin;
    _motion.open(
      _motion.clock.now,
      caret: place.caret,
      point: place.point,
      bounds: place.bounds,
    );
    if (!_portal.isShowing) _portal.show();
    // After the frame: the frame that would have built the relay says whether
    // the gesture, such as a quick tap on a handle, ended before it and took
    // the relay out unbuilt, a teardown.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (controller.overlayEntry != null) return;
      _lowerOne(raised);
      _shownChanged();
    });
    return LoupeRelay(() => _lowerOne(raised));
  }

  MotionSelection<bool> _hearShown() =>
      _motion.select((m) => m.isShownAt(m.now))..addListener(_shownChanged);

  void _move() {
    final raised = _raised;
    final place = raised == null ? null : _placeOf(raised.info.value);
    if (raised == null || place == null) return;
    if (place.origin != _origin) {
      _origin = place.origin;
      onMoved();
    }
    if (raised.drag case final drag?) {
      drag.align(place.point);
      if (drag.dropped) {
        _motion.close(_motion.clock.now);
        _shownChanged();
        return;
      }
    }
    _motion.move(_motion.clock.now, caret: place.caret, point: place.point);
  }

  /// Lowers the loupe, whether its gesture has ended or not.
  void lower() {
    if (_raised case final raised?) _lowerOne(raised);
  }

  void _lowerOne(_RaisedLoupe raised) {
    if (!identical(raised, _raised)) return;
    raised.info.removeListener(_move);
    _raised = null;
    if (_field.mounted) _motion.close(_motion.clock.now);
  }

  // Runs too where the loupe is told to close: one closed as it opens never
  // showed, and its selection tells no change.
  void _shownChanged() {
    if (!_motion.isShownAt(_motion.now) && _portal.isShowing) _portal.hide();
  }

  // The loupe stands on the root overlay, where Flutter places its
  // magnifier and in whose coordinates it reports the caret: above every
  // nested navigator, and clear of any layer of an offset that would move
  // a backdrop's magnification off the view's coordinates.
  ({Rect caret, Offset point, Rect bounds, Offset origin})? _placeOf(
    MagnifierInfo info,
  ) {
    final root = _field.context
        .findRootAncestorStateOfType<OverlayState>()
        ?.context
        .findRenderObject();
    if (root is! RenderBox || !root.hasSize) return null;
    // A list keeps a field under a finger that it scrolls out of view, where
    // its caret has no place.
    if (!info.caretRect.isFinite) return null;
    return (
      caret: info.caretRect,
      point: info.globalGesturePosition,
      bounds: Offset.zero & root.size,
      origin: root.localToGlobal(Offset.zero),
    );
  }

  Widget _overlay(BuildContext context) {
    final look = this.look;
    if (look == null) return const SizedBox.shrink();
    final loupe = look(
      context,
      GlassTextLoupeDetailsInternal.create(
        frame: _frame,
        lens: _lens,
        origin: _origin,
      ),
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        // A layer of its own keeps the app's ground under the overlay as it
        // was painted, but one off the view's corner would move a backdrop's
        // magnification ([_placeOf]).
        child: _origin == Offset.zero ? RepaintBoundary(child: loupe) : loupe,
      ),
    );
  }

  /// The text [child] with its loupe over it.
  Widget over(Widget child, {required Key key}) => MotionScope(
    key: key,
    motion: _motion,
    child: OverlayPortal(
      controller: _portal,
      overlayLocation: OverlayChildLocation.rootOverlay,
      overlayChildBuilder: _overlay,
      child: child,
    ),
  );

  /// Lets go of the gesture that holds the loupe.
  void dispose() {
    _raised?.info.removeListener(_move);
    _shown?.removeListener(_shownChanged);
  }
}

// A loupe a gesture holds up, which moves it through [info]: for a gesture of
// Flutter's [drag] says when the finger dropped it, as the press's own does.
final class _RaisedLoupe(
  final ValueNotifier<MagnifierInfo> info, {
  required final CaretDrag? drag,
});
