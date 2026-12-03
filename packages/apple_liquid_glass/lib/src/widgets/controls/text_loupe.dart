import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/raw/text_loupe.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/widgets.dart';

/// The loupe of a text or search field as iOS 27 draws it: the magnified
/// line under a lifted lens of clear glass.
Widget glassTextLoupe(BuildContext context, GlassTextLoupeDetails details) =>
    Stack(
      fit: StackFit.expand,
      children: [
        GlassMagnifier(frame: details.frame, lens: details.lens),
        GlassSurface.live(
          role: GlassRole.lens,
          glass: const Glass.clear(),
          frame: details.frame,
          child: const SizedBox.expand(),
        ),
      ],
    );
