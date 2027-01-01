import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/foundation/direction.dart';
import 'package:apple_liquid_glass/src/foundation/held_stop.dart';
import 'package:apple_liquid_glass/src/foundation/inherited_place.dart';
import 'package:apple_liquid_glass/src/foundation/row_actions.dart';
import 'package:apple_liquid_glass/src/foundation/theme.dart';
import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_fusion.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_motion.dart';
import 'package:apple_liquid_glass/src/raw/large_content.dart'
    show LargeContentPress, LargeContentScope;
import 'package:apple_liquid_glass/src/raw/source.dart'
    show elementBelow, hearDescribed;
import 'package:apple_liquid_glass/src/raw/zone_states_mirror.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/page_route.dart'
    show GlassZoomSource;
import 'package:apple_liquid_glass/src/widgets/presentations/dimming.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/held_ground.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/held_view.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_anchor_look.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_anchor_semantics.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_content.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_entries.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_layer_cards.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_layer_highlight.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_layer_hover.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_layer_keys.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_layer_scope.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_layer_scroll.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_rows.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_style.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_zone_ids.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion_laws.dart' show MenuSource;

part 'package:apple_liquid_glass/src/widgets/presentations/menu_anchor_context.dart';
part 'package:apple_liquid_glass/src/widgets/presentations/menu_anchor_inputs.dart';
part 'package:apple_liquid_glass/src/widgets/presentations/menu_anchor_layer.dart';
part 'package:apple_liquid_glass/src/widgets/presentations/menu_anchor_widget.dart';

/// Opens and closes the menu of a [GlassMenuAnchor] or a
/// [GlassContextMenu] from code.
///
/// A controller follows the newest menu that takes it, and a menu lets it go
/// only if it still holds it, as Flutter's `MenuController` does.
///
/// Flutter: `MenuController`.
///
/// See also:
///
///  * [GlassMenuAnchor] and [GlassContextMenu], which it opens.
base class GlassMenuController() {
  /// Creates a controller no menu has taken yet.
  this;

  _MenuHost<StatefulWidget>? _held;

  // Whether a menu has ever taken it: without one, opening it is a mistake,
  // and with one that has gone it may be a race.
  bool _debugTaken = false;

  _MenuHost<StatefulWidget>? get _host => _held;

  set _host(_MenuHost<StatefulWidget>? host) {
    _held = host;
    _debugTaken = true;
  }

  /// Whether the menu shows or is on its way to showing.
  bool get isOpen => _host?._isOpen ?? false;

  /// Opens the menu; does nothing once its menu has left the tree.
  void open() {
    assert(
      _debugTaken,
      'GlassMenuController.open needs a menu: give the controller to a '
      'GlassMenuAnchor, a GlassContextMenu or a GlassPopUpButton first.',
    );
    _host?._openFromCode();
  }

  /// Closes the menu.
  void close() => _host?._close();
}

/// What a bar asks of the menu of an item.
@internal
extension GlassMenuControllerInternal on GlassMenuController {
  /// Whether a touch may yet open the menu.
  bool get isArming => _host?._motion?.isArming ?? false;

  /// The page the menu opened from gives its place to another, which stays
  /// under the menu. One that stands open is gone at once
  /// ([MenuMotion.leaveWithPage]). One on its way out goes on, one whose row
  /// was chosen, which closes a moment after the row's action runs, does so at
  /// once, and one that still opens turns back, all with the rows they have
  /// ([goesWithPage]).
  void leaveWithPage() {
    final host = _host;
    final motion = host?._motion;
    if (motion == null || !motion.isPresented) return;
    if (motion.isOpenInFull && !motion.isAboutToClose) {
      return host!._leave((motion, t) => motion.leaveWithPage(t));
    }
    host!._keepsRows = true;
    if (motion.isOpen) close();
  }

  /// Whether the menu is on its way out with the page it opened from.
  bool get goesWithPage => _host?._keepsRows ?? false;
}

/// The state of a widget whose menu shows on the overlay: the motion, the
/// commands and events, the touches of the open menu.
abstract class _MenuHost<W extends StatefulWidget>() extends State<W> {
  final _portal = PresentationPortalController();
  late final _content = MenuContent(onChanged: _contentChanged);
  bool _showing = false;

  /// What the menu grows out of.
  MotionSource get _source;

  /// What the open menu holds, hidden by whatever shows it: by default the
  /// control, in its box of [_source].
  MotionSource get _heldSource => _source;

  // The node the open menu holds while no row has the focus, so Escape
  // reaches the menu's own action before the presentation's.
  final _menuFocus = FocusNode(debugLabel: 'Menu', skipTraversal: true);
  MenuMotion? _motion;
  MotionSelection<MenuMotion>? _steps;
  OverlayState? _overlay;

