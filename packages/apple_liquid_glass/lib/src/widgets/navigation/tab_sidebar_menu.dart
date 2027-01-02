part of 'package:apple_liquid_glass/src/widgets/navigation/tab_scaffold.dart';

// A [row] that opens [entries], lifted as a pill.
class const _SideRowMenu({
  required final List<GlassMenuEntry> entries,
  required final Widget row,
}) extends StatelessWidget {
  // More than half the height of a row, which makes a pill of any.
  static const _pill = BorderRadius.all(Radius.circular(1000));

  @override
  Widget build(BuildContext context) {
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
        menuChildren: entries,
        enabled: entries.isNotEmpty,
        child: row,
      ),
    );
  }
}
