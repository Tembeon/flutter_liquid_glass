import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const PullUpPlayer({super.key}) extends StatefulWidget {
  @override
  State<PullUpPlayer> createState() => _PullUpPlayerState();
}

class _PullUpPlayerState() extends State<PullUpPlayer> {
  // #docregion pull
  final _bar = MotionSource(debugLabel: 'mini player');

  GlassPageRoute<void> _open() => GlassPageRoute(
    source: _bar,
    title: 'Now playing',
    builder: (context) => const OpenPlayer(),
  );

  Widget _miniPlayer() => GlassZoomSource(
    source: _bar,
    borderRadius: BorderRadius.circular(28),
    pullToOpen: AxisDirection.up,
    openRoute: _open,
    child: const GlassSurface(child: MiniRow()),
  );
  // #enddocregion pull

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Image(image: Photo.dunes.image, fit: BoxFit.cover),
      Positioned(
        left: 16,
        right: 16,
        bottom: 40,
        child: SafeArea(top: false, bottom: false, child: _miniPlayer()),
      ),
    ],
  );
}

// #docregion cover
class const Cover({required final double radius, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Matched(
    id: 'cover',
    child: ClipRSuperellipse(
      borderRadius: BorderRadius.circular(radius),
      child: AspectRatio(
        aspectRatio: 1,
        child: Image(image: Photo.bloom.image, fit: BoxFit.cover),
      ),
    ),
  );
}
// #enddocregion cover

class const MiniRow({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 56,
    child: Row(
      children: [
        SizedBox(width: 10),
        SizedBox.square(dimension: 38, child: Cover(radius: 8)),
        SizedBox(width: 12),
        Expanded(child: Text('Ranunculus', maxLines: 1)),
        Icon(CupertinoIcons.pause_fill, size: 22),
        SizedBox(width: 20),
      ],
    ),
  );
}

class const OpenPlayer({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: Color(0xFF7A3410),
    child: Column(
      children: [
        SizedBox(height: 96),
        Flexible(
          flex: 5,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Cover(radius: 24),
          ),
        ),
        SizedBox(height: 24),
        Expanded(
          flex: 4,
          child: SafeArea(top: false, bottom: false, child: Lyrics()),
        ),
      ],
    ),
  );
}

// #docregion lyrics
/// The words of the song. The line that is sung is bright, and the others
/// slide past it.
class const Lyrics({super.key}) extends StatefulWidget {
  static const lines = [
    'Paper petals, layer on layer',
    'Open slowly in the sun',
    'Count them, and you start again',
    'Never at the final one',
    'Leave the window as it is',
  ];

  @override
  State<Lyrics> createState() => _LyricsState();
}

class _LyricsState() extends State<Lyrics> {
  final _sung = Stream.periodic(
    const Duration(seconds: 2),
    (i) => (i + 2) % Lyrics.lines.length,
  );

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _sung,
    initialData: 1,
    builder: (context, sung) => ClipRect(
      child: Stack(
        children: [
          for (final (i, words) in Lyrics.lines.indexed)
            Positioned.directional(
              textDirection: Directionality.of(context),
              top: 48,
              start: 24,
              end: 24,
              child: MotionPosed(
                alignment: AlignmentDirectional.centerStart,
                pose: MotionPose(
                  offset: Offset(0, 48.0 * (i - sung.data!)),
                  scale: i == sung.data ? 1 : 0.94,
                  opacity: i == sung.data ? 1 : 0.4,
                ),
                child: GlassDefaultTextStyle(
                  role: GlassTextRole.title2,
                  style: const TextStyle(color: Color(0xFFFFFFFF)),
                  maxLines: 1,
                  child: Text(words),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
// #enddocregion lyrics
// #enddocregion

const demo = Demo(child: PullUpPlayer(), frame: DemoFrame.phone);
