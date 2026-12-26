import random
from datetime import date, timedelta

import pytest
from arcade import games


def frame(label, target=None):
    return {"label": label, "target": target, "confidence": 0.8}


def test_secret_throws_and_scoring():
    run = games.begin("duel")
    for turn in range(5):
        assert run["excluded"] != run["_bot"]
        assert "_bot" not in games.view(run)
        winning_sign = next(k for k, v in games.BEATS.items() if v == run["_bot"])
        games.play(run, frame(winning_sign))
        assert run["turn"] == turn + 1
    assert run["score"] == 340 and run["over"] and run["cleared"]
    with pytest.raises(games.Problem):
        games.play(run, frame("paper"))


def test_invalid_hands_are_bounded_and_do_not_spend_a_throw():
    run = games.begin("duel")
    games.play(run, frame("point"))
    for _ in range(9):
        games.play(run, frame(None))
    assert run["attempts"] == 10 and run["turn"] == 0 and run["over"]
    assert not run["cleared"] and run["score"] == 0


def test_draw_and_loss():
    run = games.begin("duel")
    games.play(run, frame(run["_bot"]))
    games.play(run, frame(games.BEATS[run["_bot"]]))
    assert (run["score"], run["draws"], run["losses"]) == (10, 1, 1)


def test_echo_retries_and_three_levels():
    run = games.begin("echo")
    games.play(run, frame(None))
    assert run["hearts"] == 3
    for level in range(1, 4):
        assert len(run["sequence"]) == level + 1
        for sign in run["sequence"]:
            games.play(run, frame(sign))
    assert run["over"] and run["cleared"] and run["hits"] == 9 and run["score"] == 405


def test_echo_three_misses_end_game():
    run = games.begin("echo")
    for i in range(3):
        games.play(run, frame("down"))
        assert run["hearts"] == 2 - i
    assert run["over"] and run["score"] == 0 and not run["cleared"]


@pytest.mark.parametrize("line", games.LINES)
@pytest.mark.parametrize("room", games.ROOMS)
def test_bingo_lines_and_duplicate_protection(room, line):
    run = games.begin("bingo", room, random.Random(2))
    assert len(set(run["board"])) == 9
    for i in line:
        tile = run["board"][i]
        games.check_move(run, run["attempts"], tile)
        games.play(run, frame(tile, tile))
        with pytest.raises(games.Problem):
            games.check_move(run, run["attempts"], tile)
    assert run["score"] == 270 and run["over"] and run["line"] == list(line)


def test_daily_once_streak_and_records():
    player = {
        "lastDaily": None,
        "best": {},
        "points": 0,
        "played": 0,
        "clears": 0,
        "wins": {},
        "lastDay": None,
        "streak": 0,
        "badges": [],
    }
    today = date(2026, 12, 26)
    for d in range(3):
        stamp = today + timedelta(days=d)
        run = games.begin(games.daily(stamp))
        run.update(attempts=5, score=280, cleared=True, over=True)
        first = games.award(player, run, stamp)
        second = games.award(player, run, stamp)
        assert first["bonus"] == 75 and second["bonus"] == 0
        assert first["newBest"] and not second["newBest"]
        assert not set(first["earned"]).intersection(second["earned"])
        assert player["streak"] == d + 1
    assert sorted(player["badges"]) == sorted(
        ["debut", "daily", "duelist", "mastermind", "scout", "club", "triple", "streak"]
    )
