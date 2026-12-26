"""Server-only rules. Camera predictions enter here, never client scores."""

from __future__ import annotations

import secrets
from datetime import date, timedelta
from typing import Any

State = dict[str, Any]
GAMES = {"duel": 10, "echo": 15, "bingo": 10}
THROWS = ("rock", "paper", "scissors")
SIGNS = (*THROWS, "up", "point")
BEATS = {"rock": "scissors", "paper": "rock", "scissors": "paper"}
ROOMS = {
    "desk": (
        "laptop",
        "keyboard",
        "mouse",
        "book",
        "cup",
        "chair",
        "bottle",
        "cell phone",
        "clock",
    ),
    "home": ("cup", "bowl", "bottle", "chair", "book", "tv", "remote", "couch", "clock"),
    "kitchen": ("apple", "bottle", "cup", "bowl", "banana", "spoon", "fork", "orange", "chair"),
}
OBJECTS = frozenset(item for room in ROOMS.values() for item in room)
LINES = ((0, 1, 2), (3, 4, 5), (6, 7, 8), (0, 3, 6), (1, 4, 7), (2, 5, 8), (0, 4, 8), (2, 4, 6))
DAILY_BONUS = 75


class Problem(Exception):
    def __init__(self, code: str, status: int = 409):
        self.code, self.status = code, status
        super().__init__(code)


def daily(day: date) -> str:
    return tuple(GAMES)[day.toordinal() % len(GAMES)]


def catalogue(day: date) -> State:
    return {
        "games": [{"id": k, "limit": v} for k, v in GAMES.items()],
        "daily": daily(day),
        "date": day.isoformat(),
        "bonus": DAILY_BONUS,
    }


def deal_duel(state: State, rng: Any) -> None:
    # The bot commits before a photo is sent. Only the impossible move is public.
    state["_bot"], state["excluded"] = rng.sample(THROWS, 2)


def begin(game: str, room: str = "desk", rng: Any = None) -> State:
    if game not in GAMES or (game == "bingo" and room not in ROOMS):
        raise Problem("invalid_game", 422)
    rng = rng or secrets.SystemRandom()
    state = {
        "game": game,
        "attempts": 0,
        "limit": GAMES[game],
        "hits": 0,
        "score": 0,
        "over": False,
        "cleared": False,
        "last": None,
    }
    if game == "duel":
        state.update(turn=0, losses=0, draws=0, throws=[])
        deal_duel(state, rng)
    elif game == "echo":
        state.update(level=1, position=0, hearts=3, sequence=rng.sample(SIGNS, 2))
    else:
        board = list(ROOMS[room])
        rng.shuffle(board)
        state.update(board=board, marked=[], line=[], room=room)
    return state


def view(state: State) -> State:
    return {k: v for k, v in state.items() if not k.startswith("_")}


def check_move(state: State, version: int, target: str | None) -> None:
    if state["over"] or version != state["attempts"]:
        raise Problem("stale_turn")
    if state["game"] == "bingo":
        if target not in state["board"] or state["board"].index(target) in state["marked"]:
            raise Problem("invalid_tile", 422)
    elif target is not None:
        raise Problem("invalid_target", 422)


def play(state: State, prediction: State, rng: Any = None) -> None:
    """Apply one previously stored classifier verdict, in a transaction."""
    rng = rng or secrets.SystemRandom()
    if state["over"]:
        raise Problem("stale_turn")
    state["attempts"] += 1
    sign = prediction["label"]
    result = {**prediction, "delta": 0, "outcome": "unclear"}
    if state["game"] == "duel":
        if sign in THROWS:
            opponent = state["_bot"]
            result["bot"] = opponent
            state["turn"] += 1
            if BEATS[sign] == opponent:
                result.update(outcome="win", delta=60)
                state["hits"] += 1
            elif sign == opponent:
                result.update(outcome="draw", delta=10)
                state["draws"] += 1
            else:
                result["outcome"] = "loss"
                state["losses"] += 1
            state.setdefault("throws", []).append(
                {"you": sign, "bot": opponent, "outcome": result["outcome"]}
            )
            if state["turn"] == 5:
                state.update(over=True, cleared=state["hits"] >= 3)
                if state["hits"] == 5:
                    result["delta"] += 40
            else:
                deal_duel(state, rng)
        elif sign is not None:
            result["outcome"] = "wrong_sign"
    elif state["game"] == "echo":
        expected = state["sequence"][state["position"]]
        if sign == expected:
            state["hits"] += 1
            state["position"] += 1
            result.update(outcome="match", delta=35)
            if state["position"] == len(state["sequence"]):
                result.update(outcome="level", delta=65)
                if state["level"] == 3:
                    state.update(over=True, cleared=True)
                else:
                    state["level"] += 1
                    state.update(position=0, sequence=rng.sample(SIGNS, state["level"] + 1))
        elif sign is not None:
            state["hearts"] -= 1
            result["outcome"] = "miss"
            state["over"] = state["hearts"] == 0
    else:
        target = prediction["target"]
        if sign == target:
            state["marked"].append(state["board"].index(target))
            state["hits"] += 1
            result.update(outcome="stamp", delta=50)
            for line in LINES:
                if set(line).issubset(state["marked"]):
                    state.update(over=True, cleared=True, line=list(line))
                    result.update(outcome="bingo", delta=170)
                    break
        elif sign is not None:
            result["outcome"] = "miss"
    state["score"] += result["delta"]
    state["last"] = result
    if state["attempts"] >= state["limit"]:
        state["over"] = True
        if state["game"] == "duel":
            state["cleared"] = state["hits"] >= 3


def award(player: State, state: State, today: date) -> State:
    """Mutate the user's aggregate stats and return a compact history record."""
    game, won = state["game"], state["cleared"]
    stamp = today.isoformat()
    bonus = 0
    if won and game == daily(today) and player.get("lastDaily") != stamp:
        bonus = DAILY_BONUS
        player["lastDaily"] = stamp
    score = state["score"] + bonus
    record = state["score"] > player["best"].get(game, 0)
    if record:
        player["best"][game] = state["score"]
    player["points"] += score
    player["played"] += 1
    player["clears"] += int(won)
    if won:
        player["wins"][game] = player["wins"].get(game, 0) + 1
    if player["lastDay"] != stamp:
        yesterday = (today - timedelta(days=1)).isoformat()
        player["streak"] = player["streak"] + 1 if player["lastDay"] == yesterday else 1
        player["lastDay"] = stamp
    conditions = {
        "debut": True,
        "duelist": player["wins"].get("duel", 0) > 0,
        "mastermind": player["wins"].get("echo", 0) > 0,
        "scout": player["wins"].get("bingo", 0) > 0,
        "triple": len(player["wins"]) == 3,
        "club": player["points"] >= 1000,
        "streak": player["streak"] >= 3,
        "daily": bonus > 0,
    }
    earned = [k for k, v in conditions.items() if v and k not in player["badges"]]
    player["badges"].extend(earned)
    return {
        "game": game,
        "score": score,
        "base": state["score"],
        "bonus": bonus,
        "hits": state["hits"],
        "attempts": state["attempts"],
        "cleared": won,
        "newBest": record,
        "earned": earned,
        "early": not state["over"],
        "room": state.get("room"),
    }
