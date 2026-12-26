import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const SnoozePage({super.key}) extends StatefulWidget {
  @override
  State<SnoozePage> createState() => _SnoozePageState();
}

class _SnoozePageState() extends State<SnoozePage> {
  final _letters = {
    'Ada Holm': 'The greenhouse roof leaks again',
    'Bo Lind': 'Seeds for March',
    'Cleo Marsh': 'Two photos of the fig',
    'Dag Berg': 'Lunch on Friday?',
  };

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: const GlassNavigationBar(largeTitle: Text('Inbox')),
    child: ListView(
      children: [
        GlassListSection(
          ids: [..._letters.keys],
          children: [
            for (final MapEntry(key: from, value: subject) in _letters.entries)
              SnoozeRow(
                from,
                subject,
                key: ValueKey(from),
                onSnoozed: (until) => withSpring(
                  Spring.smooth,
                  () => setState(() => _letters.remove(from)),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

// #docregion look
/// A letter whose swipe action asks for a time in a menu out of its button.
class const SnoozeRow(
  final String from,
  final String subject, {
  required final ValueChanged<String> onSnoozed,
  super.key,
}) extends StatefulWidget {
  @override
  State<SnoozeRow> createState() => _SnoozeRowState();
}

class _SnoozeRowState() extends State<SnoozeRow> {
  static const _times = ['This evening', 'Tomorrow', 'Next week'];

  final _row = GlassSwipeActionsController();
  final _menu = GlassMenuController();
  Completer<bool>? _asked;
  String? _until;

  /// Holds the row where it is until a time is picked, or none.
  Future<bool> _ask() async {
    _until = null;
    // A screen reader asks a closed row, which has no button for a menu.
    if (_row.openSide == null) {
      _until = await showGlassActionSheet<String>(
        context: context,
        anchor: GlassAnchor.context(context),
        title: const Text('Snooze until'),
        actions: [
          for (final time in _times)
            GlassAlertAction(value: time, child: Text(time)),
          const GlassAlertCancel(child: Text('Cancel')),
        ],
      );
      return _until != null;
    }
    _menu.open();
    return (_asked = Completer()).future;
  }

  void _closed() {
    _asked?.complete(_until != null);
    _asked = null;
  }

  late final _style = GlassSwipeActionsStyle(
    builder: (context, details) => GlassMenuAnchor(
      controller: _menu,
      menuChildren: [
        for (final time in _times)
          GlassMenuItem(title: time, onPressed: () => _until = time),
      ],
      onClose: _closed,
      child: GlassSwipeActionButton(details: details),
    ),
  );

  @override
  void dispose() {
    _row.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GlassSwipeActions(
    controller: _row,
    style: _style,
    trailing: [
      GlassSwipeAction(
        title: 'Snooze',
        icon: const Icon(CupertinoIcons.clock_fill),
        backgroundColor: GlassColors.systemIndigo,
        destructive: true,
        confirm: _ask,
        onPressed: () => widget.onSnoozed(_until!),
      ),
    ],
    child: GlassListRow(
      title: Text(widget.from),
      subtitle: Text(widget.subject),
    ),
  );
}
// #enddocregion look
// #enddocregion

const demo = Demo(child: SnoozePage(), frame: DemoFrame.phone, height: 560);
