// Source for the Play icon and localized feature graphics. No device data.
import 'package:flutter/material.dart';
import 'package:snapjolt/core/domain.dart';
import 'package:snapjolt/ui/design.dart';

class StoreBanner extends StatelessWidget {
  const StoreBanner({super.key, required this.french});
  final bool french;

  @override
  Widget build(BuildContext context) => ArtBox(
    Game.duel,
    radius: 0,
    purple: true,
    center: const Alignment(.48, .04),
    child: Stack(
      children: [
        const Positioned(
          left: 424,
          top: 92,
          child: Spark(size: 40, color: InkTone.lime),
        ),
        const Positioned(left: 82, bottom: 81, child: Spark(size: 24)),
        const Positioned(right: 86, top: 85, child: Spark(size: 28)),
        const Positioned(right: 340, bottom: 48, child: Spark(size: 28)),
        const Positioned(
          right: 58,
          bottom: 90,
          child: Spark(size: 38, color: InkTone.lime),
        ),
        Positioned(
          left: 74,
          top: 131,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: const [
                    TextSpan(text: 'Snap'),
                    TextSpan(
                      text: 'Jolt',
                      style: TextStyle(color: InkTone.lime),
                    ),
                  ],
                ),
                style: headline(97, color: Colors.white, height: 1.12),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  french ? 'Joue avec ta caméra' : 'Play with your camera',
                  style: body(
                    30,
                    color: Colors.white,
                    weight: 800,
                    spacing: -.7,
                  ),
                ),
              ),
              const SizedBox(height: 19),
              const Row(
                children: [
                  Glyph('rock', size: 62),
                  SizedBox(width: 9),
                  Glyph('paper', size: 62),
                  SizedBox(width: 9),
                  Glyph('scissors', size: 62),
                ],
              ),
            ],
          ),
        ),
        const Positioned(
          left: 519,
          top: 30,
          child: Mascot(Game.duel, size: 287, tilt: -.12),
        ),
        const Positioned(
          right: 48,
          top: 136,
          child: Mascot(Game.bingo, size: 277, tilt: .12),
        ),
        const Positioned(
          left: 448,
          top: 212,
          child: Mascot(Game.echo, size: 248, tilt: -.11),
        ),
        const Positioned(
          left: 749,
          top: 373,
          child: Spark(size: 25, color: InkTone.lime),
        ),
      ],
    ),
  );
}

class StoreIcon extends StatelessWidget {
  const StoreIcon({super.key});
  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: InkTone.purple,
    child: Center(child: Mark(size: 466)),
  );
}
