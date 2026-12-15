import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:layer_rules/layer_rules.dart';

const _material = 'package:material_ui/material_ui.dart';
const _cupertino = 'package:cupertino_ui/cupertino_ui.dart';
const _widgets = 'package:flutter/widgets.dart';
const _rendering = 'package:flutter/rendering.dart';
const _services = 'package:flutter/services.dart';
const _gestures = 'package:flutter/gestures.dart';

/// The glass renderer's values: its shapes, fields and looks, which draw
/// nothing.
/// The glass renderer past its values.
const _glassDrawing = [
  'package:liquid_glass_renderer/liquid_glass_renderer.dart',
  'package:liquid_glass_renderer/rendering.dart',
  'package:liquid_glass_renderer/widgets.dart',
  'package:liquid_glass_renderer/src/',
];

/// What the motion engine leaves alone: of packages it builds on Flutter and
/// meta only, so it can live beside any widget set, and be a package of its
/// own again.
const _beyondFlutter = [
  'package:liquid_glass_renderer/',
  'package:objective_c/',
  'package:ffi/',
  'package:code_assets/',
  'package:hooks/',
  'package:jni/',
  'package:jni_flutter/',
];

const _kinesis = {
  'kinesis/motion',
  'kinesis/input',
  'kinesis/widgets',
  'kinesis/presentation',
};

/// Where the motion engine's code lives; its bans hold there, the glass
/// library's elsewhere.
const _kinesisCode = {'lib/src/kinesis/', 'lib/kinesis/'};

/// kinesis: motion < input < widgets < presentation. The kernel and the
/// input model stay below widgets and rendering so they can live beside any
/// widget set and replay a recording without a screen; the motion kernel
/// takes no pointer events and no platform services either. Its libraries
/// share their sources among themselves, and the glass libraries reach it
/// only through its library files, so it can stand alone again.
///
/// Above it, foundation < motions < surfaces < liquid < raw < widgets, each
/// importing only what its row names. The measured laws stay below widgets
/// and rendering so they replay a recording without a screen; only liquid
/// draws with the glass renderer, and nothing but the umbrella imports
/// liquid, so no other library picks a renderer for the app; a core knows no
/// surface. Below widgets, a library reaches kinesis no higher than its
/// widgets. Every library takes the renderer's values (its `painting.dart`): a
/// body's shape and field are the renderer's, and foundation lays a body out
/// as live glass does.
///
/// The library files are the public API: what the glass libraries share
/// among themselves goes through their sources, in the order of the table,
/// and stays out of it.
final _rules = LayerRules(
  package: 'apple_liquid_glass',
  libraries: const {
    'kinesis/motion': {},
    'kinesis/input': {'kinesis/motion'},
    'kinesis/widgets': {'kinesis/motion', 'kinesis/input'},
    'kinesis/presentation': {
      'kinesis/motion',
      'kinesis/input',
      'kinesis/widgets',
    },
    'foundation': {'kinesis/motion', 'kinesis/input', 'kinesis/widgets'},
    'motions': {'foundation', 'kinesis/motion', 'kinesis/input'},
    'surfaces': {
      'foundation',
      'motions',
      'kinesis/motion',
      'kinesis/input',
      'kinesis/widgets',
    },
    'liquid': {
      'foundation',
      'surfaces',
      'kinesis/motion',
      'kinesis/input',
      'kinesis/widgets',
    },
    'raw': {
      'foundation',
      'motions',
      'kinesis/motion',
      'kinesis/input',
      'kinesis/widgets',
    },
    'widgets': {'foundation', 'motions', 'surfaces', 'raw', ..._kinesis},
  },
  umbrella: 'apple_liquid_glass',
  umbrellaLibraries: const {
    ..._kinesis,
    'foundation',
    'surfaces',
    'liquid',
    'raw',
    'widgets',
  },
  otherUmbrellas: const {'kinesis': _kinesis},
  unchecked: const {'kinesis/testing'},
  sourceSharedWithin: const {'kinesis'},
  otherLibrariesThroughSource: true,
  closedNamespaces: const {'kinesis'},
  packages: const {
    'flutter',
    'meta',
    'liquid_glass_renderer',
    'objective_c',
    'ffi',
    'jni',
    'jni_flutter',
  },
  forbidden: const {
    everyLibrary: [_material, _cupertino],
    'kinesis/motion': [
      _widgets,
      _rendering,
      _services,
      _gestures,
      ..._beyondFlutter,
    ],
    'kinesis/input': [_widgets, _rendering, _services, ..._beyondFlutter],
    'kinesis/widgets': _beyondFlutter,
    'kinesis/presentation': _beyondFlutter,
    'foundation': _glassDrawing,
    'motions': [_widgets, _rendering, ..._glassDrawing],
    'surfaces': _glassDrawing,
    'raw': _glassDrawing,
    'widgets': _glassDrawing,
  },
  bans: [
    ...workspaceBans,
    ..._libBans,
    for (final ban in _glassBans) _outside(_kinesisCode, ban),
    for (final ban in _kinesisBans) _withinKinesis(ban),
  ],
);

