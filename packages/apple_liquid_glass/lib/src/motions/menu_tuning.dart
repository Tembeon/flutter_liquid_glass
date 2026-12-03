import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis/input.dart';
import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/src/motions/flex_interaction.dart';
import 'package:apple_liquid_glass/src/motions/flex_spec.dart';
import 'package:apple_liquid_glass/src/motions/menu_morph_spec.dart';
import 'package:apple_liquid_glass/src/motions/menu_values.dart';
import 'package:apple_liquid_glass/src/motions/touch_glow.dart';
import 'package:flutter/painting.dart';

/// The tuning of a glass button's menu, as measured on iOS 27.
///
/// Lengths are logical pixels, times seconds.
///
/// Fidelity: the morph springs come from UIKit ([MenuMorphSpec]). The
/// subject is a `UIButton` with a glass configuration whose menu is its
/// primary action. A value from another source says so on itself.
///
/// Fitted to recordings of an iPhone 16 Pro: the delays, kicks, fades and
/// metrics of the menu (menu-button passport, "Spec - progress and shapes",
/// "Spec - look and content" and "Spec - placement and triggers"), and the
/// submenu cards' springs, delays and card laws, from its menu list frames
/// and film (menu-api passport, "Measured").
class MenuTuning {
  /// Creates a tuning from explicit values.
  const MenuTuning({
    this.morph = MenuMorphSpec.standard,
    this.dim,
    this.reduced = MenuReducedMotion.tap,
    this.cornerRadius = 32,
    this.openingRadius = 195.4,
    this.radiusDelay = 0.098,
    this.sourceEndScale = 0.25,
    this.sourceTravel = 0.25,
    this.sourceReturnTolerance = 0.17,
    this.sourceReturnAfter = 0.4,
    this.capsuleAloneLanding = 2,
    this.capsuleSharedLanding = 3.33,
    this.capsuleHoldLanding = 8,
    this.crossfadeBlur = 4,
    this.fadeLead = 0.015,
    this.lookFadeStart = 0.07,
    this.lookFadeEnd = 0.42,
    this.lookStretch = 2.5,
    this.contentFadeStart = 0,
    this.contentFadeEnd = 1,
    this.contentCloseFadeEnd = 0.53,
    this.contentKickScale = 1.45,
    this.contentBlur = 8,
    this.contentKickBlur = 6,
    this.tapOpenDelay = 0.089,
    this.holdDuration = 0.22,
    this.reach = glassButtonReach,
    this.dismissDelay = 0.059,
    this.earlyCloseDelay = 0.016,
    this.actionDelay = 0.016,
    this.pressDelay = 0.015,
    this.sourceRelax = 0.05,
    this.openKickSpring = const Spring.response(0.2048, dampingRatio: 0.651),
    this.openKickGain = 4.229,
    this.closeKickSpring = const Spring.response(0.3396, dampingRatio: 0.8425),
    this.closeKickImpulse = 1450,
    this.closeKickDelay = 0.012,
    this.closeKickReach = 31.7,
    this.sourceKickSpring = const Spring.response(0.3102, dampingRatio: 0.6335),
    this.sourceKickGain = 2.02,
    this.edgeMargin = defaultEdgeMargin,
    this.glowDiameter = 160,
    this.glowRiseLag = 0.03,
    this.glowMinimumLit = 0.1,
    this.flex = FlexSpec.menu,
    this.flexInBoundsPoints = 40,
    this.flexPulseSpring = const Spring.response(0.574, dampingRatio: 0.548),
    this.flexPulseRate = 30,
    this.flexPulseRetargetStep = 1 / 60,
    this.flexDelay = 0.023,
    this.fusionRadius = 20,
    this.fusionCloseAmplitude = 20.95,
    this.fusionOpenRise = 0.0161,
    this.fusionCloseRise = 0.0213,
    this.fusionOpenHold = 0.199,
    this.fusionCloseHold = 0.057,
    this.fusionSpring = const Spring.response(0.4286),
    this.fusionCutoff = 0.2,
    this.submenuSpring = const Spring.response(0.395, dampingRatio: 0.86),
    this.submenuDelay = 0.076,
    this.deeperSubmenuSpring = const Spring.response(0.405, dampingRatio: 0.84),
    this.deeperSubmenuDelay = 0.04,
    this.backSpring = const Spring.response(0.4),
    this.backDelay = 0.022,
    this.hoverOpenDelay = 0.525,
    this.submenuActionDelay = 0.019,
    this.submenuCloseDelay = 0.031,
    this.keptActionDelay = 0.02,
    this.parentScale = 0.97,
    this.parentRowOpacity = 0.5,
    this.cardStartWidth = 230,
    this.cardLead = 36,
    this.cardRowsFadeIn = 0.25,
    this.cardRowsFadeOut = 0.55,
    this.cardPlatterFade = 0.3,
    this.cardHeaderBoldStart = 0.15,
    this.cardHeaderBoldEnd = 0.35,
    this.cardChevronTurn = 0.4,
    this.cardChevronBack = 0.2,
    this.cardHeaderBoldBack = 0.9,
    this.cardCloseFadeEnd = 0.2,
    this.cardCloseCenter = 0.5,
    this.cardContainerSpring = const Spring.response(0.35, dampingRatio: 0.85),
    this.cardContainerDelay = 0,
    this.cardContainerEndWidth = 50,
    this.cardGone = 0.007,
    this.growSpring = const Spring.response(0.565, dampingRatio: 0.84),
    this.growDelay = 0.045,
    this.shrinkSpring = const Spring.response(0.4),
    this.shrinkDelay = 0.03,
    this.highlightSpring = const Spring.response(0.12, dampingRatio: 1),
  });

