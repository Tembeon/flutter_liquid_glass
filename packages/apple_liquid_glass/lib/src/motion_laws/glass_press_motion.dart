import 'dart:math' as math;
import 'dart:ui';

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/src/motion_laws/flex_interaction.dart';
import 'package:apple_liquid_glass/src/motion_laws/flex_spec.dart';
import 'package:apple_liquid_glass/src/motion_laws/followed.dart';
import 'package:apple_liquid_glass/src/motion_laws/touch_glow.dart';
import 'package:flutter/foundation.dart';

export 'package:apple_liquid_glass/foundation.dart' show GlassTouchGlow;
export 'package:apple_liquid_glass/motion/animation.dart' show MotionSelection;
export 'package:apple_liquid_glass/motion/input.dart' show PointerFollower;

/// How a [GlassPressMotion] takes a touch: whether it stretches after a
/// dragging finger and glows, and how late it takes the touch up.
///
/// See also:
///
///  * [GlassPressMotion], the press that reads it.
@immutable
final class FlexLaw {
  /// Creates a law that rides the springs of the surface's size.
  const FlexLaw({
    this.stretches = true,
    this.glows = false,
    this.activationDelay = 0,
    this.touchDelay = 0,
  }) : _spring = null;

  const FlexLaw._fitted({
    required Spring this._spring,
    this.stretches = true,
    this.glows = false,
    this.activationDelay = 0,
    this.touchDelay = 0,
  });

  /// A glass button's: it stretches, glows and takes every touch
  /// [GlassPressMotion.touchDelay] after its stamp.
  static const button = FlexLaw(
    glows: true,
    touchDelay: GlassPressMotion.touchDelay,
  );

  /// Whether a dragging finger stretches the surface and shifts it after
  /// the finger; without it the flex only lifts.
  final bool stretches;

  /// Whether the press carries the touch glow.
  final bool glows;

  /// Seconds between the flex taking up a touch and it following the
  /// finger.
  final double activationDelay;

  /// Seconds between a touch's own stamp and the flex taking it up: the
  /// touch-down, every move and the release.
  final double touchDelay;

  final Spring? _spring;

  @override
  bool operator ==(Object other) =>
      other is FlexLaw &&
      other.stretches == stretches &&
      other.glows == glows &&
      other.activationDelay == activationDelay &&
      other.touchDelay == touchDelay &&
      other._spring == _spring;

  @override
  int get hashCode =>
      Object.hash(stretches, glows, activationDelay, touchDelay, _spring);

  @override
  String toString() =>
      'FlexLaw(stretches: $stretches, glows: $glows, '
      'activationDelay: $activationDelay, touchDelay: $touchDelay'
      '${_spring == null ? '' : ', spring: $_spring'})';
}

/// Package-internal members of [FlexLaw].
@internal
extension FlexLawInternal on FlexLaw {
  /// Creates the law of a surface whose springs were fitted on the surface
  /// itself rather than taken from its size: [spring].
  static FlexLaw fitted({
    required Spring spring,
    bool stretches = true,
    bool glows = false,
    double activationDelay = 0,
    double touchDelay = 0,
  }) => FlexLaw._fitted(
    spring: spring,
    stretches: stretches,
    glows: glows,
    activationDelay: activationDelay,
    touchDelay: touchDelay,
  );

  /// The spring the flex returns to rest on, carrying its lift on its
  /// tracking spring while a finger is down, or null for the spring of the
  /// surface's size ([FlexSpec.channelSpring]).
  Spring? get spring => _spring;
}

