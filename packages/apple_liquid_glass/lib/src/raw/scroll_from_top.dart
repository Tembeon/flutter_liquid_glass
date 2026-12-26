import 'package:flutter/widgets.dart';

/// A scroll view's offsets as they count down the page, from the top of the
/// content on: those of a list that grows from the bottom, as a chat's, run the
/// other way, and the bars answer to where the content stands under them.
extension ScrollFromTop on ScrollMetrics {
  /// [pixels] as an offset that grows as the content goes up; and an offset of
  /// that kind back as the scroll view's own.
  double downward(double pixels) =>
      axisDirection == AxisDirection.up ? -pixels : pixels;

  /// The [downward] offset at which the content stands at its top.
  double get topEnd =>
      axisDirection == AxisDirection.up ? -maxScrollExtent : minScrollExtent;

  /// The [downward] offset at which the content stands at its bottom.
  double get bottomEnd =>
      axisDirection == AxisDirection.up ? -minScrollExtent : maxScrollExtent;

  /// How far the content has gone up from its top; negative while it is pulled
  /// down past it.
  double get fromTop => downward(pixels) - topEnd;

  /// How far the content has left to go up to its bottom; negative past it.
  double get toBottom => bottomEnd - downward(pixels);
}
