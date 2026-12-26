import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/domain.dart';
import '../core/session.dart';
import '../ui/design.dart';
import '../ui/words.dart';
import 'challenge.dart';
import 'finder.dart';
import 'lens.dart';
import 'results.dart';

enum _Scene { board, watch, camera, verdict, results, issue }

class PlayPage extends StatefulWidget {
  const PlayPage({super.key, required this.initial, this.lens});
  final Run initial;
  final Lens? lens;
  @override
  State<PlayPage> createState() => _PlayPageState();
}

class _PlayPageState extends State<PlayPage> with WidgetsBindingObserver {
  late Run run;
  late final Lens lens;
  late _Scene scene;
  RoundResult? result;
  String? target, photo, turnId;
  bool busy = false, background = false, leaving = false, pausing = false;
  int watchVersion = 0;
  int count = 0, token = 0;
  Object? problem;
  VoidCallback? retry;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    run = widget.initial;
    lens = widget.lens ?? CameraLens(front: run.game != Game.bingo);
    scene = run.over
        ? _Scene.verdict
        : switch (run.game) {
            Game.bingo => _Scene.board,
            Game.echo => _Scene.watch,
            Game.duel => _Scene.camera,
          };
    if (scene == _Scene.camera) unawaited(lens.start());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    token++;
    lens.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (background &&
          scene == _Scene.camera &&
          !busy &&
          !pausing &&
          !leaving) {
        unawaited(lens.start());
      }
      background = false;
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden ||
        (state == AppLifecycleState.inactive &&
            lens.status == CameraStatus.live)) {
      background = true;
      token++;
      if (mounted) setState(() => count = 0);
      unawaited(lens.stop());
    }
  }

  void camera([String? tile]) {
    if (pausing || leaving) return;
    setState(() {
      scene = _Scene.camera;
      target = tile;
      photo = null;
      turnId = null;
    });
    if (!background) unawaited(lens.start());
  }

  void change() {
    if (run.game == Game.duel) {
      sheet<void>(
        context,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.t('Beat Blitz', 'Bats Blitz'), style: headline(24)),
            gap16,
            for (final (a, b) in [
              ('rock', 'scissors'),
              ('scissors', 'paper'),
              ('paper', 'rock'),
            ]) ...[
              Row(
                children: [
                  Glyph(a, size: 35),
                  gap10,
                  Expanded(
                    child: Text(context.sign(a), style: body(15, weight: 800)),
                  ),
                  const Icon(Icons.arrow_forward_rounded),
                  gap12,
                  Glyph(b, size: 35),
                  gap10,
                  Expanded(
                    child: Text(context.sign(b), style: body(15, weight: 800)),
                  ),
                ],
              ),
              gap12,
            ],
            Text(
              run.game.rules(context)[1],
              style: body(14, color: InkTone.soft),
            ),
          ],
        ),
      );
      return;
    }
    unawaited(lens.stop());
    setState(
      () => scene = run.game == Game.bingo ? _Scene.board : _Scene.watch,
    );
  }

  Future<void> shoot() async {
    if (busy || count > 0 || background || lens.status != CameraStatus.live) {
      return;
    }
    final serial = ++token;
    final prefs = context.read.prefs;
    if (prefs.timer) {
      for (int i = 3; i > 0; i--) {
        if (!mounted || serial != token) return;
        setState(() => count = i);
        unawaited(prefs.play(Cue.tick));
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
    if (!mounted || serial != token || background) return;
    setState(() {
      busy = true;
      count = 0;
    });
    try {
      final jpeg = await lens.capture();
      if (!mounted) return;
      if (serial != token || background) {
        setState(() => busy = false);
        if (!background) unawaited(lens.start());
        return;
      }
      setState(() {
        photo = jpeg;
        turnId = const Uuid().v4();
      });
      unawaited(lens.stop());
      await submit();
    } catch (e) {
      if (mounted) showProblem(e, () => camera(target));
    }
  }

  Future<void> submit() async {
    final s = context.read;
    setState(() {
      scene = _Scene.camera;
      busy = true;
    });
    try {
      final updated = await s.api.submit(run, turnId!, photo!, target);
      if (mounted) verdict(updated);
    } catch (e) {
      if (!mounted) return;
      if (e is ArcadeError &&
          [
            'bad_image',
            'image_size',
            'invalid_request',
            'invalid_tile',
          ].contains(e.code)) {
        showProblem(e, () => camera(target));
      } else {
        // The network may have failed after the server committed the prediction.
        // Resume first, then retry the same ID only if the turn was not saved.
        showProblem(e, recover);
      }
    }
  }

  Future<void> recover() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final updated = await context.read.api.resume(run.id);
      if (!mounted) return;
      if (updated.attempts > run.attempts || updated.over) {
        if (updated.lastId != turnId) photo = null;
        verdict(updated);
      } else {
        await submit();
      }
    } catch (e) {
      if (mounted) showProblem(e, recover);
    }
  }

  void verdict(Run updated) {
    setState(() {
      run = updated;
      scene = _Scene.verdict;
      busy = false;
    });
    unawaited(context.read.prefs.play(updated.last!.cue));
  }

  void showProblem(Object error, VoidCallback again) {
    setState(() {
      problem = error;
      retry = again;
      busy = false;
      scene = _Scene.issue;
    });
    unawaited(lens.stop());
  }

  Future<void> next() async {
    if (busy) return;
    if (run.over) {
      await save();
      return;
    }
    photo = null;
    if (run.game == Game.bingo) {
      setState(() => scene = _Scene.board);
    } else if (run.game == Game.echo && run.last?.outcome == 'level') {
      setState(() => scene = _Scene.watch);
    } else {
      camera();
    }
  }

  Future<void> save() async {
    if (busy) return;
    final s = context.read;
    unawaited(lens.stop());
    setState(() => busy = true);
    try {
      final saved = await s.api.finish(run.id);
      if (!mounted) return;
      if (saved == null) {
        close();
        return;
      }
      setState(() {
        result = saved;
        scene = _Scene.results;
        busy = false;
        photo = null;
      });
      unawaited(s.prefs.play(Cue.finish));
      unawaited(s.prefs.reward(saved));
      try {
        await s.refresh();
      } catch (_) {
        /* The game was committed. Refresh on return. */
      }
    } catch (e) {
      if (mounted) showProblem(e, save);
    }
  }

  Future<void> replay() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final another = await context.read.api.start(
        run.game,
        run.room ?? Room.desk,
      );
      if (!mounted) return;
      setState(() {
        run = another;
        busy = false;
        photo = null;
        turnId = null;
        target = null;
        result = null;
        scene = switch (run.game) {
          Game.duel => _Scene.camera,
          Game.echo => _Scene.watch,
          Game.bingo => _Scene.board,
        };
      });
      if (scene == _Scene.camera && !background) unawaited(lens.start());
    } catch (e) {
      if (!mounted) return;
      setState(() => busy = false);
      toast(context, context.failure(e));
    }
  }

  void close() {
    if (leaving || !mounted) return;
    leaving = true;
    Navigator.pop(context);
  }

  Future<void> exit() async {
    if (busy || leaving || pausing) return;
    if (scene == _Scene.results || scene == _Scene.issue) {
      close();
      return;
    }
    token++;
    if (count > 0) setState(() => count = 0);
    if (run.over) {
      await save();
      return;
    }
    final reopen =
        scene == _Scene.camera &&
        (lens.status == CameraStatus.live ||
            lens.status == CameraStatus.starting);
    setState(() {
      pausing = true;
      // Cancel a running sequence so that it cannot open a camera under a sheet.
      watchVersion++;
    });
    if (reopen) unawaited(lens.stop());
    final c = context;
    final response = await sheet<String>(
      c,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(c.t('Pause game?', 'Mettre en pause ?'), style: headline(26)),
          gap12,
          Text(
            c.t(
              'Your progress is saved. Finish now to bank ${run.score} points or come back later.',
              'Ta progression est sauvegardée. Termine pour garder tes ${run.score} points ou reprends plus tard.',
            ),
            style: body(14),
          ),
          gap20,
          ActionButton(
            c.t('Keep playing', 'Continuer'),
            onPressed: () => Navigator.pop(c, 'play'),
            icon: Icons.play_arrow_rounded,
          ),
          gap8,
          TextButton(
            onPressed: () => Navigator.pop(c, 'later'),
            child: Text(c.t('Save for later', 'Reprendre plus tard')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, 'end'),
            child: Text(
              run.attempts == 0
                  ? c.t('Cancel game', 'Annuler la partie')
                  : c.t('End & save score', 'Terminer et enregistrer'),
            ),
          ),
        ],
      ),
    );
    if (!mounted) return;
    pausing = false;
    if (response == 'later') {
      close();
    } else if (response == 'end') {
      await save();
    } else if (reopen && !background) {
      unawaited(lens.start());
    }
  }

  @override
  Widget build(BuildContext c) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) exit();
    },
    child: Scaffold(
      body: switch (scene) {
        _Scene.board => BingoGrid(run, onTile: camera, exit: exit),
        _Scene.watch => EchoDemo(
          run,
          key: ValueKey(watchVersion),
          done: camera,
          exit: exit,
        ),
        _Scene.camera => Finder(
          lens: lens,
          run: run,
          target: target,
          exit: exit,
          shoot: shoot,
          swap: change,
          busy: busy,
          count: count,
          photo: photo,
        ),
        _Scene.verdict => TurnCard(
          run,
          next: next,
          exit: exit,
          photo: photo,
          saving: busy,
        ),
        _Scene.results => Results(
          result!,
          replay: replay,
          close: close,
          busy: busy,
        ),
        _Scene.issue => SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Mascot(run.game, size: 135),
                  gap20,
                  Text(c.t('One moment', 'Un instant'), style: headline(28)),
                  gap12,
                  Text(
                    c.failure(problem),
                    style: body(15, color: InkTone.soft),
                    textAlign: TextAlign.center,
                  ),
                  gap16,
                  ActionButton(
                    c.t('Try again', 'Réessayer'),
                    busy: busy,
                    onPressed: retry,
                    icon: Icons.refresh_rounded,
                  ),
                  TextButton(
                    onPressed: busy ? null : close,
                    child: Text(c.t('Back to arcade', 'Retour à l’arcade')),
                  ),
                ],
              ),
            ),
          ),
        ),
      },
    ),
  );
}
