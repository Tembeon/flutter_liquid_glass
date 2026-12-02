import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/src/motions/sheet_tuning.dart';

/// A full-screen presentation's slide: [progress] runs from 0, the page
/// below the screen, to 1, the page covering it.
///
/// UIKit's `coverVertical` presentation and dismissal, frame by frame on
/// the iOS 27.2 simulator (presentation passport): a critically damped
/// spring of response 0.344, the sheet's, which UIKit cuts at 0.5 s a point
/// short of its end; this one runs on to rest within a tenth of a point.
final class FullScreenMotion extends PresentedProgress {
  /// Creates the motion of a page [height] points tall that is not shown
  /// yet, on [clock].
  FullScreenMotion({required double height, super.clock})
    : super(
        openSpring: SheetTuning.spring,
        restDistance: MotionRest.scale(height),
      );

  @override
  bool get needsFullFrameRate => true;
}
