import 'dart:math' as math;

import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// What the software keyboard is doing.
enum GlassKeyboardPhase() {
  /// Off the screen.
  hidden,

  /// On its way in.
  showing,

  /// At rest on the screen.
  shown,

  /// On its way out.
  hiding,

  /// Following a finger that drags it down, until the finger lets go; see
  /// [GlassKeyboardDismissRegion].
  interactive,
}

/// The software keyboard as the platform reports it: what it is doing, the
/// height it rests at or heads to over the bottom of the screen, and how
/// long its move takes.
///
/// UIKit: `keyboardWillShowNotification` and its kin, with
/// `frameEndUserInfoKey` and `animationDurationUserInfoKey`, and
/// `UIKeyboardLayoutGuide` for [heightOf]. Flutter:
/// `MediaQueryData.viewInsets`, which follows the keyboard frame by frame.
///
/// ```dart
/// final keyboard = GlassKeyboard.of(context);
/// if (keyboard.phase == GlassKeyboardPhase.showing) {
///   // Lay out for keyboard.restHeight, over keyboard.duration.
/// }
/// ```
///
/// On iOS the outermost `GlassPlatformScope` reads UIKit's keyboard
/// notifications, so the height a keyboard heads to is known as it starts
/// to move, before the view insets follow it. Elsewhere, and in tests, it is
/// derived from the [MediaQuery]'s bottom view inset: [restHeight] is the
/// inset now, and the keyboard is [GlassKeyboardPhase.shown] while the inset
/// is above zero.
///
/// See also:
///
///  * [GlassKeyboardDismissRegion], which lets a drag pull it down.
///  * `GlassMediaQueryData.paddingAboveKeyboardOf`, the safe area above it.
///  * `GlassPlatformScope`, which reads it on iOS.
@immutable
final class const GlassKeyboard({
  /// What the keyboard is doing.
  final GlassKeyboardPhase phase = GlassKeyboardPhase.hidden,

  /// The height the keyboard rests at, or heads to while it moves, over the
  /// bottom of the screen, or of the box [GlassKeyboard.of] reads it in:
  /// zero while it hides, and the open height while a finger drags it.
  final double restHeight = 0,

  /// How long the keyboard's present move takes; zero when the platform
  /// gives no time.
  final Duration duration = Duration.zero,
}) {
  /// Describes a keyboard.
  this;

  /// The keyboard as the platform reports it above [context], where it
  /// comes to rest in the terms of the box [context] lays out in, as
  /// [heightOf] tells where it stands; or as [heightOf] tells it where
  /// nothing reports it.
  factory GlassKeyboard.of(BuildContext context) {
    final reported = context
        .dependOnInheritedWidgetOfExactType<_GlassKeyboardInherited>()
        ?.keyboard;
    if (reported != null) return reported;
    final inset = heightOf(context);
    return inset > 0
        ? GlassKeyboard(phase: GlassKeyboardPhase.shown, restHeight: inset)
        : hidden;
  }

  /// How far the keyboard reaches over the bottom of the box [context] lays out
  /// in, in this frame: the [MediaQuery]'s bottom view inset, which rebuilds
  /// [context] as it moves.
  ///
  /// As UIKit's `keyboardLayoutGuide`, it is the keyboard in the box's own
  /// terms: a container whose box does not end at the view's bottom writes
  /// the keyboard for its content with a [GlassKeyboardInsets], as a sheet
  /// does with the part of the keyboard over it, and one that keeps its
  /// content clear of the keyboard writes zero.
  ///
  /// At the view it is the inset Flutter's engine eases along the
  /// keyboard's own curve. A finger that drags the keyboard down
  /// ([GlassKeyboardDismissRegion]) moves no inset of the engine's: they
  /// stay at the open height until the finger lets go. So on iOS the
  /// outermost `GlassPlatformScope` puts the keyboard's height in each
  /// frame, read off a probe that rides on the keyboard's top, into the
  /// bottom view inset below it from the drag until the keyboard rests
  /// where the engine's inset stands again, and the bottom padding with it,
  /// so every widget that reads the insets follows the finger. Where
  /// Flutter's text input view is not found the inset stays the engine's.
  static double heightOf(BuildContext context) =>
      MediaQuery.maybeViewInsetsOf(context)?.bottom ?? 0;

  /// No keyboard.
  static const hidden = GlassKeyboard();

  /// The spring what rides on the keyboard heads to its rest height on
  /// while the keyboard moves as UIKit announces it ([GlassKeyboardGuide]):
  /// critically damped, response 0.2667 s (stiffness 555, damping 47.1), laid
  /// out inside the keyboard's animation.
  ///
  /// Measured on a sheet following the keyboard on the iOS 27.2 simulator;
  /// no bar has been measured on it.
  @internal
  static const spring = Spring.response(0.2667);

  /// Whether any of the keyboard is on the screen or on its way there.
  bool get isVisible => phase != GlassKeyboardPhase.hidden;

  /// This keyboard in [phase].
  GlassKeyboard inPhase(GlassKeyboardPhase phase) => GlassKeyboard(
    phase: phase,
    restHeight: restHeight,
    duration: duration,
  );

  @override
  bool operator ==(Object other) =>
      other is GlassKeyboard &&
      other.phase == phase &&
      other.restHeight == restHeight &&
      other.duration == duration;

  @override
  int get hashCode => Object.hash(phase, restHeight, duration);

  @override
  String toString() =>
      'GlassKeyboard(${phase.name}, rests at $restHeight, over $duration)';
}

