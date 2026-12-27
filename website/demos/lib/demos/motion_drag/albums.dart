import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Albums({super.key}) extends StatefulWidget {
  @override
  State<Albums> createState() => _AlbumsState();
}

class _AlbumsState() extends State<Albums> {
  final _albums = {
    'Trip': [Photo.coast, Photo.dunes, Photo.alpine, Photo.city],
    'Home': [Photo.bloom, Photo.aurora],
  };
  var _shown = 'Trip';

  void _put(MotionDrop<Photo> drop, String album) => setState(() {
    _albums.updateAll((_, photos) => drop.outOf(photos));
    _albums[album] = drop.into(_albums[album]!);
  });

  // #docregion look
  Widget _tab(String album) => MotionDropTarget<Photo>(
    semanticLabel: album,
    borderRadius: BorderRadius.circular(20),
    onSpringLoad: () => setState(() => _shown = album),
    onDrop: (drop) => _put(drop, album),
    child: GlassButton(
      onPressed: () => setState(() => _shown = album),
      child: Text('$album ${_albums[album]!.length}'),
    ),
  );

  Widget _grid() => MotionDragLayout<Photo>(
    key: ValueKey(_shown),
    items: _albums[_shown]!,
    borderRadius: BorderRadius.circular(18),
    itemBuilder: (context, photo) => PhotoTile(photo),
    layoutBuilder: (context, tiles) =>
        Wrap(spacing: 8, runSpacing: 8, children: tiles),
    onDrop: (drop) => _put(drop, _shown),
  );
  // #enddocregion look

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 316,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 12,
          children: [for (final album in _albums.keys) _tab(album)],
        ),
        Expanded(child: _grid()),
      ],
    ),
  );
}

class const PhotoTile(final Photo photo, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(18),
    child: Image(
      image: photo.image,
      width: 100,
      height: 100,
      fit: BoxFit.cover,
      semanticLabel: photo.name,
    ),
  );
}
// #enddocregion

const demo = Demo(child: Albums(), height: 400, zoom: 1.2);
