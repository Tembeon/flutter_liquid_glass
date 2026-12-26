import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_example/backdrop.dart';
import 'package:apple_liquid_glass_example/gallery_bar.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter/widgets.dart';

const _white = Color(0xFFFFFFFF);
const _song = [
  'Morning comes in over the water',
  'Slow, the way it always does',
  'You were counting all the harbors',
  'I was counting all of us',
  'Leave the light on, leave it low',
  'There is nowhere else to go',
  'Say the names of every river',
  'Say them till they start to flow',
  'Hold the line and let it run',
  'We are older than the sun',
  'Evening comes in off the water',
  'Slow, the way it always does',
];

/// A player that a finger pulls out of a capsule over the page into the whole
/// screen, and puts away again from anywhere, its scrolling lyrics included.
///
/// Three ideas carry it. [PlayerMotion] has one number, how far the player is
/// open, and every part of the picture is a function of it, so a finger, a
/// spring and a test all draw the same. A [PresentationPortal] shows the
/// player over everything and leaves the finger that pulled it out on it. And
/// a [ScrollHandoffController] gives the lyrics' drags to the player when they
/// are at their top, or while the player is on its way.
class const PlayerPage({super.key}) extends StatefulWidget {
  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

/// The player between its capsule, at 0, and the whole screen, at 1.
///
/// It works in the reading direction, with the start of a line at 0, and
/// [_mirrored] turns what it answers around right to left.
final class PlayerMotion({
  required final Size room,
  required final EdgeInsets safe,
  required final bool isRtl,

  /// The corners of the window, which the open player fits.
  required final double corner,
  super.clock,
}) extends Motion with Presented, Sourced {
  static const _spring = Spring(bounce: 0.14);

  late final _open = own(Presence(openAnimation: _spring));
  late final _words = own(MotionValue<double>(0));
  Rect _home = Rect.zero;
  // The rest of a fade that a finger cut short.
  late final _lit = own(MotionValue<double>(1));
  static const _band = RubberBand(0, 1, dimension: 0.1);
  double _from = 0;
  bool _pulled = false;

  /// How far the player is open, past 1 while a finger pulls it further.
  double get progress => _open.progress;

  /// Whether it fades in place: under Reduce Motion, unless a finger moves it.
  bool get _fades => traits.reduceMotion && !_pulled;
  double get _p => _fades ? 1 : progress;

  double get opacity => _fades ? _open.opacity : _lit.valueAt(now);
  bool get isOut => progress != 1;

  /// Whether it is open or on its way there, which holds the page below.
  bool get headsOpen =>
      _open.status == PresenceStatus.opening ||
      _open.status == PresenceStatus.shown;

  @override
  PresenceStatus get presence => _open.status;

  @override
  bool get hidesSource => !_fades;

  @override
  void sourceMoved(double t, SourceGeometry? geometry) {
    if (geometry != null) _home = _mirrored(geometry.rect);
  }

  @override
  void open(double t) {
    advance(t);
    if (_open.isHidden) _pulled = false;
    _open.open(t);
  }

  @override
  bool leave(double t) {
    advance(t);
    _open.leave(t);
    return !_open.isHidden;
  }

  void grab(double t) {
    advance(t);
    // What fades stands where it is to be already.
    _from = _fades ? 1 : _band.invert(progress);
    if (_fades) {
      _lit
        ..snap(t, opacity)
        ..retarget(t, 1, spring: _spring);
    }
    _pulled = true;
    _open.hold(t, _band.apply(_from));
  }

  void pull(double t, double dy) {
    advance(t);
    _open.hold(t, _band.apply(_from - dy / _home.top));
  }

  /// Lets go of it. A finger that rests before it lifts throws nothing.
  void letGo(DragInteractionDetails drag) =>
      goOn(drag.time, drag.heldStill ? 0 : drag.velocity.dy);

  /// Sends it on at [velocity], down the screen, home or open.
  void goOn(double t, double velocity) {
    advance(t);
    final speed = velocity / _home.top;
    final closes = Projection.fast.landing(1 - progress, speed) > 0.4;
    _open
      // Past its end it moves less than the finger, and goes on as it moved.
      ..setVelocity(t, -speed * _band.slopeAt(_band.invert(progress)))
      ..turn(t, shown: !closes);
  }

  void turnLyrics(double t) {
    advance(t);
    _words.retarget(t, _words.target == 0 ? 1 : 0, spring: _spring);
  }

  /// How far the lyrics are out, which shrinks the picture into their heading.
  double get lyrics => _words.valueAt(now);

  // The parts. Each goes from the capsule to the screen on its own curve of
  // the one number.

  Rect _mirrored(Rect rect) => isRtl
      ? Rect.fromLTRB(
          room.width - rect.right,
          rect.top,
          room.width - rect.left,
          rect.bottom,
        )
      : rect;

  /// Whether the screen is too low for a title under the cover, as on a phone
  /// held sideways. It stays beside it there.
  bool get _isLow => room.height < 560;

  Rect get _body => _p < 0
      ? _home.inflate(_p * 30)
      : Rect.lerp(_home, Offset.zero & room, _p)!;

  Rect get _cover {
    final p = _p;
    const inset = 8.0;
    final small = _home.height - inset * 2;
    final large = math.min(room.width - 72, room.height * 0.42);
    final side = lerpDouble(small, lerpDouble(large, 64, lyrics), p)!;
    final middle = (room.width - large) / 2 - (_isLow ? 60 : 0);
    final left = lerpDouble(middle, 28, lyrics)!;
    final top = safe.top + lerpDouble(56, 40, lyrics)!;
    return Rect.fromLTWH(
      // Up first, and only then across to the middle.
      lerpDouble(_home.left + inset, left, _late(p, 0.15))!,
      _body.top + lerpDouble(inset, top, p)!,
      side,
      side,
    );
  }

  static double _late(double p, double from) =>
      Curves.easeInOut.transform(Ramp(start: from, end: 1).at(p));

  Rect get body => _mirrored(_body);
  double get radius => _p < 0.5
      ? lerpDouble(_home.height / 2, 44, (_p * 4).clamp(0, 1))!
      : lerpDouble(44, corner, const Ramp(start: 0.85, end: 1).at(_p))!;
  Rect get cover => _mirrored(_cover);
  double get coverRadius => cover.width * lerpDouble(0.3, 0.09, _p)!;

  /// The start of the title's line, along the reading direction, and its
  /// size. The title stands beside a small cover and under a large one. It
  /// goes down before it goes across, so it never lies on the picture.
  (Offset, double) get title {
    final cover = _cover;
    final under = _isLow ? 0.0 : const Ramp(end: 0.5).at(_p) * (1 - lyrics);
    return (
      Offset(
        lerpDouble(
          cover.right + 10,
          cover.left,
          const Ramp(start: 0.4, end: 1).at(under),
        )!,
        lerpDouble(
          cover.center.dy,
          cover.bottom + 40,
          const Ramp(end: 0.6).at(under),
        )!,
      ),
      lerpDouble(1, lerpDouble(1.55, 1.2, lyrics), _p)!,
    );
  }

  /// The middle of the play button.
  Offset get play {
    final large = Offset(room.width / 2, room.height - safe.bottom - 112);
    final small = Offset(_home.right - 34, _home.center.dy);
    final x = lerpDouble(small.dx, large.dx, _late(_p, 0.3))!;
    return Offset(
      isRtl ? room.width - x : x,
      lerpDouble(small.dy, large.dy, _p)!,
    );
  }

  double get playScale => lerpDouble(1, 1.9, _p)!;

  /// How far the paper covers the glass, and what only the open player has.
  double get paper => const Ramp(start: 0.3, end: 0.65).at(_p);
  double get extras => const Ramp(start: 0.6, end: 1).at(_p);
}

class _PlayerPageState() extends State<PlayerPage> {
  final _source = MotionSource(debugLabel: 'player');
  final _portal = PresentationPortalController();
  final _playing = ValueNotifier(true);
  late PlayerMotion _motion;

