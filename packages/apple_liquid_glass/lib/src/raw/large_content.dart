import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart' show GlassTextScale;
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// When large content shows over a held control and how it comes and goes.
///
/// NEAR, ours: none of it is measured. A still of the iOS 27.2 simulator has
/// it up 2.6 s into a hold.
@internal
abstract final class LargeContentTuning() {
  /// How long a finger rests before the content shows, in seconds from
  /// contact: a long press's.
  static const double delay = 0.5;

  /// How far the finger may travel before the content shows, in points: a long
  /// press's.
  static const double travel = 10;

  /// How long the hold that opens a control's own menu takes, in seconds,
  /// where the control's content shows first: long enough to read it and lift.
  static const double menuHold = 1.5;

  /// How the content fades in and out.
  static const TimingCurve fade = TimingCurve(duration: 0.2);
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
/// ([LargeContentStage.lift]).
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

  bool get _isActive => _stage?.isActive ?? false;

  @override
  bool get contendsWithControls => _around && _isActive;

  @override
  bool accepts(PointerDownInput down) =>
      _down == null && _isActive && super.accepts(down);

  @override
  double? get nextDue => _due;

  @override
  InteractionUpdate handle(InteractionInput input) {
    final down = _down;
    switch (input) {
      case PointerDownInput() when accepts(input):
        _down = input;
        _taken = false;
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
        if (at == null) return const InteractionUpdate(fails: true);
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
    final due = _due;
    if (due == null || time < due) return InteractionUpdate.none;
    _due = null;
    return _follow();
  }

  // A finger off every item is still on the one it went down on for as long as
  // that item's control would answer its lift.
  InteractionUpdate _follow() {
    final (stage, touch) = (_stage!, _touch!);
    final at = _at =
        stage.itemAt(touch) ?? (touch.isInside && !_taken ? _from : null);
    stage.show(at);
    if (_taken || at == null || at == _from || stage.lift == null) {
      return InteractionUpdate.none;
    }
    _taken = true;
    return const InteractionUpdate(verdict: .recognized);
  }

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
          child: Padding(
            padding: MediaQuery.viewInsetsOf(context),
            child: Center(
              child: ListenableBuilder(
                listenable: _item,
                builder: (context, _) {
                  final item = _item.value;
                  final content = item == null
                      ? null
                      : contentOf(context, item);
                  return _last = content ?? _last ?? const SizedBox.shrink();
                },
              ),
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

/// Says to the menus below whether the content of their controls shows before
/// a hold opens them.
@internal
final class const LargeContentScope({
  /// Whether it does.
  required final bool shows,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Marks the controls of [child].
  this;

  /// The hold that opens a menu at [context], in seconds, for one that takes
  /// [duration] where no content shows.
  static double holdOf(BuildContext context, double duration) =>
      context.dependOnInheritedWidgetOfExactType<LargeContentScope>()?.shows ??
          false
      ? math.max(duration, LargeContentTuning.menuHold)
      : duration;

  @override
  bool updateShouldNotify(LargeContentScope oldWidget) =>
      shows != oldWidget.shows;
}
