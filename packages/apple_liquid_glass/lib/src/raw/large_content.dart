import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart' show GlassTextScale;
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// When large content shows over a held control and how it comes and goes.
///
/// Measured on the iOS 27.3 simulator, on a tab, a button of a toolbar and a
/// control of an app's own.
@internal
abstract final class LargeContentTuning() {
  /// How long a finger rests before the content shows, in seconds from
  /// contact.
  static const double delay = 0.15;

  /// How far the finger may travel before the content shows, in points.
  ///
  /// NEAR: 8 leave it to show and 12 do not.
  static const double travel = 10;

  /// How long the hold that opens a control's own menu takes, in seconds from
  /// contact, where the control's content shows first.
  static const double menuHold = 1.3;

  /// How long before that menu opens the content starts to go, in seconds.
  static const double menuLead = 0.17;

  /// How the content fades in and out.
  ///
  /// NEAR: the fade takes 0.08 to 0.1 s, soft at both ends.
  static const TimingCurve fade = TimingCurve(duration: 0.1);
}

/// Where the finger of a [LargeContentPress] is.
@internal
final class const LargeContentTouch({
  /// The finger in the coordinates of the region the press runs in.
  required final Offset position,

  /// The finger in global coordinates.
  required final Offset globalPosition,

  /// Whether a control in the region still counts it as inside.
  required final bool isInside,
}) {
  /// A finger at [position].
  this;
}

/// The touch that shows the large content of the items under it.
///
/// It takes nothing from a control while the finger stays on the item it went
/// down on, so the control answers the lift itself, and a longer hold still
/// opens the control's menu. Once the content shows, a finger that slides onto
/// another item takes the touch where the stage answers lifts itself
/// ([LargeContentStage.lift]). It goes before a menu that the hold opens
/// ([holdsMenu]).
@internal
final class LargeContentPress<T extends Object>({
  var LargeContentStage<T>? _stage,

  /// Whether the controls the press goes around are inside its region, in
  /// regions of their own, and not beside it in its own region.
  final bool _around = false,
}) extends Interaction {
  /// A press for a stage, or for the one its [stage] is set to.
  this;

  /// Where the press shows what it finds, or null for a press that takes no
  /// touch.
  LargeContentStage<T>? get stage => _stage;
  set stage(LargeContentStage<T>? value) {
    if (identical(value, _stage)) return;
    _end();
    _stage = value;
  }

  PointerDownInput? _down;
  double? _due;
  LargeContentTouch? _touch;
  T? _from;
  T? _at;
  bool _taken = false;
  ({int pointer, double after})? _menu;
  bool _left = false;

  bool get _isActive => _stage?.isActive ?? false;

  @override
  bool get contendsWithControls => _around && _isActive;

  @override
  bool accepts(PointerDownInput down) =>
      _down == null && _isActive && super.accepts(down);

  /// Takes that a menu opens once [pointer] has held its source for [after]
  /// seconds: the content goes before it does, unless the finger has slid onto
  /// another item.
  void holdsMenu(int pointer, {required double after}) =>
      _menu = (pointer: pointer, after: after);

  /// Takes that the hold opens no menu any more.
  void dropsMenu() {
    _menu = null;
    _left = false;
  }

  double? get _leaveDue => switch ((_down, _menu)) {
    (final down?, (:final pointer, :final after))
        when !_left && down.pointer == pointer =>
      down.contactTime + after - LargeContentTuning.menuLead,
    _ => null,
  };

  @override
  double? get nextDue => _due ?? _leaveDue;

  @override
  InteractionUpdate handle(InteractionInput input) {
    final down = _down;
    switch (input) {
      case PointerDownInput() when accepts(input):
        _down = input;
        _taken = false;
        _left = false;
        _touch = LargeContentTouch(
          position: input.position,
          globalPosition: input.globalPosition,
          isInside: true,
        );
        _from = _stage!.itemAt(_touch!);
        if (_from == null) return _fail();
        _due = input.contactTime + LargeContentTuning.delay;
        return advance(input.time);
      case PointerMoveInput(:final position, :final globalPosition)
          when down != null && input.pointer == down.pointer:
        _touch = LargeContentTouch(
          position: position,
          globalPosition: globalPosition,
          isInside: down.reach.contains(input.regionBox, position),
        );
        if (_due == null) return _follow();
        return (position - down.position).distance > LargeContentTuning.travel
            ? _fail()
            : InteractionUpdate.none;
      case PointerUpInput() when input.pointer == down?.pointer:
        if (!_taken) return _fail();
        final (stage, at) = (_stage!, _at);
        _end();
        if (at == null || !stage.isEnabled(at)) {
          return const InteractionUpdate(fails: true);
        }
        stage.lift!(at);
        return InteractionUpdate.activated(input);
      case PointerCancelInput() when input.pointer == down?.pointer:
        return _fail();
      default:
        return InteractionUpdate.none;
    }
  }

  @override
  InteractionUpdate advance(double time) {
    var update = InteractionUpdate.none;
    if (_due case final due? when time >= due) {
      _due = null;
      update = _follow();
    }
    if (_leaveDue case final due? when _due == null && time >= due) {
      _left = true;
      return update.then(_follow());
    }
    return update;
  }

  // A finger off every item is still on the one it went down on for as long as
  // that item's control would answer its lift.
  InteractionUpdate _follow() {
    final (stage, touch) = (_stage!, _touch!);
    final at = _at = stage.itemAt(touch) ?? (_holdsFrom ? _from : null);
    stage.show(_left && !_taken && at == _from ? null : at);
    if (_taken || at == null || at == _from || stage.lift == null) {
      return InteractionUpdate.none;
    }
    _taken = true;
    return const InteractionUpdate(verdict: .recognized);
  }

  bool get _holdsFrom =>
      _touch!.isInside && !_taken && _stage!.isEnabled(_from!);

  InteractionUpdate _fail() {
    _end();
    return const InteractionUpdate(fails: true);
  }

  void _end() {
    if (_down == null) return;
    _down = null;
    _due = null;
    _touch = null;
    _from = null;
    _at = null;
    _menu = null;
    _stage?.show(null);
  }
}