  // What the last build said of the menu, null before the first.
  _MenuSaid? _saidLast;
  _MenuSaid get _said => _saidLast!;

  // What the menu keeps as it opened with it, whatever a build says later.
  _MenuKept? _kept;
  int? _pointer;

  // Whether the touch the menu follows came while it waited to open and its
  // layer does not hear it: its release is the motion's to answer.
  bool _early = false;

  // The touch on the source that a hold may open the menu under, and where
  // the finger the menu follows, or is about to, rests.
  int? _held;
  Offset _finger = Offset.zero;

  // Takes a touch made between a tap's release and the menu's opening,
  // which no region lies under yet, as UIKit's menu does.
  InputCapture? _capture;

  // Where the rest of a touch goes once the menu shows under the finger:
  // the open menu's layer, which then follows it.
  final _port = InputPort();

  // The touch handed on through the port last, and whether the layer took
  // it: until then its source still ends it, and from then on the layer
  // does, also when it goes with the finger still down.
  int? _handedOn;
  bool _adopted = false;

  // The touch the layer took fresh, and whether the finger that held the
  // menu open still rests where it held, which holds the rows back until
  // its touch is over.
  int? _layerPointer;
  bool _heldInPlace = false;

  // The release of a touch on the source, until the source's own control,
  // which decides whether it was a tap, has heard it in the same event.
  double? _tapAt;

  bool _delivering = false;

  // What the motion raised and the menu has not answered yet: an app's action
  // waits for the command, or the clock's step, that chose its row.
  final List<MenuEvent> _raised = [];

  // Whether the menu closes because the room it was laid out in changed: it
  // then follows the source while it closes, and takes no touch and no opening
  // until it has gone, as it could not lay out again.
  bool _roomLeft = false;

  // Whether the menu goes with its page while its place is another's already:
  // it keeps the rows it has until it opens again.
  bool _keepsRows = false;

  // The change under the open menu that the next frame answers.
  _MenuChange? _change;
  VoidCallback? _cancelChange;

  // Only read while there is a motion, whose clock it is.
  double get _now => _motion!.clock.now;

  bool get _isOpen => _motion?.isOpen ?? false;

  List<GlassMenuEntry> get _entries;
  GlassMenuOrder get _order;
  GlassMenuSelection<Object?>? get _selection => null;
  GlassMenuController? get _controller;
  bool get _enabled;
  String? get _semanticLabel;

  /// A picture of the source the menu draws in the button shape as it
  /// grows out of it, for a source wider than the control; null draws
  /// [_sourceContent] live.
  Widget? get _sourceLook => null;

  /// The box the menu draws live in the button shape while it hides the
  /// source, or null for none.
  RenderBox? _sourceContent() => null;

  /// The way from [content], the source's, to [overlay], without the press the
  /// menu gives the source: the button shape has that press
  /// ([MenuMotion.buttonBlob]).
  Matrix4 _contentTo(RenderBox overlay, RenderBox content) =>
      transformBetween(content, overlay);

  /// How present the source is: as what it stands in is, and as
  /// [_sourceLook] pictures it there.
  double get _sourceFade =>
      _motion!.sourceOpacity *
      switch (_sourceLook) {
        MenuFadingLook(:final presence) => presence.clamp(0.0, 1.0),
        _ => 1,
      };

  /// How present the glass of the source is, as [_sourceFade].
  double get _sourceGlass =>
      _motion!.sourceOpacity *
      switch (_sourceLook) {
        MenuFadingLook(:final glassPresence) => glassPresence.clamp(0.0, 1.0),
        _ => 1,
      };

  /// Whether the menu draws the whole source, which has no glass of its
  /// own: the menu's glass then appears as the source fades.
  bool get _drawsSourceWhole => false;

  // The box the menu drew of the source last, which left the source's own
  // layer for the menu's.
  RenderBox? _mirrored;

  /// The overlay the menu shows on, while it does.
  RenderBox? get _overlayBox {
    final box = _overlay?.context.findRenderObject();
    return box is RenderBox && box.attached ? box : null;
  }

  /// The color of the source's glass at rest (see
  /// [GlassSourceDescription.tint]).
  Color? get _sourceTint => null;

  // The motion laid out in [overlayBox] opens under a press before its
  // presentation holds it, so the anchor gives it the preferences of its
  // place, as a host that holds a motion without a MotionScope does, where
  // the overlay stands and where the held source stands as it was
  // measured; the room it was laid out in is kept.
  void _laidOut(MenuMotion motion, RenderBox overlayBox) {
    motion
      ..traits = MotionTraitsOverride.of(context)
      ..origin = overlayBox.localToGlobal(Offset.zero)
      ..sourceMoved(motion.now, _heldSource.geometry);
    _kept = (
      motion: identical(motion, _motion) ? _kept?.motion : _said.style.motion,
      room: _roomOf(overlayBox),
    );
  }

