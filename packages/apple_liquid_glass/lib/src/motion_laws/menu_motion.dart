import 'dart:collection';
import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/followed.dart';
import 'package:apple_liquid_glass/src/motion_laws/glass_press_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_event.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_flex.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_fusion.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_layout.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_outline_math.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_placed.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_tuning.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_values.dart';
import 'package:apple_liquid_glass/src/motion_laws/outline_boxes.dart';
import 'package:apple_liquid_glass/src/motion_laws/touch_glow.dart';
import 'package:flutter/painting.dart';
import 'package:meta/meta.dart';

part 'package:apple_liquid_glass/src/motion_laws/menu_card_stack.dart';
part 'package:apple_liquid_glass/src/motion_laws/menu_motion_state.dart';
part 'package:apple_liquid_glass/src/motion_laws/menu_shapes.dart';
part 'package:apple_liquid_glass/src/motion_laws/menu_hits.dart';
part 'package:apple_liquid_glass/src/motion_laws/menu_content_motion.dart';
part 'package:apple_liquid_glass/src/motion_laws/menu_morph.dart';
part 'package:apple_liquid_glass/src/motion_laws/menu_commands.dart';

/// The motion of a glass button turning into its menu and back: a pure
/// function of the touches it is fed and the time it is advanced to.
///
/// One progress drives two shapes. The menu shape grows out of the button: a
/// square of the menu's width scaled down to half the button's height that
/// stretches to the menu's height while it scales up, rides from the button's
/// center to the menu's center and dips past it on a vertical kick. The button
/// shape shrinks to a quarter and slides a quarter of the way toward the menu.
/// The two are drawn as one body: fused, neck included, while a turn's fusion
/// runs ([fusionRadius]), their plain union otherwise. The button's glyph rides
/// the button shape, widening as it blurs out early; the menu content rides the
/// menu shape at the shape's scale, swelling a little with its kick, and fades
/// in with the progress, so the menu unfolds out of the drop.
///
/// A context menu grows out of the held view's center: its shape turns from
/// the held view's size into its own while the whole scales up
/// ([MenuAttachment.originSize], [MenuAttachment.originScale]). Its content
/// fills the shape from the top left corner and fades on the progress
/// squared; its glass comes in last and goes first, on the progress cubed
/// ([glassOpacity]), so a closing menu clears over the held view instead of
/// shrinking onto it as a pale blob. The finger that holds it open neither
/// stretches nor lights it: it pulls the preview a little ([previewPull]).
///
/// Fidelity of a context menu's morph.
///
/// Measured on the iOS 27.2 simulator (context-menu passport, "The morph
/// under the finger"): the shape and the content's place, within 0.05 points;
/// the content's presence and blur, fitted to its frames; the preview's pull,
/// fitted within 0.2 points. NEAR: the glass goes within 0.05 of the measured
/// presence.
///
/// The kicks are a second degree of freedom per shape, driven by the
/// progress spring: while the menu opens, the menu shape's kick chases
/// the velocity of the opening spring, played from the moment the menu
/// started opening, on [MenuTuning.openKickSpring]; a close strikes
/// it away from the button ([MenuTuning.closeKickImpulse]) and it
/// rings out on [MenuTuning.closeKickSpring], and the button
/// shape's kick chases the velocity of the closing spring. Each kick steps
/// on its own fixed grid ([MenuTuning.kickIntegrationStep]), so it carries
/// through every reversal.
///
/// The content is a [MenuLayout]: uniform rows for a plain item count, or
/// whatever the `layout` builder lays out. A submenu
/// target opens a card that grows out of its row over the menu
/// ([MenuTuning.submenuSpring]), the cards under it shrink to
/// [MenuTuning.parentScale] and dim, and the menu grows to cover the
/// card; a card's header, or a touch beside it, sends it back. Content
/// that changes while the menu is open ([updateLayout]) resizes the menu
/// on [MenuTuning.growSpring] or [MenuTuning.shrinkSpring].
/// Content taller than [GlassMenuMetrics.maxHeight] or the safe area is
/// cut to it and scrolls, the root list by [scrollOffset].
///
/// Feed the finger the host follows in the coordinate space the menu is placed
/// in with its timestamps, call [advance] with the frame time, then read
/// [menuBlob], [buttonBlob] and the crossfade values. The finger stretches and
/// lights the menu; what a touch decides comes as commands from the host,
/// which recognizes it, such as a tap's opening ([openAfterTap]), a hold's
/// ([holdOpen]), a row's choice ([select]), a close or a card sent back after
/// a release off the rows ([closeAfterRelease], [backAfterRelease]) and the
/// release of a touch from before the opening ([releaseEarlyTouch]).
///
/// What a host acts on goes to [onEvent] as the command or the step that
/// raises it runs.
///
/// Under Reduce Motion ([MenuTuning.reduced]) the menu stands at its own
/// frame at full size and fades there ([fadesInPlace]), with no kick, no
/// fusion, no blur and no growth: a menu out of a source fades in while
/// the source, at its own frame, fades out, and the other way as it
/// closes, as iOS draws a bar item's and a button's menu
/// ([MenuReducedMotion.tap]); a context menu keeps its open morph and fades
/// and slides toward its preview as it closes
/// ([MenuReducedMotion.context]). The preference is taken from [traits] as the
/// menu opens and kept until it has gone; a host that opens the menu before its
/// presentation holds it sets [traits] from its own place first. A context
/// menu closed before its open morph has run in full closes by the same
/// morph, so it never jumps to the faded frame.
///
/// Fidelity under Reduce Motion.
///
/// Measured on the iOS 27.2 and 27.3 simulators (context-menu passport,
/// "Reduce Motion and large Dynamic Type, button menu"). NEAR: the dim of a
/// context menu rises without its overshoot on iOS, its spring unmeasured, and
/// keeps the dim's; its preview goes to its place and back without an overshoot
/// on iOS, its spring unmeasured, and keeps the menu's; a menu opened again on
/// its way out, or closed on its way in, turns from as present as it is.
/// Measured on the iOS 27.3 simulator: the open menu stands still under a
/// finger and keeps its glow, and the view a context menu holds does not show
/// while its preview is lifted. Not measured under Reduce Motion and kept as
/// without it: the submenu cards, which stand still under a finger as the menu
/// does. A hold's menu lands on a bar capsule's edges as a tap's does,
/// unmeasured.
///
/// See also:
///
///  * [MenuTuning], the springs and delays it runs on.
///  * [MenuLayout], the content it lays its rows out with.
///  * [MenuEvent], what a host acts on.
///  * `GlassMenuAnchor` and `GlassContextMenu`, the widgets that run it.
final class MenuMotion._({
  required var MenuSource _source,
  required var Size _bounds,
  final int _itemCount = 0,
  MenuLayout Function({required bool reversed})? layout,
  var EdgeInsets _padding = EdgeInsets.zero,
  var GlassMenuMetrics _metrics = GlassMenuMetrics.ios,
  final MenuTuning _tuning = MenuTuning.standard,
  var MenuAttachment? _attachment,

  /// Called with each [MenuEvent], oldest first.
  ///
  /// It runs inside the command or the step that raised the event: a finger
  /// that rests may choose a row inside the clock's step, before the other
  /// motions of the frame have moved. So keep the event and run an app's action
  /// once the command has returned, or from a listener of the motion.
  final void Function(MenuEvent event)? onEvent,
  super.clock,
}) extends Motion with Presented, Sourced {
  /// Creates the motion of the source `source` whose menu is `layout` (uniform
  /// rows of `itemCount` when null), inside `bounds` minus the safe-area
  /// `padding`.
  ///
  /// `metrics` are the ones `layout` lays out with.
  ///
  /// `layout` is asked for the content in the order it shows: reversed when the
  /// menu opens upward.
  ///
  /// With an [attachment] the menu is a context menu: it stands beside the
  /// attachment's preview and grows out of the held view's center
  /// ([MenuAttachment.originSize]) instead of out of the source, and no
  /// source shape is drawn ([drawsSource]). The source is then the
  /// held view's frame, which a finger holding the menu open leaves to
  /// choose.
  MenuMotion({
    required MenuSource source,
    required Size bounds,
    int itemCount = 0,
    MenuLayout Function({required bool reversed})? layout,
    EdgeInsets padding = EdgeInsets.zero,
    GlassMenuMetrics metrics = GlassMenuMetrics.ios,
    MenuAttachment? attachment,
    void Function(MenuEvent event)? onEvent,
    MotionClock? clock,
  }) : this._(
         source: source,
         bounds: bounds,
         itemCount: itemCount,
         layout: layout,
         padding: padding,
         metrics: metrics,
         attachment: attachment,
         onEvent: onEvent,
         clock: clock,
       );

  /// Creates a menu motion; the package's menus build one.
  this : _layoutFor = layout {
    _radius = own(
      MotionValue<double>(
        0,
        spring: _tuning.openSpring,
        restDistance: () =>
            _phase == _Phase.idle ? double.infinity : _progressRest,
      ),
    );
    _kicks = own(_KickLoop(_tuning));
    _root = _build(reversed: false);
    _rootHeight = own(
      MotionValue<double>(
        _visibleRoot(_root),
        spring: _tuning.growSpring,
        converter: MotionConverter.length,
      ),
    );
    _cardContainer = own(
      MotionValue<double>(
        1,
        spring: _tuning.cardContainerSpring,
        restDistance: () => _cardContainerActive ? _cardRest : double.infinity,
      ),
    );
    _place(1);
  }

  /// Creates the motion of an iOS 27 context menu: the menu of the default
  /// constructor on the context menu's morph, dimming the page under it,
  /// beside the preview of [attachment].
  MenuMotion.context({
    required MenuSource source,
    required Size bounds,
    required MenuAttachment attachment,
    MenuLayout Function({required bool reversed})? layout,
    EdgeInsets padding = EdgeInsets.zero,
    GlassMenuMetrics metrics = GlassMenuMetrics.ios,
    void Function(MenuEvent event)? onEvent,
    MotionClock? clock,
  }) : this._(
         source: source,
         bounds: bounds,
         layout: layout,
         padding: padding,
         metrics: metrics,
         tuning: MenuTuning.context,
         attachment: attachment,
         onEvent: onEvent,
         clock: clock,
       );

  /// Seconds a held finger needs to open the menu without a release, as
  /// measured: the host's hold recognizes it after this, or after the hold
  /// delay its style sets, and calls [holdOpen].
  static double get holdDuration => MenuTuning.standard.holdDuration;

  // UIKit's link for the open and the close asks for 48 - 120 Hz and the
  // device's rows step at 120 Hz [device, menu-button.md]: at 60 the morph
  // reads as stuttering beside everything else on a 120 Hz screen.
  @override
  bool get needsFullFrameRate => true;

  /// The layout of the inside of the menu, which its content is laid out
  /// with.
  GlassMenuMetrics get metrics => followed(_metrics);

  /// The width of the open menu.
  double get menuWidth => followed(_metrics.width);

  /// The height of one row.
  double get rowHeight => followed(_metrics.rowHeight);

  /// The corner radius of the open menu.
  double get cornerRadius => followed(_metrics.cornerRadius);

  late final MotionValue<double> _progress = own(
    MotionValue<double>(
      0,
      spring: _tuning.openSpring,
      restDistance: () => _progressRest,
    ),
  );
  final MenuLayout Function({required bool reversed})? _layoutFor;

  // How far an open morph has run when a close under Reduce Motion fades
  // in place: the morph and the faded frame meet there within a pixel.
  static const double _openedProgress = 0.999;

  // The Reduce Motion preference the menu opened with, and whether it
  // stands at its frame and fades there, both kept until the next open.
  bool _reduced = false;
  bool _fading = false;

  // Whether a menu that fades in place is as present as the square of its
  // progress: it came in so, and goes evenly.
  bool _comesIn = false;

  // How present the source of such a menu is, as a square too.
  late final MotionValue<double> _sourceFade = own(
    MotionValue<double>(1, restDistance: () => MotionRest.opacity / 2),
  );

  // The reduced law ignores an app's springs: where it keeps the morph, the
  // morph runs on the measured ones.
  Spring get _openSpring =>
      _reduced ? _tuning.measuredOpenSpring : _tuning.openSpring;
  Spring get _closeSpring =>
      _reduced ? _tuning.measuredCloseSpring : _tuning.closeSpring;

  Offset _shift = Offset.zero;
  late final MotionValue<double> _radius;
  late final GlassPressMotion _press = own(
    GlassPressMotion(
      size: _source.laidOutSize,
      law: FlexLaw(stretches: false, activationDelay: _tuning.pressDelay),
    ),
  );
  late final MenuFlex _flex = _flexOf(() => menuRect);
  late final MotionValue<double> _rootHeight;
  late final MotionValue<double> _cardContainer;
  bool _cardContainerActive = false;

  late MenuLayout _root;
  bool _reversed = false;

  // Whether two entries of targets are the same row, one of them given anew.
  bool Function(Object? was, Object? now) _sameEntry = (was, now) => was == now;

  late final _CardStack _stack = _CardStack(this);
  Ramp _cardFade = const Ramp(from: 1);
  double _resizeTo = 0;
  bool _resizeGrows = false;

  static const _resizeSlot = #resize;
  static const _cardSlot = #card;
  static const _radiusSlot = #radius;
  static const _containerSlot = #container;
  static const _closeKickSlot = #closeKick;
  // Taken while what a closing menu goes back into still changes.
  static const _sourceSlot = #source;
  static const _closeSlot = #close;

  late final _KickLoop _kicks;
  late final FusionTurns _fusions = FusionTurns(_tuning);
  final MenuFusion _fusion = MenuFusion();

  _Phase _phase = _Phase.idle;
  double _sourceScale = 1;
  double _left = 0;
  double _anchor = 0;
  bool _down = true;

  // Whether the content, taller than wide, hangs from the top of the shape it
  // grows in rather than from its middle: said as the menu sets out, since rows
  // that come and go on the way would move it from one to the other.
  bool _hangs = false;
  double _radiusFrom = 0;
  double _closeRadius = 0;
  double _closeProgress = 1;
  // What the menu grew out of as it began to close, or null for one that was
  // open in full: how much of it is left in what the menu closes into goes with
  // the way back.
  MenuSource? _closedFrom;
  double _closeStart = 0;
  double _closeSource = 1;
  double _closeLive = 1;
  Ramp _contentFade = const Ramp();
  // When a tap's opening comes due; null while none is pending.
  double? _opensAt;
  bool get _openPending => _opensAt != null;
  // The source is whole in its place again, or the menu went at once, whatever
  // of the motion has yet to settle.
  bool _returned = false;
  ({double t, Offset position})? _earlyRelease;
  _Pointer? _pointer;
  int? _highlighted;
  int _highlightCard = 0;
  late final TouchGlowMotion _touchGlow = own(_tuning.touchGlow());

  late final MotionValue<double> _dim = own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );

  // How far the finger on a context menu's preview pulls it.
  late final MotionValue<Offset> _pull = own(
    MotionValue<Offset>(Offset.zero),
  );

  /// How far the page under the menu is dimmed, 0 clear to 1 fully dimmed;
  /// 0 without a [MenuTuning.dim].
  double get dim => _dim.valueAt(now).clamp(0.0, 1.0);

  /// How present the menu's glass is, 0 gone to 1 there: whole for a menu
  /// that grows out of its button, as its content while the menu
  /// [fadesInPlace], and the progress cubed for a context menu, whose glass
  /// has nothing to melt into over the held view.
  double get glassOpacity {
    if (fadesInPlace) return contentOpacity;
    return drawsSource ? 1 : _clearing(progress);
  }

  static double _clearing(double p) {
    final shown = p.clamp(0.0, 1.0);
    return shown * shown * shown;
  }

  // Called as an idle menu opens, before it is placed: one held open does so a
  // while after its touch, and its source may have moved since.
  bool Function()? _opens;

  /// Lays out the card opened by a submenu target; no card opens while
  /// it is null or returns null.
  MenuLayout? Function(MenuTarget target)? submenuLayout;

  /// Whether choosing a target closes the menu: null leaves it to the
  /// target ([MenuTarget.keepsOpen]), true always closes, false
  /// never does (SwiftUI's `menuActionDismissBehavior`).
  bool? dismissOnSelect;

  /// How far the root list is scrolled, in points.
  ///
  /// Only content taller than the menu scrolls; the host keeps this in
  /// step with its scroll view so touches find the rows under them.
  double get scrollOffset => followed(_scrollOffset);
  set scrollOffset(double value) {
    _scrollOffset = value;
    _frameMemo = null;
  }

  double _scrollOffset = 0;

  MenuFlex _flexOf(Rect Function() frame) => own(
    MenuFlex(
      _tuning,
      frame: frame,
      side: () => _side,
      active: () => _phase == _Phase.opening,
    ),
  );

  double get _side => _down ? 1.0 : -1.0;

  double? _prefetchedFrom;

  /// Where a [MenuMotion.context] stands; null for a menu that grows out of
  /// its button.
  MenuAttachment? get attachment => followed(_attachment);

  /// How far a context menu moved its preview to fit the menu inside the
  /// safe area; zero for a menu without an [attachment].
  Offset get previewShift => followed(_shift);

  /// How far a finger pulls a context menu's preview off its place: the one
  /// that holds the menu open, or one that landed on the open preview.
  ///
  /// The preview follows it across and away from the menu on a rubber band
  /// ([MenuTuning.previewBand]), never toward the menu, stays as it is while the
  /// finger is over the menu, and springs back when the finger lifts. A closing
  /// menu takes the pull down with its [progress].
  Offset get previewPull => _pull.valueAt(now) * progress.clamp(0.0, 1.0);

  /// Whether [position] is on the open preview of a context menu, where a
  /// finger pulls it ([previewPull]).
  bool onPreview(Offset position) => followed(
    _phase == _Phase.opening &&
        _attachment != null &&
        _holdArea.shift(previewPull).contains(position),
  );

  /// Whether the menu draws a source shape it grows out of: the button
  /// shape, which a context menu has none of, nor a menu whose source shows by
  /// itself again.
  bool get drawsSource =>
      followed(_attachment == null && !_sourceShows && !_leftWithPage);

  /// Whether the menu stands at its frame and fades there, as under
  /// Reduce Motion, or as its page goes: [menuBlob] at the menu's frame and
  /// [buttonBlob] at the source's, the menu's glass and content as present as
  /// [contentOpacity] and the source as [buttonLookOpacity], drawn on glass of
  /// its own rather than in [rootBody]. It holds until the next open, so a menu
  /// that has faded out stays so while its presentation waits for the rest of
  /// its parts to settle.
  bool get fadesInPlace => followed(_fading);

  /// A menu hides its source while it shows, and draws it, a context menu the
  /// preview of the held view; one at a point holds nothing.
  @override
  bool get hidesSource => followed(!_source.shape.isEmpty && !_sourceShows);

  /// The source of a menu that goes with its page comes back there as the menu
  /// fades ([leaveWithPage]).
  @override
  double get sourceShown => followed(_leftWithPage ? _sourceShownNow : 0);

  // How present the source of a menu that fades in place is. A view a context
  // menu holds has no spring of its own: what is left of the menu's way.
  double get _sourceShownNow {
    if (_attachment != null) return 1 - progress.clamp(0.0, 1.0);
    final shown = _sourceFade.valueAt(now).clamp(0.0, 1.0);
    return shown * shown;
  }

  // Whether the source shows by itself again, and whether the menu left with
  // its page: until the next open, and the one that brings the menu back as it
  // goes with its page.
  bool _sourceShows = false;
  bool _leftWithPage = false;

  /// The content of the root list, in the order it shows.
  MenuLayout get layout => followed(_root);

  /// The height of the menu's visible root list.
  double get visibleRootHeight => _rootHeight.valueAt(now);

  MenuLayout _build({required bool reversed}) {
    final builder = _layoutFor;
    if (builder != null) {
      final layout = builder(reversed: reversed);
      assert(
        layout.width == _metrics.width,
        'The content of a menu is laid out with the metrics of its motion.',
      );
      return layout;
    }
    return MenuLayout.uniform(
      _itemCount,
      width: _metrics.width,
      rowHeight: _metrics.rowHeight,
      inset: _metrics.topInset,
      reversed: reversed,
    );
  }

  double get _cap => math.max(
    _metrics.rowHeight + 2 * _metrics.topInset,
    math.min(
      _metrics.maxHeight,
      _bounds.height - _padding.top - _padding.bottom,
    ),
  );

  // How far the root list hangs past the top of a menu still on its way to the
  // height its entries take: the rows of one that opened upward, the first at
  // the button, stay with the bottom edge, which stands still as the top one
  // goes.
  double get _rootShift =>
      _reversed ? _visibleRoot(_root) - _rootHeight.valueAt(now) : 0;

  double _visibleRoot(MenuLayout layout) => math.min(layout.height, _cap);

  /// What the menu grows out of.
  MenuSource get source => followed(_source);

  /// Updates the geometry, and the [metrics] when given; ignored while the
  /// menu is shown, where [sourceMoved] carries the source along.
  void relayout({
    required MenuSource source,
    required Size bounds,
    EdgeInsets padding = EdgeInsets.zero,
    GlassMenuMetrics? metrics,
    MenuAttachment? attachment,
  }) {
    if (_phase != _Phase.idle) return;
    if (metrics != null) _metrics = metrics;
    _attachment = attachment;
    _source = source;
    _sourceAt = _sourceTold = null;
    _bounds = bounds;
    _padding = padding;
    _press.size = source.laidOutSize;
    _root = _build(reversed: _reversed);
    _rootHeight.snap(now, _visibleRoot(_root));
    _place(_press.scaleAt(now));
  }

  /// Where the overlay the menu is laid out in stands on the screen: the
  /// source is told in the screen's coordinates.
  Offset origin = Offset.zero;

  // Where what shows the source stood, in the overlay's coordinates, when
  // the menu last took the source: null until it is told after a layout.
  Rect? _sourceAt;

  /// How much of what shows the source is there, from 0 to 1
  /// ([SourceGeometry.opacity]): less than 1 in a page on its way out, whose
  /// menu closes into a control as faint as the page.
  ///
  /// NEAR: not measured, as the zooms of pages and sheets go.
  double get sourceOpacity => followed(_sourceOpacity);
  double _sourceOpacity = 1;

  /// What shows the source is at [geometry] at time [t]: while the menu is
  /// shown, it carries [source] along as that moves and scales from where
  /// it stood when the menu took the source, so that the button shape closes
  /// into the control where it stands now, as into a pop-up button whose
  /// title took the chosen item, while the menu stays where it was placed,
  /// and as faint as it is there ([sourceOpacity]). One gone keeps its last
  /// place.
  ///
  /// Moves nothing while idle, where [relayout] places the menu.
  @override
  void sourceMoved(double t, SourceGeometry? geometry) {
    if (geometry == null) return;
    if (geometry.opacity != _sourceOpacity) {
      advance(t);
      _sourceOpacity = geometry.opacity;
      changed();
    }
    final at = geometry.rect.shift(-origin);
    final from = _sourceAt;
    _sourceAt = at;
    if (from == null || from == at || _phase == _Phase.idle) return;
    advance(t);
    _source = _source.carried(from, at);
    _closedFrom = _closedFrom?.carried(from, at);
    _press.size = _source.laidOutSize;
    _prefetchedFrom = null;
    _frameMemo = null;
    changed();
  }

  // Where what the menu grew out of went on to as it was told last
  // ([MenuMotionInternal.sourceChanged]).
  Rect? _sourceTold;

  // Goes back into [source], which goes on to [to].
  void _followSource(double t, MenuSource source, {required MenuSource to}) {
    final was = _sourceTold ?? _source.shape;
    final now = _sourceTold = to.shape;
    // What shows once the menu is gone stands still: a source on its way goes
    // on under the menu until it is there, a frame of a tenth of a second at
    // the longest after its last step.
    if (!_leftWithPage &&
        (now.topLeft - was.topLeft).distance +
                (now.bottomRight - was.bottomRight).distance >
            _tuning.sourceReturnTolerance) {
      at(t + 0.1, (_) {}, slot: _sourceSlot);
    }
    if (source.shape == _source.shape && source.body == _source.body) return;
    advance(t);
    _source = source;
    _press.size = source.laidOutSize;
    _prefetchedFrom = null;
    _frameMemo = null;
    changed();
  }

  void _roomChanged(
    double t, {
    required MenuSource source,
    required Size bounds,
    required EdgeInsets padding,
    required MenuAttachment? attachment,
  }) {
    if (_phase == _Phase.idle) return;
    advance(t);
    _source = source;
    _sourceAt = _sourceTold = null;
    if (_closedFrom != null) _closedFrom = source;
    _bounds = bounds;
    _padding = padding;
    _attachment = attachment;
    _press.size = source.laidOutSize;
    _place(_sourceScale);
    _prefetchedFrom = null;
    changed();
  }

  void _attachedAgain(
    double t, {
    required Size preferred,
    required double? accessoryHeight,
  }) {
    if (_phase != _Phase.opening) return;
    advance(t);
    _attachment = MenuMotionInternal.attachmentTo(
      _attachment!.held,
      preferred: preferred,
      accessoryHeight: accessoryHeight,
      bounds: _bounds,
      padding: _padding,
    );
    _place(_sourceScale);
    _prefetchedFrom = null;
    changed();
  }

  /// Lays the content out again at time [t], as after a change of the
  /// entries while the menu is open.
  ///
  /// With [animate] the menu grows on [MenuTuning.growSpring] or
  /// shrinks on [MenuTuning.shrinkSpring] after their delays, the
  /// way an open UIKit menu takes `updateVisibleMenu`; otherwise the new
  /// height applies at once. A change in the same direction while a
  /// resize waits for its delay joins it: the resize takes the latest
  /// height, so content that changes every frame still resizes the menu.
  /// Open cards are laid out again from the targets that opened them, found
  /// by their entries where they stand now; a card whose target is gone
  /// closes.
  void updateLayout(double t, {bool animate = true}) {
    _take(t);
    // The highlight stays under a finger, else on its row.
    final lit = _pointer == null || isAboutToClose
        ? _targetOf(_highlightCard, _highlighted)
        : null;
    _root = _build(reversed: _reversed);
    if (_stack.relayout(t, animate: animate && _phase != _Phase.idle) != null) {
      _setHighlight(null, 0);
    }
    _frameMemo = null;
    if ((lit, _highlighted) case (final lit?, final index?)) {
      final now = _indexOf(_stack.layoutOf(_highlightCard), lit, index);
      if (now != null) _highlighted = now;
    }
    if (_highlighted != null) {
      final targets = _stack.layoutOf(_highlightCard).targets;
      if (_highlighted! >= targets.length) _setHighlight(null, 0);
    }
    final height = _visibleRoot(_root);
    if (_phase == _Phase.idle || !animate) {
      unschedule(_resizeSlot);
      _rootHeight.snap(t, height);
      _frameMemo = null;
      if (_phase == _Phase.idle) _place(_press.scaleAt(t));
      return;
    }
    final unchanged = (height - _rootHeight.target).abs() < 1e-6;
    final grow = height > _rootHeight.target;
    if (isScheduled(_resizeSlot)) {
      if (unchanged) {
        unschedule(_resizeSlot);
        return;
      }
      if (grow == _resizeGrows) {
        _resizeTo = height;
        return;
      }
    }
    if (unchanged) return;
    _resizeTo = height;
    _resizeGrows = grow;
    at(
      t + (grow ? _tuning.growDelay : _tuning.shrinkDelay),
      (double s) => _rootHeight.retarget(
        s,
        _resizeTo,
        spring: grow ? _tuning.growSpring : _tuning.shrinkSpring,
      ),
      slot: _resizeSlot,
    );
  }

  /// The progress of the morph at the time the motion was last advanced
  /// to: 0 is the button, 1 the menu.
  ///
  /// The opening spring overshoots, so the value briefly exceeds 1, and
  /// the closing one briefly dips below 0.
  double get progress => _progress.valueAt(now);

  /// Whether the menu is on screen, opening, open or closing.
  bool get isPresented => followed(_phase != _Phase.idle);

  /// Whether the menu is opening or open.
  bool get isOpen => followed(_phase == _Phase.opening);

  /// Whether the menu is closing.
  bool get isClosing => followed(_phase == _Phase.closing);

  /// Whether the menu is about to close: a row was chosen or a tap fell
  /// outside, and it still stands for the moment before its close starts.
  bool get isAboutToClose => isOpen && isScheduled(_closeSlot);

  /// Whether closing cards use the carrier's matched glass copy: from the
  /// close's kick on, the card's own glass leaves and its rows and the
  /// matched copy shrink with the carrier.
  bool get cardGlassTransferred => followed(
    !_fading &&
        isClosing &&
        _stack.isNotEmpty &&
        now >= _closeStart + _tuning.closeKickDelay,
  );

  /// Visibility of the matched card material during a whole-stack close: it
  /// follows the carrier spring, a context menu's as its [glassOpacity]
  /// follows the progress.
  ///
  /// A menu that [fadesInPlace] fades its cards' glass with its own.
  double get cardMaterialOpacity {
    if (fadesInPlace) return glassOpacity;
    if (!cardGlassTransferred) return 1;
    final carried = _cardContainer.valueAt(now);
    return drawsSource ? carried.clamp(0.0, 1.0) : _clearing(carried);
  }

  /// Whether a tap's release has scheduled the opening and the menu is
  /// not on its way yet.
  ///
  /// A touch that lands anywhere in this window belongs to the menu, as
  /// on iOS: the menu follows it from its opening, and a release that came
  /// before then counts at the opening ([releaseEarlyTouch]).
  bool get isOpenPending => followed(_openPending);

  /// Whether the menu is not shown yet but a touch may open it: a finger
  /// held on the button, or a tap's opening pending.
  bool get isArming => followed(
    _phase == _Phase.idle && (_openPending || (_pointer?.fromButton ?? false)),
  );

  /// The frame of the open menu at the time the motion was last advanced
  /// to; its height follows resizes and submenu cards.
  Rect get menuRect => followed(_frame.rect);

  _MenuFrame? _frameMemo;

  // The frame at [now], made once and kept until a write drops it.
  _MenuFrame get _frame {
    if (_resting) return _MenuFrame(this, now);
    final memo = _frameMemo;
    if (memo != null && memo.time == now) return memo;
    return _frameMemo = _MenuFrame(this, now);
  }

  /// Declares the parts at rest from [t] as [Motion.restFrom] does; a
  /// part at rest answers its target from then on, so no frame is kept
  /// while they come to rest or after.
  @override
  void restFrom(double t) {
    _resting = true;
    try {
      super.restFrom(t);
    } finally {
      _resting = false;
      _frameMemo = null;
    }
  }

  // Parts come to rest one after another while the flex reads the frame.
  bool _resting = false;

  /// Runs every reaction of the law with the frame dropped before and
  /// after it: a reaction writes, and the reactions of the law's parts at
  /// the same time read what it wrote.
  @override
  VoidCallback at(double t, void Function(double t) action, {Object? slot}) =>
      super.at(t, (double s) {
        _frameMemo = null;
        action(s);
        _frameMemo = null;
      }, slot: slot);

  /// The swing at which a card's progress and the card container rest.
  /// NEAR: a card lands by up to 0.001 of its travel (0.25 pt on a 250 pt
  /// menu), looser than [MotionRest.length]; resting at 0.1 pt costs about
  /// five more frames of captured glass.
  static const double _cardRest = 1e-3;

  /// The visible rest ([MotionRest], NEAR) of the progresses that grow the
  /// menu, its corners and its cards out of the button: a swing below it
  /// moves no edge of the open menu by [MotionRest.length] and changes no
  /// fade by [MotionRest.opacity].
  double get _progressRest => math.min(
    MotionRest.opacity,
    MotionRest.scale(math.max(menuWidth, _rootHeight.target)),
  );

  Rect _frameAt(double t) {
    final h = _rootHeight.valueAt(t) + _stack.extra(t);
    var top = _down ? _anchor : _anchor - h;
    final maxBottom = _bounds.height - _padding.bottom;
    top = math.max(_padding.top, math.min(top, maxBottom - h));
    return Rect.fromLTWH(_left, top, menuWidth, h);
  }

  MotionValue<double> _ownCardProgress(Spring spring) => own(
    MotionValue<double>(0, spring: spring, restDistance: () => _cardRest),
  );

  MotionValue<double> _ownCardHeight(double height) => own(
    MotionValue<double>(
      height,
      spring: _tuning.growSpring,
      converter: MotionConverter.length,
    ),
  );

  void _disownCard(_Card card) {
    disown(card.progress);
    disown(card.height);
    disown(card.flex);
    _frameMemo = null;
  }

  double _cardFadeProgress(double t) => _phase == _Phase.idle
      ? 1
      : _progress.valueAt(_fading ? t : t + _tuning.fadeLead);

  /// The cards of the menu, the root list first.
  List<MenuCard> get cards => followed(_frame.cards);

  /// The scale of the button's press growth.
  double get pressScale => _press.scaleAt(now);

  /// The highlighted target of [highlightedCard] - under the finger, or
  /// the chosen one while the menu closes.
  int? get highlighted => followed(_highlighted);

  /// Whether the held button's finger is sliding through the menu.
  bool get isSliding => followed(_pointer?.openedByHold ?? false);

  /// The card [highlighted] belongs to, 0 for the root list.
  int get highlightedCard => followed(_highlightCard);

  /// The glow under a finger on the menu, centered in the motion's
  /// coordinates, or null while it does not show.
  GlassTouchGlow? get touchGlow => _touchGlow.glow;

  /// [touchGlow] on the root list: while a card is on top, the finger lights
  /// the card.
  GlassTouchGlow? get rootGlow => followed(topCard == 0 ? touchGlow : null);

  /// [touchGlow] on card [index], in the card's own coordinates, while it is
  /// the top card.
  GlassTouchGlow? cardGlow(int index) {
    final glow = touchGlow;
    if (glow == null || index == 0 || index != topCard) return null;
    return GlassTouchGlow(
      wash: glow.wash,
      center:
          _unflexed(glow.center) -
          _stack.frame(_stack.all[index - 1], menuRect, now).topLeft,
      sigma: glow.sigma,
      spot: glow.spot,
    );
  }

  /// The flex of card [index] under a finger: the shift of its center and the
  /// growth of its width and height.
  ///
  /// Its content rides it 1:1.
  MenuFlexShape cardFlex(int index) => _stack.flex(index, menuRect, now);

  void _emit(MenuEvent event) => onEvent?.call(event);

  /// The opacity of the menu content.
  double get contentOpacity => _contentOpacityAt(now);

  /// The blur radius of the menu content, in logical pixels on screen;
  /// none while the menu [fadesInPlace]. A context menu's shrinks with its
  /// content.
  double get contentBlur => fadesInPlace
      ? 0
      : math.max(
          0,
          _tuning.contentBlur *
                  (1 - progress) *
                  (_fillsShape ? contentScale : 1) +
              _tuning.contentKickBlur * _relativeKick,
        );

  /// The blur radius of the last of [cards], in logical pixels on screen.
  ///
  /// The card of a submenu takes the title of its row over and gives it back,
  /// so it is as blurred as the row ([contentBlur]) while it lies on it. One
  /// that stands open is sharp, also while the whole menu closes, as UIKit's.
  /// NEAR: the way between the two. With no submenu open it is the root list's
  /// [contentBlur].
  double get cardBlur {
    final cards = this.cards;
    if (cards.length < 2) return contentBlur;
    return contentBlur * (1 - cards.last.progress.clamp(0.0, 1.0));
  }

  /// The scale of the menu content relative to its final size.
  ///
  /// Closing cards use their measured container; a context menu's content
  /// covers the menu's shape; other content follows the shape's scale plus its
  /// kick.
  ///
  /// The content is placed by [contentRect] at this scale, times
  /// [contentStretch] along each axis. Root rows clip to [menuBlob];
  /// each submenu clips its rows independently.
  double get contentScale {
    final _ = now;
    if (!_cardContainerActive) return _contentScale(_frame.unflexedBlob);
    final end = (_tuning.cardContainerEndWidth / menuWidth).clamp(
      0.0,
      1.0,
    );
    return end + (1 - end) * _cardContainer.valueAt(now);
  }

  /// The frame of the menu content at [contentScale].
  ///
  /// Closing cards contract about the button's center; other content rides
  /// [menuBlob], a context menu's from the shape's top left corner.
  ///
  /// A menu taller than it is wide keeps its first row on the shape's top
  /// edge, like a list scrolled to its start, and grows below it; a menu
  /// as wide as it is tall or wider is centered on the shape.
  ///
  /// While a finger flexes the open menu, the frame is stretched with the
  /// shape by [contentStretch].
  Rect get contentRect {
    final _ = now;
    final rect = _contentRectUnflexed;
    final stretch = _stretch;
    if (stretch == null) return rect;
    return stretchRect(rect, stretch);
  }

  /// The opacity of the button's look inside the button shape; of the
  /// source, glass and look, while the menu [fadesInPlace].
  double get buttonLookOpacity {
    if (fadesInPlace) return _sourceShownNow;
    return 1 -
        Ramp.fraction(
          _leadingProgress,
          _tuning.lookFadeStart,
          _tuning.lookFadeEnd,
        );
  }

  /// The blur radius of the button's look.
  double get buttonLookBlur =>
      fadesInPlace ? 0 : _tuning.crossfadeBlur * progress.clamp(0.0, 1.0);

  /// The horizontal stretch of the button's look relative to the button
  /// shape's scale.
  double get buttonLookStretch =>
      fadesInPlace ? 1 : 1 + _tuning.lookStretch * progress.clamp(0.0, 1.0);

  double get _relativeKick {
    final height = menuRect.height;
    return height > 0 && !_fading ? menuKick / height : 0;
  }

  /// The progress at which what shows at [from] as the menu closes has faded
  /// out: [end] for the open menu, and for one still on its way as far below
  /// where it turned as that fade takes for [from].
  double _closeEnd(double end, {required double from}) =>
      math.max(0, math.min(end, _closeProgress - from * (1 - end)));

  /// The fusion radius: the standard deviation, in pixels, of the
  /// Gaussian blur UIKit applies to the distance field of [menuBlob] and
  /// [buttonBlob] to fuse them into one silhouette; 0 when they are
  /// drawn as their plain union.
  ///
  /// Every open and every close starts its own envelope
  /// ([MenuTuning.fusionEnvelope]); the radius is the largest of the
  /// envelopes still running, limited to
  /// [MenuTuning.fusionRadius], so a reversal never makes it jump.
  double get fusionRadius => _fusions.radiusAt(now);

  /// The silhouette of [rootBlob] and [buttonBlob] fused at [fusionRadius]
  /// ([MenuFusion.silhouette]), in the motion's coordinates.
  ///
  /// Below 1 pixel it is the exact plain union of the two; null only while
  /// idle. Its field is computed when a renderer first reads it.
  GlassOutline? get silhouette {
    final _ = now;
    if (_phase == _Phase.idle) return null;
    if (!drawsSource) return unionOutline([rootBlob.rrect]);
    return _fusion.silhouette(rootBlob.rrect, buttonBlob.rrect, fusionRadius);
  }

  /// Whether the menu and its source draw as one [silhouette] this frame:
  /// [fusionRadius] blurs them enough to move an edge.
  bool get fused => fusionRadius >= MenuFusion.minimumRadius;

  /// The glass body of the root menu this frame, in the motion's
  /// coordinates: the [silhouette] while [fused]; else the rounded rect
  /// `shape` of [rootBlob] alone (a null `outline`) when no source is
  /// drawn, the menu covers it or the two fade in place
  /// ([fadesInPlace]); else the plain union of the menu and [buttonBlob]
  /// as the `outline`.
  MenuBody get rootBody {
    final root = rootBlob.rrect;
    if (fused) return MenuBody(shape: root, outline: silhouette);
    final source = drawsSource && !fadesInPlace ? buttonBlob.rrect : null;
    if (source == null || encloses(root, source)) {
      return MenuBody(shape: root);
    }
    return MenuBody(shape: root, outline: unionOutline([root, source]));
  }

  /// The vertical kick of the menu shape, positive toward the side the
  /// menu opens to.
  double get menuKick => followed(_frame.menuKick);

  /// The vertical kick of the button shape, positive toward the side the
  /// menu opens to.
  double get buttonKick => followed(_frame.buttonKick);

  /// The menu shape: grows out of the button into the menu; stands at the
  /// menu's frame while it [fadesInPlace].
  MenuBlob get menuBlob => followed(_frame.menuBlob);

  /// The menu shape without the flex (`from`) and with it (`to`), or null
  /// while nothing flexes it. The content and the hit testing follow the
  /// one affine map that takes `from` onto `to`.
  MenuStretch? get _stretch => _frame.stretch;

  /// How much the flex of the open menu stretches its content along each axis
  /// on top of [contentScale]: the content fills the flexed [menuBlob] as it
  /// fills the shape without the flex, the one stretch, about the same anchor
  /// and with the same shift as the shape's, so rows, icons, the highlight,
  /// headers and submenu cards ride the shape 1:1 while a finger stretches and
  /// pulses it.
  ///
  /// (1, 1) while nothing flexes the menu.
  ///
  /// The flex keeps the shape a rectangle, so the map is exact for its
  /// frame; the corners keep their radius while the content in them
  /// stretches by at most a few percent (NEAR).
  Offset get contentStretch => followed(stretchScale(_stretch));

  /// The top submenu card without the flex (`from`) and with it (`to`), or
  /// null while no card is on top or nothing flexes it.
  MenuStretch? get _cardStretch => _frame.cardStretch;

  /// The root list's glass shape, scaled about its top center by
  /// [MenuTuning.parentScale] per open card, independently of the vessel
  /// that holds the whole stack; [menuBlob] while no card is open.
  MenuBlob get rootBlob => followed(_frame.rootBlob);

  /// The button shape: shrinks into the menu; stands at the source's
  /// frame, scaled by its press alone, while the menu [fadesInPlace].
  MenuBlob get buttonBlob => followed(_buttonBlobOf(_frame));

  /// Whether something besides the parts keeps the motion awake: a close
  /// under way, or the fusion of the open menu still turning.
  ///
  /// A finger resting on the menu or its button does not keep it awake once
  /// the glow under it has faded in: its next move or release wakes it.
  @override
  bool get holds => switch (_phase) {
    _Phase.closing => true,
    _Phase.opening => !_fusionAtRest(now),
    _Phase.idle => false,
  };

  /// The motion time of the next pending event while a finger rests and
  /// nothing else moves, or null otherwise.
  ///
  /// Until that time every frame shows the same picture, so the clock
  /// driving the motion may doze until then instead of advancing it. The
  /// reactions to a release come due within a few frames, which keep
  /// coming, so a test's `pumpAndSettle` still sees them through.
  @override
  double? get wakeTime => _pointer != null ? super.wakeTime : null;

  /// The target at [position] on the top card, or null.
  ///
  /// [position] is where the target shows: the hit testing follows the
  /// content through the flex ([contentStretch]).
  int? rowAt(Offset position) => followed(_hitAt(position).target);

  /// Where target [index] of the top card shows, through the card's scroll
  /// and the flex: the box a finger at any point of it hits ([rowAt]), for the
  /// keyboard focus, the mouse and accessibility.
  ///
  /// Null while the menu is not open or the top card has no such target.
  Rect? targetRect(int index) {
    final _ = now;
    if (_phase != _Phase.opening) return null;
    final top = topCard;
    final targets = _stack.layoutOf(top).targets;
    if (index < 0 || index >= targets.length) return null;
    final target = targets[index];
    final frame = menuRect;
    final origin = top == 0
        ? frame.topLeft
        : frame.topLeft + cards[top].rect.topLeft;
    final scrolled = target.kind == MenuTargetKind.back
        ? 0.0
        : _stack.scrollOf(top);
    final rect = target.rect.shift(origin - Offset(0, scrolled));
    return Rect.fromPoints(_flexed(rect.topLeft), _flexed(rect.bottomRight));
  }

  /// Where [position], where it shows through the flex, lies on the open
  /// menu, or null while the menu is not open.
  MenuArea? areaAt(Offset position) {
    final _ = now;
    if (_phase != _Phase.opening) return null;
    if (_onWidgetRow(position)) return MenuArea.widgetRow;
    if (_hitAt(position).beside) return MenuArea.beside;
    return _onMenu(position) ? MenuArea.list : MenuArea.off;
  }

  ({int? target, bool beside}) _hitAt(Offset shown) {
    final position = _unflexed(shown);
    if (_phase == _Phase.idle) return (target: null, beside: false);
    final frame = menuRect;
    if (!frame.contains(position)) return (target: null, beside: false);
    final local = position - frame.topLeft;
    final top = topCard;
    if (top > 0) {
      final card = cards[top];
      if (!card.rect.contains(local)) return (target: null, beside: true);
      return (
        target: card.layout.targetAt(
          _stack.contentAt(top, local - card.rect.topLeft),
        ),
        beside: false,
      );
    }
    return (
      target: _root.targetAt(_stack.contentAt(0, local)),
      beside: false,
    );
  }

  /// Opens the menu at time [t].
  ///
  /// [sourceScale] is the button's scale at that moment, which sizes the
  /// frame the menu aligns to; it defaults to the current press scale.
  @override
  void open(double t, {double? sourceScale}) {
    _take(t);
    _open(t, sourceScale: sourceScale);
  }

  /// Where the menu stands: shown once its open has come to rest, leaving
  /// from its close until the source's shape is back
  /// ([MenuTuning.sourceReturnTolerance]), or, for a menu without a source
  /// shape, until nothing of it moves.
  @override
  PresenceStatus get presence => followed(switch (_phase) {
    _Phase.opening => PresenceStatus.of(
      shown: true,
      settled: _progress.restsAt(now),
    ),
    _Phase.closing => PresenceStatus.leaving,
    _Phase.idle => PresenceStatus.of(
      shown: false,
      settled: _returned || isSettled,
    ),
  });

  /// Closes the menu at time [t], or drops an opening still pending
  /// ([isOpenPending]); a menu already on its way out keeps going.
  @override
  bool leave(double t) {
    if (_phase == _Phase.opening || _openPending) close(t);
    return presence != PresenceStatus.hidden;
  }

  /// Closes the menu at time [t] as the page it opened from goes, and what it
  /// grew out of with it.
  ///
  /// The open menu of a bar's capsule ([MenuCapsuleSource]) is gone at once,
  /// under Reduce Motion too: iOS 27.3 has it off the screen in the first frame
  /// of a push or a pop, the bar's button in its place again (measured on the
  /// simulator, the navigation bar's and the toolbar's). Any other fades out
  /// where it stands ([fadesInPlace]) and its source comes back in the page by
  /// as much ([sourceShown]). The view a context menu holds is there at once
  /// where its preview still lies over it: both are the same picture. A menu
  /// still on its way closes back into its source, a bar's too, and so does one
  /// whose row was chosen: at once, where it was to close a moment later
  /// ([isAboutToClose]), as a page that its row opens and the close set out
  /// together on iOS 27.3.
  ///
  /// NEAR: what UIKit does with the open menu of a button in the page, and with
  /// one that still opens, is not measured; the fade is the measured one under
  /// Reduce Motion.
  @override
  bool leaveWithPage(double t) {
    advance(t);
    if (isOpenInFull && !isAboutToClose) {
      if (_source is MenuCapsuleSource) {
        goneWithPlace(t);
        return false;
      }
      if (!_fading) _sourceFade.snap(t, 0);
      _fading = _leftWithPage = true;
      _sourceShows = _attachment != null && _shift == Offset.zero;
    }
    return leave(t);
  }

  /// Closes the menu at time [t].
  void close(double t) {
    changed();
    if (_phase == _Phase.idle) _fusion.settle();
    _opensAt = null;
    unscheduleAll();
    _press.unscheduleAll();
    _flex.unscheduleAll();
    for (final card in _stack.all) {
      card.flex.unscheduleAll();
    }
    _pointer = null;
    advance(t);
    // The menu follows a finger still down on the source no more.
    _press.release(t);
    _close(t);
  }

  /// Chooses target [index] of the top card at time [t] as a release on
  /// it would.
  void select(double t, int index) {
    _take(t);
    if (_phase != _Phase.opening) return;
    final card = topCard;
    if (index < 0 || index >= _stack.layoutOf(card).targets.length) return;
    _select(t, card, index);
  }

  /// Highlights target [index] of the top card at time [t], as a finger
  /// or the keyboard would; null clears the highlight.
  void highlight(double t, int? index) {
    _take(t);
    if (_phase != _Phase.opening) return;
    _setHighlight(index, topCard);
  }

  /// Sends the top submenu card back into its row at time [t]; returns
  /// whether there was one.
  bool back(double t) {
    _take(t);
    if (_phase != _Phase.opening || topCard == 0) return false;
    _back(t);
    return true;
  }

  /// Opens the card of submenu target [index] of the top card at time [t],
  /// as a finger resting on its row does.
  void openCard(double t, int index) {
    _take(t);
    if (_phase != _Phase.opening) return;
    _openCard(t, topCard, index);
  }

  /// Opens the menu at time [t] under the finger that has held its source and
  /// rests at [position]: the one the motion follows from its touch on the
  /// source, or, when it follows none (a context menu's view, which it does not
  /// press), a new one.
  ///
  /// The finger then slides onto a row and chooses it on release, and a release
  /// before it left the source keeps the menu open. Under a context menu it
  /// pulls the preview ([previewPull]) and leaves the menu still.
  void holdOpen(double t, Offset position) {
    _take(t);
    if (_phase == _Phase.opening) return;
    final pointer = _pointer ??= _sourcePointer(position);
    if (!pointer.fromButton) return;
    pointer.position = position;
    pointer.openedByHold = true;
    _open(t);
  }

  /// A finger touched down at [position].
  void pointerDown(double t, Offset position) {
    _take(t);
    if (_pointer != null) return;
    if (areaAt(position) case final area?) {
      final pointer = _pointer = _Pointer(
        fromButton: false,
        position: position,
        touchesTopList: area == MenuArea.list,
        pullsPreview: area == MenuArea.off && onPreview(position),
      );
      if (!pointer.touchesTopList) return;
      _touchGlow.pointerDown(t, position);
      if (!_reduced) (pointer.flex = _topFlex).down(t, position);
      return;
    }
    if (_openPending) {
      _pointer = _Pointer(
        fromButton: false,
        position: position,
      );
      return;
    }
    if (!_tuning.reach.hitRect(_source.body).contains(position)) return;
    _pointer = _sourcePointer(position)..holdsAt = t + _tuning.holdDuration;
    _press.pointerDown(t, position - _source.shape.topLeft);
  }

  // A finger on the held view of a context menu rests beside the list, not on
  // it: it pulls the preview and leaves the menu alone.
  _Pointer _sourcePointer(Offset position) => _Pointer(
    fromButton: true,
    position: position,
    touchesTopList: drawsSource,
    pullsPreview: !drawsSource,
  );

  /// The finger moved to [position].
  void pointerMove(double t, Offset position) {
    _take(t);
    final pointer = _pointer;
    if (pointer == null) return;
    final previous = pointer.position;
    pointer.position = position;
    if (pointer.fromButton && !_holdArea.contains(position)) {
      pointer.leftButton = true;
    }
    if (_phase != _Phase.opening) return;
    if (pointer.pullTo(position) case final travel? when !_onMenu(position)) {
      _pull.retarget(
        t,
        MenuTuning.previewPull(travel, side: _side),
        spring: MenuTuning.previewFollowSpring,
      );
    }
    if (!pointer.touchesTopList) return;
    // A finger that held the menu open lights it once it moves (device:
    // none under a still hold).
    if (_touchGlow.isDown) {
      _touchGlow.pointerMove(t, position);
    } else {
      _touchGlow.pointerDown(t, position);
    }
    if (!_reduced) {
      final flex = pointer.flex ??= _topFlex;
      if (!flex.isTouched) flex.down(t, previous);
      flex.move(t, position);
    }
    _frameMemo = null;
  }

  /// The finger lifted.
  void pointerUp(double t) {
    _take(t);
    final pointer = _pointer;
    _pointer = null;
    if (pointer == null) return;
    _relax(t);
    if (pointer.fromButton) _letGo(t);
  }

  // The finger that would have held the menu open is gone.
  void _letGo(double t) {
    _press.release(t);
    if (_phase == _Phase.idle) _fusion.settle();
  }

  /// Closes the menu as a finger lifted off it at time [t] does: after
  /// [MenuTuning.dismissDelay].
  void closeAfterRelease(double t) {
    _take(t);
    _closeAt(t + _tuning.dismissDelay);
  }

  /// Sends the top submenu card back into its row as a finger lifted on
  /// the list beside it at time [t] does: after [MenuTuning.backDelay].
  void backAfterRelease(double t) {
    _take(t);
    at(t + _tuning.backDelay, _back);
  }

  /// Takes the release, at time [t] and [position], of a touch made while the
  /// menu waits to open ([isOpenPending]), which is the menu's as on iOS.
  ///
  /// A release before the opening counts there: on an action row it chooses
  /// that row [MenuTuning.actionDelay] after the opening, and closes the menu
  /// [MenuTuning.earlyCloseDelay] after it; off the menu it only closes it.
  /// One after the opening does what a finger lifted there does: it chooses the
  /// row, or closes the menu from off it.
  void releaseEarlyTouch(double t, Offset position) {
    _take(t);
    if (_openPending) {
      _earlyRelease = (t: t, position: position);
      return;
    }
    if (_phase != _Phase.opening) return;
    if (rowAt(position) case final row?) return _select(t, topCard, row);
    _setHighlight(null, _highlightCard);
    if (!_onMenu(position)) _closeAt(t + _tuning.dismissDelay);
  }

  /// Opens the menu as a tap released on the source at [t] does: after
  /// [MenuTuning.tapOpenDelay], and [MenuTuning.barItemTapLag] more from a bar
  /// item.
  ///
  /// For a host whose source's tap opens the menu, which the source's own
  /// control decides.
  void openAfterTap(double t) {
    _take(t);
    if (_phase == _Phase.opening || _openPending) return;
    final opens = _opensAt = t + _tapOpenDelay;
    at(opens, _open);
  }

  /// The touch was cancelled.
  void pointerCancel(double t) {
    _take(t);
    final pointer = _pointer;
    _pointer = null;
    if (pointer == null) return;
    _relax(t);
    if (_phase == _Phase.opening) _setHighlight(null, _highlightCard);
    if (pointer.fromButton) _letGo(t);
  }

  void _dropChosenCard() => unschedule(_cardSlot);

  // Drops what the menu has yet to do on its way: a close, a step of its size.
  void _dropAll() => const [
    _closeSlot,
    _cardSlot,
    _radiusSlot,
    _resizeSlot,
    _containerSlot,
    _closeKickSlot,
    _sourceSlot,
  ].forEach(unschedule);

  // A command advances to its time and tells the selections it may have
  // changed what they read, the flags of the layout and the highlight
  // included.
  void _take(double t) {
    advance(t);
    _frameMemo = null;
    changed();
  }

  @override
  void didAdvance(double t) {
    _frameMemo = null;
    _stack.dropGone(t);
    // A menu opened again on its way out carries its cards until they are
    // back in their rows; then it is a menu of its root list again.
    if (_phase == _Phase.opening &&
        _cardContainerActive &&
        _stack.isEmpty &&
        _cardContainer.restsAt(t)) {
      _cardContainerActive = false;
    }
    if (_phase == _Phase.closing && !isScheduled(_sourceSlot)) {
      if (_sourceReturned(t)) {
        _returned = true;
        _cutShort(t);
        _end(t);
      } else if (_progress.restsAt(t) &&
          _sourceFade.restsAt(t) &&
          _kicks.isAtRest &&
          _fusionAtRest(t) &&
          _dim.restsAt(t)) {
        _end(t);
      }
    }
    _frameMemo = null;
    if (drawsSource) _prefetchSilhouette();
  }

  /// The final frame of a menu of [size] opened from a button whose frame
  /// at its current scale is [button], inside [bounds] minus [padding].
  ///
  /// The menu opens downward with its top on the button's top when the
  /// button's center is in the upper half of the safe area, and upward with its
  /// bottom on the button's bottom otherwise. It is centered on the button
  /// when that keeps [edgeMargin] from the safe area's sides, and aligns
  /// with the button's nearer edge otherwise; the result is then clamped
  /// into the safe area.
  static MenuPlacement place({
    required Rect button,
    required Size size,
    required Size bounds,
    EdgeInsets padding = EdgeInsets.zero,
    double edgeMargin = MenuTuning.defaultEdgeMargin,
  }) {
    final down =
        button.center.dy <= (padding.top + bounds.height - padding.bottom) / 2;
    final minLeft = padding.left;
    final maxRight = bounds.width - padding.right;
    var left = button.center.dx - size.width / 2;
    if (left < minLeft + edgeMargin ||
        left + size.width > maxRight - edgeMargin) {
      left = button.center.dx < bounds.width / 2
          ? button.left
          : button.right - size.width;
    }
    left = math.max(minLeft, math.min(left, maxRight - size.width));
    var top = down ? button.top : button.bottom - size.height;
    final maxBottom = bounds.height - padding.bottom;
    top = math.max(padding.top, math.min(top, maxBottom - size.height));
    return MenuPlacement(
      rect: Rect.fromLTWH(left, top, size.width, size.height),
      down: down,
    );
  }

  static Rect _roomOf(
    MenuAttachment attachment,
    Size bounds,
    EdgeInsets padding,
  ) => padding.deflateRect(Offset.zero & bounds).deflate(attachment.margin);

  /// The final frame of a context menu of [size] attached to
  /// [attachment] inside [bounds] minus [padding], whether it stands below
  /// the preview, and how far the preview moves with it.
  ///
  /// The menu stands [MenuAttachment.gap] below the preview when the
  /// preview, its accessory and the menu fit inside the safe area minus
  /// [MenuAttachment.margin] that way, above it when they fit that
  /// way, and below it otherwise, the preview and the menu then shifting
  /// together. A preview that hangs over the foot of that room comes up into it
  /// first, and no farther where the menu fits above it there, as on the iOS
  /// 27.3 simulator. A preview with an accessory above it has no menu there:
  /// the column shifts instead. If their whole column cannot fit, the preview,
  /// or its accessory, stays inside the safe top and the menu overlaps the
  /// preview at the safe bottom. Across, the menu centers on the preview when
  /// that keeps [edgeMargin] from the safe area and aligns with the preview's
  /// nearer edge otherwise; a preview that leaves the safe area moves back
  /// into it.
  static MenuPlacement placeAttached({
    required MenuAttachment attachment,
    required Size size,
    required Size bounds,
    EdgeInsets padding = EdgeInsets.zero,
    double edgeMargin = MenuTuning.defaultEdgeMargin,
  }) {
    final preview = attachment.preview;
    final gap = attachment.gap;
    final Rect(:left, :top, :right, :bottom) = _roomOf(
      attachment,
      bounds,
      padding,
    );
    final columnTop = preview.top - attachment.accessory;
    final below = preview.bottom + gap + size.height;
    final intoRoom = math.min<double>(0, bottom - preview.bottom);
    final above = preview.top + intoRoom - gap - size.height;
    var down = true;
    var dy = 0.0;
    if (columnTop >= top && below <= bottom) {
      down = true;
    } else if (attachment.accessory == 0 && above >= top) {
      down = false;
      dy = intoRoom;
    } else {
      dy = math.min(0, bottom - below);
      if (columnTop + dy < top) dy = top - columnTop;
    }
    var dx = 0.0;
    if (preview.right > right) dx = right - preview.right;
    if (preview.left + dx < left) dx = left - preview.left;
    final shifted = preview.shift(Offset(dx, dy));
    var x = shifted.center.dx - size.width / 2;
    final minLeft = padding.left + edgeMargin;
    final maxRight = bounds.width - padding.right - edgeMargin;
    if (x < minLeft || x + size.width > maxRight) {
      x = shifted.center.dx < bounds.width / 2
          ? shifted.left
          : shifted.right - size.width;
    }
    x = math.max(left, math.min(x, right - size.width));
    final y = down
        ? math.min(shifted.bottom + gap, bottom - size.height)
        : shifted.top - gap - size.height;
    return MenuPlacement(
      rect: Rect.fromLTWH(x, y, size.width, size.height),
      down: down,
      shift: Offset(dx, dy),
    );
  }

  // Its close, short of its rest, is over.
  void _cutShort(double t) {
    _fusions.clear();
    _fusion.settle();
    _progress.snap(t, 0);
  }

  // The menu is off the screen at [t]: its next opening is a new one, and what
  // only it showed moves no more, or its presentation would wait for that.
  void _end(double t) {
    _phase = _Phase.idle;
    _comesIn = false;
    _sourceFade.snap(t, 1);
    _dropAll();
    _setHighlight(null, 0);
    _stack.clear();
    _cardContainerActive = false;
    scrollOffset = 0;
    _kicks.rest();
    _flex.rest(t);
    _touchGlow.rest(t);
    _pull.snap(t, Offset.zero);
    _rootHeight.snap(t, _visibleRoot(_root));
  }

  void _open(double t, {double? sourceScale, bool? reduced}) {
    _opensAt = null;
    _returned = false;
    if (_phase == _Phase.opening) return;
    final fresh = _phase == _Phase.idle;
    // One that comes back as it goes with its page fades in as it faded out.
    if (fresh) _leftWithPage = false;
    if (!_leftWithPage) _sourceShows = false;
    final opacity = fresh ? 0.0 : _contentOpacityAt(t);
    if (fresh) {
      if (!(_opens?.call() ?? true)) {
        _pointer = null;
        _letGo(t);
        return;
      }
      _reduced = reduced ?? traits.reduceMotion;
      _fading = _reduced && _tuning.reduced.open != null;
      _place(sourceScale ?? _press.scaleAt(t));
      _hangs = _frameAt(t).height > menuWidth;
      _radiusFrom = _tuning.openingRadius;
    } else {
      _sourceScale = sourceScale ?? _sourceScaleAt(t);
      _radiusFrom = _closingRadius(_progress.valueAt(t));
      // A menu opened again on its way out opens on its root list: its
      // submenu cards go back into their rows.
      while (_stack.back(t) != null) {}
      _setHighlight(null, 0);
    }
    _phase = _Phase.opening;
    if (_tuning.dim case final dim?) {
      _dim.retarget(t, 1, spring: dim.openSpring, delay: dim.openDelay);
    }
    if (fresh) {
      _cardContainerActive = false;
      _cardContainer.snap(t, 1);
    } else if (_cardContainerActive) {
      _cardContainer.retarget(t, 1, spring: _openSpring);
    }
    final p = _cardFadeProgress(t);
    _cardFade = Ramp(from: fresh ? 1 : _cardFade.at(p), start: p);
    unschedule(_containerSlot);
    unschedule(_closeKickSlot);
    unschedule(_sourceSlot);
    if (_fading) {
      final comesOn = _tuning.reduced.open;
      if (comesOn != null) _comeIn(t);
      _progress.retarget(t, 1, spring: comesOn ?? _tuning.openSpring);
      _sourceFade.retarget(t, 0, spring: _tuning.reduced.close);
      _radius.snap(t, 1);
      unschedule(_radiusSlot);
    } else {
      if (_tuning.morph.fuses && drawsSource) {
        _fusions.start(t, opening: true);
      }
      _kicks.open(t);
      _progress.retarget(t, 1, spring: _openSpring);
      _fadeIn(t, from: opacity, fresh: fresh);
      _radius.snap(t, 0);
      at(
        t + _tuning.radiusDelay,
        (double s) => _radius.retarget(s, 1, spring: _openSpring),
        slot: _radiusSlot,
      );
    }
    _frameMemo = null;
    _takeEarlyTouch(t);
  }

  // The progress of a menu that fades in place, taken over at [t] by the way it
  // turns to: as present as it is and as fast, on the square of its progress as
  // it comes in and on the progress itself as it goes.
  void _comeIn(double t) {
    if (_comesIn) return;
    _comesIn = true;
    final root = math.sqrt(math.max<double>(0, _progress.valueAt(t)));
    _progress.setPresentation(
      t,
      root,
      velocity: root > 0 ? _progress.velocityAt(t) / (2 * root) : 0,
    );
  }

  void _goOut(double t) {
    if (!_comesIn) return;
    _comesIn = false;
    final p = _progress.valueAt(t);
    _progress.setPresentation(
      t,
      p * p,
      velocity: 2 * p * _progress.velocityAt(t),
    );
  }

  void _closeAt(double t) {
    if (!isScheduled(_closeSlot)) at(t, _close, slot: _closeSlot);
  }

  void _close(double t) {
    if (_phase != _Phase.opening) return;
    // In full the shape is as tall as the content, which lies in it either way.
    final inFull = _progress.valueAt(t) >= _openedProgress;
    if (inFull) _hangs = _frameAt(t).height > menuWidth;
    _closedFrom = inFull || _fading ? null : _source;
    final opacity = _contentOpacityAt(t);
    _closeRadius = _openingRadius(t);
    _closeProgress = _progress.valueAt(t);
    _closeStart = t;
    _closeSource = _sourceScale;
    _closeLive = _press.scaleAt(t);
    unschedule(_radiusSlot);
    unschedule(_resizeSlot);
    unschedule(_cardSlot);
    _phase = _Phase.closing;
    if (_tuning.dim case final dim?) {
      _dim.retarget(t, 0, spring: dim.closeSpring, delay: dim.closeDelay);
    }
    // Both ways out let the finger go only once the progress has left its rest:
    // the release advances the motion, which would find the close over.
    // A morph that has not run in full closes as it opened: the faded frame
    // stands at full size, where the morph would jump to it.
    if (_fading || _reduced && inFull) {
      _fading = true;
      final card = _cardFade.at(_cardFadeProgress(t));
      _goOut(t);
      _cardFade = Ramp(
        from: card,
        to: 0,
        start: _cardFadeProgress(t),
        end: 0,
      );
      final reduced = _tuning.reduced;
      _progress.retarget(t, 0, spring: reduced.close);
      _sourceFade.retarget(t, 1, spring: reduced.open ?? reduced.close);
      _relax(t);
      _frameMemo = null;
      return;
    }
    if (_tuning.morph.fuses && drawsSource) {
      _fusions.start(t, opening: false);
    }
    _kicks.close(t);
    final p = _cardFadeProgress(t);
    final card = _cardFade.at(p);
    _cardFade = Ramp(
      from: card,
      to: 0,
      start: p,
      end: _closeEnd(_tuning.cardCloseFadeEnd, from: card),
    );
    _progress.retarget(t, 0, spring: _closeSpring);
    _relax(t);
    _fadeOut(t, from: opacity);
    if (_stack.isNotEmpty && !_cardContainerActive) {
      _cardContainerActive = true;
      _cardContainer.snap(t, 1);
    }
    if (_cardContainerActive) {
      at(
        t + _tuning.cardContainerDelay,
        (double s) =>
            _cardContainer.retarget(s, 0, spring: _tuning.cardContainerSpring),
        slot: _containerSlot,
      );
    }
    _frameMemo = null;
    if (!_tuning.morph.kicks) return;
    at(t + _tuning.closeKickDelay, _kicks.strike, slot: _closeKickSlot);
  }
}

