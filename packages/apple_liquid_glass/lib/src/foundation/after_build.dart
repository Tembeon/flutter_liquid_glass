import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:flutter/foundation.dart';

/// Runs [callback], a rebuild of the package's own, now, or after the frame
/// while the framework builds or finalizes the tree: in line with what the app
/// is told then ([tellApp]).
///
/// A callback that sets a state checks that it is still mounted.
void runAfterBuild(VoidCallback callback) => tellApp(callback);
