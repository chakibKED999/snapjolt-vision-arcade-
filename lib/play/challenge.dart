import 'dart:async';

import 'package:flutter/material.dart';

import '../core/domain.dart';
import '../core/session.dart';
import '../ui/design.dart';
import '../ui/words.dart';

class PlayHeader extends StatelessWidget {
  const PlayHeader(
    this.run, {
    super.key,
    required this.exit,
    this.dark = false,
  });
  final Run run;
  final VoidCallback? exit;
  final bool dark;
  @override
  Widget build(BuildContext c) {
    final color = dark ? Colors.white : InkTone.ink;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 16, 8),
      child: Row(
        children: [
          RoundButton(
            Icons.close_rounded,
            label: c.t('Leave game', 'Quitter la partie'),
            tap: exit,
            color: dark ? Colors.white12 : Colors.white,
            ink: color,
          ),
          gap12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(run.game.title, style: headline(20, color: color)),
                Text(
                  c.t(
                    '${run.attempts} / ${run.limit} shots',
                    '${run.attempts} / ${run.limit} photos',
                  ),
                  style: body(
                    12,
                    color: dark ? const Color(0xFFC8C7DB) : InkTone.soft,
                  ),
                ),
              ],
            ),
          ),
          Pill(
            '${run.score} pts',
            color: InkTone.ink,
            background: InkTone.lime,
            icon: Icons.bolt_rounded,
          ),
        ],
      ),
    );
  }
}

