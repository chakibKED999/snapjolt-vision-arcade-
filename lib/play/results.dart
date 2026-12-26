import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/domain.dart';
import '../core/session.dart';
import '../ui/design.dart';
import '../ui/words.dart';
import 'challenge.dart';
import 'score_card.dart';

class TurnCard extends StatelessWidget {
  const TurnCard(
    this.run, {
    super.key,
    required this.next,
    required this.exit,
    this.photo,
    this.saving = false,
  });
  final Run run;
  final VoidCallback next, exit;
  final String? photo;
  final bool saving;

  @override
  Widget build(BuildContext c) {
    final last = run.last!;
    final found = c.sign(last.label);
    final label = switch (last.outcome) {
      'win' => c.t('You win the throw!', 'Manche gagnée !'),
      'draw' => c.t('It’s a tie', 'Égalité'),
      'loss' => c.t('Blitz wins this one', 'Blitz gagne la manche'),
      'match' => c.t('That’s the sign!', 'Bien joué !'),
      'level' => c.t('Sequence clear!', 'Série réussie !'),
      'stamp' => c.t('Tile stamped!', 'Case validée !'),
      'bingo' => c.t('Bingo!', 'Bingo !'),
      'miss' => c.t('Almost!', 'Presque !'),
      'wrong_sign' => c.t('Try a game sign', 'Geste hors jeu'),
      _ => c.t('Couldn’t tell', 'Image incertaine'),
    };
    final explanation = switch (last.outcome) {
      'win' when run.hits == 5 => c.t(
        'A clean sweep! 40 extra points.',
        'Sans-faute ! 40 points bonus.',
      ),
      'win' when run.hits >= 3 => c.t(
        'You’ve secured the match. Every win adds 60 points.',
        'Victoire assurée ! Chaque manche gagnée rapporte 60 points.',
      ),
      'win' => c.t(
        'You beat Blitz. Win three throws to clear the game.',
        'Bien joué ! Gagne trois manches pour remporter la partie.',
      ),
      'loss' => c.t(
        'Blitz takes the throw. Check the clue before your next move.',
        'Blitz gagne ce tour. Lis l’indice avant le prochain geste.',
      ),
      'draw' => c.t(
        'Same move. You still get 10 points.',
        'Même geste. Tu gagnes quand même 10 points.',
      ),
      'match' => c.t(
        'Keep the sequence going. What came next?',
        'Continue la série. Quel était le geste suivant ?',
      ),
      'level' => c.t(
        '35 for the sign and 30 for the complete sequence.',
        '35 pour le geste et 30 pour la série complète.',
      ),
      'stamp' => c.t(
        'One more step towards a line.',
        'Tu te rapproches d’une ligne complète.',
      ),
      'bingo' => c.t(
        'Three in a row! That’s 120 extra points.',
        'Trois en ligne ! Tu gagnes 120 points de plus.',
      ),
      'miss' when run.game == Game.echo => c.t(
        'One heart lost. ${run.hearts} left. The sequence stays the same.',
        'Un cœur perdu. Il en reste ${run.hearts}. La série reste la même.',
      ),
      'miss' => c.t(
        'Find the ${c.sign(last.target).toLowerCase()} or choose another tile.',
        'Cible demandée • ${c.sign(last.target)}. Change d’angle ou choisis une autre case.',
      ),
      'wrong_sign' => c.t(
        'Show rock, paper or scissors. This shot did not use a throw.',
        'Montre pierre, feuille ou ciseaux. Cette photo ne consomme pas de manche.',
      ),
      _ when run.game == Game.bingo => c.t(
        'Move closer and show one whole object against a clear background.',
        'Approche-toi et cadre l’objet en entier sur un fond uni.',
      ),
      _ => c.t(
        'Show just one hand, including your wrist, against a plain background.',
        'Montre une seule main, poignet compris, sur un fond uni.',
      ),
    };
    final good = last.good, draw = last.draw;
    final tint = good
        ? InkTone.mint
        : draw
        ? InkTone.lavender
        : InkTone.rose;
    final color = good
        ? InkTone.good
        : draw
        ? InkTone.grape
        : InkTone.bad;
    return SafeArea(
      child: Column(
        children: [
          PlayHeader(run, exit: saving ? null : exit),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
              children: [
                Semantics(
                  liveRegion: true,
                  child: Column(
                    children: [
                      Pill(
                        '+${last.delta} pts',
                        background: tint,
                        color: color,
                        icon: good
                            ? Icons.add_task_rounded
                            : draw
                            ? Icons.remove_rounded
                            : Icons.refresh_rounded,
                      ),
                      gap12,
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        style: headline(29),
                      ),
                    ],
                  ),
                ),
                gap20,
                Panel(
                  child: Column(
                    children: [
                      if (last.bot != null)
                        Row(
                          children: [
                            Expanded(
                              child: _Move(last.label!, c.t('YOU', 'TOI')),
                            ),
                            Text(
                              'VS',
                              style: headline(18, color: InkTone.soft),
                            ),
                            Expanded(child: _Move(last.bot!, 'BLITZ')),
                          ],
                        )
                      else if (run.game == Game.bingo)
                        Board(run)
                      else
                        Center(
                          child: last.label == null
                              ? const Mascot(Game.echo, size: 122)
                              : Glyph(last.label!, size: 108),
                        ),
                      if (last.label != null || photo != null) ...[
                        gap16,
                        const Divider(height: 1, color: InkTone.stroke),
                        gap12,
                        Row(
                          children: [
                            if (photo != null) ...[
                              ClipRRect(
                                borderRadius: rounded(13),
                                child: Image.memory(
                                  base64Decode(photo!),
                                  width: 54,
                                  height: 54,
                                  fit: BoxFit.cover,
                                  cacheWidth: 148,
                                  errorBuilder: (_, _, _) => const SizedBox(),
                                ),
                              ),
                              gap12,
                            ],
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.t(
                                      'Camera result',
                                      'Résultat de la caméra',
                                    ),
                                    style: body(12, color: InkTone.soft),
                                  ),
                                  Text(found, style: headline(19)),
                                ],
                              ),
                            ),
                            if (last.label != null)
                              Semantics(
                                label: c.t(
                                  'Model confidence',
                                  'Confiance du modèle',
                                ),
                                child: Pill(
                                  '${(last.confidence * 100).round()}%',
                                  background: InkTone.bg,
                                  color: InkTone.slate,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                gap16,
                Text(
                  explanation,
                  textAlign: TextAlign.center,
                  style: body(15, color: InkTone.slate, height: 1.52),
                ),
                if (run.game == Game.duel) ...[gap24, _ThrowHistory(run)],
                if (run.game == Game.echo && !run.over) ...[
                  gap16,
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (int i = 0; i < 3; i++)
                        Icon(
                          i < run.hearts
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: const Color(0xFFEA4964),
                          size: 24,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
            child: ActionButton(
              run.over
                  ? c.t('See results', 'Voir le résultat')
                  : !good && !draw && last.bot == null
                  ? c.t('Try again', 'Réessayer')
                  : c.t('Continue', 'Continuer'),
              key: const Key('turn.next'),
              busy: saving,
              onPressed: next,
            ),
          ),
        ],
      ),
    );
  }
}

class _ThrowHistory extends StatelessWidget {
  const _ThrowHistory(this.run);
  final Run run;
  @override
  Widget build(BuildContext c) {
    return Panel(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  c.t('Match so far', 'Récapitulatif'),
                  style: headline(19),
                ),
              ),
              Text(
                '${run.hits} – ${run.losses}',
                style: headline(20, color: InkTone.grape),
              ),
            ],
          ),
          gap12,
          Row(
            children: [
              for (int i = 0; i < 5; i++) ...[
                if (i > 0) gap6,
                Expanded(
                  child: _ThrowCell(
                    i,
                    i < run.throwsLog.length ? run.throwsLog[i] : null,
                  ),
                ),
              ],
            ],
          ),
          gap10,
          Text(
            c.t(
              'Your signs above, Blitz’s below.',
              'Tes gestes en haut, ceux de Blitz en bas.',
            ),
            style: body(12, color: InkTone.soft),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _ThrowCell extends StatelessWidget {
  const _ThrowCell(this.index, this.move);
  final int index;
  final Json? move;
  @override
  Widget build(BuildContext c) {
    final (tint, color, icon, meaning) = switch (move?['outcome']) {
      'win' => (
        InkTone.mint,
        InkTone.good,
        Icons.check_rounded,
        c.t('Win', 'Victoire'),
      ),
      'loss' => (
        InkTone.rose,
        InkTone.bad,
        Icons.close_rounded,
        c.t('Loss', 'Défaite'),
      ),
      'draw' => (
        InkTone.lavender,
        InkTone.grape,
        Icons.horizontal_rule_rounded,
        c.t('Draw', 'Nul'),
      ),
      _ => (InkTone.bg, InkTone.soft, Icons.more_horiz_rounded, ''),
    };
    return Semantics(
      excludeSemantics: true,
      label: move == null
          ? '${index + 1}'
          : '$meaning, ${c.sign(move!['you'])} / ${c.sign(move!['bot'])}',
      child: Container(
        height: 104,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: tint, borderRadius: rounded(14)),
        child: move == null
            ? Text('${index + 1}', style: headline(18, color: color))
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Glyph(move!['you'], size: 28),
                  gap4,
                  Icon(icon, color: color, size: 20),
                  gap4,
                  Glyph(move!['bot'], size: 28),
                ],
              ),
      ),
    );
  }
}

class _Move extends StatelessWidget {
  const _Move(this.sign, this.player);
  final String sign, player;
  @override
  Widget build(BuildContext c) => Column(
    children: [
      Text(
        player,
        style: body(12, color: InkTone.soft, weight: 800, spacing: .7),
      ),
      gap8,
      Glyph(sign, size: 76),
      gap8,
      Text(c.sign(sign), style: headline(17)),
    ],
  );
}

class Results extends StatelessWidget {
  const Results(
    this.result, {
    super.key,
    required this.replay,
    required this.close,
    required this.busy,
  });
  final RoundResult result;
  final VoidCallback close, replay;
  final bool busy;
  @override
  Widget build(BuildContext c) {
    final r = result;
    return Stack(
      children: [
        SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              Row(
                children: [
                  RoundButton(
                    Icons.close_rounded,
                    label: c.t('Back to arcade', 'Retour'),
                    tap: busy ? null : close,
                  ),
                  gap12,
                  Expanded(child: Text(r.game.title, style: headline(21))),
                  if (r.newBest)
                    Pill(
                      c.t('New best', 'Record'),
                      icon: Icons.emoji_events_rounded,
                      color: InkTone.ink,
                      background: InkTone.honey,
                    ),
                ],
              ),
              gap16,
              ArtBox(
                r.game,
                purple: true,
                center: const Alignment(.1, -.13),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
                  child: Column(
                    children: [
                      Text(
                        r.cleared
                            ? c.t('Game cleared!', 'Partie gagnée !')
                            : r.early
                            ? c.t('Score saved', 'Score enregistré')
                            : c.t('Round complete', 'Partie terminée'),
                        style: headline(30, color: Colors.white),
                        textAlign: TextAlign.center,
                      ),
                      gap12,
                      Mascot(r.game, size: 148, tilt: -.08, float: true),
                      gap10,
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: r.score.toDouble()),
                        duration: c.still
                            ? Duration.zero
                            : const Duration(milliseconds: 850),
                        curve: Curves.easeOutCubic,
                        builder: (context, points, _) => Text(
                          '+${c.number(points.round())} pts',
                          style: headline(43, color: InkTone.lime),
                        ),
                      ),
                      if (r.bonus > 0) ...[
                        gap8,
                        Pill(
                          c.t(
                            'Includes ${r.bonus} daily bonus points',
                            'Dont ${r.bonus} points du défi du jour',
                          ),
                          color: Colors.white,
                          background: Colors.white24,
                          icon: Icons.bolt_rounded,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              gap16,
              Panel(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final item in [
                      (r.base, c.t('Base score', 'Score de base')),
                      (
                        r.hits,
                        r.game == Game.duel
                            ? c.t('Wins', 'Victoires')
                            : c.t('Hits', 'Réussites'),
                      ),
                      (r.attempts, c.t('Shots', 'Photos')),
                    ])
                      Expanded(
                        child: Column(
                          children: [
                            Text(c.number(item.$1), style: headline(24)),
                            gap4,
                            Text(
                              item.$2,
                              textAlign: TextAlign.center,
                              style: body(12, color: InkTone.soft),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              if (r.earned.isNotEmpty) ...[
                gap16,
                Text(
                  c.t('Badges unlocked', 'Badges débloqués'),
                  style: headline(21),
                ),
                gap10,
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final badge in r.earned)
                      if (badges.containsKey(badge))
                        Panel(
                          radius: 16,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Glyph(badges[badge]!.$1, size: 24),
                              gap8,
                              Text(
                                c.t(badges[badge]!.$2, badges[badge]!.$3),
                                style: body(13, weight: 800),
                              ),
                            ],
                          ),
                        ),
                  ],
                ),
              ],
              gap24,
              Row(
                children: [
                  Expanded(
                    child: ActionButton(
                      c.t('Play again', 'Rejouer'),
                      key: const Key('results.again'),
                      icon: Icons.replay_rounded,
                      busy: busy,
                      onPressed: replay,
                    ),
                  ),
                  gap12,
                  RoundButton(
                    Icons.ios_share_rounded,
                    key: const Key('results.share'),
                    label: c.t('Share score', 'Partager le score'),
                    color: InkTone.lavender,
                    ink: InkTone.grape,
                    tap: busy ? null : () => previewScore(c, r),
                  ),
                ],
              ),
              gap6,
              TextButton(
                key: const Key('results.close'),
                onPressed: busy ? null : close,
                child: Text(c.t('Back to arcade', 'Retour à l’arcade')),
              ),
            ],
          ),
        ),
        if (!c.still && (r.cleared || r.newBest))
          Positioned.fill(
            child: IgnorePointer(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1550),
                builder: (context, t, _) =>
                    CustomPaint(painter: _Celebration(t)),
              ),
            ),
          ),
      ],
    );
  }
}

class _Celebration extends CustomPainter {
  const _Celebration(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    final rng = math.Random(818);
    const colors = [
      InkTone.honey,
      InkTone.lime,
      Colors.pinkAccent,
      Colors.cyanAccent,
      Colors.white,
    ];
    for (int i = 0; i < 68; i++) {
      final left = i.isEven;
      final x = left ? 0.0 : size.width;
      final y = size.height * (.41 + rng.nextDouble() * .15);
      final speedX =
          size.width * (.3 + rng.nextDouble() * 1.35) * (left ? 1 : -1);
      final speedY = -size.height * (.9 + rng.nextDouble() * 1.1);
      final offset = Offset(
        x + t * speedX,
        y + t * speedY + size.height * 2.3 * t * t,
      );
      canvas.save();
      canvas.translate(offset.dx, offset.dy);
      canvas.rotate(t * 24 * rng.nextDouble());
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 6, height: 11),
          const Radius.circular(2),
        ),
        Paint()
          ..color = colors[i % colors.length].withValues(alpha: (1 - t * t)),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Celebration old) => old.t != t;
}
