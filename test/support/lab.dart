import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:snapjolt/core/domain.dart';
import 'package:snapjolt/core/preferences.dart';
import 'package:snapjolt/core/session.dart';
import 'package:snapjolt/play/lens.dart';

Json gameJson(Game game) => {
  'id': '281ec810-6221-4670-9671-ad690c414da1',
  'game': game.name,
  'attempts': 0,
  'hits': 0,
  'score': 0,
  'limit': game == Game.echo ? 15 : 10,
  'over': false,
  'cleared': false,
  'last': null,
  'excluded': 'scissors',
  'turn': 0,
  'losses': 0,
  'level': 1,
  'sequence': ['paper', 'up'],
  'position': 0,
  'hearts': 3,
  'room': game == Game.bingo ? 'desk' : null,
  'board': [
    'keyboard',
    'book',
    'laptop',
    'clock',
    'cup',
    'mouse',
    'cell phone',
    'chair',
    'bottle',
  ],
  'marked': <int>[],
  'line': <int>[],
};

final demoResult = <String, dynamic>{
  'id': 'a',
  'game': 'duel',
  'score': 325,
  'base': 250,
  'bonus': 75,
  'hits': 4,
  'attempts': 5,
  'cleared': true,
  'early': false,
  'earned': ['duelist', 'daily'],
  'newBest': true,
  'finished': '2026-12-26T14:23:05Z',
};

class LabService implements ArcadeService {
  LabService({this.authenticated = true, this.fresh = false});
  bool authenticated, fresh;
  int sent = 0, finished = 0;
  bool failSave = false, loseValidation = false, failStart = false;
  Json? current;
  String? _lastId;
  String first = 'Lina', last = 'Benali';
  Game avatar = Game.echo;
  String? resetEmail;

  @override
  bool get local => !const bool.fromEnvironment('STORE');
  @override
  String? get email => authenticated ? 'lina@example.test' : null;
  @override
  String? get uid => authenticated ? 'abc' : null;

  @override
  Future<Profile> fetchProfile() async => Profile({
    'first': first,
    'last': last,
    'avatar': avatar.name,
    'email': email,
    'nickname': 'Neon Fox 2440',
    'rank': fresh ? 1 : 4,
    'points': fresh ? 0 : 2840,
    'played': fresh ? 0 : 18,
    'clears': fresh ? 0 : 12,
    'streak': fresh ? 0 : 4,
    'best': fresh ? <String, int>{} : {'duel': 250, 'echo': 405, 'bingo': 320},
    'wins': fresh ? <String, int>{} : {'duel': 2, 'echo': 5, 'bingo': 5},
    'badges': fresh
        ? <String>[]
        : [
            'debut',
            'duelist',
            'mastermind',
            'scout',
            'daily',
            'triple',
            'club',
          ],
    'activeId': current?['id'],
    'activeGame': current?['game'],
  });

  @override
  Future<void> register(String email, String password) async {
    authenticated = true;
  }

  @override
  Future<void> signIn(String email, String password) async {
    if (password == 'wrong') throw const ArcadeError('wrong-password');
    authenticated = true;
  }

  @override
  Future<void> signOut() async {
    authenticated = false;
  }

  @override
  Future<void> deleteAccount(String password) => signOut();
  @override
  Future<void> requestReset(String email) async {
    resetEmail = email;
  }

  @override
  Future<Profile> saveProfile(String first, String last, Game avatar) async {
    if (failSave) throw const ArcadeError('offline');
    this.first = first;
    this.last = last;
    this.avatar = avatar;
    return fetchProfile();
  }

  @override
  Future<Catalog> catalog() async => Catalog({
    'date': '2026-12-26',
    'daily': 'duel',
    'bonus': 75,
    'games': [
      for (final game in Game.values)
        {'id': game.name, 'limit': game == Game.echo ? 15 : 10},
    ],
  });

  @override
  Future<Run> start(Game game, Room room) async {
    if (failStart) throw const ArcadeError('offline');
    current = gameJson(game);
    return Run(current!);
  }