/// The press iOS gives one glass surface: the lift, the stretch and shift
/// toward a finger that drags, and the touch glow.
///
/// The tuning comes from the surface's size ([FlexSpec.forSize]). A touch
/// scales the whole surface by [FlexSpec.liftScaleFor], the lift over its
/// long side; the press rides the tracking spring, the release the scale
/// spring, so a small button rings below its size while a wide one barely
/// does. The surface stays lifted for the whole touch, even far outside. A
/// finger that drags stretches it along the drag, narrows it across and
/// shifts it toward the finger: a quarter as much per pixel inside the
/// surface as beyond its edge, over the spec's stretch threshold. With
/// [FlexLaw.glows] it glows by [TouchGlowMotion], the glow measured on the
/// tab bar and the open menu, with the peaks of its spec, a
/// [TouchGlowMotion.buttonDiameter] spot and [FlexLaw.touchDelay] as its
/// rise lag: the glow rises as the flex takes up the touch.
///
/// The flex takes up every touch [FlexLaw.touchDelay] after the touch's
/// own stamp, as UIKit's button does; whether the surface is pressed
/// ([isPressed]) follows the touch at once. A tap that
/// lifts sooner shows no glow, as the tab bar's law shows none for a tap
/// under its rise lag; the menu's least lit time
/// ([TouchGlowMotion.minimumLit]) is not measured on a button.
///
/// As a [PointerFollower] it takes the touch in its region's box, whose size
/// it takes at the touch-down.
///
/// Under Reduce Motion (the motion's [Motion.traits]) the surface still
/// glows but its flex holds still ([FlexChannels]). This approximates the
/// platform's behavior; it is not measured.
///
/// Times are seconds and positions pixels in the surface's own space. The
/// channels rest within a tenth of a pixel over the long side and the glow
/// within a visible opacity step; a finger held still counts, so a held
/// surface stops asking for frames once its lift and glow are in place.
///
/// Measured on an iPhone 16 Pro: the lift, stretch and shift (lens-and-flex
/// passport, "Spec").
///
/// See also:
///
///  * [FlexLaw], how it takes a touch.
///  * [TouchGlowMotion], its touch glow.
final class GlassPressMotion({
  var Size _size = Size.zero,

  /// How the press takes a touch.
  final FlexLaw law = FlexLaw.button,
  super.clock,
}) extends Motion with PointerFollower {
  /// Creates the press of a surface of [size] at rest, taking touches by
  /// [law].
  this : _spec = FlexSpec.forSize(_size);

  /// Creates the press of a search field of [size]: it lifts like a glass
  /// button of its size [searchDelay] after the contact.
  ///
  /// No drag on it was measured, so it does not stretch.
  GlassPressMotion.search({Size size = Size.zero, MotionClock? clock})
    : this(
        size: size,
        law: const FlexLaw(stretches: false, activationDelay: searchDelay),
        clock: clock,
      );

  /// The time from a touch on a search field to the start of its lift; the
  /// lift itself is the glass button's.
  ///
  /// Fitted to film: 0.051 s, rounded (search passport, "Spec - field").
  static const double searchDelay = 0.05;

  /// Seconds between a touch's own time stamp and a glass button's flex taking
  /// it up: the touch-down, every move and the release.
  ///
  /// UIKit delivers the touch 10 to 25 ms after its stamp and begins the flex
  /// on the frame after.
  ///
  /// Fitted to an iPhone 16 Pro's touches on a glass button (glass-button
  /// passport, "Spec"). NEAR: the first touch after a button appears starts
  /// 38 - 47 ms after its stamp on iOS; that one-time setup is not
  /// reproduced.
  static const double touchDelay = 0.026;

  FlexSpec _spec;

  late final _flex = _flexOf(own);

  _PressFlex _flexOf(P Function<P extends MotionPart>(P part) own) =>
      _PressFlex(
        this,
        FlexChannels(
          own,
          rest: () => MotionRest.length,
          extent: () => math.max(_size.width, _size.height),
        ),
      );

  // What the finger did that the flex takes up later ([FlexLaw.touchDelay]),
  // each at its time.
  final List<(double, _TakeUp)> _onTheWay = [];

  late final _glow = own(
    TouchGlowMotionInternal.create(
      flex: _spec,
      diameter: TouchGlowMotion.buttonDiameter,
      riseLag: law.touchDelay,
    ),
  );

  static const _activation = #activation;

  bool _pressed = false;

  /// The size of the surface at rest.
  Size get size => followed(_size);

  set size(Size value) {
    if (value == _size) return;
    _size = value;
    _spec = FlexSpec.forSize(value);
    if (law.glows) _glow.flex = _spec;
  }

  // The box the surface was last laid out in, once a host told it.
  Size? _box;

  void _fit(Size box) {
    if (box == _box) return;
    _box = box;
    if (!isAtRest) changed();
  }

  /// The scale of the fully lifted surface.
  double get liftedScale => followed(_spec.liftScaleFor(_size));

  /// Whether a finger is down on the surface.
  bool get isPressed => followed(_pressed);

  /// Whether the flex follows the finger: from [FlexLaw.activationDelay]
  /// after it takes up the touch until it takes up the release.
  bool get isActive => followed(_flex.active);

  /// Whether the surface rests undeformed: settled with no finger on it.
  bool get isAtRest => followed(!_pressed && isSettled);

  /// The lift: the mean of [scaleX] and [scaleY], which the stretch leaves
  /// alone.
  double get scale => scaleAt(now);

  /// The lift at time [t] as the press stands, its pending reactions not
  /// run: for an owner that samples ahead of its cursor.
  double scaleAt(double t) =>
      (_flex.channels.scaleXAt(t) + _flex.channels.scaleYAt(t)) / 2;

  /// The horizontal scale, lift and drag stretch combined.
  double get scaleX => _flex.channels.scaleXAt(now);

  /// The vertical scale, lift and drag stretch combined.
  double get scaleY => _flex.channels.scaleYAt(now);

  /// How far the surface's center shows shifted toward the finger: the
  /// drift times the scale, as UIKit scales the drifted surface.
  ///
  /// Measured (lens-and-flex passport, "Spec").
  Offset get lean => values.lean;

  /// The flex's four channels.
  FlexValues get values => _flex.channels.valuesAt(now);

  // The flex as it will be at [t], a time still to come, unless the finger does
  // something more: what it did already reaches the flex by then.
  FlexValues _valuesAhead(double t) {
    final next = _onTheWay.firstOrNull?.$1 ?? double.infinity;
    if (math.min(next, _flex.activates ?? next) > t) {
      return _flex.channels.valuesAt(t);
    }
    final ahead = _flexOf(<P extends MotionPart>(part) => part)
      ..goAlong(now, _flex);
    for (final (due, takeUp) in _onTheWay) {
      if (due > t) break;
      ahead.advance(due);
      takeUp(ahead, due);
    }
    ahead.advance(t);
    return ahead.channels.valuesAt(t);
  }

  /// The touch glow, or null when it shows nothing.
  ///
  /// How bright the spot gets is the glass's own, which the renderer reads from
  /// the surface ([GlassTouchGlow.gainOn]). The press itself is the same for
  /// every glass (UIKit gives the clear configurations no press of their own).
  GlassTouchGlow? get touchGlow => followed(law.glows ? _glow.glow : null);

  @override
  void down(PointerDownInput input) {
    size = input.regionSize;
    pointerDown(input.time, input.position);
  }

  @override
  void move(PointerMoveInput input) => pointerMove(input.time, input.position);

  @override
  void up(PointerUpInput input) => pointerUp(input.time, input.position);

  @override
  void cancel(PointerCancelInput input) => pointerCancel(input.time);

  @override
  void hover(PointerHoverInput input) {}

  /// A finger touched the surface at [position].
  void pointerDown(double t, Offset position) {
    advance(t);
    _pressed = true;
    if (law.glows) _glow.pointerDown(t, position);
    _later(t, (flex, t) => flex.press(t, position));
  }

  /// The finger moved to [position].
  void pointerMove(double t, Offset position) {
    advance(t);
    if (!_pressed) return;
    if (law.glows) _glow.pointerMove(t, position);
    _later(t, (flex, t) => flex.move(t, position));
  }

  /// The finger left the surface at [position].
  void pointerUp(double t, Offset position) {
    advance(t);
    if (!_pressed) return;
    pointerMove(t, position);
    _release(t);
  }

  /// The touch was cancelled; the surface returns without activating.
  void pointerCancel(double t) {
    advance(t);
    release(t);
  }

  /// Ends the touch at [t] without activating and without advancing: for
  /// an owner that lets go of the surface from a reaction of its own.
  void release(double t) {
    if (!_pressed) return;
    _release(t);
  }

  void _release(double t) {
    _pressed = false;
    if (law.glows) _glow.release(t);
    _later(t, (flex, t) => flex.release(t));
  }

  // A touch stamped earlier than the cursor runs at its own time, as the
  // flex would have taken it up then.
  void _later(double t, _TakeUp takeUp) {
    final due = t + law.touchDelay;
    if (due <= now) {
      _takeUp(due, takeUp);
      return;
    }
    final touch = (due, takeUp);
    _onTheWay.add(touch);
    at(due, (t) {
      _onTheWay.remove(touch);
      _takeUp(t, takeUp);
    });
  }

  void _takeUp(double t, _TakeUp takeUp) {
    final before = _flex.activates;
    takeUp(_flex, t);
    final activates = _flex.activates;
    if (activates == before) return;
    if (activates == null) {
      unschedule(_activation);
    } else {
      at(activates, _flex.activate, slot: _activation);
    }
  }

  @override
  void unscheduleAll() {
    super.unscheduleAll();
    _onTheWay.clear();
    _flex.activates = null;
  }

  Offset _clamped(Offset p) =>
      Offset(p.dx.clamp(0.0, _size.width), p.dy.clamp(0.0, _size.height));
}