/// Package-internal members of [MenuMotion].
@internal
extension MenuMotionInternal on MenuMotion {
  /// How tall the root list and each card may be; what is taller scrolls.
  double get tallestCard => followed(_cap);

  /// Called as the menu opens, before it is placed: a host lays it out for its
  /// source where that is by now, or answers false where it is not to open any
  /// more.
  set opens(bool Function()? value) => _opens = value;

  /// Whether the menu is open and no longer on its way there.
  bool get isOpenInFull =>
      isOpen && _progress.valueAt(now) >= MenuMotion._openedProgress;

  /// What the menu grew out of is [source] now, at time [t]: a capsule of a
  /// bar that took or lost items under the menu, or does so as it closes.
  ///
  /// Taken while the menu closes, so that it closes into the source as it is:
  /// at once by one that was open in full, as nothing of its source shows
  /// before then, and on the way back by one caught on its way, which sets out
  /// from what it came out of. A menu that fades in place shows its source
  /// where that is all along, so it takes it in every frame: a button that
  /// fades over to another place in its bar is there at once.
  void sourceChanged(double t, MenuSource source) {
    if (!followsSource) return;
    final rest = _progressRest;
    final way = _closeProgress - rest;
    _followSource(t, switch (_closedFrom) {
      final from? when way > 0 => from.toward(
        source,
        1 - ((_progress.valueAt(t) - rest) / way).clamp(0.0, 1.0),
      ),
      _ => source,
    }, to: source);
  }

