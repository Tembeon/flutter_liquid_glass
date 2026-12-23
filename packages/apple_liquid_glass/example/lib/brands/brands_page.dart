import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/brands/brand.dart';
import 'package:apple_liquid_glass_example/brands/brand_app.dart';
import 'package:apple_liquid_glass_example/brands/brands.dart';
import 'package:flutter/widgets.dart';

/// One app in five brands: each row opens [BrandApp] under another theme.
class const BrandsPage({super.key}) extends StatelessWidget {
  void _open(BuildContext context, Brand brand) => unawaited(
    showGlassFullScreen<void>(
      context: context,
      builder: (context) => GlassTheme(
        data: brand.theme,
        child: BrandApp(
          brand: brand,
          onClose: () => Navigator.of(context, rootNavigator: true).pop(),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: const GlassNavigationBar(title: Text('Brands')),
    child: GlassContentScroll(
      child: ListView(
        children: [
          GlassListSection(
            footer: const Text(
              'The five apps are one, with the same widgets. A theme and the '
              'words are all they differ in.',
            ),
            children: [
              for (final brand in brands)
                GlassListRow(
                  leading: _Swatch(brand.theme),
                  title: Text(
                    brand.name,
                    style: TextStyle(fontFamily: brand.theme.fontFamily),
                  ),
                  subtitle: Text(brand.about),
                  accessories: const [
                    GlassListAccessory.disclosureIndicator(),
                  ],
                  onPressed: () => _open(context, brand),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

// A brand's accent on its page.
class const _Swatch(final GlassThemeData theme) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassTheme(
    data: theme,
    child: Builder(
      builder: (context) => Container(
        width: 30,
        height: 30,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: GlassTheme.colorsOf(context).background,
          border: Border.all(
            color: GlassDynamicColor.resolve(GlassColors.separator, context),
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: GlassTheme.tintOf(context),
          ),
        ),
      ),
    ),
  );
}
