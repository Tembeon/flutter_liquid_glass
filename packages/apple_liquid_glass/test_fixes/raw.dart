import 'package:apple_liquid_glass/raw.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

Widget slider(RawGlassSlider child) {
  return SizedBox(height: RawGlassSlider.height, child: child);
}

Size switchSize(RawGlassSwitch control) => RawGlassSwitch.size;

Size stepperSize(RawGlassStepper control) => RawGlassStepper.iosSize;

Object? wheelStates(GlassWheelSelectionDetails details) => details.states;

GlassWheelSelectionDetails wheelDetails(
  ValueListenable<Set<WidgetState>> states,
) => GlassWheelSelectionDetails(states: states);

Widget popover(RawGlassPopover shown, Widget child) => RawGlassPopover(
  anchor: shown.anchor,
  motion: shown.motion,
  glass: (context, details) => const SizedBox.expand(),
  child: child,
);

GlassPopoverGlassBuilder popoverGlass(RawGlassPopover popover) => popover.glass;

Widget datePickerDay(BuildContext context, GlassDatePickerDay day) =>
    Text('${day.date.day}');

Widget datePickerWeekday(
  BuildContext context,
  GlassDatePickerWeekday weekday,
) => Text(weekday.label);

Widget datePickerTitle(BuildContext context, GlassDatePickerTitle title) =>
    Text(title.text);

Object? datePickerArrow(GlassDatePickerArrow arrow) => arrow.next;

Object? datePickerMonthYear(GlassDatePickerMonthYear details) => details.month;

Object wheelRows(GlassWheelRowBuilder rowBuilder) => rowBuilder;