  /// Whether [sourceChanged] is heard: the menu goes back into its source.
  bool get followsSource =>
      followed(_phase == _Phase.closing || _fading && drawsSource);

  /// The menu went off the screen at [t] with the place it stood in, as with a
  /// page that another covers, however far it was on its way.
  void goneWithPlace(double t) {
    advance(t);
    if (_phase == _Phase.idle) return;
    _returned = true;
    _dim.snap(t, 0);
    _cutShort(t);
    _end(t);
    _frameMemo = null;
  }

  /// Where the rows of the top card show, the open menu or the submenu over
  /// it: what cuts target [index], in the space of [MenuMotion.targetRect].
  ///
  /// The rows of a submenu card scroll under its header, which stands still.
  Rect targetClip(int index) {
    final _ = now;
    final top = topCard;
    final frame = menuRect;
    final rect = top == 0 ? frame : cards[top].rect.shift(frame.topLeft);
    final targets = _stack.layoutOf(top).targets;
    final header =
        index < targets.length && targets[index].kind == MenuTargetKind.back
        ? 0.0
        : _stack.headerOf(top);
    return Rect.fromPoints(
      _flexed(rect.topLeft + Offset(0, header)),
      _flexed(rect.bottomRight),
    );
  }

  /// The identity of card [index] of [cards]: a card opened where another was
  /// has its own.
  Object cardIdentity(int index) =>
      followed(index == 0 ? this : _stack.all[index - 1]);

