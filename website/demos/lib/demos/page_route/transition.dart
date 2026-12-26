import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const ChaptersPage({super.key}) extends StatelessWidget {
  static const _chapters = [
    ('The harbour', 'Nothing left the harbour that week but gulls.'),
    ('Low water', 'At low water you could walk to the lighthouse.'),
    ('The keeper', 'He kept the lamp, and the lamp kept him.'),
    ('North wind', 'It came at night and stayed until Friday.'),
  ];

  // #docregion look
  static const _rise = GlassPageStyle(
    motion: GlassPresentationMotionStyle(
      open: Spring.response(0.5, dampingRatio: 0.86),
      close: Spring.response(0.4),
      transition: ContentTransition.pose(
        insert: MotionPose(offsetFraction: Offset(0, 1)),
        remove: MotionPose(scale: 0.88, opacity: 0.4),
      ),
    ),
  );
  // #enddocregion look

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: const GlassNavigationBar(largeTitle: Text('Chapters')),
    child: ListView(
      children: [
        GlassListSection(
          children: [
            for (final (title, line) in _chapters)
              GlassListRow(
                title: Text(title),
                onPressed: () => unawaited(
                  Navigator.of(context).push(
                    GlassPageRoute<void>(
                      title: title,
                      style: _rise,
                      builder: (context) => ChapterPage(title, line),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class const ChapterPage(final String title, final String line, {super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(title: Text(title)),
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: GlassDefaultTextStyle(
          role: GlassTextRole.title2,
          textAlign: TextAlign.center,
          child: Text(line),
        ),
      ),
    ),
  );
}
// #enddocregion

const demo = Demo(child: ChaptersPage(), frame: DemoFrame.phone);
