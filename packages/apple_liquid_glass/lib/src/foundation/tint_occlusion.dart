import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Keeps the tint of a window dimmed while an alert, an action sheet or a
/// popover is up over it, as iOS turns the tint of the window under one
/// grey.
///
/// The presentations register their progress with [occlude]; the tint dims
/// from the frame one is past half its way in until every one is back
/// under half, a switch each way, as iOS switches the colour of a label's
/// text. What the presentation draws itself stays undimmed under [clear].
@internal
class GlassTintOcclusion extends StatefulWidget {
  /// Dims the tint of [child] while a registered presentation is up.
  const GlassTintOcclusion({required this.child, super.key});

  /// The window.
  final Widget child;

  /// Whether the tint at [context] shows dimmed.
  static bool occludedOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Occluded>()?.occluded ??
      false;

  /// Registers the [progress], 0 to 1, of a presentation over the window of
  /// [context] that dims its tint, and returns the call that forgets it.
  static VoidCallback occlude(
    BuildContext context,
    ValueListenable<double> progress,
  ) =>
      context.findAncestorStateOfType<_GlassTintOcclusionState>()?._add(
        progress,
      ) ??
      () {};

  /// [child] with the tint undimmed: what a presentation that dims the
  /// window draws itself.
  static Widget clear({required Widget child}) =>
      _Occluded(occluded: false, child: child);

  @override
  State<GlassTintOcclusion> createState() => _GlassTintOcclusionState();
}

class _GlassTintOcclusionState extends State<GlassTintOcclusion> {
  final List<ValueListenable<double>> _occluders = [];
  bool _occluded = false;

  VoidCallback _add(ValueListenable<double> progress) {
    _occluders.add(progress);
    progress.addListener(_heard);
    _heard();
    return () {
      progress.removeListener(_heard);
      _occluders.remove(progress);
      _heard();
    };
  }

  // A presentation's progress moves in the frame's motion step, where the
  // window builds again in the same frame.
  void _heard() {
    final occluded = _occluders.any((progress) => progress.value > 0.5);
    if (occluded == _occluded || !mounted) return;
    _occluded = occluded;
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase == SchedulerPhase.idle ||
        binding.schedulerPhase == SchedulerPhase.transientCallbacks) {
      setState(() {});
      return;
    }
    // After the frame: only a presentation removed while still past half
    // its way, without leaving, changes the tint while the framework builds.
    binding.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
    binding.scheduleFrame();
  }

  @override
  void dispose() {
    for (final progress in _occluders) {
      progress.removeListener(_heard);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _Occluded(occluded: _occluded, child: widget.child);
}

class _Occluded extends InheritedWidget {
  const _Occluded({required this.occluded, required super.child});

  final bool occluded;

  @override
  bool updateShouldNotify(_Occluded oldWidget) =>
      occluded != oldWidget.occluded;
}