  /// The cards on their way back into rows that another opened beside before
  /// they were there, by their identity ([cardIdentity]): only drawn, under the
  /// open card. The list goes along with the menu.
  List<Object> get leavingCards => followed(_stack.leaving);

  /// The card of [identity], one of [leavingCards], and the card it goes back
  /// into; null once it is there.
  ({MenuCard card, MenuCard parent})? leavingCard(Object identity) =>
      followed(_frame.leaving[identity]);

  /// How far the card of [identity] is scrolled, whether it is one of [cards]
  /// or of [leavingCards] ([scrollCard]).
  double scrollOf(Object identity) => followed(
    identical(identity, this) ? scrollOffset : (identity as _Card).scroll,
  );

  /// The flex of the card of [identity], one of [leavingCards].
  MenuFlexShape leavingFlex(Object identity) =>
      _stack.flexOf(identity as _Card, menuRect, now);

  /// The targets of the card of [identity], this for the root list, that cards
  /// grown out of it stand in for.
  Set<int> coveredTargets(Object identity) => followed(
    _stack.sourcesOn(identical(identity, this) ? null : identity as _Card),
  );

  /// How tall card [index] of [cards] shows once it stands open: its rows
  /// scroll where they are taller.
  double cardHeight(int index) => followed(
    index == 0
        ? visibleRootHeight
        : math.min(_stack.layoutOf(index).height, _cap),
  );

