import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const SettingsScreen({super.key}) extends StatefulWidget {
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState() extends State<SettingsScreen> {
  bool wifi = true;
  double brightness = 0.6;
  String theme = 'auto';

  Future<void> signOut() async {
    final yes = await showGlassConfirmation(
      context: context,
      title: const Text('Sign out?'),
      confirmLabel: const Text('Sign Out'),
      destructive: true,
    );
    if (yes && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: const GlassNavigationBar(largeTitle: Text('Settings')),
    child: ListView(
      children: [
        GlassListSection(
          header: const Text('Network'),
          children: [
            GlassSwitchRow(
              leading: const Icon(CupertinoIcons.wifi),
              title: const Text('Wi-Fi'),
              value: wifi,
              onChanged: (v) => setState(() => wifi = v),
            ),
            GlassListRow(
              title: const Text('VPN'),
              detail: const Text('Off'),
              accessories: const [.disclosureIndicator()],
              onPressed: () {},
            ),
          ],
        ),
        GlassListSection(
          header: const Text('Display'),
          children: [
            GlassListRow(
              title: const Text('Appearance'),
              accessories: [
                .custom(
                  GlassPopUpButton<String>(
                    value: theme,
                    onChanged: (v) => setState(() => theme = v),
                    menuChildren: const [
                      GlassPopUpItem(value: 'auto', title: 'Automatic'),
                      GlassPopUpItem(value: 'light', title: 'Light'),
                      GlassPopUpItem(value: 'dark', title: 'Dark'),
                    ],
                  ),
                ),
              ],
            ),
            GlassListRow(
              child: GlassSlider(
                value: brightness,
                onChanged: (v) => setState(() => brightness = v),
              ),
            ),
          ],
        ),
        GlassListSection(
          children: [
            GlassListRow(
              title: const Text('Sign Out'),
              destructive: true,
              onPressed: signOut,
            ),
          ],
        ),
      ],
    ),
  );
}
