import 'dart:ui';

import 'package:flutter/foundation.dart';

part 'package:apple_liquid_glass/src/foundation/alert_metrics.style.g.dart';

/// The geometry of an iOS 27 alert and action sheet: the platter, its text,
/// its text fields and its buttons; iOS's by default.
///
/// The presentation keeps [screenMargin] from the screen's sides and
/// [safeAreaInset] inside the safe area; `GlassAlert` lays its platter out
/// by the rest, [width] wide or [popoverWidth] in a popover, and
/// `GlassAlertActions` its buttons. A body of the app's own
/// (`GlassAlertStyle.builder`) reads them as it likes.
///
/// Fidelity. Measured on an iPhone 16 Pro, iOS 27, unless a field says
/// otherwise (alerts passport, "Alert").
///
/// See also:
///
///  * `GlassAlertStyle.metrics`, which holds them.
@immutable
final class const GlassAlertMetrics({
  /// The width of an alert's platter, 320 by default.
  ///
  /// At the accessibility text sizes the platter is 366 / 320 times as wide:
  /// 366 points by default, measured on the iOS 27.3 simulator.
  final double width = 320,

  /// The width of an action sheet shown as a popover, 240 by default
  /// (alerts passport, "Action sheet popover").
  ///
  /// NEAR: at the accessibility text sizes it widens as [width] does, not
  /// measured in a popover.
  final double popoverWidth = 240,

  /// The radius of the platter's corners, 34 by default.
  final double cornerRadius = 34,

  /// The least space between the platter and the screen's sides, 20 by
  /// default: an engineering layout default, not measured. At the
  /// accessibility text sizes it is 18 at most, what a platter of 366 points
  /// leaves on an iPhone 16 Pro.
  final double screenMargin = 20,

  /// How far inside the safe area an alert too tall for it stops, at its top
  /// and its bottom, 27 by default: 724 tall on an 874 point screen with
  /// insets of 62 and 34.
  final double safeAreaInset = 27,

  /// The space between the platter's top and its first text label, 22 by
  /// default.
  ///
  /// Measured on iOS 27 alerts on an iPhone 16 Pro: the title `UILabel` rests
  /// 22 points under the platter's top in a column alert (313 in a platter at
  /// 291) and in a row alert with a text field (218 in 196).
  final double headerTop = 22,

  /// The space between the platter's sides and its text, 30 by default.
  final double textInset = 30,

  /// The space between the title and the message, 22 pixels at 3x by
  /// default.
  ///
  /// Measured (see [headerTop]): the message `UILabel` starts at 340.67 under a
  /// title label of 20.33 points ending at 333.33 (245.67 under 238.33 in the
  /// row alert). The labels are as tall as UIKit makes them.
  final double titleGap = 22 / 3,

  /// The space below the text when both a title and a message show, 13
  /// pixels at 3x by default.
  ///
  /// Measured (see [headerTop]): the header scroll view ends at 363 under a
  /// message label ending at 358.67, so a title and a one-line message make a
  /// 72 point header, as the recorded platters (264 points with three actions)
  /// and the action sheet popover's header hold.
  final double headerBottom = 13 / 3,

  /// The space below the text when a title or a message shows alone, 11
  /// pixels at 3x by default.
  ///
  /// Not measured: no capture holds an alert with a title or a message
  /// alone, so the 46 point header it gives under a 20.33 point label is not
  /// replayed.
  final double singleHeaderBottom = 11 / 3,

  /// The space between the platter's sides and its buttons, and below the
  /// last button, 16 by default.
  final double buttonInset = 16,

  /// The height of a button at the default text size, 48 by default.
  ///
  /// It grows with the text size setting, to one and a half times that, 72 by
  /// default, at the third accessibility size; the button is a capsule until
  /// its corners reach a radius of 32. At the accessibility sizes a label too
  /// wide for one line wraps, and each further line makes its button taller.
  ///
  /// Measured on the iOS 27.2 simulator at those two sizes. NEAR: between them
  /// it goes linearly; and iOS adds space around the title and the message at
  /// the accessibility sizes, measured at the third alone and not reproduced.
  final double buttonHeight = 48,

  /// The space between two buttons, 8 by default.
  final double buttonGap = 8,

  /// The space between a button's sides and its label, 12 by default (UIKit
  /// layout captures).
  final double buttonTextInset = 12,

  /// The space between the platter's sides and its group of text fields, 15
  /// by default (alerts passport, 27.2).
  final double fieldInset = 15,

  /// The space between the message and the first text field, 16.33 by
  /// default (alerts passport, 27.2).
  final double fieldsTop = 16.33,

  /// The space between the last text field and the buttons, 20 by default
  /// (alerts passport, 27.2).
  final double buttonsBelowFields = 20,
}) with Diagnosticable, _$GlassAlertMetrics {
  /// Describes an alert's geometry; a field left out takes iOS's.
  this;

  /// iOS 27's `UIAlertController`.
  static const ios = GlassAlertMetrics();

  /// The metrics between [a] and [b] at [t]; a null end jumps to the other
  /// at the middle.
  static GlassAlertMetrics? lerp(
    GlassAlertMetrics? a,
    GlassAlertMetrics? b,
    double t,
  ) => _$lerpGlassAlertMetrics(a, b, t);
}
