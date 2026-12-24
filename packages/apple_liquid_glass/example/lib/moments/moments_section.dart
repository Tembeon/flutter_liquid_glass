import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/moments/add_row_page.dart';
import 'package:apple_liquid_glass_example/moments/island_page.dart';
import 'package:apple_liquid_glass_example/moments/player_page.dart';
import 'package:apple_liquid_glass_example/moments/reactions_page.dart';
import 'package:apple_liquid_glass_example/widgets.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

/// Whole moments of an app, each in one file to copy, built on the public
/// libraries alone.
class const MomentsSection({super.key}) extends StatelessWidget {
  static const pages = <(IconData, Color, String, String, Widget Function())>[
    (
      CupertinoIcons.music_note_2,
      Color(0xFFFF375F),
      'Player',
      'Pull it out of its capsule and flick it away',
      PlayerPage.new,
    ),
    (
      CupertinoIcons.capsule_fill,
      Color(0xFF1C1C1E),
      'Status island',
      'Start a timer and a call, throw the photo at it',
      IslandPage.new,
    ),
    (
      CupertinoIcons.heart_fill,
      GlassColors.systemOrange,
      'Reactions',
      'Hold a message and slide onto an emoji',
      ReactionsPage.new,
    ),
    (
      CupertinoIcons.add,
      GlassColors.systemBlue,
      'Add a row',
      'Drag the button to where the row should be',
      AddRowPage.new,
    ),
  ];

  @override
  Widget build(BuildContext context) => GlassListSection(
    header: const Text('Moments'),
    children: [
      for (final (icon, color, title, subtitle, page) in pages)
        GlassListRow(
          leading: SettingsIcon(icon: icon, color: color),
          title: Text(title),
          subtitle: Text(subtitle),
          accessories: const [GlassListAccessory.disclosureIndicator()],
          onPressed: () => Navigator.of(
            context,
          ).push(GlassPageRoute<void>(builder: (context) => page())),
        ),
    ],
  );
}
