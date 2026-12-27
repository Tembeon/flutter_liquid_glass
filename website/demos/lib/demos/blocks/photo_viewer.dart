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
  static const _across = 3;
  static const _gap = 3.0;

  final _scroll = ScrollController();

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
        onTurned: _turnedTo,
        onZoomed: (value) => zoomed = value,
      ),
    );
  }

  void _turnedTo(int i) {
    _current.value = i;
    _bringIn(i);
  }

  /// Scrolls the grid under the viewer no further than to where photo [i]
  /// stands clear of the bars: a lazy grid builds no card far off the screen,
  /// and the viewer has none to return into there.
  void _bringIn(int i) {
    final position = _scroll.position;
    final bars = MediaQuery.paddingOf(context);
    final side = (context.size!.width + _gap) / _across - _gap;
    final top = i ~/ _across * (side + _gap);
    final least = top + side + bars.vertical - position.viewportDimension;
    position.jumpTo(
      math
          .min(math.max(position.pixels, least), top)
          .clamp(position.minScrollExtent, position.maxScrollExtent),
    );
  }
  // #enddocregion source

  @override
  void dispose() {
    _scroll.dispose();
    _current.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GridView.builder(
    controller: _scroll,
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: _across,
      mainAxisSpacing: _gap,
      crossAxisSpacing: _gap,
    ),
    itemCount: widget.shots.length,
    itemBuilder: (context, i) => InputRegion(
      interactions: [
        PressInteraction(
          role: InteractionRole.content,
          onTap: (_) => unawaited(_open(i)),
        ),
      ],
      semantics: SemanticsProperties(
        label: widget.shots[i].name,
        button: true,
      ),
      child: ValueListenableBuilder(
        valueListenable: _current,
        builder: (context, current, photo) => GlassZoomSource(
          source: _sourceOf(i, current),
          backgroundColor: const Color(0xFF000000),
          child: photo!,
        ),
        child: Image(
          image: widget.shots[i].image,
          excludeFromSemantics: true,
          fit: BoxFit.cover,
        ),
      ),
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
                physics: const GlassPageScrollPhysics(),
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
              _Fading(
                shown: !_bare,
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

class const _Fading({required final bool shown, required final Widget child})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !shown,
    child: ExcludeFocus(
      excluding: !shown,
      child: AnimatedOpacity(
        opacity: shown ? 1 : 0,
        duration: const Duration(milliseconds: 200),
        child: child,
      ),
    ),
  );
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
  static const _band = RubberBand(1, _most, dimension: 1.5);

  final _scale = MotionValue<double>(1);
  final _offset = MotionValue(Offset.zero);
  final _photo = GlobalKey();

  var _from = 1.0;

  late final List<Interaction> _interactions = [
    PinchInteraction(
      movesWithOneFinger: () => _scale.target > 1,
      onStart: (_) => _from = _band.invert(_scale.value),
      onUpdate: _update,
      onEnd: (pinch) => _let(pinch.velocity),
      onCancel: (_) => _let(Offset.zero),
    ),
    TapInteraction(
      count: 2,
      onTap: (_, at) => _scale.target > 1 ? _zoom(1) : _zoom(2.5, at: at),
    ).exclusively(TapInteraction(onTap: (_, _) => widget.onTap())),
    CommandInteraction(
      onAdjust: (input) => _zoom(switch (input.command) {
        ValueCommand.increase => _scale.target * 1.5,
        ValueCommand.decrease => _scale.target / 1.5,
        ValueCommand.increaseLarge || ValueCommand.toMaximum => _most,
        ValueCommand.decreaseLarge || ValueCommand.toMinimum => 1,
      }),
    ),
  ];

  /// The middle of the screen, which the photo scales about.
  Offset get _middle => context.size!.center(Offset.zero);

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

  void _update(PinchInteractionDetails pinch) {
    final scale = _band.apply(_from * pinch.scale);
    final center = _middle + _offset.value;
    _offset.target =
        pinch.carry(center, scaledBy: scale / _scale.value) - _middle;
    _scale.target = scale;
  }

  void _let(Offset speed) {
    final Offset(:dx, :dy) = _offset.value;
    _offset.velocity = speed;
    _settle(
      _scale.value.clamp(1, _most),
      Offset(
        Projection.normal.landing(dx, speed.dx),
        Projection.normal.landing(dy, speed.dy),
      ),
    );
  }

  /// Zooms to [to], what lies [at] a place staying there.
  void _zoom(double to, {Offset? at}) {
    final scale = to.clamp(1.0, _most);
    final spot = (at ?? _middle) - _middle;
    _settle(scale, spot + (_offset.target - spot) * (scale / _scale.target));
  }

  void _settle(double scale, Offset offset) {
    withSpring(Spring.smooth, () {
      _scale.target = scale;
      _offset.target = _held(offset, scale);
    });
    widget.onZoomed(scale > 1);
  }

  @override
  Widget build(BuildContext context) => InputRegion(
    interactions: _interactions,
    child: ClipRect(
      child: MotionTransition(
        offset: _offset,
        scale: _scale,
        child: Center(
          child: GlassZoomTarget(
            child: Image(
              key: _photo,
              image: widget.shot.image,
              semanticLabel: widget.shot.name,
            ),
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
    child: PhotoGrid(
      shots: [
        for (var i = 0; i < 18; i++)
          (
            image: Photo.values[(i * 5 + i ~/ 6) % 6].image,
            name: Photo.values[(i * 5 + i ~/ 6) % 6].name,
          ),
      ],
    ),
  );
}

const demo = Demo(child: _Album(), frame: DemoFrame.phone);
