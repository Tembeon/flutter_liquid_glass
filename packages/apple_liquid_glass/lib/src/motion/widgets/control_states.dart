import 'package:apple_liquid_glass/src/motion/widgets/input_target.dart';
import 'package:apple_liquid_glass/src/motion/widgets/wasted_frames.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The states a control shows: what it says of itself ([declared]), disabled
/// when it is not [enabled], and while it is, the [inputStates] its input
/// keeps.
///
/// A disabled control shows none of them but focus under directional
/// navigation (a TV remote), whose focus can rest on it.
@internal
Set<WidgetState> shownStates({
  required Set<WidgetState> declared,
  required bool enabled,
  required Set<WidgetState> inputStates,
  bool? isFocused,
  NavigationMode? navigation,
}) {
  assert(
    declared.every(
      (s) => s != WidgetState.disabled && !InputTarget.inputOwned.contains(s),
    ),
    'A control declares neither disabled (controlled by enabled) nor an '
    'input-owned state: $declared',
  );
  final focused = isFocused ?? inputStates.contains(WidgetState.focused);
  return {
    ...declared,
    if (!enabled) WidgetState.disabled,
    if (enabled)
      for (final state in inputStates)
        if (state != WidgetState.focused) state,
    if (focused && (enabled || navigation == NavigationMode.directional))
      WidgetState.focused,
  };
}

/// [current] with the states a control's region writes replaced by [shown].
///
/// The region owns disabled, the input states and what it showed [before],
/// such as a state its control no longer declares; a state another writer
/// put there, such as an app's selected or error, stays.
@internal
Set<WidgetState> replaceShown(
  Set<WidgetState> current, {
  required Set<WidgetState> before,
  required Set<WidgetState> shown,
}) => {
  for (final state in current)
    if (state != WidgetState.disabled &&
        !InputTarget.inputOwned.contains(state) &&
        !before.contains(state))
      state,
  ...shown,
};

// What each control on a controller shows there now, and what the last to go
// left there.
final _holds = Expando<Map<Object, Set<WidgetState> Function()>>();
final _left = Expando<Set<WidgetState>>();

/// Says that [holder] writes what it [shown] on [controller], until
/// [letGoOfStates]: a control that leaves the tree takes off only what no
/// other shows there ([ControlStates.release]), as the one that takes its
/// place under a new key does with the focus of the same node, and one that
/// comes knows the states that are not the app's ([statesOfControls]).
@internal
void holdStates(
  WidgetStatesController controller,
  Object holder,
  Set<WidgetState> Function() shown,
) {
  (_holds[controller] ??= Map.identity())[holder] = shown;
  if (_left[controller] == null) return;
  // After the frame: all that come in it have to know what was left. The next
  // to come finds it taken off, and what stands there then is the app's.
  SchedulerBinding.instance.addPostFrameCallback(
    (_) => _left[controller] = null,
  );
}

/// Ends the [holdStates] of [holder].
@internal
void letGoOfStates(WidgetStatesController controller, Object holder) {
  final shown = _holds[controller]?.remove(holder);
  if (shown != null) _left[controller] = shown();
}

/// What the controls on [controller] show there, those that left included: a
/// control that comes says all of it anew, or it would keep what another said
/// of itself, such as selected, for a state of the app's.
@internal
Set<WidgetState> statesOfControls(WidgetStatesController controller) => {
  ...?_left[controller],
  for (final shown in [...?_holds[controller]?.values]) ...shown(),
};

