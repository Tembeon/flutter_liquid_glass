import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
typedef Shot = ({ImageProvider image, String name});

class const PhotoGrid({required final List<Shot> shots, super.key})
    extends StatefulWidget {
  @override
  State<PhotoGrid> createState() => _PhotoGridState();
}

class _PhotoGridState() extends State<PhotoGrid> {
  // #docregion source
  final _shown = MotionSource(debugLabel: 'the photo shown');
  final _others = <int, MotionSource>{};
  final _current = ValueNotifier(0);

  /// The photo on show is the one the viewer grows out of and returns into, so
  /// it moves along as the viewer turns its pages.
  MotionSource _sourceOf(int i, int current) =>
      i == current ? _shown : _others[i] ??= MotionSource();

  Future<void> _open(int i) async {
    _current.value = i;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    var zoomed = false;
    await showGlassFullScreen<void>(
      context: context,
      source: _shown,
      semanticLabel: 'Photos',
      zoomDismissShouldBegin: () => !zoomed,
      builder: (context) => PhotoViewer(
        shots: widget.shots,
        first: i,
        onTurned: (page) => _current.value = page,
        onZoomed: (value) => zoomed = value,
      ),
    );
  }
  // #enddocregion source

  @override
  void dispose() {
    _current.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _current,
    builder: (context, current, _) => GridView.count(
      crossAxisCount: 3,
      mainAxisSpacing: 3,
      crossAxisSpacing: 3,
      children: [
        for (final (i, shot) in widget.shots.indexed)
          InputRegion(
            interactions: [
              PressInteraction(
                role: InteractionRole.content,
                onTap: (_) => unawaited(_open(i)),
              ),
            ],
            semantics: SemanticsProperties(label: shot.name, button: true),
            child: GlassZoomSource(
              source: _sourceOf(i, current),
              child: Image(
                image: shot.image,
                excludeFromSemantics: true,
                fit: BoxFit.cover,
              ),
            ),
          ),
      ],
    ),
  );
}

