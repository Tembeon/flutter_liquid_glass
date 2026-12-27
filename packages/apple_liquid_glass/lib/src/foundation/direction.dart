import 'package:flutter/widgets.dart';

/// What a glass widget reads of the reading direction around it.
extension GlassDirection on BuildContext {
  /// Whether the text direction around this context runs right to left;
  /// false where no [Directionality] stands above it.
  bool get isRightToLeft => Directionality.maybeOf(this) == TextDirection.rtl;
}

final _strong = RegExp(r'[\p{L}\u200E\u200F\u061C]', unicode: true);

final _rightToLeft = RegExp(
  r'[\p{Script=Hebrew}\p{Script=Arabic}\p{Script=Syriac}\p{Script=Thaana}'
  r'\p{Script=Nko}\p{Script=Samaritan}\p{Script=Mandaic}\p{Script=Adlam}'
  r'\p{Script=Hanifi_Rohingya}\u200F\u061C]',
  unicode: true,
);

/// The direction of the first letter of [text], in which UIKit's labels read
/// it; null where it has none.
TextDirection? firstStrongOf(String text) => switch (_strong.firstMatch(text)) {
  null => null,
  final strong when _rightToLeft.hasMatch(strong[0]!) => TextDirection.rtl,
  _ => TextDirection.ltr,
};
