import 'package:flutter/material.dart';

import '../core/domain.dart';
import '../core/session.dart';
import '../ui/auth.dart' show openPrivacy;
import '../ui/design.dart';
import '../ui/words.dart';
import 'play_page.dart';

Future<void> openGame(BuildContext c, Game game) async {
  final s = c.read;
  final active = s.player?.activeGame;
  if (active != null && active != game) {
    final choice = await sheet<bool>(
      c,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            c.t('A game is waiting', 'Partie en cours'),
            style: headline(26),
          ),
          gap12,
          Text(
            c.t(
              'Resume ${active.title} or end it to save your points before switching games.',
              'Reprends ${active.title} ou termine la partie pour garder tes points avant de changer de jeu.',
            ),
            style: body(15),
          ),
          gap20,
          ActionButton(
            c.t('Resume ${active.title}', 'Reprendre ${active.title}'),
            onPressed: () => Navigator.pop(c, true),
          ),
          gap6,
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(c.t('End and switch', 'Terminer et changer')),
          ),
        ],
      ),
    );
    if (choice == null || !c.mounted) return;
    if (choice) {
      game = active;
    } else {
      try {
        final old = await s.api.resume(s.player!.activeId!);
        final result = await s.api.finish(old.id);
        if (result != null) await s.prefs.reward(result);
        await s.refresh();
      } catch (e) {
        if (c.mounted) toast(c, c.failure(e));
        if (s.api.uid != null) {
          try {
            await s.refresh();
          } catch (_) {}
        }
        return;
      }
    }
  }
  if (!c.mounted) return;
  await openScreen(c, GameIntro(game));
  if (c.mounted && s.api.uid != null) {
    try {
      await s.refresh();
    } catch (e) {
      if (c.mounted) toast(c, c.failure(e));
    }
  }
}

class GameIntro extends StatefulWidget {
  const GameIntro(this.game, {super.key});
  final Game game;
  @override
  State<GameIntro> createState() => _GameIntroState();
}

