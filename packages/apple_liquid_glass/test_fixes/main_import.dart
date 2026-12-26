import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

// raw.dart: a core by its constructor, and a typedef.
Widget bareSwitch(GlassSwitchBuilder builder) =>
    RawGlassSwitch(value: true, onChanged: null, builder: builder);

// surfaces.dart: a class in a signature.
Widget childOf(GlassSurfaceDetails details) => details.child;

// liquid.dart: a variable.
void printFrames() {
  debugPrintLiquidGlassFrameReports = true;
}

// foundation.dart: an enum, a function and a constant.
bool isRising(GlassKeyboardPhase phase) => phase == GlassKeyboardPhase.showing;

double labelTop(LiquidShape shape, Size size) =>
    glassCornerRadii(shape, size).top + glassMinimumTargetExtent;

// motion.dart: a mixin class.
abstract base class Finger extends PointerFollower {}

// motion_laws.dart: a law.
bool shows(ScrollIndicatorMotion indicator) => indicator.opacity > 0;

// What the main import still brings.
Widget button() => GlassButton(onPressed: () {}, child: const Text('Ok'));