  /// Whether card [index] scrolls at the height it is going to: one still
  /// growing to take all of its rows is shorter than them on the way.
  bool cardScrolls(int index) =>
      followed(_stack.layoutOf(index).height > _cap + 0.5);

  /// The bottom of card [index]'s header, which stands still over the rows
  /// that scroll; 0 for the root list.
  double cardHeader(int index) => followed(_stack.headerOf(index));

  /// How far the root list hangs past the menu's top while the menu takes the
  /// height of other entries.
  double get rootShift => followed(_rootShift);

  /// Tells how far the card of [identity] is scrolled, as
  /// [MenuMotion.scrollOffset] does for the root list, and returns whether
  /// that moved its rows: a card that is gone hears nothing.
  bool scrollCard(Object identity, double offset) {
    final _ = now;
    if (identical(identity, this)) {
      if (scrollOffset == offset) return false;
      scrollOffset = offset;
      return true;
    }
    for (final card in _stack.all) {
      if (!identical(card, identity)) continue;
      if (card.scroll == offset) return false;
      card.scroll = offset;
      _frameMemo = null;
      return true;
    }
    return false;
  }

  /// Creates the motion of a menu on [tuning]; the other parameters are
  /// those of [MenuMotion.new].
  static MenuMotion create({
    required MenuSource source,
    required Size bounds,
    required MenuTuning tuning,
    int itemCount = 0,
    MenuLayout Function({required bool reversed})? layout,
    EdgeInsets padding = EdgeInsets.zero,
    GlassMenuMetrics metrics = GlassMenuMetrics.ios,
    MenuAttachment? attachment,
    void Function(MenuEvent event)? onEvent,
    MotionClock? clock,
  }) => MenuMotion._(
    source: source,
    bounds: bounds,
    itemCount: itemCount,
    layout: layout,
    padding: padding,
    metrics: metrics,
    tuning: tuning,
    attachment: attachment,
    onEvent: onEvent,
    clock: clock,
  );