  /// The smallest gap a menu keeps from the safe area's sides, where its
  /// host sets no other.
  ///
  /// Measured on a device.
  static const double defaultEdgeMargin = 8;

  /// The numerical integration step of the measured driven kicks, in
  /// seconds: the kicks step on a fixed grid of it in motion time.
  ///
  /// Fitted to the device's recordings: the kicks, stepping this long
  /// between frame samples (menu-button passport, "Spec - progress and
  /// shapes"). NEAR: on the fixed grid the menu kick stays within 0.85 pt
  /// of that at its 31 pt peak and the button kick within 0.08 pt.
  static const double kickIntegrationStep = 0.001;

  /// The driven kick displacement considered at rest, in points.
  static const double kickRestValue = 0.01;

  /// The driven kick velocity considered at rest, in points per second.
  static const double kickRestVelocity = 0.1;

  /// How far, in points, a finger that touched down beside the menu moves
  /// before the menu closes under it.
  ///
  /// The recordings do not tell a distance from a time; a still finger holds
  /// the menu open until its lift (NEAR).
  ///
  /// Measured on an iPhone 16 Pro (menu-button passport, "Submenu and
  /// outside touches").
  static const double outsideMoveClose = 18;

  /// The largest move, in points, of a menu edge that the flex pulse
  /// channel may still make once it stops stepping while a finger rests.
  ///
  /// A NEAR trade, not a measured value (0.75 px on a 3x screen at most;
  /// the bound is the channel's largest possible remaining swing, the swing
  /// itself is smaller): the channel ([MenuTuning.flexPulseSpring]) stops
  /// stepping once what is left of it cannot move an edge by more than this,
  /// and the shape keeps that remainder until the finger moves or lifts.
  /// Without it a few points of slide on a row keep the menu drawing a frame
  /// per channel step through about 0.7 s of sub-pixel ringing.
  static const double flexPulseRest = 0.25;

  /// The largest move, in points, of a menu edge that the flex's return
  /// may still make when it counts as at rest.
  ///
  /// A NEAR trade, not a measured value (0.03 px on a 3x screen,
  /// invisible): the return on the flex spec's scale spring stops driving
  /// frames below it.
  static const double flexReturnRest = 0.01;

  /// The context preview and menu's margin inside the safe area, in points.
  ///
  /// Measured on the iOS 27 simulator: a 390 point card in a 402 point
  /// window fits to 370 (context-menu passport, "Viewport fitting").
  static const double contextMargin = 16;

  /// The scale of a menu's dismissed layout, which its presentation moves
  /// it from as it opens and to as it closes.
  ///
  /// From UIKit's code (context-menu passport, "Dismiss without Reduce
  /// Motion, preview tap, accessory").
  static const double dismissedScale = 0.2;

  /// The spring a submenu card grows out of its row on, over the root menu:
  /// one spring for every property.
  final Spring submenuSpring;

  /// Seconds between the release on a submenu row of the root menu and
  /// the start of its card.
  final double submenuDelay;

