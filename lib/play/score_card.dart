import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../core/domain.dart';
import '../core/session.dart';
import '../ui/design.dart';
import '../ui/words.dart';

Future<void> previewScore(BuildContext c, RoundResult result) =>
    sheet<void>(c, ScorePreview(result));

/// The export has no profile, date, private run ID, or captured photo.
class ScoreCard extends StatelessWidget {
  const ScoreCard({
    super.key,
    required this.game,
    required this.score,
    required this.hits,
    required this.attempts,
    required this.french,
  });
  final Game game;
  final int score, hits, attempts;
  final bool french;

  @override
  Widget build(BuildContext c) {
    final unit = game == Game.duel
        ? (french ? 'victoire' : 'win')
        : (french ? 'réussite' : 'hit');
    final hit = hits == 1 ? unit : '${unit}s';
    final shot = french ? 'photo' : 'shot';
    final quantity = attempts == 1 ? shot : '${shot}s';
    return SizedBox(
      width: 360,
      height: 450,
      child: MediaQuery.withNoTextScaling(
        child: ArtBox(
          game,
          radius: 0,
          purple: true,
          center: const Alignment(.06, -.25),
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Positioned(top: 22, child: Brand(inverted: true)),
              const Positioned(
                left: 52,
                top: 94,
                child: Spark(size: 34, color: InkTone.lime),
              ),
              const Positioned(right: 50, top: 118, child: Spark(size: 22)),
              const Positioned(
                right: 74,
                top: 201,
                child: Spark(size: 25, color: InkTone.lime),
              ),
              const Positioned(left: 62, top: 205, child: Spark(size: 18)),
              Positioned(top: 71, child: Mascot(game, size: 166, tilt: -.09)),
              Positioned(
                top: 243,
                child: Text(
                  game.title,
                  style: headline(29, color: Colors.white),
                ),
              ),
              Positioned(
                top: 276,
                child: Text(
                  '$score pts',
                  style: headline(56, color: InkTone.lime),
                ),
              ),
              Positioned(
                top: 348,
                left: 24,
                right: 24,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$hits $hit',
                      style: body(14, weight: 800, color: Colors.white),
                    ),
                    gap12,
                    const Icon(Icons.circle, color: Colors.white54, size: 5),
                    gap12,
                    Text(
                      '$attempts $quantity',
                      style: body(14, weight: 800, color: Colors.white),
                    ),
                  ],
                ),
              ),
              Positioned(
                bottom: 22,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: rounded(40),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 9,
                    ),
                    child: Text(
                      french
                          ? 'À toi de battre mon score !'
                          : 'Can you beat my score?',
                      style: body(14, weight: 800, color: InkTone.grape),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ScorePreview extends StatefulWidget {
  const ScorePreview(this.result, {super.key});
  final RoundResult result;

  @override
  State<ScorePreview> createState() => _ScorePreviewState();
}

class _ScorePreviewState extends State<ScorePreview> {
  final artwork = GlobalKey();
  Uint8List? png;
  bool busy = false, error = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(render());
    });
  }

  Future<void> render() async {
    if (!mounted) return;
    setState(() => error = false);
    try {
      // Use the same decoded asset size as Mascot so a slow first load cannot
      // leave the character out of a shared card.
      const logicalSize = 166.0;
      final asset = ResizeImage(
        AssetImage('assets/mascots/${widget.result.game.name}.png'),
        width: (logicalSize * 2.3).round(),
      );
      await precacheImage(asset, context);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final box =
          artwork.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await box.toImage(pixelRatio: 3);
      try {
        final raw = await image.toByteData(format: ui.ImageByteFormat.png);
        if (mounted) setState(() => png = raw!.buffer.asUint8List());
      } finally {
        image.dispose();
      }
    } catch (_) {
      if (mounted) setState(() => error = true);
    }
  }

  Future<void> share() async {
    if (busy || png == null) return;
    setState(() => busy = true);
    final r = widget.result;
    final name = 'snapjolt-${r.game.name}-${r.score}.png';
    try {
      await SharePlus.instance.share(
        ShareParams(
          title: 'SnapJolt · ${r.game.title}',
          files: [XFile.fromData(png!, name: name, mimeType: 'image/png')],
          fileNameOverrides: [name],
        ),
      );
    } catch (_) {
      if (mounted) {
        toast(
          context,
          context.t(
            'Couldn’t share this card. Try again.',
            'Partage impossible. Réessaie.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final r = widget.result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(c.t('Your score card', 'Ta carte de score'), style: headline(24)),
        gap8,
        Text(
          c.t(
            'Only this card is shared. Your photos and profile stay private.',
            'Seule cette carte sera partagée. Tes photos et ton profil restent privés.',
          ),
          style: body(14, color: InkTone.slate),
        ),
        gap16,
        Center(
          child: ClipRRect(
            borderRadius: rounded(20),
            child: SizedBox(
              width: 278,
              child: FittedBox(
                child: RepaintBoundary(
                  key: artwork,
                  child: ScoreCard(
                    game: r.game,
                    score: r.score,
                    hits: r.hits,
                    attempts: r.attempts,
                    french: c.fr,
                  ),
                ),
              ),
            ),
          ),
        ),
        gap16,
        if (error)
          ActionButton(
            c.t('Try again', 'Réessayer'),
            onPressed: render,
            icon: Icons.refresh_rounded,
          )
        else
          ActionButton(
            kIsWeb
                ? c.t('Share or download', 'Partager ou télécharger')
                : c.t('Share card', 'Partager la carte'),
            key: const Key('card.export'),
            busy: busy || png == null,
            onPressed: share,
            icon: Icons.ios_share_rounded,
          ),
        TextButton(
          key: const Key('card.cancel'),
          onPressed: busy ? null : () => Navigator.pop(c),
          child: Text(c.t('Close', 'Fermer')),
        ),
      ],
    );
  }
}
