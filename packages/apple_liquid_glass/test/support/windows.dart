import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';

/// The Duo's inner display with the app on the left of the system's Split
/// View, as duo_kit measured it on iOS 27.1: the app gets no room for the
/// bar column it is meant to have.
const duoInnerSplitViewLeft = GlassTestWindow(
  'Duo inner, left of Split View',
  size: Size(469, 669),
  padding: EdgeInsets.only(bottom: 34),
  display: Size(951, 669),
);

/// An iPhone's portrait window ([GlassTestWindows.iPhone]) without its safe
/// area, for tests whose positions leave the safe area out.
const iPhoneWithoutSafeArea = GlassTestWindow(
  'iPhone portrait, no safe area',
  size: Size(402, 874),
);
