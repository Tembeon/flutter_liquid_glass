import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_example/backdrop.dart';
import 'package:apple_liquid_glass_example/gallery_bar.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter/widgets.dart';

const _white = Color(0xFFFFFFFF);

/// What the island can show.
enum _Activity(final String title, final IconData icon, final Color color) {
  timer('Timer', CupertinoIcons.timer_fill, Color(0xFFFF9F0A)),
  call('Mira Lund', CupertinoIcons.phone_fill, Color(0xFF30D158)),
  download('Coast', CupertinoIcons.arrow_down_circle_fill, Color(0xFF64D2FF)),
}

/// A status island: one piece of glass at the top of the page that holds a
/// timer, a call and a download. A second activity splits it, a tap opens it,
/// and a photo thrown at it is swallowed and becomes a download.
///
/// The page never says how the glass moves. It says which islands there are:
/// the latest activity has the wide one, the one before it the round one, each
/// under an id of its own, and the [GlassContainer] works out who splits off
/// whom. The photo is three motion values, sent off by a throw whose landing
/// lies near the island.
class const IslandPage({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassTraitsOverride(
    // The street is dark in light mode too.
    data: const GlassTraitsOverrideData(brightness: Brightness.dark),
    child: GlassPageScaffold(
      hidesTabBar: true,
      // A page with no text to type stands still under a keyboard.
      resizeToAvoidBottomInset: false,
      navigationBar: GlassNavigationBar(
        title: const Text('Status island'),
        trailing: galleryItems(context),
      ),
      child: const _Street(),
    ),
  );
}

class const _Street() extends StatefulWidget {
  @override
  State<_Street> createState() => _StreetState();
}

class _StreetState() extends State<_Street> {
  static const _flight = 0.22;

  // The latest last.
  final _live = <_Activity>[];
  var _isOpen = false;

  // What has just happened, for a screen reader. The counting is not said.
  var _news = '';

  final _clock = MotionClock.instance;
  final _left = ValueNotifier(30);
  final _talked = ValueNotifier(0);
  final _loaded = MotionValue<double>(0);
  VoidCallback? _tick;

  final _island = MotionSource(debugLabel: 'island');
  final _photo = MotionSource(debugLabel: 'photo');
  final _away = MotionValue<Offset>(Offset.zero);
  final _scale = MotionValue<double>(1);
  final _opacity = MotionValue<double>(1);
  VoidCallback? _arrival;
  var _isGone = false;
  Offset _from = Offset.zero;

  late final _throw = <Interaction>[
    DragInteraction(
      onStart: (_) {
        // One on its way to the island can be taken back.
        _arrival?.call();
        _from = _away.value;
        withSpring(Spring.snappy, () {
          _scale.target = 1.05;
          _opacity.target = 1;
        });
      },
      onUpdate: (drag) => _away.target = _from + drag.translation,
      onEnd: (drag) {
        _away.velocity = drag.velocity;
        final way = _toIsland;
        final lands = drag.velocity * (Projection.fast.lookahead * 2);
        (lands - way).distance < way.distance * 0.6 ? _swallow() : _return();
      },
      onCancel: (_) => _return(),
    ),
    CommandInteraction(onActivate: (_) => _swallow()),
  ];

  /// The way from the photo's middle to the island's, as they are drawn.
  Offset get _toIsland =>
      _island.geometry!.rect.center - _photo.geometry!.rect.center;

  void _return() => withSpring(Spring.bouncy, () {
    _away.target = Offset.zero;
    _scale.target = 1;
    _opacity.target = 1;
  });

  void _swallow() {
    if (!MotionTraitsOverride.of(context).reduceMotion) {
      withSpring(const Spring(duration: 0.4), () {
        _away.target = _away.value + _toIsland;
        _scale.target = 0.08;
      });
    }
    withSpring(
      const Spring(duration: 0.3),
      () => _opacity.target = 0,
      delay: _flight / 2,
    );
    _arrival = _clock.schedule(_clock.now + _flight, (_) => _arrive());
  }

  void _arrive() {
    MotionHaptic.softImpact.play(context);
    _isGone = true;
    _start(_Activity.download);
    _loaded.target = 0;
    withAnimation(
      const TimingCurve.linear(duration: 4),
      () => _loaded.target = 1,
      onComplete: (finished) {
        if (!mounted || !finished) return;
        MotionHaptic.success.play(context);
        _end(_Activity.download);
        // The photo is back for another throw.
        _away.target = Offset.zero;
        _scale.target = 0.8;
        _return();
      },
    );
  }

  /// Changes the islands, on the container's own springs.
  void _change(VoidCallback change) =>
      withGlassContainerAnimation(() => setState(change));

  void _start(_Activity activity) {
    if (activity == _Activity.timer) _left.value = 30;
    if (activity == _Activity.call) _talked.value = 0;
    _tick ??= _clock.schedule(_clock.now + 1, _count);
    _change(() {
      _live
        ..remove(activity)
        ..add(activity);
      _isOpen = false;
      _news = '${activity.title} started';
    });
  }

  void _end(_Activity activity) => _change(() {
    _live.remove(activity);
    _isOpen = false;
    if (activity == _Activity.download) _isGone = false;
    _news = '${activity.title} ended';
  });

  void _count(double t) {
    _tick = null;
    if (_live.contains(_Activity.call)) _talked.value++;
    if (_live.contains(_Activity.timer) && --_left.value == 0) {
      MotionHaptic.success.play(context);
      _end(_Activity.timer);
    }
    if (_live.any((activity) => activity != _Activity.download)) {
      _tick = _clock.schedule(t + 1, _count);
    }
  }

  @override
  void dispose() {
    _tick?.call();
    _arrival?.call();
    _left.dispose();
    _talked.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Image(image: Wallpaper.city.image, fit: BoxFit.cover),
      SafeArea(
        minimum: const EdgeInsets.only(bottom: 24),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Column(
            children: [
              // The island grows over the page and moves nothing on it.
              SizedBox(
                height: 116,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: GlassContainer(
                      spacing: 9,
                      child: MotionSourceBox(
                        source: _island,
                        child: _islands(),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(child: Center(child: _photoCard())),
              _buttons(),
            ],
          ),
        ),
      ),
      Align(
        alignment: Alignment.topLeft,
        child: Semantics(
          container: true,
          liveRegion: true,
          label: _news,
          child: const SizedBox.square(dimension: 1),
        ),
      ),
    ],
  );

  Widget _islands() {
    final wide = _live.lastOrNull;
    final round = _live.length < 2 ? null : _live[_live.length - 2];
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        if (wide == null)
          const GlassIsland(
            id: 'none',
            key: ValueKey('none'),
            child: SizedBox(width: 110, height: 34),
          )
        else
          GlassIsland(
            id: wide,
            key: ValueKey(wide),
            interactive: true,
            shape: LiquidRoundedSuperellipse(radius: _isOpen ? 40 : 100),
            child: _Touch(
              label: wide.title,
              expanded: _isOpen,
              size: _isOpen
                  ? Size(
                      math.min(MediaQuery.sizeOf(context).width - 40, 380),
                      96,
                    )
                  : const Size(168, 36),
              onTap: () => _change(() => _isOpen = !_isOpen),
              child: _isOpen ? _open(wide) : _compact(wide),
            ),
          ),
        if (round != null && !_isOpen)
          GlassIsland(
            id: round,
            key: ValueKey(round),
            interactive: true,
            child: _Touch(
              label: round.title,
              expanded: false,
              size: const Size.square(36),
              onTap: () => _change(() {
                _live
                  ..remove(round)
                  ..add(round);
                _isOpen = true;
              }),
              child: Icon(round.icon, color: round.color, size: 20),
            ),
          ),
      ],
    );
  }

  Widget _compact(_Activity activity) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Row(
      children: [
        Icon(activity.icon, color: activity.color, size: 20),
        const Spacer(),
        _value(activity, size: 15),
      ],
    ),
  );

  Widget _open(_Activity activity) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(24, 0, 20, 0),
    child: Row(
      spacing: 16,
      children: [
        Icon(activity.icon, color: activity.color, size: 38),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                activity.title,
                maxLines: 1,
                style: const TextStyle(
                  color: _white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _value(activity, size: 30),
            ],
          ),
        ),
        if (activity != _Activity.download)
          GlassButton.tinted(
            onPressed: () => _end(activity),
            semanticLabel: 'End',
            child: const Icon(CupertinoIcons.xmark, color: _white),
          ),
      ],
    ),
  );

  Widget _value(_Activity activity, {required double size}) =>
      switch (activity) {
        _Activity.download => SizedBox(
          width: size * 4,
          height: 5,
          child: CustomPaint(painter: _Bar(_loaded, activity.color)),
        ),
        _Activity.timer => _Time(_left, color: activity.color, size: size),
        _Activity.call => _Time(_talked, color: activity.color, size: size),
      };

  Widget _photoCard() => MotionTransition(
    offset: _away,
    scale: _scale,
    opacity: _opacity,
    child: InputRegion(
      interactions: _throw,
      enabled: !_isGone,
      semantics: const SemanticsProperties(
        button: true,
        label: 'Coast, photo',
        hint: 'Downloads it',
      ),
      child: MotionSourceBox(
        source: _photo,
        child: ClipRSuperellipse(
          borderRadius: BorderRadius.circular(30),
          child: Image(
            image: Wallpaper.coast.image,
            width: 220,
            height: 270,
            fit: BoxFit.cover,
          ),
        ),
      ),
    ),
  );

  Widget _buttons() => Wrap(
    alignment: WrapAlignment.center,
    spacing: 12,
    runSpacing: 12,
    children: [
      for (final activity in const [_Activity.timer, _Activity.call])
        GlassButton(
          onPressed: () =>
              _live.contains(activity) ? _end(activity) : _start(activity),
          // As wide for either word, or both buttons would move at the tap.
          child: IndexedStack(
            alignment: Alignment.center,
            children: [
              for (final verb
                  in _live.contains(activity)
                      ? const ['End', 'Start']
                      : const ['Start', 'End'])
                Text('$verb ${activity.name}'),
            ],
          ),
        ),
    ],
  );
}