/// Holds a control's [WidgetState] set in one [WidgetStatesController] of the
/// state's own ([widgetStates]), in step with the one the control's widget
/// gives ([statesController]), if any.
///
/// The control's `InputRegion` writes the control's states there: the control
/// says its facts to the region (`enabled`, `states`, `isFocused`) and builds
/// its look as the region's child through [withStates], which reads them. A
/// state an app keeps on a controller it gives (selected, error) stays.
///
/// What the control says of itself changes as it builds. Its look shows it in
/// that build; the app's controller has it once the frame is over, as what
/// listens there may be a widget that cannot build again in it.
///
/// See also:
///
///  * `InputRegion`, which writes the states.
///  * `InputZonesController`, which holds the states of zones.
///  * `ControlledValue`, for a control whose parent owns the value.
mixin ControlStates<T extends StatefulWidget> on State<T> {
  WidgetStatesController? _own;

  // The app's controller, and what the two last held alike: written before
  // either is, so each write is no news to the other.
  WidgetStatesController? _given;
  Set<WidgetState> _same = const {};
  bool _waits = false;

  /// The controller supplied by the widget, or null to allocate an internal
  /// one.
  WidgetStatesController? get statesController;

  /// The resolved [WidgetStatesController] for this control.
  WidgetStatesController get widgetStates => _own ??= _join();

  WidgetStatesController _join() {
    final given = _given = statesController;
    if (given == null) {
      _same = const {};
      return WidgetStatesController()..addListener(_changed);
    }
    given.addListener(_heard);
    _same = {...given.value};
    final own = WidgetStatesController(
      _same.difference(statesOfControls(given)),
    )..addListener(_changed);
    holdStates(given, this, () => statesOfControls(own));
    if (own.value.length != _same.length) _changed();
    return own;
  }

  // The region finds a new controller, as it would the app's: what it wrote on
  // the last stays there, and the new one starts with what the app has on it.
  void _part() {
    if (_given case final given?) {
      given.removeListener(_heard);
      letGoOfStates(given, this);
    }
    _own?.dispose();
    _own = null;
  }

  // [states] with what the control changed since the two were the same.
  Set<WidgetState> _changedIn(Set<WidgetState> states) {
    final own = _own!.value;
    return {
      ...states.difference(_same.difference(own)),
      ...own.difference(_same),
    };
  }

  void _changed() {
    if (_given == null) return;
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      _tell();
    } else if (!_waits) {
      _waits = true;
      // After the frame: what listens on the app's controller may be a widget
      // that cannot build in it. The control's own look has the change already.
      scheduler.addPostFrameCallback((_) {
        _waits = false;
        if (mounted && _own != null) _tell();
      });
    }
  }

  void _tell() {
    final given = _given;
    if (given == null || _isDisposed(given)) return;
    final states = _changedIn(given.value);
    _same = {..._own!.value};
    if (!setEquals(states, given.value)) given.value = states;
  }

  // The app wrote on its controller.
  void _heard() {
    final given = _given!.value;
    final states = _changedIn(given);
    _same = {...given};
    if (!setEquals(states, _own!.value)) _own!.value = states;
  }

  /// Takes off [controller] what a control that leaves the tree has [shown]
  /// there of its input: pressed, dragged, hovered and focused. Nothing of it
  /// is there to end them later. What another control in the tree shows on
  /// [controller] stays, such as the focus of the one that took its place.
  ///
  /// An `InputRegion` does it for its own controller. A control whose parts
  /// are zones calls it as it goes, for a controller the app gave a part.
  ///
  /// It writes after the frame, so what outlives the control may rebuild on
  /// it, and leaves alone a controller that was disposed with the control.
  static void release(
    WidgetStatesController controller, {
    required Set<WidgetState> shown,
  }) {
    final input = shown.intersection(InputTarget.inputOwned);
    if (input.isEmpty) return;
    // After the frame: the tree is locked while it drops the control.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (_isDisposed(controller)) return;
      final kept = {
        for (final shown in (_holds[controller] ?? const {}).values) ...shown(),
      };
      final states = controller.value.difference(input.difference(kept));
      if (!setEquals(states, controller.value)) controller.value = states;
    });
  }

  // Known in debug builds alone: a write to a disposed controller is an
  // error there and unheard in a release build.
  static bool _isDisposed(WidgetStatesController controller) {
    try {
      return !ChangeNotifier.debugAssertNotDisposed(controller);
    } on Object {
      return true;
    }
  }

  /// Builds the control's look with its states, as a child of the
  /// `InputRegion` that writes them: its first build and each change show
  /// what the region wrote, and a change rebuilds only the look.
  @protected
  Widget withStates(
    Widget Function(BuildContext context, Set<WidgetState> states) builder,
  ) => ValueListenableBuilder(
    valueListenable: widgetStates,
    builder: (context, states, _) => builder(context, {...states}),
  );

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_own != null && !identical(statesController, _given)) _part();
    assert(() {
      DebugRebuilds.built(this);
      return true;
    }(), 'counts what a change builds in debug only');
  }

  @override
  void dispose() {
    if (_given case final given?) {
      release(given, shown: {...?_own?.value});
    }
    _part();
    super.dispose();
  }
}