/// Shows the content of the item a [LargeContentPress] finds in the middle of
/// the window, over all of it, at the accessibility text sizes.
@internal
final class LargeContentStage<T extends Object>(
  /// The state of the widget that builds [over].
  final State _owner, {

  /// The item under a finger, or null for none.
  required final T? Function(LargeContentTouch touch) itemAt,

  /// Builds the content of an item, or null for one that is gone.
  required final Widget? Function(BuildContext context, T item) contentOf,

  /// Answers a finger that lifts off an item it slid onto, or null where the
  /// control follows the finger itself.
  final ValueChanged<T>? lift,

  /// Whether the control of an item answers a lift, or null where every item's
  /// does.
  final bool Function(T item)? _isEnabled,
}) {
  /// A stage in the build of a widget's state.
  this;

  final _portal = OverlayPortalController();
  final _item = ValueNotifier<T?>(null);
  MotionValue<double>? _opacity;
  MotionValue<double> get _shown => _opacity ??= MotionValue(
    0,
    converter: MotionConverter.opacity,
    clock: MotionClockScope.of(_owner.context),
  )..addListener(_fadeChanged);
  bool _isUp = false;
  bool _isActive = false;
  Widget? _last;

  /// Whether the control of [item] answers a lift.
  bool isEnabled(T item) => _isEnabled?.call(item) ?? true;

  /// Whether content shows at the text size, as of the last [follow].
  bool get isActive => _isActive;

  /// Takes the text size at [context], in the build of the widget; with
  /// [enabled] false, content shows at none.
  void follow(BuildContext context, {bool enabled = true}) =>
      _isActive = enabled && GlassTextScale.of(context).isAccessibilitySize;

  /// Shows the content of [item], or none.
  void show(T? item) {
    if (!_owner.mounted) return;
    final shows = item != null;
    if (shows) {
      if (_owner.context.findRootAncestorStateOfType<OverlayState>() == null) {
        return;
      }
      _item.value = item;
    }
    if (shows == _isUp) return;
    _isUp = shows;
    if (shows && !_portal.isShowing) _portal.show();
    _shown.animate(
      _shown.clock.now,
      shows ? 1 : 0,
      animation: LargeContentTuning.fade,
    );
  }

  void _fadeChanged() {
    if (_isUp || _shown.value > 0 || !_portal.isShowing) return;
    _portal.hide();
    _last = null;
  }

  /// [child] with the content over the window.
  ///
  /// It lies inside the region of the press: an `OverlayPortal` takes no hits
  /// past its box, where a small control's region does.
  Widget over(Widget? child) => OverlayPortal(
    controller: _portal,
    overlayLocation: OverlayChildLocation.rootOverlay,
    overlayChildBuilder: _overlay,
    child: child,
  );

  Widget _overlay(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: ExcludeFocus(
        child: MotionTransition(
          opacity: _shown,
          child: CustomSingleChildLayout(
            delegate: _LargeContentPlace(MediaQuery.viewInsetsOf(context)),
            child: ListenableBuilder(
              listenable: _item,
              builder: (context, _) {
                final item = _item.value;
                final content = item == null ? null : contentOf(context, item);
                return _last = content ?? _last ?? const SizedBox.shrink();
              },
            ),
          ),
        ),
      ),
    ),
  );

  /// Lets go of the content.
  void dispose() {
    _opacity
      ?..removeListener(_fadeChanged)
      ..snap(_shown.clock.now, 0);
    _item.dispose();
  }
}

// The middle of the window, whatever of it the keyboard covers, as on iOS.
// There the content lies over the keyboard, where an app cannot draw, so here
// it goes as far up as keeps it whole.
class const _LargeContentPlace(final EdgeInsets covered)
    extends SingleChildLayoutDelegate {
  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.deflate(covered).loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final spare = size - childSize as Offset;
    return Offset(
      math.max(covered.left, math.min(spare.dx / 2, spare.dx - covered.right)),
      math.max(covered.top, math.min(spare.dy / 2, spare.dy - covered.bottom)),
    );
  }

  @override
  bool shouldRelayout(_LargeContentPlace oldDelegate) =>
      covered != oldDelegate.covered;
}

/// Says to the menus below whether the content of their controls shows before
/// a hold opens them.
@internal
final class const LargeContentScope({
  /// What shows it.
  required final LargeContentPress press,

  /// Whether it does.
  required final bool shows,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Marks the controls of [child].
  this;

  static LargeContentScope? _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LargeContentScope>();

  /// The hold that opens a menu at [context], in seconds, for one that takes
  /// [duration] where no content shows.
  static double holdOf(BuildContext context, double duration) =>
      _of(context)?.shows ?? false
      ? math.max(duration, LargeContentTuning.menuHold)
      : duration;

  /// The press that shows the content at [context] before a hold opens a menu
  /// there, or null where none shows.
  static LargeContentPress? pressOf(BuildContext context) =>
      switch (_of(context)) {
        LargeContentScope(shows: true, :final press) => press,
        _ => null,
      };

  @override
  bool updateShouldNotify(LargeContentScope oldWidget) =>
      shows != oldWidget.shows || !identical(press, oldWidget.press);
}
