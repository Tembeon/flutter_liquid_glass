import 'package:apple_liquid_glass/widgets.dart';
import 'package:flutter/widgets.dart';

BorderRadius fieldCorners() => BorderRadius.circular(GlassTextField.radius);

double fieldHeight() => GlassTextField.height;

Widget toaster(Widget app) => GlassToaster(maxShownCount: 2, child: app);

Object listState() => GlassTabListState(width: 300, shown: false);

GlassTabListState? noListState() => null;

Object tabPage() => GlassTabPage(title: 'About', child: const SizedBox());

List<GlassTabPage> tabPages() => [];

GlassTabListMode listMode() => GlassTabListMode.stacked;

Object besideMode() => GlassTabListMode.beside;
