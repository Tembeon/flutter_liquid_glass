import 'dart:async' show unawaited;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// Has a screen reader say [text] of what is at [context].
///
/// Where the system takes no announcement, as Android does not, a live region
/// in [overlay] says it, which the reader reads by itself and never goes to;
/// with no overlay nothing is said there.
@internal
void announce(
  BuildContext context,
  String text, {
  required MotionClock clock,
  required OverlayState? overlay,
}) {
  final view = View.of(context);
  if (view.platformDispatcher.accessibilityFeatures.supportsAnnounce) {
    final direction = context
        .getInheritedWidgetOfExactType<Directionality>()
        ?.textDirection;
    unawaited(
      SemanticsService.sendAnnouncement(
        view,
        text,
        direction ?? TextDirection.ltr,
      ),
    );
  } else if (overlay != null) {
    _said(text, clock, overlay);
  }
}

// What the live region of an overlay says, while there is one.
final Expando<ValueNotifier<String>> _saying = Expando();

void _said(String text, MotionClock clock, OverlayState overlay) {
  if (_saying[overlay] case final said?) {
    said.value = text;
    return;
  }
  final said = _saying[overlay] = ValueNotifier(text);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => Positioned(
      left: 0,
      top: 0,
      width: 1,
      height: 1,
      child: ValueListenableBuilder(
        valueListenable: said,
        builder: (context, text, _) => _LiveRegion(
          text: text,
          clock: clock,
          leave: () {
            _saying[overlay] = null;
            entry
              ..remove()
              ..dispose();
          },
        ),
      ),
    ),
  );
  overlay.insert(entry);
}

class const _LiveRegion({
  required final String text,
  required final MotionClock clock,

  // Takes the region away once its text has had its time.
  required final VoidCallback leave,
}) extends StatefulWidget {
  @override
  State<_LiveRegion> createState() => _LiveRegionState();
}

class _LiveRegionState() extends State<_LiveRegion> {
  // How long what was said stays to be read. Not measured.
  static const double _stays = 2;

  VoidCallback? _cancel;

  void _wait() {
    final clock = widget.clock;
    _cancel?.call();
    _cancel = clock.schedule(clock.now + _stays, (_) => widget.leave());
  }

  @override
  void initState() {
    super.initState();
    _wait();
  }

  @override
  void didUpdateWidget(_LiveRegion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) _wait();
  }

  // The wait goes with the tree.
  @override
  void dispose() {
    _cancel?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    accessibilityFocusBlockType: AccessibilityFocusBlockType.blockNode,
    label: widget.text,
    child: const SizedBox.expand(),
  );
}