  /// Whether the menu opens below the button; otherwise it opens above it
  /// and its content is reversed.
  bool get opensDown => followed(_down);

  /// What the flex's pulse channel ([MenuTuning.flexPulseSpring])
  /// last published: its value and its velocity per second of its own
  /// clock.
  ({double value, double velocity}) get flexPulse => _flex.pulse;

  /// [MenuMotion.menuRect] flexed by the finger on the menu, without the
  /// morph from the button: the frame the native menu's list takes.
  Rect get flexedMenuRect => followed(flexedRect(menuRect, _frame.flex));

  /// How far, in points, a finger that touched off the open menu travels
  /// before the menu closes under it, 18: the host recognizes it and calls
  /// [close].
  static double get outsideMoveClose => MenuTuning.outsideMoveClose;

  /// How far, in points, a finger on a context menu's preview travels before
  /// it pulls the preview and no longer taps it, 10.
  static double get previewPullSlop => MenuTuning.previewPullSlop;

  /// Whether a finger on a context menu's preview that moved by [travel] pulls
  /// the preview and no longer taps it.
  static bool pullsPreview(Offset travel) => MenuTuning.pullsPreview(travel);

  /// How far, in points, [position] is off the way from [from] to the menu, the
  /// menu itself included: nothing for a finger that goes straight to any part
  /// of it.
  ///
  /// NEAR: where iOS 27 draws that way is not measured.
  double offMenuWay(Offset from, Offset position) {
    final menu = menuRect;
    final by = position - from;
    var (near, far) = (1.0, double.infinity);
    for (final (at, step, low, high) in [
      (from.dx, by.dx, menu.left, menu.right),
      (from.dy, by.dy, menu.top, menu.bottom),
    ]) {
      if (step == 0) {
        if (at < low || at > high) far = double.negativeInfinity;
        continue;
      }
      final (a, b) = ((low - at) / step, (high - at) / step);
      near = math.max(near, math.min(a, b));
      far = math.min(far, math.max(a, b));
    }
    if (near <= far) return 0;
    final corners = [
      menu.topLeft,
      menu.topRight,
      menu.bottomRight,
      menu.bottomLeft,
    ];
    return [
      for (final (i, corner) in corners.indexed) ...[
        _distanceTo(position, from, corner),
        _distanceTo(position, corner, corners[(i + 1) % 4]),
      ],
    ].reduce(math.min);
  }

