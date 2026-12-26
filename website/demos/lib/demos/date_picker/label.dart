import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const DepartureDay({super.key}) extends StatefulWidget {
  @override
  State<DepartureDay> createState() => _DepartureDayState();
}

class _DepartureDayState() extends State<DepartureDay> {
  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July', //
    'August', 'September', 'October', 'November', 'December',
  ];

  var _day = DateTime(2026, 11, 14);

  // #docregion look
  static Widget _label(
    BuildContext context,
    GlassDatePickerLabelDetails details,
  ) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      GlassDefaultTextStyle(
        role: GlassTextRole.largeTitle,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: details.isOpen ? GlassTheme.tintOf(context) : null,
        ),
        child: Text('${details.value.day}'),
      ),
      GlassDefaultTextStyle(
        role: GlassTextRole.subheadline,
        child: Text(_months[details.value.month - 1]),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => GlassCompactDatePicker(
    value: _day,
    semanticLabel: 'Departure',
    style: const GlassDatePickerStyle(labelBuilder: _label),
    onChanged: (day) => setState(() => _day = day),
  );
  // #enddocregion look
}
// #enddocregion

const demo = Demo(
  child: Align(alignment: Alignment.topLeft, child: DepartureDay()),
  height: 460,
);