/// Gives [child] the keyboard in the terms of its own box: how far it
/// reaches over the box's bottom in this frame ([height], the bottom view
/// inset [GlassKeyboard.heightOf] reads) and where it comes to rest there
/// ([restHeight], which [GlassKeyboard.of] reads while the platform reports
/// the keyboard), written together so they cannot disagree.
///
/// UIKit: a view's `keyboardLayoutGuide`, which a view whose bottom is not
/// the window's reads in its own terms. Flutter:
/// `MediaQuery.removeViewInsets`, which writes the inset alone.
///
/// A container whose box does not end where the view does writes it for its
/// content: a sheet gives the part of the keyboard over it, and a container
/// that keeps its content clear of the keyboard, as a page that resizes for
/// it, gives zero for both. A [GlassKeyboardGuide] below rides the keyboard
/// to the container's rest height, not the screen's.
///
/// The keyboard's phase and the length of its move, and whether a finger
/// drags it, come from above.
///
/// ```dart
/// GlassKeyboardInsets(
///   height: math.max(0, GlassKeyboard.heightOf(context) - lift),
///   restHeight: math.max(0, GlassKeyboard.of(context).restHeight - lift),
///   child: panel,
/// )
/// ```
class const GlassKeyboardInsets({
  /// How far the keyboard reaches over the bottom of [child]'s box in this
  /// frame.
  required final double height,

  /// Where the keyboard comes to rest over the bottom of [child]'s box, or
  /// heads to while it moves.
  required final double restHeight,

  /// The subtree that reads the keyboard in these terms.
  required final Widget child,

  /// The media [child] reads apart from the keyboard, or null for the
  /// enclosing [MediaQuery]'s. Its bottom view inset becomes [height]; its
  /// padding stays as given, so a container that writes the padding its
  /// content keeps beside the keyboard writes it here, in the same
  /// [MediaQuery].
  final MediaQueryData? data,
  super.key,
}) extends StatelessWidget {
  /// Gives [child] the keyboard [height] and [restHeight] over its box.
  this;

  @override
  Widget build(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<_GlassKeyboardInherited>();
    final keyboard = scope?.keyboard;
    final Widget reported = _GlassKeyboardInherited(
      keyboard: keyboard == null || keyboard.restHeight == restHeight
          ? keyboard
          : GlassKeyboard(
              phase: keyboard.phase,
              restHeight: restHeight,
              duration: keyboard.duration,
            ),
      dragged: scope?.dragged ?? false,
      child: child,
    );
    final given = data;
    if (given == null &&
        (MediaQuery.maybeViewInsetsOf(context)?.bottom ?? 0) == height) {
      return reported;
    }
    final media = given ?? MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        viewInsets: media.viewInsets.copyWith(bottom: height),
      ),
      child: reported,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DoubleProperty('height', height))
      ..add(DoubleProperty('restHeight', restHeight));
  }
}

