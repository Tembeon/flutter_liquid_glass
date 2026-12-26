import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/backdrop.dart';
import 'package:apple_liquid_glass_example/greenhouse/greenhouse_page.dart';
import 'package:apple_liquid_glass_example/widgets.dart';
import 'package:flutter/widgets.dart';

/// The way into [GreenhousePage], which grows out of it over the whole app.
class const GreenhouseCard({super.key}) extends StatefulWidget {
  @override
  State<GreenhouseCard> createState() => _GreenhouseCardState();
}

class _GreenhouseCardState() extends State<GreenhouseCard> {
  static const _corners = BorderRadius.all(Radius.circular(26));

  final _source = MotionSource();

  void _open() => unawaited(
    showGlassFullScreen<void>(
      context: context,
      source: _source,
      builder: (context) => const GreenhousePage(),
    ),
  );

  // The least width the words and the button share.
  static const _leastBeside = 220.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: _card);

  Widget _card(BuildContext context, BoxConstraints box) {
    // Beside a large button the words would break, and so they would in a
    // narrow column.
    final stacked =
        GlassTextScale.of(context).isAccessibilitySize ||
        box.maxWidth < _leastBeside;
    const words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: PhotoText('Greenhouse', size: 26, weight: FontWeight.w700),
        ),
        SizedBox(height: 2),
        PhotoText('The whole package on one screen', align: TextAlign.start),
      ],
    );
    final open = GlassButton(
      onPressed: _open,
      semanticLabel: 'Open Greenhouse',
      child: const Text('Open'),
    );
    return GlassZoomSource(
      source: _source,
      borderRadius: _corners,
      child: GestureDetector(
        onTap: _open,
        excludeFromSemantics: true,
        child: ClipRSuperellipse(
          borderRadius: _corners,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 190),
            child: Stack(
              alignment: AlignmentDirectional.bottomStart,
              children: [
                Positioned.fill(
                  child: Image(
                    image: Wallpaper.bloom.image,
                    fit: BoxFit.cover,
                  ),
                ),
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(0, -0.2),
                        end: Alignment.bottomCenter,
                        colors: [Color(0x00000000), Color(0xB3000000)],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(18, 18, 14, 14),
                  child: stacked
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 12,
                          children: [words, open],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          spacing: 12,
                          children: [
                            const Expanded(child: words),
                            open,
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
