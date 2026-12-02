import 'package:apple_liquid_glass/kinesis/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/platform.dart';

/// The reader where `dart:ffi` is missing: the web.
GlassPlatformReader createGlassPlatformReader() =>
    const GlassSilentPlatformReader();

/// The haptics where `dart:ffi` is missing: Flutter's `HapticFeedback`.
MotionHapticPlayer createGlassHapticPlayer() => const FlutterHapticPlayer();
