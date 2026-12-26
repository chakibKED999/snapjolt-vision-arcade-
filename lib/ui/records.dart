import 'package:flutter/material.dart';

import '../core/domain.dart';
import '../core/session.dart';
import '../play/score_card.dart';
import 'design.dart';
import 'words.dart';

class _StreamIssue extends StatelessWidget {
  const _StreamIssue({required this.retry});
  final VoidCallback retry;
  @override
  Widget build(BuildContext c) => Panel(
    child: Column(
      children: [
        Text(
          c.t(
            'Couldn’t load scores. Check your connection.',
            'Scores indisponibles. Vérifie ta connexion.',
          ),
          style: body(14),
        ),
        TextButton.icon(
          onPressed: retry,
          icon: const Icon(Icons.refresh),
          label: Text(c.t('Retry', 'Réessayer')),
        ),
      ],
    ),
  );
}

class RecentGames extends StatefulWidget {
  const RecentGames({super.key});
  @override
  State<RecentGames> createState() => _RecentGamesState();
}

class _RecentGamesState extends State<RecentGames> {
  late Stream<List<RoundResult>> _stream = context.read.api.history(2);
  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _stream,
    builder: (c, snap) {
      if (snap.hasError) {
        return _StreamIssue(
          retry: () => setState(() => _stream = c.read.api.history(2)),
        );
      }
      if (!snap.hasData) return const Loading();
      if (snap.data!.isEmpty) return const NoRounds();
      return Column(
        children: [
          for (final r in snap.data!) ...[_HistoryTile(r), gap10],
        ],
      );
    },
  );
}

class NoRounds extends StatelessWidget {
  const NoRounds({super.key});
  @override
  Widget build(BuildContext c) => Panel(
    child: Row(
      children: [
        const Glyph('target', size: 40),
        gap12,
        Expanded(
          child: Text(
            c.t(
              'Play your first game to start your history.',
              'Joue ta première partie pour démarrer ton historique.',
            ),
            style: body(14, color: InkTone.slate),
          ),
        ),
      ],
    ),
  );
}

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});
  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  int limit = 20;
  Game? filter;
  late Stream<List<RoundResult>> stream = context.read.api.history(limit + 1);
  void update() {
    setState(() => stream = context.read.api.history(limit + 1));
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: Text(c.t('Game history', 'Historique'))),
    body: SafeArea(
      child: StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return Padding(
              padding: side,
              child: _StreamIssue(retry: update),
            );
          }
          if (!snap.hasData) return const Loading();
          final rounds = snap.data!;
          if (rounds.isEmpty) {
            return const Padding(
              padding: side,
              child: Align(alignment: Alignment.topCenter, child: NoRounds()),
            );
          }
          final filtered = rounds
              .take(limit)
              .where((r) => filter == null || r.game == filter)
              .toList();
          return Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: side,
                child: Row(
                  children: [
                    for (final game in [null, ...Game.values]) ...[
                      ChoiceChip(
                        selected: filter == game,
                        showCheckmark: false,
                        selectedColor: InkTone.purple,
                        side: BorderSide.none,
                        backgroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: rounded(24),
                        ),
                        label: Text(
                          game?.title ?? c.t('All', 'Tout'),
                          style: body(
                            13,
                            weight: 800,
                            color: filter == game ? Colors.white : InkTone.ink,
                          ),
                        ),
                        onSelected: (_) => setState(() => filter = game),
                      ),
                      gap8,
                    ],
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(20),
                  itemCount: filtered.length + 1,
                  itemBuilder: (c, i) {
                    if (i == filtered.length) {
                      return Column(
                        children: [
                          if (filtered.isEmpty)
                            Text(
                              c.t(
                                'No matches in these rounds.',
                                'Aucun résultat pour ces parties.',
                              ),
                              style: body(14),
                            ),
                          if (rounds.length > limit)
                            TextButton(
                              onPressed: () {
                                limit += 20;
                                update();
                              },
                              child: Text(
                                c.t(
                                  'Load older games',
                                  'Charger les anciennes parties',
                                ),
                              ),
                            ),
                        ],
                      );
                    }
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _HistoryTile(filtered[i], detail: true),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile(this.round, {this.detail = false});
  final RoundResult round;
  final bool detail;
  @override
  Widget build(BuildContext c) {
    final r = round;
    return Panel(
      padding: const EdgeInsets.all(13),
      child: Column(
        children: [
          Row(
            children: [
              Avatar(r.game, size: 48, ring: r.game.tint),
              gap12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.game.title, style: headline(18)),
                    gap4,
                    Text(
                      c.when(r.finished),
                      style: body(12.5, color: InkTone.soft),
                    ),
                  ],
                ),
              ),
              gap6,
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '+${c.number(r.score)}',
                    style: headline(21, color: InkTone.grape),
                  ),
                  Text(
                    r.attempts == 1
                        ? c.t('1 shot', '1 photo')
                        : c.t('${r.attempts} shots', '${r.attempts} photos'),
                    style: body(11.5, color: InkTone.soft),
                  ),
                ],
              ),
            ],
          ),
          if (detail) ...[
            gap12,
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  Pill(
                    r.cleared
                        ? c.t('Cleared', 'Réussi')
                        : r.early
                        ? c.t('Ended early', 'Arrêt anticipé')
                        : c.t('Finished', 'Terminé'),
                    background: r.cleared ? InkTone.mint : InkTone.bg,
                    color: r.cleared ? InkTone.good : InkTone.slate,
                  ),
                  Pill(
                    r.hits == 1
                        ? c.t('1 hit', '1 réussite')
                        : c.t('${r.hits} hits', '${r.hits} réussites'),
                    background: InkTone.bg,
                    color: InkTone.slate,
                  ),
                  if (r.bonus > 0) Pill('+${r.bonus} bonus'),
                  if (r.room != null)
                    Pill(
                      c.roomName(r.room!),
                      background: InkTone.bg,
                      color: InkTone.slate,
                    ),
                  InkWell(
                    onTap: () => previewScore(c, r),
                    borderRadius: rounded(24),
                    child: Pill(
                      c.t('Share score', 'Partager'),
                      icon: Icons.ios_share_rounded,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class Rankings extends StatefulWidget {
  const Rankings({super.key});
  @override
  State<Rankings> createState() => _RankingsState();
}

class _RankingsState extends State<Rankings> {
  late Stream<List<Standing>> stream = context.read.api.standings();
  @override
  Widget build(BuildContext c) {
    final s = c.session, p = s.player!;
    return StreamBuilder(
      stream: stream,
      builder: (ctx, snap) {
        final rows = snap.data ?? [];
        final own =
            rows.where((row) => row.uid == s.api.uid).firstOrNull ??
            Standing(s.api.uid!, p.nickname, p.avatar, p.points, p.rank);
        return ListView(
          key: const PageStorageKey('rankings'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
          children: [
            Text(c.t('Leaderboard', 'Classement'), style: headline(34)),
            gap6,
            Text(
              c.t(
                'Top 50 players by total points.',
                'Les 50 meilleurs scores cumulés.',
              ),
              style: body(14, color: InkTone.soft),
            ),
            gap16,
            if (snap.hasError)
              _StreamIssue(
                retry: () => setState(() => stream = c.read.api.standings()),
              )
            else if (!snap.hasData)
              const Loading()
            else if (rows.isEmpty)
              Notice(
                c.t('Scores will appear here.', 'Les scores apparaîtront ici.'),
              )
            else ...[
              ArtBox(
                Game.echo,
                purple: true,
                center: const Alignment(0, .07),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 18, 10, 18),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final index
                          in rows.length >= 3
                              ? [1, 0, 2]
                              : List.generate(rows.length, (i) => i))
                        Expanded(child: _Podium(rows[index])),
                    ],
                  ),
                ),
              ),
              gap16,
              _Line(own, me: true),
              if (rows.length > 3) ...[
                gap20,
                Section(c.t('The field', 'Autres joueurs')),
                gap12,
                for (final row in rows.skip(3)) ...[
                  if (row.uid != s.api.uid) ...[_Line(row), gap8],
                ],
              ] else ...[
                gap16,
                Notice(
                  c.t(
                    'Players with the same score share a rank. Only your arcade nickname appears here.',
                    'Les ex æquo partagent le même rang. Seul ton pseudo apparaît ici.',
                  ),
                  icon: Icons.shield_outlined,
                ),
              ],
            ],
          ],
        );
      },
    );
  }
}