  // The capsule's own gestures. The finger that pulls the player out keeps
  // on pulling it: a portal takes no touch from the page.
  late final _interactions = <Interaction>[
    DragInteraction(
      axis: Axis.vertical,
      global: true,
      contendsWithControls: true,
      onStart: (drag) {
        _portal.present();
        _motion.grab(drag.time);
      },
      onUpdate: (drag) => _motion.pull(drag.time, drag.translation.dy),
      onEnd: (drag) => _motion.letGo(drag),
      onCancel: (t) => _motion.goOn(t, 0),
    ),
    PressInteraction(onTap: (_) => _portal.present()),
  ];

  @override
  void dispose() {
    _playing.dispose();
    super.dispose();
  }

  PlayerMotion _make(PresentationEnvironment environment) =>
      _motion = PlayerMotion(
        room: environment.bounds,
        safe: MediaQuery.viewPaddingOf(context),
        isRtl: Directionality.of(context) == TextDirection.rtl,
        corner: GlassEnvironment.of(context).windowCornerRadius ?? 0,
        clock: environment.clock,
      );

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    hidesTabBar: true,
    backgroundColor: GlassColors.systemBackground,
    navigationBar: GlassNavigationBar(
      title: const Text('Player'),
      trailing: galleryItems(context),
    ),
    child: Stack(
      children: [
        GlassContentScroll(
          child: CustomScrollView(
            slivers: [
              SliverSafeArea(
                sliver: SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                  sliver: SliverGrid.extent(
                    maxCrossAxisExtent: 240,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    children: [
                      for (final album in Wallpaper.values)
                        ClipRSuperellipse(
                          borderRadius: BorderRadius.circular(22),
                          child: Image(image: album.image, fit: BoxFit.cover),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        SafeArea(
          minimum: const EdgeInsets.fromLTRB(21, 0, 21, 21),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: PresentationPortal(
              controller: _portal,
              presentation: Presentation<void, PlayerMotion>(
                source: _source,
                catchable: true,
                motion: _make,
                dim: (motion) => 0.3 * motion.extras * motion.opacity,
                modal: (motion) => motion.headsOpen,
                dismiss: DismissPolicy.allButOutside,
                semanticLabel: 'Player',
                builder: (context, motion) =>
                    _Player(motion: motion, playing: _playing),
              ),
              child: InputRegion(
                interactions: _interactions,
                semantics: const SemanticsProperties(
                  button: true,
                  label: 'Harbors, Mira Lund',
                  hint: 'Opens the player',
                ),
                child: MotionSourceBox(
                  source: _source,
                  child: _Capsule(playing: _playing),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

const _title = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);

/// The capsule at rest, which looks as the player does at 0.
class const _Capsule({required final ValueNotifier<bool> playing})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassSurface(
    child: SizedBox(
      height: 56,
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 10, 8),
            child: ClipRSuperellipse(
              borderRadius: BorderRadius.circular(12),
              child: Image(
                image: Wallpaper.coast.image,
                width: 40,
                height: 40,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const Expanded(
            child: ExcludeSemantics(
              child: Text(
                'Harbors',
                maxLines: 1,
                style: _title,
                textScaler: TextScaler.noScaling,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: _PlayButton(playing: playing),
          ),
        ],
      ),
    ),
  );
}

class const _PlayButton({
  required final ValueNotifier<bool> playing,
  final Color? color,
}) extends StatefulWidget {
  @override
  State<_PlayButton> createState() => _PlayButtonState();
}

class _PlayButtonState() extends State<_PlayButton> {
  late final _interactions = <Interaction>[
    PressInteraction(
      onTap: (_) => widget.playing.value = !widget.playing.value,
    ),
  ];

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: widget.playing,
    builder: (context, playing, _) => InputRegion(
      interactions: _interactions,
      semantics: SemanticsProperties(
        button: true,
        label: playing ? 'Pause' : 'Play',
      ),
      child: SizedBox.square(
        dimension: 44,
        child: Center(
          child: MotionContentTransition(
            transition: const ContentTransition.scale(),
            child: Icon(
              playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
              key: ValueKey(playing),
              size: 24,
              color: widget.color,
            ),
          ),
        ),
      ),
    ),
  );
}

class const _Player({
  required final PlayerMotion motion,
  required final ValueNotifier<bool> playing,
}) extends StatefulWidget {
  @override
  State<_Player> createState() => _PlayerState();
}

class _PlayerState() extends State<_Player> {
  // The cover and the play button are laid out once, at these sizes, and
  // drawn scaled.
  static const _coverSide = 330.0;
  static const _playSide = 44.0;

  PlayerMotion get _motion => widget.motion;
  late final _opacity = _motion.select((m) => m.opacity);
  late final _glass = _motion.select(
    (m) => GlassFrame(
      rect: m.body,
      shape: LiquidRoundedSuperellipse(radius: m.radius),
      opacity: 1 - m.paper,
    ),
  );
  late final _body = _motion.select(
    (m) => RSuperellipse.fromRectAndRadius(m.body, Radius.circular(m.radius)),
  );
  late final _paper = _motion.select((m) => m.paper);
  late final _cover = _motion.select(
    (m) =>
        MotionPose(offset: m.cover.topLeft, scale: m.cover.width / _coverSide),
  );
  late final _coverRadius = _motion.select(
    (m) => m.coverRadius * _coverSide / m.cover.width,
  );
  late final _name = _motion.select((m) {
    final (at, scale) = m.title;
    return MotionPose(
      offset: Offset(m.isRtl ? -at.dx : at.dx, at.dy),
      scale: scale,
    );
  });
  late final _play = _motion.select(
    (m) => MotionPose(
      offset: m.play - const Offset(_playSide / 2, _playSide / 2),
      scale: m.playScale,
    ),
  );
  late final _extras = _motion.select((m) => m.extras);
  late final _artistHeight = _motion.select((m) => m.extras * 17);
  late final _lyrics = _motion.select((m) => m.extras * m.lyrics);
  late final _hasLyrics = _motion.select((m) => m.lyrics > 0.01);
  late final _onPaper = _motion.select((m) => m.paper > 0.5);

  late final _pull = DragInteraction(
    axis: Axis.vertical,
    global: true,
    contendsWithControls: true,
    onStart: (drag) => _motion.grab(drag.time),
    onUpdate: (drag) => _motion.pull(drag.time, drag.translation.dy),
    onEnd: (drag) => _motion.letGo(drag),
    onCancel: (t) => _motion.goOn(t, 0),
  );
  late final _interactions = <Interaction>[
    _pull,
    CommandInteraction(onDismiss: (_) => _close()),
  ];

  // The list takes the finger before the region around it does, and hands it
  // to the same drag.
  late final _scroll = ScrollHandoffController.drag(
    _pull,
    isAway: () => _motion.isOut,
  );

  void _close() =>
      PresentationHandle.of(context).dismiss(DismissTrigger.programmatic);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MotionTransition(
    opacity: _opacity,
    child: Stack(
      fit: StackFit.expand,
      children: [
        GlassSurface.live(
          role: GlassRole.panel,
          frame: _glass,
          child: const SizedBox.expand(),
        ),
        // The player takes a touch where it is drawn, and the page around it
        // the others.
        ClipRSuperellipse(
          clipper: _BodyClipper(_body),
          child: InputRegion(
            interactions: _interactions,
            child: Stack(
              fit: StackFit.expand,
              children: [
                MotionTransition(opacity: _paper, child: const _Paper()),
                _lines(),
                _coverImage(),
                _names(context),
                _playButton(context),
                MotionTransition(opacity: _extras, child: _controls()),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _lines() => MotionVisibility(
    visible: _hasLyrics,
    child: MotionTransition(
      opacity: _lyrics,
      child: Padding(
        padding: EdgeInsets.only(
          top: _motion.safe.top + 116,
          bottom: _motion.safe.bottom + 170,
        ),
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0, 0.08, 0.88, 1],
            colors: [Color(0x00FFFFFF), _white, _white, Color(0x00FFFFFF)],
          ).createShader,
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            children: [
              for (final (i, line) in _song.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Text(
                    line,
                    style: TextStyle(
                      fontSize: 26,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: _white.withValues(alpha: i == 1 ? 1 : 0.45),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _coverImage() => Positioned(
    left: 0,
    top: 0,
    width: _coverSide,
    height: _coverSide,
    child: MotionTransition(
      pose: _cover,
      alignment: Alignment.topLeft,
      child: MotionDriven(
        template: () => ClipRSuperellipse(
          borderRadius: BorderRadius.circular(_coverRadius.value),
        ),
        child: Image(image: Wallpaper.coast.image, fit: BoxFit.cover),
      ),
    ),
  );

  Widget _names(BuildContext context) => PositionedDirectional(
    start: 0,
    top: 0,
    child: MotionTransition(
      pose: _name,
      alignment: AlignmentDirectional.topStart,
      child: FractionalTranslation(
        translation: const Offset(0, -0.5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ValueListenableBuilder(
              valueListenable: _onPaper,
              builder: (context, onPaper, _) => Text(
                'Harbors',
                style: _title.copyWith(color: _ink(context, onPaper: onPaper)),
                textScaler: TextScaler.noScaling,
              ),
            ),
            MotionTransition(
              opacity: _extras,
              height: _artistHeight,
              child: const Text(
                'Mira Lund',
                style: TextStyle(fontSize: 12, color: Color(0xB3FFFFFF)),
                textScaler: TextScaler.noScaling,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _playButton(BuildContext context) => Positioned(
    left: 0,
    top: 0,
    child: MotionTransition(
      pose: _play,
      child: ValueListenableBuilder(
        valueListenable: _onPaper,
        builder: (context, onPaper, _) => _PlayButton(
          playing: widget.playing,
          color: _ink(context, onPaper: onPaper),
        ),
      ),
    ),
  );

  static Color _ink(BuildContext context, {required bool onPaper}) =>
      onPaper ? _white : GlassDynamicColor.resolve(GlassColors.label, context);

  Widget _controls() => Stack(
    children: [
      Positioned(
        top: _motion.safe.top + 8,
        left: 0,
        right: 0,
        child: const Center(
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: Color(0x66FFFFFF),
              shape: StadiumBorder(),
            ),
            child: SizedBox(width: 36, height: 5),
          ),
        ),
      ),
      for (final (icon, label, side) in const [
        (CupertinoIcons.backward_fill, 'Previous', -1),
        (CupertinoIcons.forward_fill, 'Next', 1),
      ])
        Positioned(
          left: 0,
          right: 0,
          bottom: _motion.safe.bottom + 112 - 25,
          height: 50,
          child: Center(
            child: Transform.translate(
              offset: Offset(108.0 * side, 0),
              child: GlassButton.plain(
                onPressed: () {},
                semanticLabel: label,
                child: Icon(icon, size: 30, color: _white),
              ),
            ),
          ),
        ),
      Positioned(
        left: 0,
        right: 0,
        bottom: _motion.safe.bottom + 6,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 90,
          children: [
            GlassButton.plain(
              onPressed: () => _motion.turnLyrics(_motion.clock.now),
              semanticLabel: 'Lyrics',
              child: const Icon(CupertinoIcons.quote_bubble, color: _white),
            ),
            GlassButton.plain(
              onPressed: _close,
              semanticLabel: 'Close the player',
              child: const Icon(CupertinoIcons.chevron_down, color: _white),
            ),
          ],
        ),
      ),
    ],
  );
}

/// The body of the player, cut out of the screen.
class _BodyClipper(final MotionSelection<RSuperellipse> body)
    extends CustomClipper<RSuperellipse> {
  this : super(reclip: body.inFrame);

  @override
  RSuperellipse getClip(Size size) => body.value;

  @override
  bool shouldReclip(_BodyClipper oldClipper) => body != oldClipper.body;
}

/// What the open player is drawn on, in the colors of its cover.
class const _Paper() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF3E8E95), Color(0xFF14343C)],
      ),
    ),
  );
}