class BingoGrid extends StatelessWidget {
  const BingoGrid(
    this.run, {
    super.key,
    required this.onTile,
    required this.exit,
  });
  final Run run;
  final void Function(String) onTile;
  final VoidCallback exit;
  @override
  Widget build(BuildContext c) {
    return SafeArea(
      child: Column(
        children: [
          PlayHeader(run, exit: exit),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Pill(
                            c.roomName(run.room!),
                            icon: Icons.place_outlined,
                          ),
                          gap10,
                          Text(
                            c.t('Pick a tile', 'Choisis une case'),
                            style: headline(29),
                          ),
                          gap6,
                          Text(
                            c.t(
                              'Line up three photos to win.',
                              'Aligne trois photos pour gagner.',
                            ),
                            style: body(14, color: InkTone.soft),
                          ),
                        ],
                      ),
                    ),
                    const Mascot(Game.bingo, size: 86, tilt: .15),
                  ],
                ),
                gap20,
                Board(run, onTile: onTile),
                gap20,
                Row(
                  children: [
                    const Glyph('target', size: 36),
                    gap10,
                    Expanded(
                      child: Text(
                        c.t(
                          'Tap an object you can see nearby. Use the rear camera to show it to Pico.',
                          'Choisis un objet accessible. Montre-le à Pico avec la caméra arrière.',
                        ),
                        style: body(13, color: InkTone.soft),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class Board extends StatelessWidget {
  const Board(this.run, {super.key, this.onTile});
  final Run run;
  final ValueChanged<String>? onTile;
  @override
  Widget build(BuildContext c) {
    final compact = onTile == null;
    return LayoutBuilder(
      builder: (context, box) {
        final gap = compact ? 5.0 : 9.0;
        final cell = (box.maxWidth - gap * 2) / 3;
        final labelHeight = MediaQuery.textScalerOf(c).scale(12) * 2.6;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (i, tile) in run.board.indexed)
              SizedBox(
                width: cell - .01,
                height: compact ? cell * .58 : cell * .77 + labelHeight,
                child: _Tile(
                  tile,
                  marked: run.marked.contains(i),
                  winner: run.line.contains(i),
                  onTile: onTile,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(
    this.tile, {
    required this.marked,
    required this.winner,
    this.onTile,
  });
  final String tile;
  final bool marked, winner;
  final ValueChanged<String>? onTile;
  @override
  Widget build(BuildContext c) {
    final compact = onTile == null;
    return Semantics(
      button: !compact,
      selected: marked,
      label: c.sign(tile),
      excludeSemantics: true,
      child: Material(
        color: winner
            ? InkTone.lime
            : marked
            ? InkTone.mint
            : Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: rounded(compact ? 12 : 21),
          side: BorderSide(
            color: marked ? const Color(0xFF33B583) : InkTone.stroke,
            width: marked ? 1.8 : 1,
          ),
        ),
        child: InkWell(
          key: ValueKey('tile.$tile'),
          onTap: marked || compact ? null : () => onTile!(tile),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Padding(
                padding: EdgeInsets.all(compact ? 4 : 7),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(child: Glyph(tile, size: compact ? 30 : 49)),
                    if (!compact) ...[
                      gap8,
                      Text(
                        c.sign(tile),
                        style: body(12.2, weight: 800),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              if (marked)
                Positioned(
                  right: 5,
                  top: 5,
                  child: Icon(
                    Icons.check_circle_rounded,
                    color: InkTone.good,
                    size: compact ? 16 : 21,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class EchoDemo extends StatefulWidget {
  const EchoDemo(this.run, {super.key, required this.exit, required this.done});
  final Run run;
  final VoidCallback exit, done;
  @override
  State<EchoDemo> createState() => _EchoDemoState();
}

class _EchoDemoState extends State<EchoDemo> with WidgetsBindingObserver {
  Timer? timer;
  int step = -1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      timer?.cancel();
      if (mounted) setState(() => step = -1);
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void watch() {
    timer?.cancel();
    setState(() => step = 0);
    context.read.prefs.play(Cue.tick);
    timer = Timer.periodic(const Duration(milliseconds: 1250), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (step == widget.run.sequence.length - 1) {
        t.cancel();
        widget.done();
      } else {
        context.read.prefs.play(Cue.tick);
        setState(() => step++);
      }
    });
  }

  @override
  Widget build(BuildContext c) {
    final r = widget.run;
    final list = r.sequence;
    return SafeArea(
      child: Column(
        children: [
          PlayHeader(r, exit: widget.exit),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              children: [
                Align(
                  child: Pill(
                    c.t('LEVEL ${r.level} / 3', 'NIVEAU ${r.level} / 3'),
                  ),
                ),
                gap16,
                Text(
                  step < 0
                      ? c.t('Ready to remember?', 'Prêt à mémoriser ?')
                      : c.t('Watch closely', 'Regarde bien'),
                  textAlign: TextAlign.center,
                  style: headline(29),
                ),
                gap12,
                Text(
                  c.t(
                    'Repeat ${list.length} signs in order.',
                    'Reproduis les ${list.length} gestes dans l’ordre.',
                  ),
                  textAlign: TextAlign.center,
                  style: body(14, color: InkTone.soft),
                ),
                gap24,
                ArtBox(
                  Game.echo,
                  center: Alignment.center,
                  child: SizedBox(
                    height: MediaQuery.sizeOf(c).height.clamp(420, 850) * .35,
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: c.still
                            ? Duration.zero
                            : const Duration(milliseconds: 160),
                        transitionBuilder: (w, a) => ScaleTransition(
                          scale: Tween(begin: .8, end: 1.0).animate(a),
                          child: FadeTransition(opacity: a, child: w),
                        ),
                        child: step < 0
                            ? const Mascot(Game.echo, size: 193, float: true)
                            : Semantics(
                                liveRegion: true,
                                key: ValueKey(step),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Flexible(
                                      child: Glyph(list[step], size: 144),
                                    ),
                                    gap12,
                                    Text(
                                      c.sign(list[step]),
                                      style: headline(27),
                                    ),
                                  ],
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
                gap20,
                Dots(count: list.length, filled: step + 1, current: -1),
                gap24,
                if (step < 0)
                  ActionButton(
                    c.t('Show the sequence', 'Voir la série'),
                    key: const Key('echo.watch'),
                    onPressed: watch,
                    icon: Icons.play_arrow_rounded,
                  )
                else
                  Text(
                    '${step + 1} / ${list.length}',
                    textAlign: TextAlign.center,
                    style: headline(22, color: InkTone.grape),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class Dots extends StatelessWidget {
  const Dots({
    super.key,
    required this.count,
    required this.filled,
    required this.current,
    this.light = false,
  });
  final int count, filled, current;
  final bool light;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (int i = 0; i < count; i++)
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 8,
          width: i == current ? 34 : 21,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            borderRadius: rounded(10),
            color: i < filled
                ? (light ? InkTone.lime : InkTone.purple)
                : i == current
                ? Colors.white
                : light
                ? Colors.white30
                : const Color(0xFFDAD7E9),
          ),
        ),
    ],
  );
}