  /// The spring of a card opened from another card.
  final Spring deeperSubmenuSpring;

  /// Seconds between the release on a submenu row of a card and the
  /// start of the next card.
  final double deeperSubmenuDelay;

  /// The spring a card shrinks back into its row on, critically damped.
  final Spring backSpring;

  /// Seconds between the release on a card's header and the start of the
  /// way back.
  final double backDelay;

  /// Seconds a held finger rests on a submenu row before its card opens.
  final double hoverOpenDelay;

  /// Seconds between the release on a row of a card and its action.
  final double submenuActionDelay;

  /// Seconds between the release on a row of a card and the start of the
  /// whole menu's close; a release on a root row closes after
  /// [dismissDelay].
  final double submenuCloseDelay;

  /// Seconds between the release on a row that keeps the menu open and
  /// its action.
  final double keptActionDelay;

  /// The scale of every card under an open card, per card above it,
  /// about the top center of the menu, including its glass platter.
  final double parentScale;

  /// The opacity of the rows of a card under an open card.
  final double parentRowOpacity;

  /// The width a card starts at, centered on its row.
  final double cardStartWidth;

  /// How far above its row's center an open card's top sits: the header
  /// centers 5 pt above the row.
  final double cardLead;

  /// The card progress at which a growing card's rows are fully shown:
  /// they read at full contrast while the card is still small, clipped by
  /// its edges rather than faded.
  final double cardRowsFadeIn;

  /// The fraction of its progress at the start of the way back by which a
  /// card's rows have faded out, while the card is still over half its size.
  ///
  /// The header is not faded: it turns back into the row it came from.
  final double cardRowsFadeOut;

  /// The card progress below which the card's platter fades, as the
  /// square root of progress over this value: the shrunk card still shows
  /// as a pill around its row at a quarter of its progress and fades out as
  /// it reaches the row.
  final double cardPlatterFade;

  /// The card progress at which a growing card's header title starts to
  /// turn from the row's regular weight to its bold one.
  final double cardHeaderBoldStart;

  /// The card progress at which a growing card's header title is bold.
  final double cardHeaderBoldEnd;

  /// The fraction of its progress at the start of the way back at which a
  /// card's header title is regular again: bold on one frame, regular on the
  /// next.
  final double cardHeaderBoldBack;

  /// The card progress at which a growing card's chevron has turned from
  /// pointing at the trailing edge to pointing down (read by eye from film).
  final double cardChevronTurn;

  /// The fraction of its progress at the start of the way back at which
  /// a card's chevron points at the trailing edge again (read by eye from
  /// film).
  final double cardChevronBack;

  /// The menu progress at which the top card's rows and platter have
  /// faded out while the whole menu closes: UIKit shrinks the open card
  /// with the menu shape at full contrast and without the content blur of
  /// the root list, fading it only near the end.
  final double cardCloseFadeEnd;

  /// The progress span over which opening content approaches the open card's
  /// center.
  ///
  /// Closing stacks use [cardContainerSpring] instead.
  final double cardCloseCenter;

  /// The closing spring of the submenu lists' container, independent of the
  /// glass.
  ///
  /// Fitted to the device's window bounds (menu-api passport, "Open").
  final Spring cardContainerSpring;

  /// The container's delay after the close starts, in seconds: it and the
  /// menu glass start together.
  ///
  /// Fitted to the device's records (menu-api passport, "Open").
  final double cardContainerDelay;

  /// The width the 250 point list container shrinks to.
  ///
  /// Measured on the device (menu-api passport, "Measured").
  final double cardContainerEndWidth;

  /// The progress below which a card on its way back is gone: the pill it
  /// leaves around its row disappears at once.
  final double cardGone;

  /// The spring the menu grows on when its content gets taller while it is
  /// open: a row added through `updateVisibleMenu`, or a deferred group
  /// answered.
  ///
  /// Fitted to the device (menu-api passport, "Measured").
  final Spring growSpring;

  /// Seconds between a content change (the action that made it) and the
  /// start of the growth.
  ///
  /// Fitted to the device (menu-api passport, "Measured").
  final double growDelay;

  /// The spring the menu shrinks on when its content gets shorter,
  /// critically damped.
  ///
  /// Fitted to the device (menu-api passport, "Measured").
  final Spring shrinkSpring;

