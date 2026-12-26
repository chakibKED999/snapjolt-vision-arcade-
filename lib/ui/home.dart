import 'dart:async';

import 'package:flutter/material.dart';

import '../core/domain.dart';
import '../core/session.dart';
import '../play/intro.dart';
import 'design.dart';
import 'profile.dart';
import 'records.dart';
import 'words.dart';

class ArcadeHome extends StatefulWidget {
  const ArcadeHome({super.key});
  @override
  State<ArcadeHome> createState() => _ArcadeHomeState();
}

class _ArcadeHomeState extends State<ArcadeHome> with WidgetsBindingObserver {
  bool refreshing = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ModalRoute.of(context)?.isCurrent == true) {
      unawaited(reload());
    }
  }

  Future<void> reload() async {
    if (refreshing || context.read.stage != Stage.ready) return;
    refreshing = true;
    try {
      await context.read.refresh();
    } catch (e) {
      if (mounted) toast(context, context.failure(e));
    } finally {
      refreshing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.session;
    final index = s.homeIndex;
    final tabs = [
      (Icons.home_rounded, context.t('Home', 'Accueil')),
      (Icons.sports_esports_rounded, context.t('Games', 'Jeux')),
      (Icons.emoji_events_rounded, context.t('Ranks', 'Classement')),
      (Icons.person_rounded, context.t('Profile', 'Profil')),
    ];
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) s.go(0);
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: reload,
            child: AnimatedSwitcher(
              duration: context.still
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              child: switch (index) {
                0 => const Dashboard(),
                1 => const Library(),
                2 => const Rankings(),
                _ => const PlayerPage(),
              },
            ),
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: InkTone.stroke)),
          ),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(10, 7, 10, 7),
            child: Row(
              children: [
                for (final (i, tab) in tabs.indexed)
                  Expanded(
                    child: Semantics(
                      selected: i == index,
                      button: true,
                      child: InkWell(
                        key: ValueKey('tab.$i'),
                        borderRadius: rounded(18),
                        onTap: () {
                          if (index != i) {
                            s.go(i);
                            if (i == 0 || i == 2) unawaited(reload());
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                width: 53,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: i == index
                                      ? InkTone.lavender
                                      : Colors.transparent,
                                  borderRadius: rounded(14),
                                ),
                                child: Icon(
                                  tab.$1,
                                  size: 25,
                                  color: i == index
                                      ? InkTone.purple
                                      : InkTone.soft,
                                ),
                              ),
                              const SizedBox(height: 3),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  tab.$2,
                                  style: body(
                                    11.5,
                                    color: i == index
                                        ? InkTone.grape
                                        : InkTone.soft,
                                    weight: i == index ? 800 : 650,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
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

class Dashboard extends StatelessWidget {
  const Dashboard({super.key});
  @override
  Widget build(BuildContext c) {
    final s = c.session, p = s.player!, catalog = s.games!;
    final game = p.activeGame ?? catalog.daily;
    final active = p.activeGame != null;
    final done = p.lastDaily == catalog.stamp;
    return ListView(
      key: const PageStorageKey('home'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
      children: [
        Row(
          children: [
            const Expanded(
              child: Align(alignment: Alignment.centerLeft, child: Brand()),
            ),
            gap10,
            RoundButton(
              s.prefs.reminders
                  ? Icons.notifications_active_rounded
                  : Icons.notifications_none_rounded,
              label: c.t('Preferences', 'Préférences'),
              tap: () => openScreen(c, const SettingsPage()),
            ),
            gap8,
            Semantics(
              label: c.t('Open profile', 'Ouvrir le profil'),
              button: true,
              child: GestureDetector(
                onTap: () => s.go(3),
                child: Avatar(p.avatar, size: 48),
              ),
            ),
          ],
        ),
        gap20,
        Text(
          c.t('Welcome,', 'Bienvenue,'),
          style: body(15, color: InkTone.soft, weight: 650),
        ),
        const SizedBox(height: 2),
        Text(p.fullName, style: headline(33), softWrap: true),
        gap16,
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 14),
          onTap: () => s.go(2),
          child: Row(
            children: [
              Expanded(
                flex: 11,
                child: _Stat(
                  'bolt',
                  c.t('Total points', 'Points cumulés'),
                  c.number(p.points),
                  const Color(0xFFFFF3C6),
                ),
              ),
              Container(height: 38, width: 1, color: InkTone.stroke),
              gap12,
              Expanded(
                flex: 10,
                child: _Stat(
                  'trophy',
                  c.t('Global rank', 'Classement'),
                  '#${c.number(p.rank)}',
                  InkTone.lavender,
                ),
              ),
            ],
          ),
        ),
        gap16,
        Semantics(
          button: true,
          child: GestureDetector(
            key: const Key('home.featured'),
            onTap: () => openGame(c, game),
            child: ArtBox(
              game,
              purple: true,
              child: LayoutBuilder(
                builder: (context, box) {
                  final artSize = box.maxWidth * .52;
                  return Stack(
                    alignment: Alignment.centerRight,
                    children: [
                      Positioned(
                        right: -artSize * .13,
                        child: Mascot(
                          game,
                          size: artSize,
                          tilt: .05,
                          float: true,
                        ),
                      ),
                      Positioned(
                        right: box.maxWidth * .37,
                        top: 13,
                        child: const Spark(size: 20, color: InkTone.lime),
                      ),
                      const Positioned(
                        right: 14,
                        bottom: 19,
                        child: Spark(size: 22),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          19,
                          18,
                          box.maxWidth * .39,
                          19,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Pill(
                                active
                                    ? c.t('IN PROGRESS', 'EN COURS')
                                    : done
                                    ? c.t('DAILY CLEARED', 'DÉFI RÉUSSI')
                                    : c.t(
                                        'DAILY +${catalog.bonus} PTS',
                                        'DÉFI +${catalog.bonus} PTS',
                                      ),
                                icon: active
                                    ? Icons.restore_rounded
                                    : done
                                    ? Icons.check_rounded
                                    : Icons.bolt_rounded,
                                color: InkTone.ink,
                                background: InkTone.lime,
                              ),
                            ),
                            gap12,
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                game.title,
                                style: headline(32, color: Colors.white),
                              ),
                            ),
                            gap4,
                            Text(
                              active
                                  ? c.t(
                                      'Pick up where you left off.',
                                      'Reprends ta partie.',
                                    )
                                  : game.tagline(c),
                              style: body(
                                13.2,
                                color: Colors.white,
                                weight: 600,
                                height: 1.36,
                              ),
                            ),
                            gap16,
                            ActionButton(
                              active
                                  ? c.t('Resume', 'Reprendre')
                                  : c.t('Play now', 'Jouer'),
                              compact: true,
                              color: Colors.white,
                              foreground: InkTone.ink,
                              icon: Icons.play_arrow_rounded,
                              onPressed: () => openGame(c, game),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
        gap12,
        Section(
          c.t('Your arcade', 'Ton arcade'),
          link: c.t('All games', 'Tous les jeux'),
          action: () => s.go(1),
        ),
        gap4,
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, g) in catalog.limits.keys.indexed) ...[
              if (i != 0) gap10,
              Expanded(
                child: Semantics(
                  button: true,
                  child: GestureDetector(
                    key: ValueKey('quick.${g.name}'),
                    onTap: () => openGame(c, g),
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      children: [
                        AspectRatio(
                          aspectRatio: 1.13,
                          child: ArtBox(
                            g,
                            radius: 21,
                            center: Alignment.center,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                const Positioned(
                                  top: 6,
                                  right: 7,
                                  child: Spark(size: 15),
                                ),
                                Positioned.fill(
                                  top: 8,
                                  bottom: -12,
                                  child: Mascot(g, tilt: i.isEven ? -.07 : .09),
                                ),
                              ],
                            ),
                          ),
                        ),
                        gap8,
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(g.title, style: headline(16)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        gap12,
        Section(
          c.t('Recent games', 'Parties récentes'),
          link: c.t('History', 'Historique'),
          action: () => openScreen(c, const HistoryPage()),
        ),
        gap4,
        const RecentGames(),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.glyph, this.label, this.value, this.background);
  final String glyph, label, value;
  final Color background;
  @override
  Widget build(BuildContext c) => Row(
    children: [
      Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: background, borderRadius: rounded(14)),
        child: Glyph(glyph, size: 26),
      ),
      gap10,
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: headline(24)),
            ),
            const SizedBox(height: 2),
            Text(label, style: body(11.5, weight: 650, color: InkTone.soft)),
          ],
        ),
      ),
    ],
  );
}

class Library extends StatelessWidget {
  const Library({super.key});
  @override
  Widget build(BuildContext c) {
    final s = c.session;
    return ListView(
      key: const PageStorageKey('library'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
      children: [
        Text(c.t('Games', 'Jeux'), style: headline(36)),
        gap6,
        Text(
          c.t(
            'Pick a game and get your camera ready.',
            'Choisis un jeu et prépare ta caméra.',
          ),
          style: body(14, color: InkTone.soft),
        ),
        gap20,
        for (final game in s.games!.limits.keys) ...[
          Semantics(
            button: true,
            child: GestureDetector(
              key: ValueKey('game.${game.name}'),
              onTap: () => openGame(c, game),
              child: ArtBox(
                game,
                child: LayoutBuilder(
                  builder: (context, box) {
                    final size = box.maxWidth * .475;
                    final active = s.player!.activeGame == game;
                    return Stack(
                      alignment: Alignment.centerRight,
                      children: [
                        Positioned(
                          right: -size * .07,
                          bottom: -size * .025,
                          child: Mascot(game, size: size, tilt: .04),
                        ),
                        const Positioned(right: 13, top: 15, child: Spark()),
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            18,
                            17,
                            box.maxWidth * .44,
                            17,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Pill(
                                active
                                    ? c.t('In progress', 'En cours')
                                    : game.tag(c),
                                color: InkTone.ink,
                                background: Colors.white.withValues(alpha: .76),
                                icon: active
                                    ? Icons.restore_rounded
                                    : game == Game.bingo
                                    ? Icons.photo_camera_outlined
                                    : Icons.back_hand_outlined,
                              ),
                              gap10,
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(game.title, style: headline(28)),
                              ),
                              gap4,
                              Text(
                                game.tagline(c),
                                style: body(13.5, weight: 650),
                              ),
                              gap12,
                              Row(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: const BoxDecoration(
                                      color: InkTone.ink,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.arrow_forward_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                  gap8,
                                  Flexible(
                                    child: Text(
                                      c.t(
                                        'Best ${s.player!.best[game.name] ?? 0}',
                                        'Record ${s.player!.best[game.name] ?? 0}',
                                      ),
                                      style: body(12, weight: 800),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          gap16,
        ],
      ],
    );
  }
}