/// [ban] held outside [paths] as well as where it already allows.
Ban _outside(Set<String> paths, Ban ban) => ban.bannedIn.isNotEmpty
    ? ban
    : Ban(
        ban.name,
        ban.pattern,
        reason: ban.reason,
        code: ban.code,
        allowedIn: {...ban.allowedIn, ...paths},
        allowedWith: ban.allowedWith,
      );

/// One of kinesis's bans, written as its own package wrote it, held in the
/// engine's code only.
Ban _withinKinesis(Ban ban) {
  Set<String> moved(Set<String> paths) => {
    for (final path in paths)
      if (path == 'lib/')
        ..._kinesisCode
      else
        path.replaceFirst('lib/src/', 'lib/src/kinesis/'),
  };
  return Ban(
    'kinesis: ${ban.name}',
    ban.pattern,
    reason: ban.reason,
    code: ban.code,
    bannedIn: ban.bannedIn.isEmpty ? _kinesisCode : moved(ban.bannedIn),
    allowedIn: moved(ban.allowedIn),
    allowedWith: ban.allowedWith,
  );
}

/// Code the stack replaced, and reads the renderer owns, banned in all of
/// lib, kinesis included.
const _libBans = [
  Ban(
    'velocity-tracker',
    r'\bVelocityTracker\b',
    reason: 'A release velocity comes from InputRegion.',
  ),
  Ban(
    'clock-of-its-own',
    r'\bdouble _now\b',
    reason:
        "A motion keeps its time on its Motion's cursor and asks its parts "
        "whether they rest; the cursor and the clock are kinesis's own.",
    allowedWith: "Kinesis's own time:",
  ),
  Ban(
    'glass-rest',
    r'\bGlassRest\b',
    reason: 'Rest tolerances are MotionRest.',
  ),
  Ban(
    'renderer-check',
    r'(?<!other )\bis!? (?:Flat|Liquid|Adaptive)GlassRenderer\b',
    reason:
        "No widget asks which renderer draws it: a renderer reads a body's "
        'field when it draws one (GlassOutline).',
  ),
  Ban(
    'flex-interaction',
    r'(?<!class )\bFlexInteraction\(',
    reason: 'A press is a GlassPressMotion.',
  ),
  Ban(
    'card-material',
    r'\bGlassSheet\.fillOf\b|\b_GlassCard\b|\b_CardPress\b',
    reason: 'What content sits on is a GlassMaterialContext.',
  ),
  Ban(
    'object-reaction-slot',
    r'static const _\w+ = Object\(\);',
    reason:
        'A reaction slot is a symbol: every const Object() is one object, so '
        "two such slots of a motion would replace each other's reactions.",
  ),
  Ban(
    'backdrop-read',
    r'toImageSync\(|pushBackdropFilter\(|(?<![\w.])(?:BackdropFilterLayer|'
        r'BackdropFilter|BackdropKey|BackdropGroup)\(',
    reason:
        'The renderer reads the backdrop for every surface, through the '
        "view's composer (LiquidGlassBackdropFilterLayer for a filter of the "
        "widget layer's own); nothing else reads it or copies the screen.",
    allowedWith: 'Reads past the renderer:',
  ),
];

/// A ban the glass library and kinesis hold alike.
const _memberLevelInternal = Ban(
  'member-level @internal',
  r'^[ \t]+@internal\b',
  reason:
      'What the package shares among its files and no app may call is '
      'a private member reached through an @internal extension in the '
      "class's own file, or an @internal top-level declaration: a member "
      'marked @internal stays in the public API listing and in every '
      "subclass's interface.",
);

