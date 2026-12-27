import 'package:apple_liquid_glass/src/motion/widgets/copy.dart';
import 'package:flutter/widgets.dart';

/// Holds a control's focus in one node ([focusNode]): the one its widget gives
/// ([givenFocusNode]), or one of the state's own.
///
/// A control in a [MotionCopy] keeps to its own while the control it is a copy
/// of has the given one. A node is in one place of the tree, and Flutter puts
/// it where it was attached last: the copy would take it along as it goes, and
/// the first control be out of reach of the keyboard from then on.
///
/// `InputRegion` and `InputZones` do this for a node they are given. A control
/// that builds a [Focus] itself, or listens to its node, has the mixin.
///
/// See also:
///
///  * `ControlStates`, which holds a control's states in the same way.
mixin ControlFocus<T extends StatefulWidget> on State<T> {
  FocusNode? _own;
  FocusNode? _held;

  /// The node the widget gives, or null.
  FocusNode? get givenFocusNode;

  /// The node the control has the focus with now.
  FocusNode get focusNode => _held ??= _choose(listen: false);

  /// Makes the control's own node, once it needs one. The state disposes it.
  @protected
  FocusNode createFocusNode() => FocusNode(debugLabel: '$T');

  /// Called in a build that has changed [focusNode], which was [last]: a node
  /// of the control's own is disposed after it.
  @protected
  void focusNodeChanged(FocusNode last) {}

  FocusNode _choose({required bool listen}) {
    if (givenFocusNode case final given?
        when !isBuiltAgain(context, listen: listen) ||
            identical(given, _held) ||
            given.parent == null) {
      return given;
    }
    return _own ??= createFocusNode();
  }

  void _follow() {
    final last = _held;
    if (last == null && givenFocusNode == null) return;
    final now = _held = _choose(listen: true);
    if (last == null || identical(now, last)) return;
    focusNodeChanged(last);
    if (!identical(last, _own)) return;
    last.dispose();
    _own = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    _follow();
  }

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }
}