/// Where what rides on the software keyboard stands over the bottom of its
/// box, in each frame: a bar seated on the keyboard, a panel kept above it.
///
/// UIKit: `UIKeyboardLayoutGuide`, which UIKit moves inside the keyboard's
/// animation, aimed at its end frame.
///
/// While the keyboard moves as UIKit announces it
/// ([GlassKeyboardPhase.showing] and [GlassKeyboardPhase.hiding]) the guide
/// heads where the keyboard comes to rest in the box ([GlassKeyboard.of]) on
/// [GlassKeyboard.spring], from where it stands; at once for a move that
/// takes no time. Elsewhere it is the keyboard's height in each frame
/// ([GlassKeyboard.heightOf]): where nothing reports the keyboard, while a
/// finger drags it and until it rests after the drag, and while it rests,
/// where the guide settles on the spring first if it still moves. Under a
/// [GlassKeyboardInsets] both are that box's.
///
/// A host [read]s the keyboard where its context reads it whenever that
/// changes, and lays out from [value]: a render object that listens to the
/// guide and marks its layout moves with the keyboard without a build. The
/// guide tells its listeners in the frame it changes, from a read as well as
/// from the clock's frames.
///
/// ```dart
/// late final _guide = GlassKeyboardGuide(
///   clock: MotionClockScope.of(context),
/// );
///
/// @override
/// void didChangeDependencies() {
///   super.didChangeDependencies();
///   _guide.read(context);
/// }
/// ```
final class GlassKeyboardGuide({required final MotionClock _clock})
    extends ChangeNotifier
    implements ValueListenable<double> {
  /// Creates a guide at the bottom of its box, stepped on `clock`.
  this;

  late final _motion = MotionValue<double>(
    0,
    spring: GlassKeyboard.spring,
    converter: MotionConverter.length,
    clock: _clock,
  );
  bool _springing = false;
  bool _read = false;
  bool _held = false;
  double _still = 0;
  double _target = 0;

  @override
  double get value => _springing ? _motion.value : _still;

  /// Where the latest [read] sends the guide.
  double get target => _target;

  /// Whether the guide stands where it is, taking reads without following
  /// them; let go, it is at once where the latest [read] sends it.
  bool get held => _held;
  set held(bool value) {
    if (value == _held) return;
    _held = value;
    _stand(value ? this.value : _target);
  }

  /// Takes the keyboard where [context] reads it. With [jump] the guide is
  /// there at once, for a host whose own motion carries what rides on it,
  /// as a search field's focus transition carries the field.
  void read(BuildContext context, {bool jump = false}) {
    final live = GlassKeyboard.heightOf(context);
    final keyboard = GlassKeyboard.of(context);
    final follows = _followed(context);
    final first = !_read;
    _read = true;
    final aims =
        !follows &&
        (keyboard.phase == GlassKeyboardPhase.showing ||
            keyboard.phase == GlassKeyboardPhase.hiding);
    _target = aims ? keyboard.restHeight : live;
    if (_held) return;
    if (first ||
        jump ||
        follows ||
        (aims ? keyboard.duration == Duration.zero : !_springing)) {
      _stand(_target);
    } else {
      _springTo(_target);
    }
  }

  void _stand(double value) {
    final was = this.value;
    if (_springing) {
      _springing = false;
      _motion.removeListener(_stepped);
    }
    _still = value;
    if (value != was) notifyListeners();
  }

  void _springTo(double target) {
    final t = _clock.now;
    if (!_springing) {
      if (_still == target) return;
      _motion.snap(t, _still);
      _springing = true;
      _motion.addListener(_stepped);
    } else if (_motion.target == target) {
      return;
    }
    _motion.retarget(t, target);
  }

  void _stepped() {
    if (_motion.restsAt(_clock.now)) {
      _springing = false;
      _motion.removeListener(_stepped);
      _still = _motion.target;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    if (_springing) _motion.removeListener(_stepped);
    super.dispose();
  }
}

// Whether what rides on the keyboard at [context] follows its height in each
// frame rather than where it heads: nothing reports the keyboard there, or a
// finger drags it, or a finger's drag moved it and it has not come to rest
// since. The platform announces none of these moves.
bool _followed(BuildContext context) {
  final scope = context
      .dependOnInheritedWidgetOfExactType<_GlassKeyboardInherited>();
  final keyboard = scope?.keyboard;
  return keyboard == null ||
      scope!.dragged ||
      keyboard.phase == GlassKeyboardPhase.interactive;
}

/// How a scroll view lets the software keyboard go as a finger drags it.
///
/// UIKit: `UIScrollView.KeyboardDismissMode`. Flutter:
/// `ScrollViewKeyboardDismissBehavior`, which has no [interactive].
enum GlassKeyboardDismissBehavior() {
  /// A drag leaves the keyboard.
  manual,

  /// The keyboard hides as a drag starts to scroll.
  onDrag,

  /// The keyboard follows a finger that drags down into it, and hides once
  /// the finger lets go low enough or fast enough; see
  /// [GlassKeyboardDismissRegion].
  interactive,
}

/// The keyboard's frame as the platform reads it in the latest display
/// frame: its height over the bottom of the view, how fast that height
/// changes in points a second, the display's frame period in seconds,
/// whether the height changes, and whether a finger drags the keyboard.
@internal
typedef GlassKeyboardReading = ({
  double height,
  double velocity,
  double period,
  bool moving,
  bool interactive,
});

/// Where a finger drags the keyboard, its height in each frame, which the
/// engine's view insets do not follow, published on the motion clock for
/// the `GlassPlatformScope` to put into the view insets below it; and where
/// touches on a [GlassKeyboardDismissRegion] landed, told to the platform
/// through [arm].
///
/// Flutter's engine eases the view insets along the keyboard's own curve,
/// timed to the frame it draws, so they stand where the keyboard does
/// through every move UIKit announces (measured against the keyboard on the
/// iOS 27.2 simulator within a few points, a little ahead of the probe). A
/// drag announces nothing: the insets stay at the open height until the
/// finger lets go, then ease from there. So [height] is null, and the
/// insets tell the height, until a drag moves the keyboard; from then on it
/// is the probe's, until the keyboard rests where the insets stand again.
@internal
final class GlassKeyboardTracking({
  /// The clock the height publishes on.
  required final MotionClock clock,

  /// Reads the keyboard's latest frame.
  required final GlassKeyboardReading Function() read,

  /// The keyboard as its notifications last told it.
  required final GlassKeyboard? Function() rest,

  /// The view's bottom inset now, in logical pixels.
  required final double Function() inset,

  /// Tells the platform where the touches that may drag the keyboard down
  /// landed, in the view's logical pixels.
  required final void Function(List<Offset> points) arm,
}) {
  /// Tracks the keyboard on [clock].
  this : height = MotionSignal<double?>(null, clock: clock);

  /// The keyboard's height in this frame where it differs from the view
  /// insets', or null.
  final MotionSignal<double?> height;

  final _armed = <int, Offset>{};
  VoidCallback? _cancel;

  /// Looks at the keyboard in the coming frame, and in each frame after
  /// while a drag moves it: the keyboard or the view insets moved.
  void moved() {
    if (_cancel != null) return;
    _cancel = clock.schedule(clock.frameTime, _step);
  }

  void _step(double _) {
    _cancel = null;
    final reading = read();
    final now = clock.frameTime;
    final double? next;
    if (reading.interactive) {
      next = heightAhead(reading, rest());
    } else if (height.value == null ||
        !reading.moving && (inset() - reading.height).abs() <= 0.5) {
      next = null;
    } else {
      next = heightAhead(reading, rest());
    }
    if (next != height.value) height.write(now, next);
    if (reading.moving && next != null) {
      _cancel = clock.schedule(now + 1e-6, _step);
    }
  }

  /// The height [reading] puts on the screen a frame later, kept between
  /// where the keyboard stands and where [keyboard] says it heads; a finger
  /// may drag it anywhere below its open height.
  @visibleForTesting
  static double heightAhead(
    GlassKeyboardReading reading,
    GlassKeyboard? keyboard,
  ) {
    final now = reading.height;
    if (!reading.moving) return now;
    final ahead = now + reading.velocity * reading.period;
    final rest = keyboard?.restHeight ?? now;
    if (reading.interactive) return ahead.clamp(0, math.max(now, rest));
    return ahead.clamp(math.min(now, rest), math.max(now, rest));
  }

  void _arm(int pointer, Offset position) {
    _armed[pointer] = position;
    arm(_armed.values.toList(growable: false));
  }

  void _disarm(int pointer) {
    if (_armed.remove(pointer) == null) return;
    arm(_armed.values.toList(growable: false));
  }

  /// Stops stepping.
  void dispose() {
    _cancel?.call();
    _cancel = null;
  }
}

/// Gives the subtree the keyboard the platform reports and, where the
/// platform tracks it, its height in each frame.
@internal
class const GlassKeyboardScope({
  /// The keyboard as the platform reports it, or null where it reports none.
  required final GlassKeyboard? keyboard,

  /// The keyboard's height in each frame, or null where the platform does
  /// not track it.
  required final GlassKeyboardTracking? tracking,

  /// The subtree.
  required final Widget child,

  /// Whether a finger's drag moved the keyboard away from where the view
  /// insets stand, until it rests there again: its height in each frame is
  /// then the platform's, which no notification announces.
  final bool dragged = false,
  super.key,
}) extends StatelessWidget {
  /// Gives [child] [keyboard] and [tracking].
  this;

  @override
  Widget build(BuildContext context) {
    final tracking = this.tracking;
    final inner = _GlassKeyboardInherited(
      keyboard: keyboard,
      dragged: dragged,
      child: child,
    );
    if (tracking == null) return inner;
    return _GlassKeyboardTrackingInherited(tracking: tracking, child: inner);
  }
}

class const _GlassKeyboardInherited({
  required final GlassKeyboard? keyboard,
  required final bool dragged,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_GlassKeyboardInherited oldWidget) =>
      keyboard != oldWidget.keyboard || dragged != oldWidget.dragged;
}

class const _GlassKeyboardTrackingInherited({
  required final GlassKeyboardTracking tracking,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_GlassKeyboardTrackingInherited oldWidget) =>
      !identical(tracking, oldWidget.tracking);
}

/// Lets a finger that starts a drag on [child] pull the software keyboard
/// down, as UIKit's interactive keyboard dismissal does under a scroll view:
/// the keyboard follows the finger once it reaches the keyboard's top, and
/// hides when the finger lets go low enough or fast enough, or rises back.
///
/// UIKit: `UIScrollView.KeyboardDismissMode.interactive`. `GlassContentScroll`
/// puts one around its scroll view for
/// [GlassKeyboardDismissBehavior.interactive].
///
/// On iOS under a `GlassPlatformScope` a pan of UIKit's lies on the Flutter
/// view beside Flutter's own touches and begins only for a touch that landed
/// here; the widgets under the finger keep receiving it as before, so a
/// scroll view keeps scrolling. [GlassKeyboard.heightOf] follows the
/// keyboard as it moves. Elsewhere it does nothing.
///
/// See also:
///
///  * [GlassKeyboardDismissBehavior], how a scroll view asks for it.
///  * [GlassKeyboard], the keyboard it moves.
///  * `GlassContentScroll`, which puts one around its scroll view.
class const GlassKeyboardDismissRegion({super.child, super.key})
    extends SingleChildRenderObjectWidget {
  /// Lets a drag that starts on [child] pull the keyboard down.
  this;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderKeyboardDismissRegion(_trackingOf(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderKeyboardDismissRegion).tracking = _trackingOf(
        context,
      );

  static GlassKeyboardTracking? _trackingOf(BuildContext context) => context
      .getInheritedWidgetOfExactType<_GlassKeyboardTrackingInherited>()
      ?.tracking;
}

class _RenderKeyboardDismissRegion(var GlassKeyboardTracking? _tracking)
    extends RenderProxyBoxWithHitTestBehavior {
  this : super(behavior: HitTestBehavior.translucent);

  final _down = <int>{};

  GlassKeyboardTracking? get tracking => _tracking;
  set tracking(GlassKeyboardTracking? value) {
    if (identical(value, _tracking)) return;
    _releaseAll();
    _tracking = value;
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    final tracking = _tracking;
    if (tracking == null) return;
    switch (event) {
      case PointerDownEvent(kind: PointerDeviceKind.touch):
        _down.add(event.pointer);
        tracking._arm(event.pointer, event.position);
      case PointerUpEvent() || PointerCancelEvent():
        if (_down.remove(event.pointer)) tracking._disarm(event.pointer);
      default:
    }
  }

  void _releaseAll() {
    final tracking = _tracking;
    if (tracking != null) _down.forEach(tracking._disarm);
    _down.clear();
  }

  @override
  void detach() {
    _releaseAll();
    super.detach();
  }
}