  /// Where the menu grows out of in [overlay]'s coordinates, or null for
  /// this widget's box.
  MenuSource _sourceIn(RenderBox overlay, Rect box) => MenuSource(box);

  /// What the menu grew out of as it is now, where it changes by more than its
  /// place under the open menu, or null.
  MenuSource? _sourceAgain(RenderBox overlay) => null;

  /// The motion of a menu opening from [source], in the overlay's
  /// coordinates.
  MenuMotion _createMotion(MenuSource source, Size bounds, EdgeInsets padding);

  /// Lays a closed motion out again for [source].
  void _relayout(
    MenuMotion motion,
    MenuSource source,
    Size bounds,
    EdgeInsets padding,
  );

  /// Puts a menu that shows where it would have opened from [source] in a room
  /// that changed under it.
  void _moveWithRoom(
    MenuMotion motion,
    MenuSource source,
    Size bounds,
    EdgeInsets padding,
  );

  /// What the layer draws under the menu.
  List<Widget> _backdrop(_MenuLayerState layer) => const [];

  /// Whether [at], in the overlay's coordinates, is on what the layer draws
  /// beside the menu for its own touches, which the menu follows none of.
  bool _isBeside(Offset at) => false;

  // Whether the controller has been asked for since the host came to be.
  bool _tookControl = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_tookControl) return;
    _tookControl = true;
    _takeControl();
  }

  // A second build of what holds the menu leaves the controller to the first.
  void _takeControl() {
    final controller = _controller;
    if (controller == null) return;
    if (controller._host != null && MotionCopy.of(context)) return;
    controller._host = this;
  }

  /// Takes all that this build says of the menu, with [style] its look: the
  /// one place an open menu hears of its anchor. Its colors, its name and the
  /// source's look change with the build; new rows animate its size; what its
  /// rows measure or read by lays it out again in the next frame; and one that
  /// is turned off closes.
  void _say(GlassMenuStyle style) {
    final old = _saidLast;
    final now = _saidLast = _MenuSaid(
      entries: _entries,
      order: _order,
      selection: _selection,
      enabled: _enabled,
      style: style,
      subtitle: GlassTheme.textStyleOf(context, MenuLook.subtitleRole),
      scale: GlassTextScale.of(context, role: MenuLook.titleRole),
      loadingLabel: GlassLocalizations.of(context).loadingLabel,
      rtl: context.isRightToLeft,
    );
    if (_keepsRows) return;
    _list();
    if (old == null) return;
    if (!now.reads(old)) _onEnvironmentChanged(_MenuChange.text);
    if (!now.lists(old)) _contentChanged(animate: true);
    // After the build: closed in it, the rows would go from the semantics a
    // frame before the menu they stand in.
    if (old.enabled && !now.enabled) {
      _motion?.clock.schedulePublish(() {
        if (mounted && !_enabled) _close();
      });
    }
  }

  // The menu lists the rows of its place as it was built last.
  void _list() {
    _keepsRows = false;
    _content
      ..entries = _said.entries
      ..order = _said.order
      ..selection = _said.selection;
  }

  /// Lets go of [old], the controller before this build's.
  void _controlled(GlassMenuController? old) {
    if (old == _controller) return;
    if (identical(old?._host, this)) old?._host = null;
    _takeControl();
  }

  /// Whether the anchor is in the tree.
  bool _inTree = true;

  @override
  void activate() {
    super.activate();
    _inTree = true;
  }

  @override
  void deactivate() {
    _inTree = false;
    super.deactivate();
  }

  @override
  void dispose() {
    if (identical(_controller?._host, this)) {
      _controller?._host = null;
    }
    // A touch the capture holds ends with the menu, which commands nothing
    // more.
    _pointer = null;
    _capture?.dispose();
    _cancelChange?.call();
    _steps?.removeListener(_stepped);
    _content.dispose();
    _menuFocus.dispose();
    super.dispose();
  }

  void _adopt(MenuMotion motion) {
    _steps?.removeListener(_stepped);
    _motion = motion;
    final steps = _steps = MotionSelect(
      motion,
    ).select((m) => m, equals: (_, _) => false);
    steps.addListener(_stepped);
  }

  void _stepped() {
    final motion = _motion;
    if (motion == null) return;
    _deliver(motion);
    if (!motion.isOpenPending) _capture?.disarm();
    if (motion.isClosing && !motion.drawsSource) _returnMirrored();
  }

  void _command(
    void Function(MenuMotion motion, double t) command, {
    double? at,
  }) {
    final motion = _motion;
    // A menu whose place has gone fades out as it stands and answers nothing.
    if (motion == null || !mounted) return;
    final t = at ?? _now;
    motion.advance(t);
    _deliver(motion);
    command(motion, t);
    _deliver(motion);
  }

  static bool get _building =>
      SchedulerBinding.instance.schedulerPhase ==
      SchedulerPhase.persistentCallbacks;

  // Events a callback raises while others are delivered follow them, in
  // order, instead of interrupting them.
  void _deliver(MenuMotion motion) {
    if (motion.isOpen) _show();
    if (_delivering) return;
    _delivering = true;
    try {
      while (_raised.isNotEmpty) {
        _receive(_raised.removeAt(0));
      }
      _content.relight(motion.highlightedTarget);
    } finally {
      _delivering = false;
    }
  }

  void _receive(MenuEvent event) {
    switch (event) {
      case MenuHighlightChanged(:final to):
        _content.highlight(to);
      case MenuActivated(:final target):
        if (_motion?.isAboutToClose ?? false) _portal.releaseBack();
        _content.activate(target);
    }
  }

  void _contentChanged({required bool animate}) {
    final motion = _motion;
    if (motion == null || !(motion.isPresented || motion.isArming)) return;
    final animated = animate && motion.isPresented;
    _command((motion, t) => motion.updateLayout(t, animate: animated));
    _tellRole();
  }

  // Whether the last build gave the menu its role: Flutter holds a node of it
  // to its rows and the rows to it, so a menu with no row at all has none, as
  // when a deferred group brings none, nor has one of free-form rows alone,
  // which may say nothing.
  bool _listed = false;

  bool get _lists =>
      _motion?.layout.elements.any(
        (element) =>
            element.kind != MenuPlacedKind.widget &&
            element.kind != MenuPlacedKind.separator,
      ) ??
      false;

  // The role comes and goes in the frame the rows do.
  void _tellRole() {
    if (_lists != _listed) setState(() {});
  }

  /// The motion, laid out for the source where it is now and advanced to
  /// [at] (now when null) if it is new.
  MenuMotion _prepare({double? at}) {
    final current = _motion?..advance(_now);
    if (current != null && current.isPresented) {
      if (current.isClosing) {
        _content.beginSession();
        _layReopened(current);
      }
      return current;
    }
    final overlay = _overlay = _portal.overlay;
    final overlayBox = overlay.context.findRenderObject()! as RenderBox;
    _content.beginSession();
    final MenuMotion motion;
    // A style of other springs takes a new motion, but not under a touch the
    // one at hand follows.
    if (current != null &&
        (current.isArming || _kept?.motion == _said.style.motion)) {
      motion = current;
      _layAnew(motion, overlayBox);
      // A menu that closed before it drew has built for the rows it had then.
      _tellRole();
    } else {
      final source = _sourceNow(overlayBox);
      final padding = _paddingFor(overlayBox, source);
      _layIn(_measured(_widthFor(overlayBox, source)));
      _raised.clear();
      motion = _createMotion(source, overlayBox.size, padding);
      _laidOut(motion, overlayBox);
      motion
        ..submenuLayout = ((target) =>
            _content.submenu(target, tallest: motion.tallestCard))
        ..sameEntry = MenuContent.sameRow
        ..opens = _opens;
      motion.advance(at ?? motion.clock.now);
      _adopt(motion);
      setState(() {});
    }
    _prepared = true;
    return motion;
  }

  // Whether the closed menu is laid out for its next opening, which a touch
  // that landed as it was still on its way out had no part in.
  bool _prepared = false;

  // Whether the page has started to go since the touch that is to open the
  // menu.
  ValueGetter<bool>? _pageGoes;

  // The closed menu opens now, whatever opens it, unless its page goes.
  bool _opens() {
    if (_pageGoes?.call() ?? false) return false;
    final motion = _motion;
    final overlayBox = _overlayBox;
    if (_prepared || motion == null || overlayBox == null || !mounted) {
      _followSource();
    } else {
      _layAnew(motion, overlayBox);
      _tellRole();
    }
    _prepared = false;
    return true;
  }

  void _layAnew(MenuMotion motion, RenderBox overlayBox) {
    final source = _sourceNow(overlayBox);
    _layIn(_measured(_widthFor(overlayBox, source)));
    _placeAgain(motion, overlayBox, source);
  }

  // What changed as [motion] closed left its rows alone until it opens again;
  // one of another width closes as the change is answered.
  void _layReopened(MenuMotion motion) {
    _list();
    if (_overlayBox case final overlayBox?) {
      final measured = _measuredIn(motion, overlayBox);
      if (measured.metrics.width == motion.menuWidth) _layIn(measured);
    }
    _contentChanged(animate: true);
  }

  _MenuMeasure _measuredIn(MenuMotion motion, RenderBox overlayBox) =>
      _measured(_widthFor(overlayBox, motion.source));

  // The width a menu out of [source] has room for.
  double _widthFor(RenderBox overlayBox, MenuSource source) =>
      _paddingFor(overlayBox, source).deflateSize(overlayBox.size).width;

  // The rows are laid out in [measured], and in the text size, the reading
  // direction and the language where the source is.
  void _layIn(_MenuMeasure measured) {
    _content
      ..rtl = _said.rtl
      ..loadingLabel = _said.loadingLabel
      ..bodySize = GlassTextScale.of(
        context,
      ).scaler.scale(GlassTextRole.body.size)
      ..texts = measured.texts
      ..metrics = measured.metrics;
  }

  /// What the rows are measured in, as the text size and Bold Text stand
  /// where the source is, in a room so wide.
  _MenuMeasure _measured(double availableWidth) {
    final title = (
      style: _said.style.textStyle!,
      scale: GlassTextScale.of(context, role: MenuLook.titleRole),
    );
    final subtitle = (
      style: _said.subtitle,
      scale: GlassTextScale.of(context, role: MenuLook.subtitleRole),
    );
    return (
      texts: (
        title: title,
        subtitle: subtitle,
        header: (
          style: MenuLook.headerStyle(title.style),
          scale: GlassTextScale.of(context, role: MenuLook.headerRole),
        ),
      ),
      metrics: _said.style.metrics!.scaled(
        titleSize: title.scale.scaler.scale(title.style.fontSize!),
        availableWidth: availableWidth,
        titleLine: title.scale.readerLineHeight(title.style),
        subtitleLine: subtitle.scale.readerLineHeight(subtitle.style),
      ),
    );
  }

  /// The room of [overlayBox]: its size and the safe area of the overlay's
  /// `MediaQuery`, read without a dependency. The view's padding, not the
  /// padding, which the keyboard takes from as it rises.
  _MenuRoom _roomOf(RenderBox overlayBox) => (
    size: overlayBox.size,
    safeArea:
        _overlay?.context
            .getInheritedWidgetOfExactType<MediaQuery>()
            ?.data
            .viewPadding ??
        EdgeInsets.zero,
  );

  /// The one switch for what changes under the open menu, answered in the
  /// next frame, once the source has its new layout: a change of the room
  /// it was laid out in closes it from where it stands in the new one
  /// ([_moveWithRoom]), landing on the source where that stands then, as
  /// Flutter's `RawMenuAnchor` closes when the view changes size;
  /// a change of the text size, of Bold Text, of the reading direction, of the
  /// language or of the style its rows are measured in lays it out again on its
  /// resize springs. The keyboard is neither: the menu takes the focus from a
  /// field it was opened from, whose keyboard then leaves.
  ///
  /// A menu a touch is about to open is laid out again at once, unseen.
  void _onEnvironmentChanged(_MenuChange change) {
    if (!_hearsChanges) return;
    if (_change != _MenuChange.room) _change = change;
    final clock = _motion!.clock;
    _cancelChange ??= clock.schedule(clock.now, (_) {
      final change = _change;
      _change = null;
      _cancelChange = null;
      if (!mounted) return;
      switch (change) {
        case _MenuChange.room:
          _leaveRoom();
        case _MenuChange.text:
          _measureAgain();
        case null:
      }
    });
  }

  // Whether a change under the menu is answered: it shows, and has not
  // left its room.
  bool get _hearsChanges {
    final motion = _motion;
    return motion != null &&
        (motion.isPresented || motion.isArming) &&
        !_roomLeft;
  }

  void _leaveRoom() {
    final motion = _motion;
    if (motion == null || !motion.isPresented) return;
    _roomLeft = true;
    if (motion.isOpen) _close();
  }

  // The motion keeps the width it opened with while it shows, so text that
  // widens the menu to its room changes the room it was laid out in.
  void _measureAgain() {
    final motion = _motion;
    final overlayBox = _overlayBox;
    if (motion == null || overlayBox == null) return;
    if (motion.isArming) {
      _layAnew(motion, overlayBox);
      return;
    }
    final measured = _measuredIn(motion, overlayBox);
    if (measured.metrics.width != motion.menuWidth) {
      _leaveRoom();
    } else if (motion.isOpen) {
      _layIn(measured);
      _contentChanged(animate: true);
    }
  }

  // Showing is a change of structure: the page a context menu's preview opens
  // grows out of the preview while it shows.
  void _shown(bool showing) {
    if (showing == _showing) return;
    _showing = showing;
    if (mounted) setState(() {});
    _reportShowing(showing);
  }

  /// Whether a tap at [at], in the menu layer's box, falls on a preview
  /// the app commits from; a tap off the rows elsewhere closes the menu.
  bool _pressesPreview(Offset at) => false;

  /// A tap fell on the preview at time [t].
  void _pressPreview(double t) {}

  /// Whether the menu's layer shows: a preview the app committed takes
  /// the menu, its dim and its preview off the screen at once, while the
  /// menu closes unseen.
  ValueListenable<bool> get _layerShown => const _Shown();

  /// Tells the app the menu now shows or no longer does.
  void _reportShowing(bool showing) {}

  void _show() {
    if (!mounted) return;
    _portal.present();
    _shown(true);
  }

  void _openFromCode() {
    if (!mounted || !_enabled || _isOpen || _roomLeft) return;
    final motion = _motion?..advance(_now);
    // A second tap while a tap's opening is pending is the menu's early
    // touch (it may choose a row as the menu shows), not another opening.
    if (motion?.isOpenPending ?? false) return;
    // The action of a tap on the source opens the menu after UIKit's tap
    // delay, as a source whose tap is the menu's does, whether the source's
    // control hears the release before the menu or after it.
    if (motion != null && !motion.isPresented) {
      final tap = _tapAt ?? (_pointer != null ? _now : null);
      if (tap != null) {
        motion.openAfterTap(tap);
        _deliver(motion);
        if (_pointer == null && motion.isOpenPending) _arm();
        return;
      }
    }
    _pageGoes = null;
    _prepare();
    _command((motion, t) => motion.open(t));
  }

  void _close() => _leave((motion, t) => motion.close(t));

  void _leave(void Function(MenuMotion motion, double t) command) {
    final motion = _motion;
    if (motion == null) return;
    // A build that turns the menu off closes it in the next frame: its rows
    // would go in this one, before its presentation says that it leaves.
    if (_building) {
      motion.clock.schedule(motion.clock.now, (_) {
        if (mounted) _leave(command);
      });
      return;
    }
    _command(command, at: math.max(_now, motion.now));
    // The presentation hears its motion once a frame, so one opened again and
    // closed within a frame leaves without its word.
    _portal.dismiss(DismissTrigger.programmatic);
  }

  Offset _local(Offset global) {
    final box = _overlay?.context.findRenderObject();
    return box is RenderBox ? box.globalToLocal(global) : global;
  }

  /// A finger touched the menu at [global] at time [t]; whether the menu
  /// takes the touch.
  bool _pointerDown(int pointer, double t, Offset global) {
    final motion = _motion;
    if (motion == null || _pointer != null || _roomLeft) return false;
    _pointer = pointer;
    _early = motion.isOpenPending;
    _finger = global;
    final local = _local(global);
    _command((motion, t) => motion.pointerDown(t, local), at: t);
    return true;
  }

  void _openByHold(int pointer, double t) {
    final motion = _motion;
    if (motion == null || _roomLeft) return;
    _pointer = pointer;
    if (motion.isClosing) _layReopened(motion);
    final local = _local(_finger);
    _command(
      (motion, t) => motion.holdOpen(t, local),
      at: math.max(t, motion.now),
    );
    _showsUnder(pointer);
  }

  /// Whether the menu shows under the finger of [pointer], which then
  /// hands the rest of its touch on to the layer.
  bool _showsUnder(int pointer) {
    if (pointer != _pointer || !_isOpen) return false;
    _handedOn = pointer;
    _adopted = false;
    _heldInPlace = _motion!.holdsInPlace;
    return true;
  }

  void _layerDown(int pointer, double t, Offset global) {
    if (pointer == _handedOn) {
      _adopted = pointer == _pointer;
      if (_adopted) _early = false;
    } else if (!_isBeside(_local(global)) && _pointerDown(pointer, t, global)) {
      _layerPointer = pointer;
    }
  }

  /// Whether the rows take the touch they are under now: not while the
  /// menu follows a finger the layer does not hear, such as one resting
  /// from before the menu showed, nor while the finger that held the menu
  /// open rests where it held.
  bool get _rowsTake {
    final pointer = _pointer;
    return !_heldInPlace &&
        (pointer == null || pointer == _layerPointer || pointer == _handedOn);
  }

  // The rows hear a release after the menu does, and a finger lifted where
  // it held chooses none.
  void _touchEnded() {
    if (_heldInPlace) scheduleMicrotask(() => _heldInPlace = false);
  }

  // A source stops feeding a touch it handed on; it still ends one no layer
  // took.
  void _sourceMove(int pointer, double t, Offset global) {
    if (pointer != _handedOn) _pointerMove(pointer, t, global);
  }

  void _sourceUp(int pointer, double t, Offset global) {
    if (pointer != _handedOn || !_adopted) _pointerUp(pointer, t, global);
  }

  void _sourceCancel(int pointer, double t) {
    if (pointer != _handedOn || !_adopted) _pointerCancel(pointer, t);
  }

  MenuSource _sourceNow(RenderBox overlayBox) {
    final box = context.findRenderObject()! as RenderBox;
    return _sourceIn(
      overlayBox,
      MatrixUtils.transformRect(
        transformBetween(box, overlayBox),
        Offset.zero & box.size,
      ),
    );
  }

  // A touch on the source before the menu shows is judged on the source as
  // it is now, as UIKit tests a control's current bounds; a menu that shows
  // follows what shows the source through its presentation, as a sheet
  // does ([MenuMotion.sourceMoved]).
  void _followSource() {
    final motion = _motion;
    final overlayBox = _overlayBox;
    if (motion == null ||
        overlayBox == null ||
        !mounted ||
        motion.isPresented) {
      return;
    }
    final source = _sourceNow(overlayBox);
    final current = motion.source;
    if (source.body == current.body &&
        source.shape == current.shape &&
        source.radius == current.radius) {
      return;
    }
    _placeAgain(motion, overlayBox, source);
  }

  void _placeAgain(
    MenuMotion motion,
    RenderBox overlayBox,
    MenuSource source,
  ) {
    _relayout(
      motion,
      source,
      overlayBox.size,
      _paddingFor(overlayBox, source),
    );
    _laidOut(motion, overlayBox);
  }

  // Whether the menu shows in another room than it was laid out in. One whose
  // source has gone has no place there, and fades where it stood.
  bool _roomChanged(RenderBox overlayBox) {
    final room = _kept?.room;
    return room != null &&
        _inTree &&
        (_motion?.isPresented ?? false) &&
        _roomOf(overlayBox) != room;
  }

  // Asked at its turn in each round of a frame's resolve phase while the
  // menu shows: whether the room it was laid out in changed, which can
  // happen without laying the menu out.
  bool _wantsResolve() {
    final overlayBox = _overlayBox;
    return overlayBox != null &&
        mounted &&
        ((_motion?.followsSource ?? false) || _roomChanged(overlayBox));
  }

  // In the frame's resolve phase while the menu shows, after layout.
  void _resolve() {
    final overlayBox = _overlayBox;
    final motion = _motion;
    if (overlayBox != null && motion != null && motion.followsSource) {
      if (_sourceAgain(overlayBox) case final source?) {
        motion.sourceChanged(motion.clock.now, source);
      }
    }
    if (overlayBox != null && motion != null && _roomChanged(overlayBox)) {
      final source = _sourceNow(overlayBox);
      _moveWithRoom(
        motion,
        source,
        overlayBox.size,
        _paddingFor(overlayBox, source),
      );
      _laidOut(motion, overlayBox);
      _onEnvironmentChanged(_MenuChange.room);
    }
  }

  // A view split by a hinge keeps the menu on the source's part. The insets
  // are the overlay's, not those of the column the source may stand in. The
  // menu of a bar item in iPhone Duo's column stands over that column.
  EdgeInsets _paddingFor(RenderBox overlayBox, MenuSource source) {
    final padding = GlassInsets.overlayPaddingOf(
      _overlay?.context ?? context,
      anchorPoint: overlayBox.localToGlobal(source.shape.center),
    );
    if (source is! MenuCapsuleSource || source.axis == Axis.horizontal) {
      return padding;
    }
    return padding.copyWith(
      left: math.max(0, math.min(padding.left, source.shape.left)),
      right: math.max(
        0,
        math.min(padding.right, overlayBox.size.width - source.shape.right),
      ),
    );
  }

  /// The finger the menu follows is at [global] at time [t]; true where it
  /// took what the menu holds away with it, and is the menu's no more.
  bool _takesHeld(int pointer, double t, Offset global) => false;

  /// Whether it took it, from then to the next touch.
  bool get _draggedAway => false;

  void _pointerMove(int pointer, double t, Offset global) {
    if (pointer != _pointer || _takesHeld(pointer, t, global)) return;
    _finger = global;
    _followSource();
    final local = _local(global);
    _command((motion, t) => motion.pointerMove(t, local), at: t);
    if (_heldInPlace) _heldInPlace = _motion!.holdsInPlace;
  }

  void _pointerUp(int pointer, double t, Offset global) {
    if (pointer == _held) _held = null;
    if (pointer != _pointer) return;
    _pointer = null;
    _touchEnded();
    final motion = _motion;
    if (motion == null) return;
    _followSource();
    final local = _local(global);
    final early = _early;
    _command((motion, t) {
      motion.pointerUp(t);
      if (early) motion.releaseEarlyTouch(t, local);
    }, at: t);
    if (motion.isOpenPending) _arm();
  }

  void _pointerCancel(int pointer, double t) {
    if (pointer == _held) _held = null;
    if (pointer != _pointer) return;
    _pointer = null;
    _touchEnded();
    _command((motion, t) => motion.pointerCancel(t), at: t);
  }

  void _arm() => (_capture ??= InputCapture(
    context: context,
    interactions: [
      _EarlyTouch(this).sequenced(_port.forward),
    ],
  )).arm();

  /// The opacity of the dim under the open menu, or null for none.
  double Function(MenuMotion motion)? get _dim => null;

  // The source's content drawn in the menu left its place in the source's
  // layer, which the source draws again now that it shows.
  void _returnMirrored() {
    final mirrored = _mirrored;
    _mirrored = null;
    final parent = mirrored?.parent;
    if (parent != null && parent.attached) parent.markNeedsPaint();
  }

  /// The menu on the root overlay over [child], the source.
  Widget _host(Widget child) => PresentationPortal(
    controller: _portal,
    presentation: Presentation<Object?, MenuMotion>(
      motion: (_) => _motion!,
      builder: (context, motion) => MotionVisibility(
        visible: _layerShown,
        child: GlassPresentationBoundary(
          level: null,
          child: _MenuLayer(host: this),
        ),
      ),
      source: _heldSource,
      dim: _dim,
      dimBuilder: (context) => dimmingFill(context, _said.style.dimmingColor),
      semanticLabel: _semanticLabel ?? GlassLocalizations.of(context).menuLabel,
      barrierLabel: GlassLocalizations.of(context).menuDismissLabel,
      semanticsRole: (_listed = _lists) ? ui.SemanticsRole.menu : null,
      focusNode: _menuFocus,
      onDismissed: (_) {
        // Where its place went first, no close of it has run. With the anchor
        // gone as well, what showed fades out as it stood.
        if (_motion case final motion? when _inTree && motion.isPresented) {
          motion.goneWithPlace(math.max(_now, motion.now));
        }
        _roomLeft = false;
        _change = null;
        _cancelChange?.call();
        _cancelChange = null;
        _returnMirrored();
        if (_keepsRows) _list();
        _shown(false);
      },
    ),
    child: child,
  );
}

