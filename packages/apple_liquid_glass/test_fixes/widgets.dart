import 'package:apple_liquid_glass/widgets.dart';
import 'package:flutter/widgets.dart';

BorderRadius fieldCorners() => BorderRadius.circular(GlassTextField.radius);

double fieldHeight() => GlassTextField.height;

Widget toaster(Widget app) => GlassToaster(maxShownCount: 2, child: app);
