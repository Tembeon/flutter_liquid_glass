import 'package:apple_liquid_glass/raw.dart';
import 'package:flutter/widgets.dart';

Widget slider(RawGlassSlider child) {
  return SizedBox(height: RawGlassSlider.height, child: child);
}

Size switchSize(RawGlassSwitch control) => RawGlassSwitch.size;

Size stepperSize(RawGlassStepper control) => RawGlassStepper.iosSize;
