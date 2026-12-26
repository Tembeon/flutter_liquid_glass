import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/edit_menu.dart';
import 'package:apple_liquid_glass/src/foundation/platform.dart';

/// The reader where `dart:ffi` is missing: the web.
GlassPlatformReader createGlassPlatformReader() => GlassPlatformReader.none;

/// Whether `flutter test` runs the app, which only the VM can say.
bool get runsInFlutterTest => false;

/// The haptics where `dart:ffi` is missing: Flutter's `HapticFeedback`.
MotionHapticPlayer createGlassHapticPlayer() => const FlutterHapticPlayer();

/// The edit menu where `dart:ffi` is missing: the web's own.
SystemEditMenu createSystemEditMenu() => SystemEditMenu.none;
