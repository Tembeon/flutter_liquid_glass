import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:apple_liquid_glass/src/raw/caret_drag.dart';
import 'package:apple_liquid_glass/src/raw/text_loupe.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Raises the loupe of a field where Flutter would show its magnifier, for the
/// text's long press and handle drags and for the field's own press of the
/// caret, and lowers it as the gesture ends.
///
/// The gesture tells of the finger alone. Where something else moves the field
/// under it or lays its text out anew, the loupe stays on the screen until the
/// finger moves or lifts, as UIKit's does ([TextLoupeMotion]).
@internal
final class TextLoupeStage(
  /// The field's state.
  final State _field, {

  /// The field's text, laid out, or null.
  required final ValueGetter<RenderEditable?> text,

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
    final text = this.text();
    if (place == null || text == null) return null;
    _raised?.info.removeListener(_move);
    final raised = _raised = _RaisedLoupe(
      info..addListener(_move),
      drag: pressed() ? null : CaretDrag(start: place.point),
    )..take(text, place);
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
    final text = this.text();
    if (raised == null || place == null || text == null) return;
    if (place.origin != _origin) {
      _origin = place.origin;
      onMoved();
    }
    raised.move(text, place);
    _motion.move(_motion.clock.now, caret: place.caret, point: place.point);
    if (raised.drag case final drag?) {
      drag.align(place.point);
      if (drag.dropped) {
        _motion.close(_motion.clock.now);
        _shownChanged();
      }
    }
  }

  // Lowers the loupe of a field that a list scrolled out of view under the
  // finger: the list keeps the field, but its caret has no place to go back to.
  void _watchText() {
    final text = this.text();
    final root = _root;
    if (text == null || root == null) return;
    final corner = MatrixUtils.transformPoint(
      transformBetween(text, root),
      Offset.zero,
    );
    if (!corner.isFinite) lower();
  }

  /// Lowers the loupe, whether its gesture has ended or not.
  void lower() {
    if (_raised case final raised?) _lowerOne(raised);
  }

  void _lowerOne(_RaisedLoupe raised) {
    if (!identical(raised, _raised)) return;
    raised.info.removeListener(_move);
    _raised = null;
    if (!_field.mounted) return;
    final text = this.text();
    final root = _root;
    _motion.close(
      _motion.clock.now,
      caret: text == null || root == null
          ? null
          : raised.movedCaret(text, transformBetween(text, root)),
    );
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
  RenderBox? get _root {
    final root = _field.context
        .findRootAncestorStateOfType<OverlayState>()
        ?.context
        .findRenderObject();
    return root is RenderBox && root.hasSize ? root : null;
  }

  _Place? _placeOf(MagnifierInfo info) {
    final root = _root;
    final text = this.text();
    // A list keeps a field under a finger that it scrolls out of view, where
    // its caret has no place.
    if (root == null || text == null || !info.caretRect.isFinite) return null;
    return (
      caret: info.caretRect,
      point: info.globalGesturePosition,
      finger: root.localToGlobal(info.globalGesturePosition),
      bounds: Offset.zero & root.size,
      origin: root.localToGlobal(Offset.zero),
      fromText: transformBetween(text, root),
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
        child: _WatchesText(
          _watchText,
          // A layer of its own keeps the app's ground under the overlay as it
          // was painted, but one off the view's corner would move a backdrop's
          // magnification ([_placeOf]).
          child: _origin == Offset.zero ? RepaintBoundary(child: loupe) : loupe,
        ),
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

// Calls [_watch] in every frame, once all is laid out.
class const _WatchesText(
  final VoidCallback _watch, {
  required Widget super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderWatchesText(_watch);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderWatchesText renderObject,
  ) => renderObject.watch = _watch;
}

class _RenderWatchesText(var VoidCallback watch)
    extends RenderProxyBox
    with MotionResolveHost {
  @override
  bool get resolvesEveryFrame => true;

  @override
  void resolve() => watch();
}

// Where a gesture has the caret and the finger, in the coordinates of the root
// overlay, a box of [bounds] whose corner is at [origin] of the screen; the
// finger's place on the screen is [finger].
typedef _Place = ({
  Rect caret,
  Offset point,
  Offset finger,
  Rect bounds,
  Offset origin,
  Matrix4 fromText,
});

// A loupe a gesture holds up, which moves it through [info]: for a gesture of
// Flutter's [drag] says when the finger dropped it, as the press's own does.
final class _RaisedLoupe(
  final ValueNotifier<MagnifierInfo> info, {
  required final CaretDrag? drag,
}) {
  // Whether a handle holds the selection's base.
  bool _base = false;
  // The place in the text under the finger, where the caret is there and not
  // at an end of the selection that a handle holds.
  TextPosition? _under;
  // Where the gesture last told that the caret is.
  Offset _told = Offset.zero;

  void take(RenderEditable text, _Place place) {
    _hear(text, place);
    if (text.selection case final selection? when _under == null) {
      double off(TextPosition end) =>
          (_rectOf(text, end, place.fromText).center - place.caret.center)
              .distance;
      _base = off(selection.base) < off(selection.extent);
    }
  }

  void move(RenderEditable text, _Place place) {
    _hear(text, place);
    // On Apple platforms the end a handle drags is the selection's extent,
    // also past the other handle, where Flutter reports that one.
    _base = switch (defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.macOS => false,
      _ => _base,
    };
  }

  void _hear(RenderEditable text, _Place place) {
    _told = place.caret.center;
    final under = text.getPositionForPoint(place.finger);
    final rect = _rectOf(text, under, place.fromText);
    _under = (rect.center - _told).distance < 0.5 ? under : null;
  }

  // The caret where [to] places it now, if the text took it elsewhere since the
  // gesture last told of it; or null.
  Rect? movedCaret(RenderEditable text, Matrix4 to) {
    final selection = text.selection;
    final at = _under ?? (_base ? selection?.base : selection?.extent);
    if (at == null || at.offset > text.plainText.length) return null;
    final now = _rectOf(text, at, to);
    return now.isFinite && (now.center - _told).distance > 0.5 ? now : null;
  }

  static Rect _rectOf(RenderEditable text, TextPosition at, Matrix4 to) =>
      MatrixUtils.transformRect(to, text.getLocalRectForCaret(at));
}