  /// Seconds between a content change and the start of the shrink.
  ///
  /// Fitted to the device (menu-api passport, "Measured").
  final double shrinkDelay;

  /// The spring a row's highlight slides on to the row the finger or the
  /// keys move to.
  ///
  /// Fitted to the iOS 27 simulator; not confirmed on a device (menu-button
  /// passport, "How UIKit renders it").
  final Spring highlightSpring;

  /// The morph tuning the menu's open and close springs come from.
  final MenuMorphSpec morph;

  /// How the page under the menu dims, or null for a menu that leaves it
  /// as it is.
  final MenuDim? dim;

  /// How the menu moves under Reduce Motion.
  final MenuReducedMotion reduced;

  /// The spring that opens the menu: the morph's eject spring at its
  /// speed.
  Spring get openSpring => morph.atSpeed(morph.eject);

  /// The spring that closes the menu: the morph's absorb spring at its
  /// speed.
  Spring get closeSpring => morph.atSpeed(morph.absorb);

  /// The corner radius of the open menu.
  final double cornerRadius;

  /// The corner radius the opening shape starts from before it eases to
  /// [cornerRadius]; the shape stays a capsule while it is smaller than
  /// this.
  final double openingRadius;

  /// Seconds the corner radius lags behind the opening.
  final double radiusDelay;

  /// The scale the button shrinks to inside the open menu.
  final double sourceEndScale;

  /// How far the shrinking button travels toward the menu center, as a
  /// fraction of the distance.
  final double sourceTravel;

  /// How close the source's shape must be to its rest for a close to end, half
  /// a pixel at 3x.
  ///
  /// The springs ring on for about 250 ms more, moving nothing the eye can see,
  /// while the menu's layer keeps its glass on screen and the real source stays
  /// hidden. Ending here is near, not identical: the last sixth of a point of
  /// the ring is skipped.
  final double sourceReturnTolerance;

  /// How long a close runs before it may end at [sourceReturnTolerance]: past
  /// the close's kick, which peaks at about 0.15 s and is down to half a point
  /// by 0.4 s.
  final double sourceReturnAfter;

  /// How far past the sides of a bar capsule holding one item a tap's menu
  /// lands: the settled right edge is 388 against the capsule's 386.
  ///
  /// Measured on an iPhone 16 Pro (menu-button passport, "What morphs, and
  /// where it lands").
  final double capsuleAloneLanding;

  /// How far past the sides of a bar capsule holding several items a tap's
  /// menu lands, whichever item opened it: the settled right edge is 389.33
  /// against the capsule's 386 with two and with three items.
  ///
  /// Measured on an iPhone 16 Pro (menu-button passport, "What morphs, and
  /// where it lands").
  final double capsuleSharedLanding;

  /// How far past the sides of a bar capsule a hold's menu lands: the settled
  /// right edge is 394 against the capsule's 386 with three items.
  ///
  /// Used for any number of items, which is an approximation.
  ///
  /// Measured on an iPhone 16 Pro (menu-button passport, "What morphs, and
  /// where it lands").
  final double capsuleHoldLanding;

  /// The blur radius of the button's look per unit of progress.
  final double crossfadeBlur;

  /// Seconds ahead at which the fades of the button's look and of the
  /// content read the progress spring.
  ///
  /// The fades lead the shapes by this much, so they run a little ahead of
  /// the geometry in both directions: the look leaves and the content
  /// arrives early while the menu opens, and the content leaves and the
  /// look returns early while it closes.
  final double fadeLead;

  /// The progress up to which the button's look stays fully opaque.
  final double lookFadeStart;

  /// The progress at which the button's look has faded out.
  ///
  /// The look leaves early: it is gone while the menu shape is still
  /// small, and it comes back only once the closing shape is nearly the
  /// button again.
  final double lookFadeEnd;

  /// How much wider the button's look grows per unit of progress, on top
  /// of the button shape's scale; its height follows the shape alone.
  final double lookStretch;

  /// The progress at which the menu content starts to appear.
  ///
  /// The content is in the drop from the start: its opacity follows the
  /// progress, so it is half there when the drop is half grown.
  final double contentFadeStart;

  /// The progress at which the menu content is fully opaque.
  final double contentFadeEnd;