  @override
  Future<Run> resume(String id) async => Run(current!);

  @override
  Future<Run> submit(
    Run run,
    String requestId,
    String jpeg,
    String? target,
  ) async {
    if (_lastId != requestId) {
      sent++;
      _lastId = requestId;
      final json = current ??= gameJson(run.game);
      json['attempts'] = run.attempts + 1;
      json['hits'] = run.hits + 1;
      json['score'] = run.score + 60;
      json['lastId'] = requestId;
      json['last'] = {
        'label': target ?? 'rock',
        'target': target,
        'confidence': .93,
        'outcome': run.game == Game.duel
            ? 'win'
            : run.game == Game.echo
            ? 'match'
            : 'stamp',
        'delta': 60,
        'bot': run.game == Game.duel ? 'scissors' : null,
      };
      json['turn'] = run.turn + 1;
      json['over'] = run.attempts == 1;
      if (target != null) {
        json['marked'] = [...run.marked, run.board.indexOf(target)];
      }
      if (loseValidation) {
        loseValidation = false;
        throw const ArcadeError('offline');
      }
    }
    return Run(current!);
  }

  @override
  Future<RoundResult?> finish(String id) async {
    finished++;
    current = null;
    return RoundResult(demoResult);
  }

  @override
  Stream<List<Standing>> standings() => Stream.value(
    fresh
        ? [const Standing('abc', 'Neon Fox 2440', Game.echo, 0, 1)]
        : const [
            Standing('anna', 'Mint Ray 3915', Game.duel, 4805, 1),
            Standing('zack', 'Solar Kiwi 1930', Game.bingo, 3620, 2),
            Standing('jo', 'Peach Lynx 1458', Game.echo, 3040, 3),
            Standing('abc', 'Neon Fox 2440', Game.echo, 2840, 4),
            Standing('jam', 'Lucky Koala 9301', Game.bingo, 2350, 5),
            Standing('sam', 'Swift Fox 6501', Game.duel, 1910, 6),
            Standing('bob', 'Wild Finch 1624', Game.echo, 940, 7),
          ],
  );

  @override
  Stream<List<RoundResult>> history(int limit) => Stream.value(
    fresh
        ? []
        : [
            RoundResult({
              ...demoResult,
              'game': 'bingo',
              'hits': 3,
              'score': 270,
              'base': 270,
              'finished': '2026-12-26T17:15:00Z',
              'bonus': 0,
              'room': 'desk',
            }),
            RoundResult({
              ...demoResult,
              'game': 'echo',
              'hits': 9,
              'score': 405,
              'base': 405,
              'finished': '2026-12-26T15:38:00Z',
              'bonus': 0,
              'attempts': 10,
            }),
            if (limit > 2) RoundResult(demoResult),
          ],
  );
  @override
  void close() {}
}

Future<Session> example({
  bool french = false,
  bool authenticated = true,
  LabService? service,
}) async {
  final prefs = Preferences(persistent: false, french: french)
    ..reduceMotion = true;
  final s = Session(service ?? LabService(authenticated: authenticated), prefs);
  await s.restore();
  return s;
}

class TestLens extends Lens {
  TestLens({this.initial = CameraStatus.live, this.testJpeg});
  final CameraStatus initial;
  final String? testJpeg;
  bool requested = false;
  int shots = 0, closed = 0;
  @override
  CameraStatus status = CameraStatus.stopped;
  @override
  bool get canFlip => true;
  @override
  Future<void> start() async {
    status = requested ? CameraStatus.live : initial;
    requested = true;
    notifyListeners();
  }

  @override
  Future<void> stop() async {
    status = CameraStatus.stopped;
    closed++;
    notifyListeners();
  }

  @override
  Future<void> flip() => start();
  @override
  Widget view() => testJpeg == null
      ? const ColoredBox(color: Color(0xFF464557))
      : Image.memory(base64Decode(testJpeg!), fit: BoxFit.contain);
  @override
  Future<String> capture() async {
    shots++;
    return testJpeg ?? 'YWJj';
  }
}
