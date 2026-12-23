import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

/// The looks the brands' app asks its theme for by name.
enum BrandLook() {
  /// What deletes.
  danger,
}

/// A line of a brand's lists.
typedef BrandItem = ({IconData icon, String title, String note, String value});

/// A brand: a theme, and the words its app says.
///
/// Everything a brand looks like is in [theme] but its [layout], which a list
/// section takes where it is built.
class const Brand({
  required final String name,

  /// What the brand is, for the list of them.
  required final String about,
  required final GlassThemeData theme,

  /// The titles and icons of the three tabs.
  required final List<(IconData, String)> tabs,
  required final String title,
  required final String figure,
  required final String figureNote,
  required final List<String> spans,
  required final String action,
  required final String otherAction,
  required final List<BrandItem> items,
  final GlassListLayout layout = GlassListLayout.insetGrouped,

  /// A large picture on the first page, or null.
  final ImageProvider? picture,
}) {}