/// How the flex takes up at a time what the finger did.
typedef _TakeUp = void Function(_PressFlex flex, double t);

/// The flex of a press: the finger as the flex has taken it up, and the
/// channels that follow it.
final class _PressFlex(
  final GlassPressMotion _press,
  final FlexChannels channels,
) {
  Offset? _down;
  Offset _position = Offset.zero;

  /// Whether the flex follows the finger ([GlassPressMotion.isActive]).
  bool active = false;

  /// When the flex starts to follow a finger it has taken up, while it waits
  /// out [FlexLaw.activationDelay].
  double? activates;

  FlexValues get targets {
    final down = _down;
    if (!active || down == null) return FlexInteraction.rest;
    return FlexInteraction.dynamicTargets(
      spec: _press._spec,
      size: _press._size,
      translation: _position - down,
      inBounds: _press._clamped(_position) - _press._clamped(down),
      stretch: _press.law.stretches,
    );
  }

  void press(double t, Offset position) {
    channels.holdsStill = _press.traits.reduceMotion;
    _down = position;
    _position = position;
    final delay = _press.law.activationDelay;
    if (delay <= 0) {
      activate(t);
    } else {
      activates = t + delay;
    }
  }

  void move(double t, Offset position) {
    if (_down == null) return;
    _position = position;
    if (active) chase(t, targets, tracking: true);
  }

  void release(double t) {
    activates = null;
    _down = null;
    active = false;
    chase(t, FlexInteraction.rest, tracking: false);
  }

  void activate(double t) {
    activates = null;
    if (_down == null) return;
    active = true;
    chase(t, targets, tracking: true);
  }

  /// Starts to follow the finger by [t], at its own time, if that has come.
  void advance(double t) {
    if (activates case final due? when due <= t) activate(due);
  }

  void chase(double t, FlexValues to, {required bool tracking}) =>
      channels.chase(
        t,
        to,
        _press.law.spring ?? _press._spec.channelSpring,
        tracking: tracking,
      );

  /// Goes the way [other] goes from [t] on.
  void goAlong(double t, _PressFlex other) {
    channels.goAlong(t, other.channels, tracking: other.active);
    _down = other._down;
    _position = other._position;
    active = other.active;
    activates = other.activates;
  }
}

