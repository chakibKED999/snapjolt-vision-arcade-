import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/domain.dart';
import '../core/session.dart';
import '../ui/design.dart';
import '../ui/words.dart';
import 'challenge.dart';
import 'lens.dart';

class Finder extends StatelessWidget {
  const Finder({
    super.key,
    required this.lens,
    required this.run,
    required this.target,
    required this.exit,
    required this.shoot,
    required this.swap,
    required this.busy,
    required this.count,
    required this.photo,
  });
  final Lens lens;
  final Run run;
  final String? target, photo;
  final VoidCallback exit, shoot, swap;
  final bool busy;
  final int count;

  @override
  Widget build(BuildContext c) => ColoredBox(
    color: InkTone.ink,
    child: SafeArea(
      child: ListenableBuilder(
        listenable: lens,
        builder: (context, _) {
          final live = lens.status == CameraStatus.live;
          final timer = c.session.prefs.timer;
          final locked = count > 0 || busy;
          return LayoutBuilder(
            builder: (context, box) {
              final tall = MediaQuery.textScalerOf(c).scale(14) > 18;
              final minHeight = (tall ? 675.0 : 530.0).clamp(0.0, 2000.0);
              final content = Column(
                children: [
                  PlayHeader(run, dark: true, exit: busy ? null : exit),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                    child: _Prompt(run: run, target: target),
                  ),
                  Expanded(
                    child: Padding(
                      padding: side,
                      child: ClipRRect(
                        borderRadius: rounded(28),
                        child: ColoredBox(
                          color: const Color(0xFF0C0A16),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (photo != null)
                                Image.memory(
                                  base64Decode(photo!),
                                  fit: BoxFit.contain,
                                )
                              else if (live)
                                lens.view()
                              else if (!busy)
                                _NoCamera(lens),
                              if (live || busy)
                                const IgnorePointer(
                                  child: CustomPaint(painter: _Corners()),
                                ),
                              if (live && !locked)
                                Positioned(
                                  top: 13,
                                  right: 13,
                                  child: RoundButton(
                                    timer
                                        ? Icons.timer_3_rounded
                                        : Icons.timer_off_outlined,
                                    label: timer
                                        ? c.t(
                                            'Disable timer',
                                            'Désactiver le retardateur',
                                          )
                                        : c.t(
                                            '3-second timer',
                                            'Retardateur 3 s',
                                          ),
                                    tap: () => c.read.prefs.setTimer(!timer),
                                    color: timer
                                        ? InkTone.lime
                                        : Colors.black54,
                                    ink: timer ? InkTone.ink : Colors.white,
                                  ),
                                ),
                              if (count > 0)
                                ColoredBox(
                                  color: Colors.black38,
                                  child: Center(
                                    child: Text(
                                      '$count',
                                      style: headline(94, color: InkTone.lime),
                                    ),
                                  ),
                                ),
                              if (busy)
                                ColoredBox(
                                  color: Colors.black54,
                                  child: Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const CircularProgressIndicator(
                                          color: InkTone.lime,
                                        ),
                                        gap16,
                                        Text(
                                          c.t('Checking…', 'Analyse…'),
                                          style: body(
                                            16,
                                            weight: 800,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  gap12,
                  Padding(
                    padding: side,
                    child: Text(
                      run.game == Game.bingo
                          ? c.t(
                              'Keep the whole object in view.',
                              'Cadre l’objet en entier.',
                            )
                          : c.t(
                              'One hand in frame, fingers fully visible.',
                              'Une main dans le cadre, doigts bien visibles.',
                            ),
                      style: body(12.5, color: const Color(0xFFD9D7E8)),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  gap10,
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        RoundButton(
                          switch (run.game) {
                            Game.bingo => Icons.grid_view_rounded,
                            Game.duel => Icons.help_outline_rounded,
                            Game.echo => Icons.replay_rounded,
                          },
                          label: switch (run.game) {
                            Game.bingo => c.t('Change tile', 'Changer de case'),
                            Game.duel => c.t('Rules', 'Règles'),
                            Game.echo => c.t('Replay signs', 'Revoir la série'),
                          },
                          tap: locked ? null : swap,
                          color: Colors.white12,
                          ink: Colors.white,
                        ),
                        Semantics(
                          button: true,
                          label: c.t(
                            'Take and send photo',
                            'Prendre et envoyer la photo',
                          ),
                          child: GestureDetector(
                            key: const Key('game.shutter'),
                            onTap: !live || locked ? null : shoot,
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 180),
                              opacity: live && !locked ? 1 : .42,
                              child: Container(
                                width: 78,
                                height: 78,
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 3,
                                  ),
                                ),
                                child: const DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: InkTone.lime,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.camera_alt_rounded,
                                    size: 29,
                                    color: InkTone.ink,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        RoundButton(
                          Icons.cameraswitch_outlined,
                          label: c.t('Switch camera', 'Changer de caméra'),
                          tap: locked || !live || !lens.canFlip
                              ? null
                              : lens.flip,
                          color: Colors.white12,
                          ink: Colors.white,
                        ),
                      ],
                    ),
                  ),
                  gap6,
                  Text(
                    timer
                        ? c.t('Snap in 3s', 'Photo dans 3 s')
                        : c.t('Snap & send', 'Photo et envoi'),
                    style: body(12, weight: 750, color: Colors.white),
                  ),
                  gap12,
                ],
              );
              if (box.maxHeight >= minHeight) return content;
              return SingleChildScrollView(
                child: SizedBox(height: minHeight, child: content),
              );
            },
          );
        },
      ),
    ),
  );
}

class _NoCamera extends StatelessWidget {
  const _NoCamera(this.lens);
  final Lens lens;
  @override
  Widget build(BuildContext c) {
    final status = lens.status;
    if (status == CameraStatus.stopped) {
      return const Center(
        child: Icon(
          Icons.videocam_off_outlined,
          size: 44,
          color: Colors.white54,
        ),
      );
    }
    if (status == CameraStatus.starting) {
      return const Center(
        child: CircularProgressIndicator(color: InkTone.lime),
      );
    }
    final blocked = status == CameraStatus.blocked && !kIsWeb;
    final message = switch (status) {
      CameraStatus.denied || CameraStatus.blocked => c.t(
        'Allow camera access to take game photos.',
        'Autorise la caméra pour prendre les photos du jeu.',
      ),
      CameraStatus.missing => c.t(
        'No camera found. Connect a camera and retry.',
        'Aucune caméra détectée. Branche une caméra et réessaie.',
      ),
      _ => c.failure(const ArcadeError('camera')),
    };
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.no_photography_outlined,
              color: Colors.white,
              size: 33,
            ),
            gap10,
            Text(
              message,
              textAlign: TextAlign.center,
              style: body(14, color: Colors.white),
            ),
            gap16,
            ActionButton(
              blocked
                  ? c.t('Settings', 'Réglages')
                  : c.t('Try again', 'Réessayer'),
              compact: true,
              icon: blocked ? Icons.settings_outlined : Icons.refresh_rounded,
              onPressed: blocked ? openAppSettings : lens.start,
            ),
          ],
        ),
      ),
    );
  }
}