  /// The progress at which the content of a closing menu has faded out.
  ///
  /// The content leaves faster than it came: a close fades it linearly
  /// from the opacity it had to nothing at this progress, so it is gone
  /// while the shape is still more than half grown. A re-open fades it
  /// back in from where it was to full at [contentFadeEnd].
  final double contentCloseFadeEnd;

  /// How much the content swells past the menu shape's scale with the
  /// shape's kick, per unit of kick relative to the menu height.
  ///
  /// The content rides the menu shape: it is scaled with it, plus this
  /// swell, so it unfolds out of the drop instead of being revealed at
  /// its final size.
  final double contentKickScale;

  /// The blur radius of the content, in logical pixels on screen, at
  /// progress 0; it falls linearly to nothing at progress 1.
  final double contentBlur;

  /// The extra blur radius of the content per unit of the menu shape's
  /// kick relative to the menu height.
  final double contentKickBlur;

  /// Seconds between the release of a tap and the start of the opening.
  ///
  /// Fitted to the start of the glass in device captures (menu-button
  /// passport, "Spec - placement and triggers").
  final double tapOpenDelay;

  /// Seconds a bar item's menu opens after an inline button's, on top of
  /// [tapOpenDelay].
  ///
  /// Measured on an iPhone 16 Pro (menu-button passport, "Bar item menu as
  /// primary action").
  static const double barItemTapLag = 0.013;

  /// Seconds a held finger needs to open the menu without a release.
  final double holdDuration;

  /// How far around the source's body ([MenuSource.body]) a touch counts
  /// as one on the source.
  final PressReach reach;

  /// Seconds between a release that dismisses and the start of the
  /// closing.
  ///
  /// Fitted to the start of the glass in device outside dismissals (menu-api
  /// passport, "Open").
  final double dismissDelay;

  /// Seconds between the opening and the start of the closing when the
  /// touch that closes the menu was released before the menu appeared.
  ///
  /// Measured on the device: the close starts this long after the opening
  /// whenever the release came, so the menu always reaches about 0.17 of its
  /// progress (menu-button passport, "Spec - placement and triggers").
  final double earlyCloseDelay;

  /// Seconds between the release on a row and its action.
  final double actionDelay;

  /// Seconds between a touch and the start of the button's press growth.
  final double pressDelay;

  /// The time constant, in seconds, over which the closing button lets go
  /// of the scale it had when the menu opened.
  final double sourceRelax;

  /// The spring of the menu shape's kick while the menu opens.
  ///
  /// The kick is a second degree of freedom driven by the progress
  /// spring: while opening, it chases [openKickGain] times the velocity
  /// of the opening spring on this spring.
  final Spring openKickSpring;

  /// The gain of the opening kick, in pixels per unit of progress
  /// velocity, for a menu 146 pixels tall; other heights scale it by an
  /// amplitude interpolated over measured menu heights.
  final double openKickGain;

  /// The spring the menu shape's closing kick rings on.
  final Spring closeKickSpring;

  /// The velocity, in pixels per second, a close strikes the menu
  /// shape's kick with, for a menu 146 pixels tall; other heights scale
  /// it by their measured closing amplitude.
  ///
  /// The close kicks the menu shape away from the button, the same way
  /// the opening does; the kick it still carries from the opening rings
  /// out on [closeKickSpring] together with the strike.
  final double closeKickImpulse;

  /// Seconds between the start of a close and its strike on the menu
  /// shape.
  final double closeKickDelay;

  /// The kick, in pixels for a menu 146 pixels tall, past which a close
  /// no longer strikes: the strike shrinks linearly with the kick the
  /// menu shape still carries, so a close during the opening only tops
  /// it up.
  final double closeKickReach;

  /// The spring of the button shape's kick.
  final Spring sourceKickSpring;

  /// The gain of the button shape's kick while the menu closes, in pixels per
  /// unit of progress velocity, for a menu 146 pixels tall (other heights scale
  /// it by their measured amplitude); the closing progress runs backward, so
  /// the button shape is kicked toward the button's side.
  ///
  /// The button shape has no kick while the menu opens.
  final double sourceKickGain;

  /// The smallest gap a centered menu keeps from the safe area's sides;
  /// a menu that would come closer aligns with the button's edge instead.
  final double edgeMargin;