/// The glass library's bans.
const _glassBans = [
  _memberLevelInternal,
  Ban(
    'empty-style-defaults',
    r'resolveStyle\(\s*context,\s*[\w.?]+,\s*const Glass\w*Style\(\)',
    reason:
        "A component passes its full defaults as resolveStyle's third "
        'argument, so what it draws with nothing set is one value; what '
        'the app set alone is givenStyle.',
  ),
  Ban(
    'hidden-constructor',
    r'@internal\s+extension\s+\w+\s+on\s+(\w+)(?:<[^>]*>)?\s*\{'
        r'(?:(?!\n\})[\s\S])*?\bstatic\b(?:(?!\n\})[\s\S])*?\b\1\._\w*\s*[(<]',
    reason:
        'A widget or a details value has one door, its public constructor: '
        'what our widgets hand it is a public parameter, so an app builds '
        'what ours build. A static of an @internal extension that calls the '
        "type's private constructor is a second door no app has. The "
        "motions library's laws and motions are built only by the widgets "
        'that run them.',
    allowedIn: {'lib/src/motions/'},
  ),
  Ban(
    'rest-scale',
    r'MotionRest\.length\s*/\s*[A-Za-z_(]',
    reason:
        "The rest of a value whose unit spans an extent is kinesis's "
        'MotionRest.scale.',
  ),
  Ban(
    'presence-table',
    r'PresenceStatus\.(?:shown|hidden)\s*:\s*PresenceStatus\.(?:opening|leaving)\b',
    reason:
        'Whether a presentation is shown or on its way is answered by '
        'PresenceStatus.of.',
  ),
  Ban(
    'MotionTransaction.layoutAnimation',
    r'\bMotionTransaction\.layoutAnimation\b',
    reason:
        "kinesis's layout hosts read the frame's layout animation; the "
        "selector's render object and the glass container's resolve are "
        "apple's own hosts.",
    allowedIn: {
      'lib/src/raw/selector_render.dart',
      'lib/src/surfaces/island.dart',
    },
  ),
  Ban(
    'GestureDetector',
    r'\b(?:Raw)?GestureDetector\b',
    reason: "Input goes through kinesis's InputRegion.",
  ),
  Ban(
    'Listener',
    r'\bListener\s*\(',
    reason: "Input goes through kinesis's InputRegion.",
  ),
  Ban(
    'CallbackShortcuts',
    r'\bCallbackShortcuts\b',
    reason: "Keys reach a control through kinesis's InputRegion.",
  ),
  Ban(
    'pointer-route',
    r'\bGestureBinding\b|\bpointerRouter\b',
    reason:
        "A touch with no region under it comes through kinesis's "
        'InputCapture.',
  ),
  Ban(
    'key-handler',
    r'\bonKey(?:Event)?\s*:|\bHardwareKeyboard\b|\bKeyboardListener\b|'
        r'\bShortcuts\s*\(',
    reason: "Keys reach a control through kinesis's InputRegion.",
  ),
  Ban(
    'AnimationController',
    animationControllerPattern,
    reason:
        "Motion runs on kinesis's clock and reaches the screen without "
        'a rebuild.',
  ),
  Ban(
    'Ticker',
    tickerPattern,
    reason:
        "Motion runs on kinesis's clock and reaches the screen without "
        'a rebuild.',
  ),
  Ban(
    'MotionClock.instance',
    r'\bMotionClock\.instance\b',
    reason:
        'A motion runs on the clock of its place (MotionClockScope.of, '
        'Motion.clock), so a subtree replays on a clock of its own.',
  ),
  Ban(
    'ValueListenableBuilder',
    r'\bValueListenableBuilder\b',
    reason:
        'Motion reaches the screen without a rebuild: a render object '
        'listens to the value it draws.',
  ),
  Ban(
    'a render object attaching its own MotionFollow',
    r'\bMotionFollow\.render\(',
    reason:
        'A render object takes its MotionFollow from '
        'RenderMotionFollowMixin, which attaches and detaches it with the '
        'render object in the one right order.',
  ),
  Ban(
    'a follower beside MotionFollow',
    r'\bListenableFollower\b|\brefollow\(',
    reason:
        'A render object hears its motion through a MotionFollow, which '
        'hears in the render phase and lets go under a muted TickerMode '
        '(followsMotion).',
  ),
  Ban(
    'reduce motion read past the scopes',
    r'\b(?:d|maybeD)isableAnimations|'
        r'GlassTraits\.of\([^)]*\)\s*\.reduceMotion\b',
    reason:
        "Only kinesis's scopes read MediaQuery's disableAnimations, and "
        'GlassTraitsOverride hands GlassTraits.reduceMotion to them; a '
        'widget or a motion reads MotionTraits (MotionTraitsOverride.of, or '
        'its MotionScope), so one rule decides what Reduce Motion means and '
        'reaches what a control presents.',
  ),
  Ban(
    'motion traits written by hand',
    r'\.traits = ',
    reason:
        'A motion takes the preferences of its place from the MotionScope '
        'that holds it, which also holds it while it follows; a render '
        'object fed by its look sets them from the look, a menu anchor, '
        'whose motion opens under a press before its presentation holds '
        'it, from its own place, a glass container from its own for the '
        'leaving bodies its render host draws with no widget of their own, '
        'and a raw glass button from its own for the press only a body that '
        'listens holds, so a body that never reads it costs no frame.',
    allowedIn: {
      'lib/src/raw/button.dart',
      'lib/src/surfaces/highlight.dart',
      'lib/src/surfaces/island.dart',
      'lib/src/widgets/presentations/menu_anchor.dart',
    },
  ),
  Ban(
    'pixel-ratio',
    r'[dD]evicePixelRatioOf\b|'
        r'\bView\.(?:maybeOf|of)\([^)]*\)\??\.devicePixelRatio\b',
    reason:
        'Apple reads the pixel ratio of the view it draws into in one '
        'place (GlassTraits.viewPixelRatio).',
    allowedIn: {'lib/src/foundation/traits.dart'},
  ),
  Ban(
    'blur-reach',
    r'\bImpellerBlur\b',
    reason:
        'How far a blur reaches, and when a band blurs at half '
        "resolution, is the renderer's.",
  ),
  Ban(
    'frost-sentinel',
    r'1e5\b',
    reason:
        'A scroll edge band says hard or soft '
        '(LiquidGlassFrostBand.hard, .soft); the renderer keeps what no '
        'dissolve is.',
  ),
  Ban(
    'shader-filters',
    r'\bisShaderFilterSupported\b|\bkIsWeb\b',
    reason:
        "Whether full glass draws is the renderer's to know: liquid "
        'builds one tree in every state and reads liquidGlassSupport '
        'where it must.',
    bannedIn: {'lib/src/liquid/'},
  ),
  Ban(
    'direct-color-model',
    r'\bLiquidGlassColorModel\.direct\b|\bLiquidGlassDirectColorModel\b',
    reason:
        "Glass here wears iOS 27's own looks (its colour models, the "
        'lifted lens among them); the direct model is a fit '
        "the renderer keeps for apps of its own.",
  ),
  Ban(
    'reducedMotion',
    r'\breducedMotion\b',
    reason: 'Reduce Motion reaches a motion through Motion.traits.',
  ),
  Ban(
    'engine-layer',
    r'\b(?:ImageFilter|BackdropFilter|ColorFilter|ShaderMask)Layer\b|'
        r'\bpush(?:ImageFilter|BackdropFilter|ColorFilter|ShaderMask)\b',
    reason:
        'A layer the frame composer does not know is drawn past it; the '
        "renderers' own layers are their business: the liquid renderer's, "
        "the flat renderer's blur of a body appearing in place, and the "
        "blur of a body's content (GlassContentLayers) a body's painter "
        'pushes. The selector blurs the items that dissolve as its bar '
        'collapses in its own paint, with either renderer. A scroll '
        "view's content on glass is masked by its bands' fades in shader "
        'masks the composer copies past (`MaskNode`), or in its seeded '
        'mask where the liquid renderers installed it.',
    allowedIn: {
      'lib/src/liquid/',
      'lib/src/surfaces/flat.dart',
      'lib/src/surfaces/scroll_edge.dart',
      'lib/src/surfaces/body_content.dart',
      'lib/src/raw/selector_render.dart',
    },
  ),
  Ban(
    'press-reach',
    r'\breleaseSlop\b|\.inflate\([^)]*[sS]lop|'
        r'\bmax\([^)]*\bglassMinimumTargetExtent\b',
    reason:
        "Where a press counts is its region's reach (glassTargetReach, "
        'glassButtonReach), applied by kinesis and by the laws that '
        'hold the same reach.',
  ),
  Ban(
    'touch-slop',
    r'\bkTouchSlop\b|\bkPanSlop\b',
    reason:
        "Whether a touch is a tap or a drag is the gesture's or its "
        "law's, in kinesis.",
  ),
  Ban(
    'state-write',
    r'\bwriteStates\b|\.update\(\s*WidgetState\.|'
        r'\.update\([^,()]+,\s*WidgetState\.|\.statesOf\(',
    reason:
        'A control states its facts to its region or zone (enabled, '
        'states, isFocused; InputZone.states), which alone writes the '
        'controller, with the states input keeps.',
  ),
  Ban(
    'states read above the region',
    r'\bwidgetStates\.value\b',
    reason:
        'A look reads its states below the region or zone that writes '
        'them, through ControlStates.withStates, so its first build and '
        'every change show what the region wrote.',
  ),
  Ban(
    'haptic-play',
    r'\.play\(\)',
    reason:
        'A haptic plays with the input that causes it, through '
        'InputRegion.',
  ),
  Ban(
    'HapticFeedback',
    r'\bHapticFeedback\.',
    reason:
        'A haptic plays with the input that causes it, through '
        'InputRegion.',
  ),
  Ban(
    'spring',
    r'\bSpring(?:\.\w+|\()',
    reason:
        "A measured spring lives with its law; the app's own choice of "
        'a spring is a parameter of its scope.',
    allowedIn: {
      'lib/src/motions/',
      'lib/src/liquid/scope.dart',
      // The generated lerps of the app's own springs for a menu and a sheet.
      'lib/src/widgets/presentations/menu_style.style.g.dart',
      'lib/src/widgets/presentations/sheet.style.g.dart',
    },
  ),
  Ban(
    'law-outside-motions',
    r'\bextends\s+Motion(?:Loop)?\b',
    reason:
        'A law lives in motions, where it replays a recording without a '
        'screen; a host tells it what happened and reads its values.',
    allowedIn: {'lib/src/motions/'},
  ),
  Ban(
    'radius-clamp',
    r'\bmin\([^;]*?\bshortestSide\s*/\s*2\b',
    reason:
        'A corner radius is drawn as Flutter scales it '
        '(glassCornerRadii); one clamped to half the short side on its '
        "own draws a pair's corners wrong.",
    allowedIn: {'lib/src/motions/'},
  ),
  Ban(
    'shadow-blur',
    r'\bBlurStyle\.|\bMaskFilter\.blur\(',
    reason:
        'Glass casts its shadows as the renderer does '
        '(LiquidGlassSilhouette.paintShadows); only a page or a list row '
        'lifted under a finger, which are no glass, blur a shadow of '
        'their own.',
    allowedIn: {
      'lib/src/widgets/controls/list_render.dart',
      'lib/src/widgets/navigation/page_route_card.dart',
      'lib/src/widgets/navigation/page_route_zoom.dart',
    },
  ),
  Ban(
    'superellipse-draw',
    r'\b(?:drawRSuperellipse|toRSuperellipse)\b',
    reason:
        'A body fills through its shape (LiquidShape.paintInterior), '
        'and its corners are fitted as Flutter fits them in '
        'glassCornerRadii alone.',
    allowedIn: {'lib/src/foundation/body.dart'},
  ),
  Ban(
    'text-scale',
    r'\btextScalerOf\b|\.textScaler\b|\bTextScaler\b|'
        r'\bwith(?:Clamped|No)TextScaling\b|\bmaxScaleFactor\b|'
        r'\bTextPainter\(',
    reason: 'Text is resolved, measured and drawn at one GlassTextScale.',
    allowedIn: {'lib/src/foundation/typography.dart'},
  ),
  Ban(
    'a touch mirrored by hand',
    r'width - \w+(?:\.\w+)*\.dx\b',
    reason:
        'A touch is mirrored for a right-to-left layout by the mirror its '
        'down makes (PointerDownInput.readingMirror), about the '
        "region's width at the down; a control whose motion space is not "
        'its region mirrors about that space, with the reason beside it.',
    allowedIn: {'lib/src/raw/selector.dart'},
  ),
  Ban(
    'a keys-only interaction by hand',
    r'\bget takes\s*=>\s*const\s*\{(?![^}]*InputKind\.pointer)',
    reason:
        'An interaction that takes no pointer is a CommandInteraction: the '
        'keyboard and accessibility reach it, and its region or zone leaves '
        'touches to what lies under or around it.',
  ),
  Ban(
    'an overlay a presentation decided again',
    r'\brootOverlay\b',
    reason:
        'The portal decides which overlay a presentation shows on: '
        'PresentationPortalController.overlay answers it. A text loupe is '
        'no presentation: it stands on the root overlay, where Flutter '
        'places its magnifier.',
    allowedIn: {'lib/src/raw/editable.dart'},
  ),
  Ban(
    'a part settled by hand',
    r'dueAfter\([^)]*\)\s*==\s*null',
    reason:
        'A part is settled at a time when it rests and nothing of its own '
        'is due after: settledAt says it once.',
  ),
  Ban(
    'a dismissal kept by a motion',
    r'\bhasLeft\b',
    reason:
        "Whether a presentation was told to go is its session's: "
        'PresentationHandle.isDismissing answers it at touch time.',
  ),
];