/// A tap on an island. It keeps its interaction through the page's builds.
class const _Touch({
  required final String label,
  required final bool expanded,
  required final Size size,
  required final VoidCallback onTap,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_Touch> createState() => _TouchState();
}

class _TouchState() extends State<_Touch> {
  late final _interactions = <Interaction>[
    PressInteraction(onTap: (_) => widget.onTap()),
  ];

  @override
  Widget build(BuildContext context) => InputRegion(
    interactions: _interactions,
    semantics: SemanticsProperties(
      button: true,
      label: widget.label,
      expanded: widget.expanded,
    ),
    // What the island holds goes over into what it holds next as the glass
    // takes its new shape. What leaves keeps the room it had.
    child: SizedBox.fromSize(
      size: widget.size,
      child: MotionContentTransition(
        child: OverflowBox(
          key: ValueKey(widget.expanded),
          minWidth: widget.size.width,
          maxWidth: widget.size.width,
          minHeight: widget.size.height,
          maxHeight: widget.size.height,
          child: widget.child,
        ),
      ),
    ),
  );
}

/// Minutes and seconds that roll as they change.
class const _Time(
  final ValueNotifier<int> seconds, {
  required final Color color,
  required final double size,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: seconds,
    builder: (context, seconds, _) => MotionNumericText(
      '${seconds ~/ 60}:${'${seconds % 60}'.padLeft(2, '0')}',
      style: TextStyle(
        color: color,
        fontSize: size,
        fontWeight: FontWeight.w600,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
}

class const _Bar(final MotionValue<double> filled, final Color color)
    extends CustomPainter {
  this : super(repaint: filled);

  @override
  void paint(Canvas canvas, Size size) {
    final corners = Radius.circular(size.height / 2);
    RRect bar(double width) =>
        RRect.fromLTRBR(0, 0, width, size.height, corners);
    canvas
      ..drawRRect(bar(size.width), Paint()..color = const Color(0x40FFFFFF))
      ..drawRRect(bar(size.width * filled.value), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Bar oldDelegate) =>
      filled != oldDelegate.filled || color != oldDelegate.color;
}
