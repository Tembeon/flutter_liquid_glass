import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const TasksPage({super.key}) extends StatefulWidget {
  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState() extends State<TasksPage> {
  static const _tasks = [
    ('Bleed the radiators', true),
    ('Call the ferry office', false),
    ('Return the ladder to Jonas', true),
    ('Sharpen the bread knife', false),
    ('Descale the kettle', false),
    ('Book the vet', true),
    ('Find the other glove', false),
  ];

  var _dueOnly = false;

  @override
  Widget build(BuildContext context) {
    final tasks = [
      for (final (task, due) in _tasks)
        if (due || !_dueOnly) (task, due),
    ];
    return GlassPageScaffold(
      backgroundColor: GlassColors.systemBackground,
      navigationBar: GlassNavigationBar(
        largeTitle: const Text('Tasks'),
        trailing: [
          GlassBarItem(
            key: const ValueKey('filter'),
            icon: const Icon(CupertinoIcons.line_horizontal_3_decrease),
            semanticLabel: 'Due today',
            isSelected: _dueOnly,
            onPressed: () => withSpring(
              Spring.smooth,
              () => setState(() => _dueOnly = !_dueOnly),
            ),
          ),
          GlassBarItem(
            icon: const Icon(CupertinoIcons.ellipsis),
            semanticLabel: 'More',
            menuChildren: [
              GlassMenuItem(
                title: 'Sort by date',
                icon: const Icon(CupertinoIcons.calendar),
                onPressed: () {},
              ),
              GlassMenuItem(
                title: 'Share the list',
                icon: const Icon(CupertinoIcons.share),
                onPressed: () {},
              ),
              GlassMenuItem(
                title: 'Delete done',
                icon: const Icon(CupertinoIcons.trash),
                destructive: true,
                onPressed: () {},
              ),
            ],
          ),
          const GlassBarSpacer(),
          GlassBarItem.prominent(
            icon: const Icon(CupertinoIcons.plus),
            semanticLabel: 'New task',
            onPressed: () {},
          ),
        ],
      ),
      child: ListView(
        children: [
          Image(image: Photo.bloom.image, height: 170, fit: BoxFit.cover),
          GlassListSection(
            layout: GlassListLayout.plain,
            ids: [for (final (task, _) in tasks) task],
            children: [
              for (final (task, due) in tasks)
                GlassListRow(
                  title: Text(task),
                  detail: due ? const Text('Today') : null,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
// #enddocregion

const demo = Demo(child: TasksPage(), frame: DemoFrame.phone, height: 560);