class const PhotoViewer({
  required final List<Shot> shots,
  required final int first,
  required final ValueChanged<int> onTurned,
  required final ValueChanged<bool> onZoomed,
  super.key,
}) extends StatefulWidget {
  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState() extends State<PhotoViewer> {
  late final _pages = PageController(initialPage: widget.first);
  late var _page = widget.first;
  var _zoomed = false;
  var _bare = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _setZoomed(bool zoomed) {
    if (zoomed == _zoomed) return;
    setState(() => _zoomed = _bare = zoomed);
    widget.onZoomed(zoomed);
  }

  /// Turns to the page on the [side] an arrow key points at.
  void _turn(TextDirection side) => unawaited(
    _pages.animateToPage(
      (_page + (side == Directionality.of(context) ? 1 : -1)).clamp(
        0,
        widget.shots.length - 1,
      ),
      duration: GlassPageScrollPhysics.turnFromCodeDuration,
      curve: GlassPageScrollPhysics.turnFromCodeCurve,
    ),
  );

  // #docregion viewer
  @override
  Widget build(BuildContext context) => GlassTraitsOverride(
    data: const GlassTraitsOverrideData(brightness: Brightness.dark),
    child: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _turn(TextDirection.ltr),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _turn(TextDirection.rtl),
      },
      child: Focus(
        autofocus: true,
        child: ColoredBox(
          color: const Color(0xFF000000),
          child: Stack(
            fit: StackFit.expand,
            children: [
              PageView.builder(
                controller: _pages,
                physics: _zoomed
                    ? const NeverScrollableScrollPhysics()
                    : const GlassPageScrollPhysics(),
                itemCount: widget.shots.length,
                onPageChanged: (page) {
                  setState(() => _page = page);
                  widget.onTurned(page);
                },
                itemBuilder: (context, i) => ZoomablePhoto(
                  widget.shots[i],
                  onTap: () => setState(() => _bare = !_bare),
                  onZoomed: _setZoomed,
                ),
              ),
              MotionVisibility(
                visible: AlwaysStoppedAnimation(!_bare),
                child: SafeArea(
                  minimum: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GlassButton(
                        semanticLabel: 'Close',
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Icon(CupertinoIcons.xmark),
                      ),
                      const Spacer(),
                      GlassSurface(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 11,
                          ),
                          child: MotionNumericText(
                            '${_page + 1} of ${widget.shots.length}',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  // #enddocregion viewer
}

// #docregion zoom
/// A photo two fingers zoom and one finger moves while it is larger than the
/// screen. A double tap zooms to where it lands, and back.
class const ZoomablePhoto(
  final Shot shot, {
  required final VoidCallback onTap,
  required final ValueChanged<bool> onZoomed,
  super.key,
}) extends StatefulWidget {
  @override
  State<ZoomablePhoto> createState() => _ZoomablePhotoState();
}

class _ZoomablePhotoState() extends State<ZoomablePhoto> {
  static const _most = 4.0;

  final _scale = MotionValue<double>(1);
  final _offset = MotionValue(Offset.zero);
  final _photo = GlobalKey();

  var _fromScale = 1.0;
  var _fromOffset = Offset.zero;
  var _fromFocal = Offset.zero;
  var _doubleTap = Offset.zero;

  /// How far the photo may move at [scale] before its edge comes in.
  Offset _held(Offset offset, double scale) {
    double hold(double at, double photo, double view) {
      final room = math.max(0, photo * scale - view) / 2;
      return at.clamp(-room, room);
    }

    final photo = _photo.currentContext!.size!;
    final view = context.size!;
    return Offset(
      hold(offset.dx, photo.width, view.width),
      hold(offset.dy, photo.height, view.height),
    );
  }

  /// [position] from the middle of the photo, which it scales about.
  Offset _middle(Offset position) =>
      position - context.size!.center(Offset.zero);

  void _start(ScaleStartDetails details) {
    _fromScale = _scale.value;
    _fromOffset = _offset.value;
    _fromFocal = _middle(details.localFocalPoint);
  }

  void _update(ScaleUpdateDetails details) {
    final scale = const RubberBand(
      1,
      _most,
      dimension: 1.5,
    ).apply(_fromScale * details.scale);
    _scale.target = scale;
    _offset.target =
        _middle(details.localFocalPoint) -
        (_fromFocal - _fromOffset) * (scale / _fromScale);
  }

  void _end(ScaleEndDetails details) {
    final speed = details.velocity.pixelsPerSecond;
    final scale = _scale.value.clamp(1.0, _most);
    final lands = Offset(
      Projection.normal.landing(_offset.value.dx, speed.dx),
      Projection.normal.landing(_offset.value.dy, speed.dy),
    );
    _offset.velocity = speed;
    _settle(scale, _held(lands, scale));
  }

  void _zoomTo(Offset position) {
    if (_scale.target > 1) return _settle(1, Offset.zero);
    const scale = 2.5;
    _settle(scale, _held(_middle(position) * (1 - scale), scale));
  }

  void _settle(double scale, Offset offset) {
    withSpring(Spring.smooth, () {
      _scale.target = scale;
      _offset.target = offset;
    });
    widget.onZoomed(scale > 1);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: widget.onTap,
    onDoubleTapDown: (details) => _doubleTap = details.localPosition,
    onDoubleTap: () => _zoomTo(_doubleTap),
    onScaleStart: _start,
    onScaleUpdate: _update,
    onScaleEnd: _end,
    child: ClipRect(
      child: MotionTransition(
        offset: _offset,
        scale: _scale,
        child: Center(
          child: Image(
            key: _photo,
            image: widget.shot.image,
            semanticLabel: widget.shot.name,
          ),
        ),
      ),
    ),
  );
}
// #enddocregion zoom
// #enddocregion

class const _Album() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: const GlassNavigationBar(title: Text('Summer')),
    child: GlassContentScroll(
      child: PhotoGrid(
        shots: [
          for (var i = 0; i < 18; i++)
            (
              image: Photo.values[(i * 5 + i ~/ 6) % 6].image,
              name: Photo.values[(i * 5 + i ~/ 6) % 6].name,
            ),
        ],
      ),
    ),
  );
}

const demo = Demo(child: _Album(), frame: DemoFrame.phone);