  /// The diameter of the glow under a finger on the menu, drawn through a
  /// vibrant color matrix.
  ///
  /// Its peak is [flex]'s little glow opacity, 0.5; the menu has no wash
  /// ([flex]'s big glow opacity is 0). It follows the tab bar's law
  /// ([TouchGlowMotion]): a finger dragged 50 pt doubles it at half the
  /// strength, which is how a finger sliding over the rows lights the whole
  /// menu faintly.
  ///
  /// Measured on an iPhone 16 Pro (menu-button passport, "Spec - touch glow
  /// on the open menu").
  final double glowDiameter;

  /// Seconds after a touch before the glow rises.
  ///
  /// Fitted to device captures (menu-button passport, "Spec - touch glow on
  /// the open menu").
  final double glowRiseLag;

  /// Seconds the glow rises at least before a lift lets it fall: a tap on a row
  /// lets the rise finish, where a long hold falls 26 ms after its lift.
  ///
  /// The value is the rise spring's response; the captures' spread around it is
  /// not modelled.
  ///
  /// Fitted to device captures (menu-button passport, "Spec - touch glow on
  /// the open menu").
  final double glowMinimumLit;

  /// The flex of the open menu under a finger: UIKit's flex interaction spec
  /// for menus, [FlexSpec.menu], applied by [flexTargets] and
  /// [chaseFlexChannel].
  ///
  /// From UIKit's code (menu-button passport, "Spec - finger dragged on and
  /// off the open menu").
  final FlexSpec flex;

  /// The points a finger moving inside the open menu adds to the stretch
  /// per menu size it travels: inside, the menu moves `40 / 6000` of the
  /// finger's travel along an axis, beyond its edge `W / 6000` (or
  /// `H / 6000`) per point further out ([flexTargets]).
  ///
  /// From UIKit's code (menu-button passport, "Spec - finger dragged on and
  /// off the open menu").
  final double flexInBoundsPoints;

  /// The spring of the flex's pulse channel, a tracking spring: it chases the
  /// finger's vertical travel, and its velocity, in points per second of the
  /// channel's own clock, sizes the pulse ([flexTargets]).
  ///
  /// How the channel steps it is [flexPulseRate] and [flexPulseRetargetStep].
  ///
  /// From UIKit's code (menu-button passport, "Spec - finger dragged on and
  /// off the open menu").
  final Spring flexPulseSpring;

  /// How many times a second the pulse channel steps [flexPulseSpring]
  /// while a finger is on the open menu.
  ///
  /// Measured on an iPhone 16 Pro at 120 Hz, where the channel publishes
  /// every fourth frame (menu-button passport, "Spec - finger dragged on and
  /// off the open menu"). An approximation: the rule UIKit schedules the
  /// channel by from touches alone is not known; this fixed rate, counted
  /// from the touch-down, is the one observed at that refresh rate and is not
  /// known for other rates or Reduce Motion.
  final double flexPulseRate;

  /// The spring time, in seconds, one channel step advances
  /// [flexPulseSpring] by when the finger moved since the previous step;
  /// a step with the finger held advances it by the time that passed.
  ///
  /// So while the finger moves the spring's clock runs at half the wall time
  /// and its velocity, which the pulse reads, runs twice the rate its value
  /// changes at.
  ///
  /// Measured on an iPhone 16 Pro (menu-button passport, "Spec - finger
  /// dragged on and off the open menu"); an approximation like
  /// [flexPulseRate].
  final double flexPulseRetargetStep;

  /// Seconds from a touch's time stamp to the open menu's flex answering it:
  /// UIKit delivers the touch to its gesture after about 15 ms and shows the
  /// result on the next 120 Hz frame.
  ///
  /// Measured on an iPhone 16 Pro (menu-button passport, "Spec - finger
  /// dragged on and off the open menu").
  final double flexDelay;

  /// The stretch UIKit's open menu takes under a finger, as the scale of
  /// its width and height and the drift of its center across and of its
  /// edge facing the button along the vertical.
  ///
  /// [translation] is the finger's travel from its touch-down,
  /// [inBounds] the travel of the finger clamped into the menu's bounds,
  /// [size] the menu's size at rest, [velocity] the pulse channel's
  /// velocity ([flexPulseSpring]) and [side] +1 for a menu below its
  /// button, -1 above it: [FlexInteraction.menuTargets] on [flex] with
  /// [flexInBoundsPoints].
  ///
  /// From UIKit's code (menu-button passport, "Spec - finger dragged on
  /// and off the open menu").
  FlexValues flexTargets({
    required Offset translation,
    required Offset inBounds,
    required Size size,
    required double velocity,
    required double side,
  }) => FlexInteraction.menuTargets(
    spec: flex,
    inBoundsPoints: flexInBoundsPoints,
    translation: translation,
    inBounds: inBounds,
    size: size,
    velocity: velocity,
    side: side,
  );