class _Prompt extends StatelessWidget {
  const _Prompt({required this.run, required this.target});
  final Run run;
  final String? target;
  @override
  Widget build(BuildContext c) {
    final title = switch (run.game) {
      Game.duel => c.t(
        'Throw ${run.turn + 1} of 5',
        'Manche ${run.turn + 1} sur 5',
      ),
      Game.echo => c.t(
        'Sign ${run.position + 1} of ${run.sequence.length}',
        'Geste ${run.position + 1} sur ${run.sequence.length}',
      ),
      Game.bingo => c.sign(target),
    };
    final hint = switch (run.game) {
      Game.duel => c.t(
        'Blitz won’t play ${c.sign(run.excluded).toLowerCase()}.',
        'Blitz ne jouera pas ${c.sign(run.excluded).toLowerCase()}.',
      ),
      Game.echo => c.t(
        'Level ${run.level}  •  ${run.hearts} hearts',
        'Niveau ${run.level}  •  ${run.hearts} cœurs',
      ),
      Game.bingo => c.t('Capture this object.', 'Photographie cet objet.'),
    };
    return Row(
      children: [
        if (run.game == Game.bingo)
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: rounded(17),
            ),
            child: Glyph(target!, size: 40),
          )
        else
          Avatar(run.game, size: 54, ring: Colors.white24),
        gap12,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: headline(22, color: Colors.white)),
              gap4,
              Text(hint, style: body(13, color: const Color(0xFFE5E2F8))),
            ],
          ),
        ),
        if (run.game == Game.duel) ...[
          gap6,
          Column(
            children: [
              Text(
                '${run.hits} – ${run.losses}',
                style: headline(20, color: InkTone.lime),
              ),
              Text(
                c.t('You • Blitz', 'Toi • Blitz'),
                style: body(10, color: Colors.white),
              ),
            ],
          ),
        ],
        if (run.game == Game.echo)
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Dots(
                count: run.sequence.length,
                filled: run.position,
                current: run.position,
                light: true,
              ),
            ),
          ),
      ],
    );
  }
}

class _Corners extends CustomPainter {
  const _Corners();
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: .75);
    final edge = size.shortestSide * .76;
    canvas.translate(size.width / 2, size.height / 2);
    for (int i = 0; i < 4; i++) {
      final x = edge / 2;
      canvas.drawPath(
        Path()
          ..moveTo(-x + 26, -x)
          ..lineTo(-x + 12, -x)
          ..quadraticBezierTo(-x, -x, -x, -x + 12)
          ..lineTo(-x, -x + 26),
        p,
      );
      canvas.rotate(1.57079632679);
    }
  }

  @override
  bool shouldRepaint(_Corners oldDelegate) => false;
}