/// Package-internal members of [GlassPressMotion].
@internal
extension GlassPressInternal on GlassPressMotion {
  /// Gives the surface another [size] at [t], under a finger too: the press
  /// goes on from there as one of a surface that large.
  void resize(double t, Size size) {
    this.size = size;
    if (_flex.active) _flex.chase(t, _flex.targets, tracking: true);
  }

  /// Goes on at [t] from where [other] deforms and lights its surface, whose
  /// touch ended with it, for the surface that takes its place: it returns to
  /// rest from there, tuned as [other] is.
  void takeOver(double t, GlassPressMotion other) {
    if (other.isAtRest) return;
    size = other._size;
    _flex
      ..goAlong(t, other._flex)
      ..release(t);
    if (law.glows && other.law.glows) _glow.fadeFrom(t, other._glow);
  }

  /// The surface was laid out in [box], which its leaning body fills from now
  /// on, as a button does whose label changes with its tap. The flex keeps the
  /// tuning of the size the finger came down on ([GlassPressMotion.size]).
  void fit(Size box) => _fit(box);

  /// [GlassPressing.pressing] of [base] as the frames a surface follows, which
  /// [glassFrameAt] also reads at a time still to come.
  MotionSelection<GlassFrame> selectPressing(GlassFrame base) {
    final frames = followed(select((press) => press.pressing(base)));
    _ahead[frames] = (t) => isAtRest || base.outline != null
        ? base
        : _drawn(base, _valuesAhead(t), null);
    return frames;
  }

