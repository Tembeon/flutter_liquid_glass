import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const ReactedMessage({super.key}) extends StatefulWidget {
  @override
  State<ReactedMessage> createState() => _ReactedMessageState();
}

class _ReactedMessageState() extends State<ReactedMessage> {
  static const _reactions = [
    ('Love', CupertinoIcons.heart_fill, Color(0xFFFF375F)),
    ('Like', CupertinoIcons.hand_thumbsup_fill, Color(0xFF0A84FF)),
    ('Laugh', CupertinoIcons.smiley_fill, Color(0xFFE08A00)),
    ('Star', CupertinoIcons.star_fill, Color(0xFFFF9500)),
  ];

  final _menu = GlassMenuController();
  (IconData, Color)? _reaction;

  @override
  // #docregion look
  Widget build(BuildContext context) => GlassContextMenu(
    controller: _menu,
    accessoryBuilder: (context) => GlassSurface(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (name, icon, color) in _reactions)
            GlassButton.plain(
              semanticLabel: name,
              onPressed: () {
                setState(() => _reaction = (icon, color));
                _menu.close();
              },
              child: Icon(icon, color: color),
            ),
        ],
      ),
    ),
    menuChildren: [
      GlassMenuItem(
        title: 'Reply',
        icon: const Icon(CupertinoIcons.arrowshape_turn_up_left),
        onPressed: () {},
      ),
      GlassMenuItem(
        title: 'Copy',
        icon: const Icon(CupertinoIcons.doc_on_doc),
        onPressed: () {},
      ),
    ],
    child: MessageBubble('See you at the lake at six?', reaction: _reaction),
  );
  // #enddocregion look
}

class const MessageBubble(
  final String text, {
  required final (IconData, Color)? reaction,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      DecoratedBox(
        decoration: ShapeDecoration(
          color: GlassDynamicColor.resolve(
            GlassColors.secondarySystemBackground,
            context,
          ),
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Text(
            text,
            style: TextStyle(
              color: GlassDynamicColor.resolve(GlassColors.label, context),
              fontSize: 16,
            ),
          ),
        ),
      ),
      if (reaction case (final icon, final color)?)
        PositionedDirectional(
          end: -8,
          bottom: -8,
          child: Icon(icon, color: color, size: 22),
        ),
    ],
  );
}
// #enddocregion

const demo = Demo(
  child: ReactedMessage(),
  backdrop: Backdrop.alpine,
  height: 440,
  zoom: 1.5,
);
