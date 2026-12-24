import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const CalendarScreen({super.key}) extends StatefulWidget {
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState() extends State<CalendarScreen> {
  DateTime day = DateTime(2026, 12, 24);
  final events = <String>['Lunch with Ida', 'Dentist'];

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: const Text('Calendar'),
      trailing: [
        GlassBarButton(
          icon: const Icon(CupertinoIcons.add),
          semanticLabel: 'New event',
          onPressed: () => showGlassSheet<void>(
            context: context,
            detents: const [.medium],
            builder: (context) => GlassListSection(
              children: [
                GlassListRow(
                  title: const Text('Starts'),
                  accessories: [
                    .custom(
                      GlassCompactDatePicker(
                        value: day,
                        mode: .dateAndTime,
                        onChanged: (v) => setState(() => day = v),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    ),
    child: ListView(
      children: [
        GlassDatePicker(
          value: day,
          onChanged: (v) => setState(() => day = v),
        ),
        GlassListSection(
          children: [
            for (final event in events)
              GlassSwipeActions(
                trailing: [
                  GlassSwipeAction(
                    title: 'Delete',
                    destructive: true,
                    onPressed: () => setState(() => events.remove(event)),
                  ),
                ],
                child: GlassListRow(
                  title: Text(event),
                  subtitle: const Text('12:00'),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}