/// The motion engine's bans, with the paths of its own package.
const _kinesisBans = [
  Ban(
    'presence-table',
    r'PresenceStatus\.(?:shown|hidden)\s*:\s*PresenceStatus\.(?:opening|leaving)\b',
    reason:
        'Whether a presentation is shown or on its way is answered by '
        'PresenceStatus.of.',
  ),
  Ban(
    'AnimationController',
    animationControllerPattern,
    reason:
        'Motion runs on a MotionClock, which a subtree can replay on a '
        'clock of its own, and reaches the screen without a rebuild.',
  ),
  Ban(
    'Ticker',
    tickerPattern,
    reason:
        "Motion runs on a MotionClock. A route's didPush must return a "
        'TickerFuture; the route gets it from a muted ticker that runs '
        'until its motion settles.',
    allowedIn: {'lib/src/presentation/route.dart'},
  ),
  Ban(
    'MotionClock.instance',
    r'\bMotionClock\.instance\b',
    reason:
        'A widget or a shell runs on the clock of its place or of its '
        'motion (MotionClockScope.of, Motion.clock), so a subtree '
        'replays on a clock of its own.',
    allowedIn: {'lib/src/motion/', 'lib/src/widgets/scope.dart'},
  ),
  Ban(
    'implements MotionStepped',
    r'\bimplements\s+MotionStepped\b',
    reason:
        'A value the clock steps and publishes keeps its listeners in a '
        'ClockPublisher; a motion and an animator step on the clock '
        'themselves.',
    bannedIn: {'lib/src/motion/'},
    allowedIn: {
      'lib/src/motion/clock.dart',
      'lib/src/motion/motion.dart',
      'lib/src/motion/animator.dart',
    },
  ),
  Ban(
    'List<VoidCallback>.of',
    r'List<VoidCallback>\.of\(',
    reason:
        'Listeners are called through notifyGuarded, which copies them '
        'and reports one that throws without stopping the frame.',
    bannedIn: {'lib/src/motion/'},
    allowedIn: {'lib/src/motion/clock.dart'},
  ),
  Ban(
    'guardMotion',
    r'\bguardMotion\(',
    reason:
        'Listeners are called through notifyGuarded, which copies them '
        'and reports one that throws without stopping the frame.',
    allowedIn: {'lib/src/motion/clock.dart'},
  ),
  Ban(
    'ValueNotifier or ChangeNotifier',
    r'\b(ValueNotifier|ChangeNotifier)\b',
    reason:
        "A motion's listeners hear in the clock's publish phase, after "
        "the frame's values moved; a notifier calls them inside the "
        'command, before the values it drives.',
    bannedIn: {'lib/src/motion/'},
  ),
  Ban(
    'an opacity turned into an alpha',
    r'\*\s*255\b|\bgetAlphaFromOpacity\b',
    reason:
        'MotionTransitionLayer.update turns an opacity into an alpha by '
        "the SDK's rule, so every layer and a transition's transparency "
        'round it alike.',
    allowedIn: {'lib/src/widgets/drawn.dart'},
  ),
  Ban(
    'MotionTransaction.layoutAnimation',
    r'\bMotionTransaction\.layoutAnimation\b',
    reason:
        "A layout host reads the frame's layout animation in one place, "
        'LayoutMotionOwner, and hands it to LayoutMotion.layout, which '
        'decides from it whether the layout jumps, moves or carries; a '
        'matched identity reads it where its flight starts, in '
        'MatchParticipant.flightAnimation; a content transition and a '
        'numeric text read it where a change starts.',
    allowedIn: {
      'lib/src/widgets/content_transition.dart',
      'lib/src/widgets/layout_item.dart',
      'lib/src/widgets/matched_identity.dart',
      'lib/src/widgets/motion_numeric_text.dart',
    },
  ),
  Ban(
    'a planner set by a host',
    r'(?<!\bthis)\.planner\s*=[^=]',
    reason:
        "A layout owner hands its widget's planner on in one place; what "
        'differs per layout, such as the rows a list scrolled into view, '
        'goes to LayoutMotion.layout as an argument, never as a planner '
        'swapped around the call.',
    bannedIn: {'lib/src/widgets/'},
    allowedIn: {'lib/src/widgets/layout_item.dart'},
  ),
  Ban(
    'a capped list of running changes',
    r'\bmaxChanges\b|List<MotionValue<double>>',
    reason:
        'Changes that run at once, each a progress of its own, up to '
        'MotionChanges.maxChanges, are MotionChanges: a text or a content '
        'that changes owns one, never a list of its own.',
    allowedIn: {'lib/src/motion/changes.dart'},
  ),
  Ban(
    'MouseRegion',
    r'\bMouseRegion\(',
    reason:
        "An input target's box is its own mouse annotation (MouseTarget): "
        'its cursor is resolved once per state change and shows on the '
        'enter, with no element, hit test entry or rebuild of a '
        'MouseRegion.',
  ),
  _memberLevelInternal,
  Ban(
    'a positioned input built outside the event intake',
    r'\b(?:Pointer(?:Down|Move|Up|Hover|Scroll)Input|ContextMenuInput)\((?!\s*[):])',
    reason:
        'A positioned input is made from its event where events become '
        'inputs (the pointer line, the input target); moved or handed on '
        'it is copied beside its class (InteractionInputInternal.shifted, '
        'PointerDownInputInternal), so a field added to it is never lost.',
    bannedIn: {'lib/src/widgets/'},
    allowedIn: {
      'lib/src/widgets/pointer_line.dart',
      'lib/src/widgets/input_target.dart',
    },
  ),
  Ban(
    'a touch mirrored by hand',
    r'width - \w+(?:\.\w+)*\.dx\b',
    reason:
        'A touch is mirrored for a right-to-left layout by the mirror its '
        'down makes (PointerDownInput.readingMirror, ReadingMirror.map), '
        "about the region's width at the down, when its down's "
        'textDirection says so, never by subtracting from a width of its '
        'own.',
    allowedIn: {'lib/src/input/interaction_input.dart'},
  ),
  Ban(
    'a look decided under Reduce Motion',
    r'\.reduceMotion\s*\?(?!\?)',
    reason:
        'What content wears of a look under Reduce Motion is decided once, '
        'MotionPose.wornUnder (and wornDuringChange for a change); a '
        'host keeps its transition and wears it, never swapping it for a '
        'fade or zeroing a direction.',
    bannedIn: {'lib/'},
    allowedIn: {'lib/src/motion/pose.dart'},
  ),
  Ban(
    'a pose worn by hand',
    r'\.offsetFor\(',
    reason:
        'A look is worn on a layer through poseTransform, which maps every '
        'field of a MotionPose; only the numeric text, which paints its '
        'glyphs on a canvas, reads the fields itself.',
    bannedIn: {'lib/'},
    allowedIn: {
      'lib/src/widgets/drawn.dart',
      'lib/src/widgets/motion_numeric_text.dart',
    },
  ),
  Ban(
    'dismissal vocabulary in motion',
    r'\bDismiss(Trigger|Policy)\b',
    reason:
        "What asked a presentation to go and which askers it lets through "
        "are the presentation shell's; a presented motion leaves the same "
        'whoever asked.',
    bannedIn: {'lib/src/motion/'},
  ),
  Ban(
    'states written outside a region or zone',
    r'\bshownStates\(',
    reason:
        "A control's states have one writer, its InputRegion or its "
        "InputZones host; a control says its facts there and reads them "
        'through ControlStates.withStates.',
    bannedIn: {'lib/'},
    allowedIn: {
      'lib/src/widgets/control_states.dart',
      'lib/src/widgets/input_region.dart',
      'lib/src/widgets/input_zones.dart',
    },
  ),
  Ban(
    'a muted ticker read by a host',
    r'TickerMode\.(valuesOf|of|getNotifier)\(',
    reason:
        'Whether a host follows its motion under a muted TickerMode is one '
        'rule, followsMotion; a render host hears its values through '
        'MotionFollow.',
    bannedIn: {'lib/'},
    allowedIn: {'lib/src/widgets/follow.dart'},
  ),
  Ban(
    'a keys-only interaction by hand',
    r'\bget takes\s*=>\s*const\s*\{(?![^}]*InputKind\.pointer)',
    reason:
        'An interaction that takes no pointer is a CommandInteraction: the '
        'keyboard and accessibility reach it, and its region or zone leaves '
        'touches to what lies under or around it.',
    bannedIn: {'lib/'},
  ),
  Ban(
    'a widget hearing a motion past MotionFollow',
    r'\.addRenderListener\(',
    reason:
        'A widget hears a motion through MotionFollow, which stops '
        'hearing under a muted TickerMode: RenderMotionFollowMixin for a '
        'render object, MotionFollow.render for an element, '
        'MotionFollow.widget for a State; the layout item hears its slot '
        'and the drop of its items itself.',
    bannedIn: {'lib/src/widgets/', 'lib/src/presentation/'},
    allowedIn: {
      'lib/src/widgets/follow.dart',
      'lib/src/widgets/layout_item.dart',
    },
  ),
  Ban(
    'a render object attaching its own MotionFollow',
    r'\bMotionFollow\.render\(',
    reason:
        'A render object takes its MotionFollow from '
        'RenderMotionFollowMixin, which attaches and detaches it with the '
        'render object in the one right order; only an element holds one '
        'of its own.',
    bannedIn: {'lib/src/widgets/', 'lib/src/presentation/'},
    allowedIn: {
      'lib/src/widgets/follow.dart',
      'lib/src/widgets/driven.dart',
    },
  ),
  Ban(
    'a State hearing past MotionFollow',
    r'\.addListener\(',
    reason:
        'A widget hears a motion through MotionFollow.widget, which stops '
        'hearing under a muted TickerMode. The input hosts hear input, '
        'not motion; a presentation hears its presence and the session '
        'its modality plainly, because Overlay mutes offstage routes that '
        'must still finish.',
    bannedIn: {'lib/src/widgets/', 'lib/src/presentation/'},
    allowedIn: {
      'lib/src/widgets/follow.dart',
      'lib/src/widgets/input_region.dart',
      'lib/src/widgets/input_target.dart',
      'lib/src/widgets/input_zones.dart',
      'lib/src/widgets/keyboard_use.dart',
      'lib/src/presentation/session.dart',
      'lib/src/presentation/shell.dart',
    },
  ),
  Ban(
    'a part settled by hand',
    r'dueAfter\([^)]*\)\s*==\s*null',
    reason:
        'A part is settled at a time when it rests and nothing of its own '
        'is due after: settledAt says it once.',
    bannedIn: {'lib/'},
    allowedIn: {'lib/src/motion/part.dart'},
  ),
  Ban(
    'a ghost decided by a layout host',
    r'\bghosts\.add\(|\bmuted\s*=',
    reason:
        'Whether an item that left is drawn leaving is decided once, '
        'LayoutMotionOwner.updateGhosts, with the ticker read it needs.',
    bannedIn: {'lib/src/widgets/'},
    allowedIn: {'lib/src/widgets/layout_item.dart'},
  ),
  Ban(
    'Duration',
    r'\bDuration\b',
    reason:
        'Times are seconds on the motion clock; a Duration is only the '
        "engine's stamp or the SDK's own API.",
    bannedIn: {'lib/'},
    allowedIn: {
      'lib/src/motion/clock.dart',
      'lib/src/motion/frame_cadence.dart',
      'lib/src/motion/frame_time.dart',
      'lib/src/motion/pointer_clock_io.dart',
      'lib/src/motion/pointer_clock_stub.dart',
      'lib/src/motion/scroll_physics.dart',
      'lib/src/widgets/haptics.dart',
      'lib/src/widgets/input_target.dart',
      'lib/src/widgets/pointer_line.dart',
      'lib/src/presentation/route.dart',
    },
  ),
];

void main() {
  final report = checkLayers(Directory.current, _rules);

  test('every lib/src folder is one library behind one library file', () {
    expect(report.structure, isEmpty);
  });

  test('imports and bans break the rules only as test/rules/debt.txt '
      'lists', () {
    final failure = holdDebt(
      File('test/rules/debt.txt'),
      report.violations,
      update: updateDebtRequested,
    );
    if (failure != null) fail(failure);
  });
}
