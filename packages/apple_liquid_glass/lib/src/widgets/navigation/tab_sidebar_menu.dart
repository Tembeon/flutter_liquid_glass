part of 'package:apple_liquid_glass/src/widgets/navigation/tab_scaffold.dart';

// What the zone of a row opens the row's menu by. The zone has the row's focus
// and its node, so the menu is no Tab stop and no node beside it.
class _SideMenu() {
  final GlassMenuController controller = GlassMenuController();

  // A pointer opens the menu where it lies.
  late final Interaction keys = CommandInteraction(
    onContextMenu: (_) => controller.open(),
  );
}

// The states of a menu whose row answers the pointer over it itself.
class _SideMenuStates() extends WidgetStatesController {
  @override
  set value(Set<WidgetState> states) {
    final shown = states.difference(const {WidgetState.hovered});
    if (!setEquals(shown, value)) super.value = shown;
  }
}

// A [row] that opens [entries], lifted as a pill.
class const _SideRowMenu({
  required final List<GlassMenuEntry> entries,

  /// The menu of the row's zone, or null for a row without one, whose menu has
  /// the focus and the node.
  required final _SideMenu? menu,
  required final Widget row,
}) extends StatefulWidget {
  @override
  State<_SideRowMenu> createState() => _SideRowMenuState();
}

class _SideRowMenuState() extends State<_SideRowMenu> {
  // More than half the height of a row, which makes a pill of any.
  static const _pill = BorderRadius.all(Radius.circular(1000));

  // The focus of a menu whose row has its own.
  final _focus = FocusNode(
    debugLabel: 'GlassTabSidebar.menu',
    skipTraversal: true,
  );
  final _states = _SideMenuStates();

  @override
  void dispose() {
    _focus.dispose();
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final _SideRowMenu(:entries, :menu, :row) = widget;
    final traits = GlassTraitsInternal.appearanceAt(context);
    return HeldGround(
      color: const Color(0x00000000),
      // NEAR: the ground of UIKit's lifted row is not measured, a list's cell
      // takes this one.
      liftedColor: GlassDynamicColor.resolveWith(
        GlassColors.secondarySystemGroupedBackground,
        GlassTraits(
          brightness: traits.brightness,
          highContrast: traits.highContrast,
          interfaceLevel: GlassInterfaceLevel.elevated,
        ),
      ),
      glass: null,
      corners: _pill,
      liftedCorners: _pill,
      child: GlassContextMenu(
        controller: menu?.controller,
        focusNode: menu == null ? null : _focus,
        statesController: menu == null ? null : _states,
        menuChildren: entries,
        enabled: entries.isNotEmpty,
        child: menu == null ? row : _ReadByZone(child: row),
      ),
    );
  }
}

// Takes what the menu around a row offers screen readers, which the row's zone
// reads.
class const _ReadByZone({required final Widget child}) extends StatefulWidget {
  @override
  State<_ReadByZone> createState() => _ReadByZoneState();
}

class _ReadByZoneState()
    extends State<_ReadByZone>
    with RowActionsClaim<_ReadByZone> {
  @override
  Widget build(BuildContext context) => widget.child;
}