  static double _distanceTo(Offset point, Offset start, Offset end) {
    final line = end - start;
    final way = point - start;
    final along = line == Offset.zero
        ? 0.0
        : ((way.dx * line.dx + way.dy * line.dy) / line.distanceSquared).clamp(
            0.0,
            1.0,
          );
    return (way - line * along).distance;
  }

  /// Whether the finger that held the menu open has not left the source,
  /// or a context menu's preview, since: until it does, it chooses
  /// nothing.
  bool get holdsInPlace {
    final _ = now;
    final pointer = _pointer;
    return pointer != null && pointer.openedByHold && !pointer.leftButton;
  }

  /// Where a context menu stands beside a preview of [preferred] size, fitted
  /// into the safe area and centered on the [held] view, under an accessory
  /// [accessoryHeight] tall, or null for none.
  static MenuAttachment attachmentTo(
    Rect held, {
    required Size preferred,
    required double? accessoryHeight,
    required Size bounds,
    required EdgeInsets padding,
  }) {
    final above = accessoryHeight == null
        ? 0.0
        : accessoryHeight + MenuTuning.contextGap;
    final fitted = MenuAttachment.fitPreview(
      preferred: preferred,
      bounds: bounds,
      padding: padding,
      accessory: above,
    );
    return MenuAttachment(
      held: held,
      preview: Rect.fromCenter(
        center: held.center,
        width: fitted.width,
        height: fitted.height,
      ),
      accessory: above,
    );
  }