  /// The largest fusion radius: the standard deviation, in pixels, of the
  /// Gaussian that blurs the distance field of the two shapes, which only that
  /// blur joins.
  ///
  /// It rises to this at every open and close and falls back to 0.
  ///
  /// Measured on an iPhone 16 Pro, where a blur of this deviation reproduces
  /// the filmed silhouettes, the neck included (menu-button passport, "Spec -
  /// progress and shapes").
  final double fusionRadius;

  /// The amplitude of the closing fusion envelope, in pixels; the envelope
  /// peaks at 19.7 because its fall starts before its rise ends.
  ///
  /// Fitted to the device's logged blur radius (menu-button passport,
  /// "Implementation notes").
  final double fusionCloseAmplitude;

  /// The time constant, in seconds, of the fusion's rise when the menu
  /// opens.
  ///
  /// Fitted to the device's logged blur radius (menu-button passport,
  /// "Implementation notes").
  final double fusionOpenRise;

  /// The time constant, in seconds, of the fusion's rise when the menu
  /// closes.
  ///
  /// Fitted to the device's logged blur radius (menu-button passport,
  /// "Implementation notes").
  final double fusionCloseRise;

  /// Seconds after an open at which the fusion starts to fall.
  ///
  /// Fitted to the device's logged blur radius (menu-button passport,
  /// "Implementation notes").
  final double fusionOpenHold;

  /// Seconds after a close at which the fusion starts to fall.
  ///
  /// Fitted to the device's logged blur radius (menu-button passport,
  /// "Implementation notes").
  final double fusionCloseHold;

  /// The spring the fusion falls on, critically damped.
  ///
  /// This envelope fit is independent of [MenuMorphSpec.atSpeed], which scales
  /// the progress springs.
  ///
  /// Fitted to the device's logged blur radius (menu-button passport,
  /// "Implementation notes").
  final Spring fusionSpring;

  /// The fusion radius under which the container drops its blur.
  ///
  /// Measured on the device, whose logged radius jumps from 0.18 to 0
  /// (menu-button passport, "Implementation notes").
  final double fusionCutoff;

  /// The fusion envelope [t] seconds after an open, or a close when
  /// [opening] is false, before it is limited to [fusionRadius].
  ///
  /// It rises as `1 - exp(-t / rise)` and, after the hold, falls as a
  /// critically damped spring released from rest.
  double fusionEnvelope(double t, {required bool opening}) {
    if (t <= 0) return 0;
    final rise = opening ? fusionOpenRise : fusionCloseRise;
    final hold = opening ? fusionOpenHold : fusionCloseHold;
    final amplitude = opening ? fusionRadius : fusionCloseAmplitude;
    final fall = math.max<double>(t - hold, 0);
    final w = fusionSpring.omega;
    return amplitude *
        (1 - math.exp(-t / rise)) *
        (1 + w * fall) *
        math.exp(-w * fall);
  }

  /// Whether the fusion envelope started [t] seconds ago has fallen
  /// under [fusionCutoff] for good.
  bool fusionEnded(double t, {required bool opening}) =>
      t > (opening ? fusionOpenHold : fusionCloseHold) &&
      fusionEnvelope(t, opening: opening) < fusionCutoff;

  /// The glow a finger raises on the open menu ([glowDiameter]).
  TouchGlowMotion touchGlow() => TouchGlowMotionInternal.create(
    flex: flex,
    diameter: glowDiameter,
    riseLag: glowRiseLag,
    minimumLit: glowMinimumLit,
  );

  /// The measured iOS 27 menu.
  static const standard = MenuTuning();

  /// The measured iOS 27 context menu: the menu of [standard] on the
  /// morph of [MenuMorphSpec.context], dimming the page by
  /// [MenuDim.context], closing as [MenuReducedMotion.context] under
  /// Reduce Motion.
  static const context = MenuTuning(
    morph: MenuMorphSpec.context,
    dim: MenuDim.context,
    reduced: MenuReducedMotion.context,
  );
}
