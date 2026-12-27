import 'dart:ui' show DisplayFeature;

import 'package:apple_liquid_glass/src/foundation/platform.dart';
import 'package:apple_liquid_glass/src/foundation/typography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Whether the window took another size in the frame that runs, a fold split it
/// or left it whole, or its text turned to read the other way or took another
/// size.
///
/// Such a step is no change of the app's: what it moves stands at its new place
/// in the frame of the step, with the page around it, where a `setState` that
/// moved it as far would have it slide there.
///
/// Measured on the iOS 27.2 simulator (iPad window passport, "Split view in a
/// window"): a window under a finger lays its page out anew at every step and
/// animates nothing, the columns a split view shows and hides on the way
/// included. So does a split view that moves to the crease as the iPhone Duo
/// comes to stand half open (fold passport, "Hinge"). NEAR: a window that
/// turns, which takes its new size in one step too as Flutter reports it; and
/// text that turns or grows, as with another language or a setting of the
/// system: Flutter lays the whole page out for it in one frame.
@internal
final class WindowStep() {
  (Size, Rect?, EdgeInsets)? _room;
  (TextDirection?, double)? _text;
  List<DisplayFeature> _features = const [];

  /// Whether the window has another size than in the last frame or other parts,
  /// other text, or other insets where [read] was given them.
  bool get taken => _taken;
  bool _taken = false;

  /// Reads the window at [context], which builds again as it changes: call it
  /// in a build or in `didChangeDependencies`.
  ///
  /// With [insets], those of what stands in the window, their change is a step
  /// too: a keyboard that rises takes a part of the window.
  void read(BuildContext context, {EdgeInsets insets = EdgeInsets.zero}) {
    // A column or a sheet tells its content its own size and no fold that lies
    // beside it.
    MediaQuery.maybeSizeOf(context);
    final fold = GlassPlatformReport.maybeOf(context)?.fold;
    final view = View.maybeOf(context);
    if (view == null) return;
    final (before, parts, was) = (_room, _features, _text);
    final room = (view.physicalSize / view.devicePixelRatio, fold, insets);
    _room = room;
    _features = view.displayFeatures;
    final text = (Directionality.maybeOf(context), glassBodySizeAt(context));
    _text = text;
    if (before == null) return;
    if (before == room && was == text && listEquals(parts, _features)) return;
    _taken = true;
    // After the frame: the step lasts for it alone, and nothing shows by this.
    SchedulerBinding.instance.addPostFrameCallback((_) => _taken = false);
  }
}