class _Podium extends StatelessWidget {
  const _Podium(this.standing);
  final Standing standing;
  @override
  Widget build(BuildContext c) {
    final first = standing.rank == 1;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (first) const Glyph('crown', size: 31),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Avatar(
                    standing.avatar,
                    size: first ? 86 : 67,
                    ring: first ? InkTone.honey : Colors.white,
                  ),
                ),
                Pill(
                  '#${standing.rank}',
                  color: InkTone.ink,
                  background: first ? InkTone.honey : Colors.white,
                ),
              ],
            ),
          ),
          gap8,
          Text(
            standing.nickname,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: body(12, color: Colors.white, weight: 750),
          ),
          gap6,
          Text(
            c.number(standing.points),
            style: headline(first ? 24 : 20, color: InkTone.lime),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.row, {this.me = false});
  final Standing row;
  final bool me;
  @override
  Widget build(BuildContext c) => Panel(
    color: me ? InkTone.lavender : Colors.white,
    border: me ? const Color(0xFFD0C6FF) : InkTone.stroke,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: Row(
      children: [
        Text(
          '#${c.number(row.rank)}',
          style: headline(18, color: me ? InkTone.grape : InkTone.soft),
        ),
        gap10,
        Avatar(row.avatar, size: 42),
        gap10,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (me)
                Text(
                  c.t('YOU', 'TOI'),
                  style: body(
                    10,
                    color: InkTone.grape,
                    weight: 800,
                    spacing: .5,
                  ),
                ),
              Text(row.nickname, style: body(13.5, weight: 750)),
            ],
          ),
        ),
        gap8,
        Text(c.number(row.points), style: headline(19)),
      ],
    ),
  );
}