class _GameIntroState extends State<GameIntro> {
  Room room = Room.desk;
  Object? problem;
  bool busy = false;
  Future<void> play() async {
    if (busy) return;
    final s = context.read;
    if (!s.cameraConsent) {
      final c = context;
      final consent = await sheet<bool>(
        c,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: Glyph('camera', size: 46),
            ),
            gap12,
            Text(
              c.t('Before your first snap', 'Avant ta première photo'),
              style: headline(26),
            ),
            gap12,
            Text(
              c.t(
                'Each time you press the shutter, SnapJolt sends one photo to its server to check your move. No video is sent. Photos are processed in memory and are not saved. Keep faces and private details out of frame.',
                'Chaque fois que tu appuies sur le déclencheur, SnapJolt envoie une photo au serveur pour vérifier ton coup. Aucune vidéo n’est transmise. Les photos sont analysées en mémoire puis supprimées. Évite les visages et les données privées.',
              ),
              style: body(14, height: 1.45),
            ),
            gap12,
            Text(
              c.t(
                'MediaPipe may share technical usage and performance metrics with Google. These exclude your photos.',
                'MediaPipe peut transmettre à Google des mesures techniques d’utilisation et de performance, sans tes photos.',
              ),
              style: body(14, height: 1.45, color: InkTone.slate),
            ),
            TextButton(
              onPressed: () => openPrivacy(c),
              child: Text(
                c.t('Privacy policy', 'Politique de confidentialité'),
              ),
            ),
            gap8,
            ActionButton(
              c.t('Agree and play', 'Accepter et jouer'),
              key: const Key('intro.agree'),
              icon: Icons.check_rounded,
              onPressed: () => Navigator.pop(c, true),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(c.t('Not now', 'Plus tard')),
            ),
          ],
        ),
      );
      if (!mounted || consent != true) return;
      s.cameraConsent = true;
    }
    setState(() {
      busy = true;
      problem = null;
    });
    try {
      final id = s.player!.activeId;
      final run = id == null
          ? await s.api.start(widget.game, room)
          : await s.api.resume(id);
      if (!mounted) return;
      await openScreen<void>(context, PlayPage(initial: run));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          problem = e;
        });
      }
      if (e is ArcadeError && ['not_active', 'another_game'].contains(e.code)) {
        try {
          await s.refresh();
        } catch (_) {}
        if (mounted) Navigator.pop(context);
      }
    }
  }

  @override
  Widget build(BuildContext c) {
    final s = c.session, game = widget.game;
    final active = s.player!.activeGame == game;
    final daily =
        game == s.games!.daily && s.player!.lastDaily != s.games!.stamp;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
          children: [
            Row(
              children: [
                RoundButton(
                  Icons.arrow_back_rounded,
                  label: c.t('Back', 'Retour'),
                  tap: busy ? null : () => Navigator.pop(c),
                ),
                gap12,
                Expanded(
                  child: Text(
                    game.tag(c),
                    style: body(14, color: InkTone.soft, weight: 750),
                  ),
                ),
                if (daily)
                  Pill(
                    '+${s.games!.bonus} bonus',
                    background: InkTone.lime,
                    color: InkTone.ink,
                    icon: Icons.bolt_rounded,
                  ),
              ],
            ),
            gap16,
            ArtBox(
              game,
              center: const Alignment(.6, .1),
              child: LayoutBuilder(
                builder: (context, box) {
                  final size = box.maxWidth * .47;
                  return Stack(
                    alignment: Alignment.centerRight,
                    children: [
                      Positioned(
                        right: 0,
                        bottom: -size * .08,
                        child: Mascot(game, size: size, float: true),
                      ),
                      const Positioned(
                        top: 12,
                        right: 14,
                        child: Spark(size: 19),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          18,
                          24,
                          box.maxWidth * .44,
                          26,
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: size * .6),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(game.title, style: headline(34)),
                              ),
                              gap8,
                              Text(
                                game.tagline(c),
                                style: body(14, weight: 700),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            if (game == Game.bingo && !active) ...[
              gap20,
              Text(c.t('Where are you?', 'Où es-tu ?'), style: headline(20)),
              gap10,
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final option in Room.values)
                    ChoiceChip(
                      label: Text(c.roomName(option)),
                      selected: room == option,
                      showCheckmark: false,
                      shape: RoundedRectangleBorder(borderRadius: rounded(16)),
                      side: BorderSide.none,
                      selectedColor: InkTone.purple,
                      backgroundColor: Colors.white,
                      labelStyle: body(
                        13.5,
                        color: room == option ? Colors.white : InkTone.ink,
                        weight: 800,
                      ),
                      onSelected: busy
                          ? null
                          : (_) => setState(() => room = option),
                    ),
                ],
              ),
            ],
            gap20,
            Text(c.t('How to play', 'Règles du jeu'), style: headline(22)),
            gap12,
            for (final (i, rule) in game.rules(c).indexed) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: InkTone.lavender,
                    child: Text(
                      '${i + 1}',
                      style: body(13, weight: 800, color: InkTone.grape),
                    ),
                  ),
                  gap12,
                  Expanded(
                    child: Text(
                      rule,
                      style: body(
                        14,
                        weight: 600,
                        color: InkTone.slate,
                        height: 1.52,
                      ),
                    ),
                  ),
                ],
              ),
              gap12,
            ],
            if (game != Game.bingo) ...[
              Panel(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 12,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final sign in [
                      'rock',
                      'paper',
                      'scissors',
                      if (game == Game.echo) ...['up', 'point'],
                    ])
                      Expanded(
                        child: Column(
                          children: [
                            Glyph(sign, size: 39),
                            gap4,
                            Text(
                              c.sign(sign),
                              textAlign: TextAlign.center,
                              style: body(11.5, weight: 750, height: 1.2),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              gap16,
            ],
            Notice(
              c.t(
                'Tap the shutter to send one photo to SnapJolt for analysis. Photos aren’t saved. Keep faces and private details out of frame.',
                'Le déclencheur envoie une seule photo au serveur pour analyse. Elle n’est pas conservée. Évite les visages et les données privées.',
              ),
              icon: Icons.shield_outlined,
            ),
            if (daily) ...[
              gap12,
              Text(
                c.t(
                  'Clear this game today for ${s.games!.bonus} extra points. Resets at midnight UTC.',
                  'Gagne ce jeu aujourd’hui pour ${s.games!.bonus} points bonus. Renouvellement à minuit UTC.',
                ),
                style: body(12, color: InkTone.soft),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (problem != null) ...[
                Notice(c.failure(problem), bad: true),
                gap8,
              ],
              ActionButton(
                active
                    ? c.t('Resume game', 'Reprendre la partie')
                    : c.t('Start game', 'Jouer'),
                key: const Key('intro.play'),
                onPressed: play,
                busy: busy,
                icon: Icons.play_arrow_rounded,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