/// All that a build of the anchor says of its menu.
///
/// An open menu reads it from here alone, and hears of it in
/// [_MenuHost._say]. What it does not take as it is open is a [_MenuKept].
@immutable
final class const _MenuSaid({
  required final List<GlassMenuEntry> entries,
  required final GlassMenuOrder order,
  required final GlassMenuSelection<Object?>? selection,
  required final bool enabled,

  /// The look of the menu, whole.
  required final GlassMenuStyle style,

  /// What the subtitles are drawn in, which no style says.
  required final TextStyle subtitle,

  /// The titles' scale, with Bold Text.
  required final GlassTextScale scale,
  required final String loadingLabel,
  required final bool rtl,
}) {
  /// Whether the menu lists the rows it does in [other].
  bool lists(_MenuSaid other) =>
      identical(entries, other.entries) &&
      order == other.order &&
      selection == other.selection;

  /// Whether its rows measure and read as they do in [other].
  bool reads(_MenuSaid other) {
    bool same(TextStyle a, TextStyle b) =>
        a.compareTo(b) != RenderComparison.layout;
    return scale == other.scale &&
        style.metrics == other.style.metrics &&
        rtl == other.rtl &&
        loadingLabel == other.loadingLabel &&
        same(style.textStyle!, other.style.textStyle!) &&
        same(subtitle, other.subtitle);
  }
}

/// What an open menu keeps as it opened with it.
///
/// Three things more are kept by its motion: the frame it opened at, as a menu
/// that moved would take its rows from under the finger, and it closes onto the
/// control where that stands then; the corners it grew out of, which only scale
/// with the control; and whether it opened under Reduce Motion, as it goes the
/// way it came, in the glass it came in. A touch held on the control keeps the
/// delay it went down with.
typedef _MenuKept = ({
  /// Its springs: a menu on its way goes on as it set out.
  GlassMenuMotionStyle? motion,

  /// The room it was laid out in, which it closes for the change of.
  _MenuRoom room,
});

/// What a menu's rows are measured in.
typedef _MenuMeasure = ({MenuTexts texts, GlassMenuMetrics metrics});

/// The room an open menu is laid out in: the overlay's size and the safe
/// area of its view.
typedef _MenuRoom = ({Size size, EdgeInsets safeArea});

/// What changed under an open menu.
enum _MenuChange() {
  /// The room it was laid out in.
  room,

  /// The text size, Bold Text, the reading direction or the language where its
  /// source stands, or the style its rows are measured in.
  text,
}
