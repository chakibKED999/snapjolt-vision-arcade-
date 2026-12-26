typedef Json = Map<String, dynamic>;

enum Game { duel, echo, bingo }

enum Room { desk, home, kitchen }

enum Cue { win, miss, draw, finish, tick }

class ArcadeError implements Exception {
  const ArcadeError(this.code);
  final String code;
  @override
  String toString() => 'ArcadeError($code)';
}

class Catalog {
  Catalog(Json data)
    : daily = Game.values.byName(data['daily'] as String),
      stamp = data['date'] as String,
      bonus = data['bonus'] as int,
      limits = {
        for (final item in data['games'] as List)
          Game.values.byName(item['id'] as String): item['limit'] as int,
      };
  final Game daily;
  final String stamp;
  final int bonus;
  final Map<Game, int> limits;
}

class Profile {
  Profile(Json data)
    : first = data['first'],
      last = data['last'],
      email = data['email'],
      nickname = data['nickname'],
      avatar = Game.values.byName(data['avatar']),
      points = data['points'],
      rank = data['rank'],
      played = data['played'],
      clears = data['clears'],
      streak = data['streak'],
      lastDaily = data['lastDaily'],
      best = Map<String, int>.from(data['best']),
      wins = Map<String, int>.from(data['wins']),
      badges = List<String>.from(data['badges']),
      activeId = data['activeId'],
      activeGame = data['activeGame'] == null
          ? null
          : Game.values.byName(data['activeGame']);

  final String first, last, email, nickname;
  final Game avatar;
  final int points, rank, played, clears, streak;
  final String? lastDaily, activeId;
  final Game? activeGame;
  final Map<String, int> best, wins;
  final List<String> badges;

  String get fullName => '$first $last';
}

class Standing {
  const Standing(this.uid, this.nickname, this.avatar, this.points, this.rank);

  static List<Standing> rankRows(List<(String, Json)> rows) {
    final result = <Standing>[];
    var rank = 0;
    for (final (uid, data) in rows) {
      final int points = data['points'];
      if (result.isEmpty || result.last.points != points) {
        rank = result.length + 1;
      }
      result.add(
        Standing(
          uid,
          data['nickname'],
          Game.values.byName(data['avatar']),
          points,
          rank,
        ),
      );
    }
    return result;
  }

  final String uid, nickname;
  final Game avatar;
  final int points, rank;
}

class RoundResult {
  RoundResult(Json data)
    : id = data['id'],
      game = Game.values.byName(data['game']),
      score = data['score'],
      base = data['base'],
      bonus = data['bonus'],
      hits = data['hits'],
      attempts = data['attempts'],
      cleared = data['cleared'],
      early = data['early'],
      newBest = data['newBest'],
      earned = List<String>.from(data['earned']),
      room = data['room'] == null ? null : Room.values.byName(data['room']),
      finished = DateTime.parse(data['finished'] as String).toLocal();

  final Game game;
  final Room? room;
  final String id;
  final int score, base, bonus, hits, attempts;
  final bool cleared, early, newBest;
  final List<String> earned;
  final DateTime finished;
}

class Verdict {
  Verdict(Json data)
    : label = data['label'],
      bot = data['bot'],
      target = data['target'],
      confidence = (data['confidence'] as num).toDouble(),
      outcome = data['outcome'],
      delta = data['delta'];
  final String? label, bot, target;
  final double confidence;
  final String outcome;
  final int delta;
  bool get draw => outcome == 'draw';
  bool get good => !draw && delta > 0;
  Cue get cue => draw
      ? Cue.draw
      : good
      ? Cue.win
      : Cue.miss;
}

class Run {
  Run(Json json)
    : id = json['id'],
      game = Game.values.byName(json['game']),
      score = json['score'],
      attempts = json['attempts'],
      limit = json['limit'],
      hits = json['hits'],
      over = json['over'],
      cleared = json['cleared'],
      pending = json['pending'],
      lastId = json['lastId'],
      last = json['last'] == null ? null : Verdict(json['last']),
      turn = json['turn'] ?? 0,
      losses = json['losses'] ?? 0,
      draws = json['draws'] ?? 0,
      throwsLog = List<Json>.from(json['throws'] ?? []),
      excluded = json['excluded'],
      level = json['level'] ?? 1,
      position = json['position'] ?? 0,
      hearts = json['hearts'] ?? 3,
      sequence = List<String>.from(json['sequence'] ?? []),
      board = List<String>.from(json['board'] ?? []),
      marked = List<int>.from(json['marked'] ?? []),
      line = List<int>.from(json['line'] ?? []),
      room = json['room'] == null ? null : Room.values.byName(json['room']);

  final Game game;
  final String id;
  final int score, attempts, limit, hits;
  final bool over, cleared;
  final String? pending, lastId;
  final Verdict? last;
  final int turn, losses, draws;
  final List<Json> throwsLog;
  final String? excluded;
  final int level, position, hearts;
  final List<String> sequence, board;
  final List<int> marked, line;
  final Room? room;
}

abstract interface class ArcadeService {
  String? get uid;
  String? get email;
  bool get local;
  Future<void> signIn(String email, String password);
  Future<void> register(String email, String password);
  Future<void> requestReset(String email);
  Future<void> signOut();
  Future<void> deleteAccount(String password);
  Future<Profile> saveProfile(String first, String last, Game avatar);
  Future<Profile> fetchProfile();
  Future<Catalog> catalog();
  Future<Run> start(Game game, Room room);
  Future<Run> resume(String id);
  Future<Run> submit(Run run, String requestId, String jpeg, String? target);
  Future<RoundResult?> finish(String id);
  Stream<List<Standing>> standings();
  Stream<List<RoundResult>> history(int limit);
  void close();
}