  /// What the finger asks of the channels now: its dynamic targets while the
  /// flex is active ([FlexInteraction.dynamicTargets]), rest otherwise.
  ///
  /// Under Reduce Motion, read as the touch begins, the channels hold still
  /// whatever it asks ([FlexChannels.holdsStill]).
  FlexValues get targets => followed(_flex.targets);
}

// The frames of presses at a time still to come, by the selection of each.
final _ahead = Expando<GlassFrame Function(double t)>('GlassPressMotion');

/// What [frames] show at [t], a time still to come: a press's
/// ([GlassPressInternal.selectPressing]) unless the finger does something more,
/// its glow left out, and any others what they show now.
@internal
GlassFrame glassFrameAt(ValueListenable<GlassFrame> frames, double t) =>
    _ahead[frames]?.call(t) ?? frames.value;

/// What content worn whole by a pressed surface follows, each bound once as
/// a selection: the surface's lean and its scales about its center, the
/// offset, scaleX and scaleY of a `MotionTransition`.
///
/// See also:
///
///  * [GlassPressing.selectContent], which binds them.
@immutable
final class const GlassPressContent({
  /// The surface's lean ([GlassPressMotion.lean]).
  required final MotionSelection<Offset> offset,

  /// The surface's width scale about its center ([GlassPressMotion.scaleX]).
  required final MotionSelection<double> scaleX,

  /// The surface's height scale about its center ([GlassPressMotion.scaleY]).
  required final MotionSelection<double> scaleY,
}) {
  /// Creates the content's selections.
  this;

  @override
  bool operator ==(Object other) =>
      other is GlassPressContent &&
      other.offset == offset &&
      other.scaleX == scaleX &&
      other.scaleY == scaleY;

  @override
  int get hashCode => Object.hash(offset, scaleX, scaleY);

  @override
  String toString() => 'GlassPressContent($offset, $scaleX, $scaleY)';
}

/// What a [GlassPressMotion] does to the surface it presses: the one mapping
/// from a press to what is drawn.
extension GlassPressing on GlassPressMotion {
  /// [base] as the press draws it: its body shifted by [GlassPressMotion.lean],
  /// its scales times [GlassPressMotion.scaleX] and [GlassPressMotion.scaleY],
  /// lit by [GlassPressMotion.touchGlow].
  ///
  /// A body that fills its box ([GlassFrame.rect] null) keeps filling it
  /// until the press leans it, and then is that box shifted: the one a
  /// `GlassSurface` or a button tells the press as it is laid out, or
  /// [GlassPressMotion.size]. A press at rest, and an outline body,
  /// draw [base] as it is. The surface's content moves with the body, as
  /// renderers draw a frame; content drawn apart from the surface, such as
  /// a bar's items over their capsule, follows the body this frame draws
  /// (`GlassBody`).
  GlassFrame pressing(GlassFrame base) =>
      isAtRest || base.outline != null ? base : _drawn(base, values, touchGlow);

  GlassFrame _drawn(
    GlassFrame base,
    FlexValues values,
    GlassTouchGlow? glow,
  ) {
    final lean = values.lean;
    final rect = base.rect;
    return base.copyWith(
      rect: lean == Offset.zero
          ? rect
          : (rect ?? Offset.zero & (_box ?? size)).shift(lean),
      scaleX: base.scaleX * values.scaleX,
      scaleY: base.scaleY * values.scaleY,
      glow: glow,
    );
  }

  /// The press as content worn whole by the surface follows it, an alert's
  /// platter: [GlassPressMotion.lean], [GlassPressMotion.scaleX] and
  /// [GlassPressMotion.scaleY], each a selection to bind once.
  GlassPressContent selectContent() => followed(
    GlassPressContent(
      offset: select((press) => press.lean),
      scaleX: select((press) => press.scaleX),
      scaleY: select((press) => press.scaleY),
    ),
  );
}