  /// The room the shown menu was laid out in is another at time [t], as with a
  /// window that turns: the menu stands at once where it would have opened
  /// there, out of [source] as that is by now and beside [attachment], and goes
  /// on from there, on its way or open.
  ///
  /// NEAR: nothing else animates in a step of the window on iOS; what it does
  /// with an open menu is not measured.
  void roomChanged(
    double t, {
    required MenuSource source,
    required Size bounds,
    required EdgeInsets padding,
    MenuAttachment? attachment,
  }) => _roomChanged(
    t,
    source: source,
    bounds: bounds,
    padding: padding,
    attachment: attachment,
  );

  /// The preview of an open context menu, or the accessory above it, was laid
  /// out at another size at time [t]: they and the menu stand by it at once.
  void attachedAgain(
    double t, {
    required Size preferred,
    required double? accessoryHeight,
  }) => _attachedAgain(
    t,
    preferred: preferred,
    accessoryHeight: accessoryHeight,
  );

  /// The room the preview of a context menu, its accessory and its menu stand
  /// in, or null without a preview.
  Rect? get attachedRoom => followed(switch (_attachment) {
    final attachment? => MenuMotion._roomOf(attachment, _bounds, _padding),
    null => null,
  });

  /// The held view was taken out of the menu, as by a drag: it shows by itself
  /// again from the close that follows on.
  void releaseSource() => _sourceShows = true;

  /// How present the preview of a context menu is: in full over an open menu
  /// and as the held view is once it is back there ([sourceOpacity]), unless
  /// that goes with its page.
  double get previewOpacity {
    final shown = progress.clamp(0.0, 1.0);
    return followed(
      _leftWithPage ? shown : 1 - (1 - shown) * (1 - sourceOpacity),
    );
  }

  /// How far the page has taken the held view of a context menu that goes with
  /// it: its preview goes along, over it.
  Offset get previewCarry => followed(switch (_attachment) {
    final attachment? when _leftWithPage =>
      _source.shape.center - attachment.held.center,
    _ => Offset.zero,
  });

  /// The index in [cards] of the card that takes the highlight and the
  /// choice: the newest one that is not on its way back.
  int get topCard => followed(_stack.top);

  /// Tells the motion which entries of its targets are the same row where a
  /// change of the layout gave them anew; equal ones unless told.
  set sameEntry(bool Function(Object? was, Object? now) same) =>
      _sameEntry = same;

  /// Where [target], which was the target [index] of a layout, stands in
  /// [layout] that took its place: at [index] where that is still the same row,
  /// else at the first that is; null where none is.
  int? indexOf(MenuLayout layout, MenuTarget target, int index) =>
      _indexOf(layout, target, index);

  /// The target [MenuMotion.highlighted] names, or null for none.
  MenuTarget? get highlightedTarget =>
      followed(_targetOf(_highlightCard, _highlighted));

  /// The measured behavior this motion reproduces.
  MenuTuning get tuning => _tuning;
}
