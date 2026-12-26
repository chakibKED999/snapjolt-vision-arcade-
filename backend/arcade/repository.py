"""Transactional Firebase storage for an authenticated player's private arcade."""

from __future__ import annotations

import secrets
import threading
import time
from collections.abc import Callable
from datetime import datetime, timedelta, timezone
from typing import Any

from firebase_admin import firestore
from google.api_core.exceptions import Aborted
from google.cloud.firestore_v1.base_query import FieldFilter

from . import games
from .games import Problem, State


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


def nickname() -> str:
    prefix = secrets.choice(
        [
            "Turbo",
            "Lucky",
            "Peach",
            "Electric",
            "Mint",
            "Swift",
            "Neon",
            "Velvet",
            "Solar",
            "Lemon",
            "Chilly",
            "Wild",
        ]
    )
    animal = secrets.choice(
        [
            "Axolotl",
            "Fox",
            "Kiwi",
            "Gecko",
            "Shark",
            "Otter",
            "Panda",
            "Finch",
            "Koala",
            "Lynx",
            "Toucan",
            "Ray",
        ]
    )
    return f"{prefix} {animal} {secrets.randbelow(9000) + 1000}"


def player_data(doc: Any) -> State:
    if not doc.exists:
        raise Problem("profile_missing", 404)
    data = doc.to_dict()
    if data.get("deleting"):
        raise Problem("deleting")
    return data


def public_row(player: State) -> State:
    return {key: player[key] for key in ("nickname", "avatar", "points", "played")}


def current(doc: Any, player: State, run_id: str) -> State:
    if not doc.exists or player.get("activeId") != run_id:
        raise Problem("not_active", 404)
    return doc.to_dict()


def snapshot(run: State) -> State:
    return {
        "id": run["id"],
        **games.view(run["state"]),
        "pending": run.get("pending", {}).get("id"),
        "lastId": run.get("lastId"),
    }


# Bound memory even when many different accounts use the server. Locally
# serialize short commits for the same player, while allowing other players
# to run concurrently. Firestore transactions remain authoritative across
# workers and instances. No model call runs under a write lock.
_WRITE_LOCKS = tuple(threading.Lock() for _ in range(512))


class Arcade:
    def __init__(self, db: Any, uid: str):
        self.db = db
        self._lock = _WRITE_LOCKS[hash(uid) % len(_WRITE_LOCKS)]
        self.player = db.collection("players").document(uid)
        self.row = db.collection("standings").document(uid)
        self.runs = self.player.collection("runs")
        self.history = self.player.collection("history")

    def _commit(self, operation: Callable[[Any], State]) -> State:
        with self._lock:
            for attempt in range(2):
                try:
                    return operation(self.db.transaction())
                except (ValueError, Aborted) as exc:
                    # The Firestore SDK wraps exhausted Aborted retries in ValueError.
                    # Never treat programming errors or domain rejections as contention.
                    if not isinstance(exc, Aborted) and not isinstance(exc.__cause__, Aborted):
                        raise
                    if attempt:
                        raise Problem("busy", 503) from None
                    time.sleep((60 + secrets.randbelow(160)) / 1000)
        raise AssertionError("Unreachable")

    def register(self, first: str, last: str, email: str, avatar: str) -> State:
        @firestore.transactional
        def save(tx: Any) -> State:
            doc = self.player.get(transaction=tx)
            player = (
                player_data(doc)
                if doc.exists
                else {
                    "nickname": nickname(),
                    "points": 0,
                    "played": 0,
                    "best": {},
                    "wins": {},
                    "clears": 0,
                    "badges": [],
                    "streak": 0,
                    "lastDay": None,
                    "lastDaily": None,
                    "activeId": None,
                    "activeGame": None,
                    "joined": utcnow(),
                }
            )
            player.update(first=first, last=last, email=email, avatar=avatar)
            tx.set(self.player, player)
            tx.set(self.row, public_row(player))
            return player

        return self._commit(save)

    def profile(self) -> State:
        player = player_data(self.player.get())
        ahead = (
            self.db.collection("standings")
            .where(filter=FieldFilter("points", ">", player["points"]))
            .count()
            .get()
        )
        player["rank"] = int(ahead[0][0].value) + 1
        if player["lastDay"] not in (
            utcnow().date().isoformat(),
            (utcnow().date() - timedelta(days=1)).isoformat(),
        ):
            player["streak"] = 0
        return player

    def start(self, run_id: str, game: str, room: str) -> State:
        @firestore.transactional
        def save(tx: Any) -> State:
            player = player_data(self.player.get(transaction=tx))
            if player["activeId"]:
                if player["activeGame"] != game:
                    raise Problem("another_game")
                return snapshot(
                    current(
                        self.runs.document(player["activeId"]).get(transaction=tx),
                        player,
                        player["activeId"],
                    )
                )
            ref = self.runs.document(run_id)
            if (
                self.history.document(run_id).get(transaction=tx).exists
                or ref.get(transaction=tx).exists
            ):
                raise Problem("already_finished")
            run = {"id": run_id, "state": games.begin(game, room), "started": utcnow()}
            tx.create(ref, run)
            tx.update(self.player, {"activeId": run_id, "activeGame": game})
            return snapshot(run)

        return self._commit(save)

    def get(self, run_id: str) -> State:
        player = player_data(self.player.get())
        return snapshot(current(self.runs.document(run_id).get(), player, run_id))

    def classify(
        self, run_id: str, request_id: str, version: int, target: str | None, jpeg: str, model: Any
    ) -> State:
        ref = self.runs.document(run_id)

        def existing(run: State) -> State | None:
            if run.get("lastId") == request_id:
                return run["state"]["last"]
            if "pending" in run:
                if run["pending"]["id"] != request_id:
                    raise Problem("pending_turn")
                return run["pending"]["prediction"]
            games.check_move(run["state"], version, target)
            return None

        player = player_data(self.player.get())
        run = current(ref.get(), player, run_id)
        result = existing(run)
        if result is not None:
            return result
        # Never hold a Firestore transaction open during expensive inference.
        verdict = model.classify(jpeg, target)

        @firestore.transactional
        def save(tx: Any) -> State:
            p = player_data(self.player.get(transaction=tx))
            latest = current(ref.get(transaction=tx), p, run_id)
            prior = existing(latest)
            if prior is not None:
                return prior
            tx.update(ref, {"pending": {"id": request_id, "prediction": verdict}})
            return verdict

        return self._commit(save)

    def validate(self, run_id: str, request_id: str) -> State:
        ref = self.runs.document(run_id)

        @firestore.transactional
        def save(tx: Any) -> State:
            player = player_data(self.player.get(transaction=tx))
            run = current(ref.get(transaction=tx), player, run_id)
            if run.get("lastId") == request_id:
                return snapshot(run)
            if run.get("pending", {}).get("id") != request_id:
                raise Problem("missing_prediction")
            games.play(run["state"], run.pop("pending")["prediction"])
            run["lastId"] = request_id
            tx.set(ref, run)
            return snapshot(run)

        return self._commit(save)

    def finish(self, run_id: str) -> State:
        ref, history = self.runs.document(run_id), self.history.document(run_id)

        @firestore.transactional
        def save(tx: Any) -> State:
            player = player_data(self.player.get(transaction=tx))
            prior = history.get(transaction=tx)
            if prior.exists:
                return prior.to_dict()
            doc = ref.get(transaction=tx)
            if doc.exists and doc.to_dict().get("cancelled"):
                return {"cancelled": True}
            run = current(doc, player, run_id)
            if "pending" in run:
                raise Problem("pending_turn")
            player.update(activeId=None, activeGame=None)
            now = utcnow()
            if not run["state"]["attempts"]:
                # Keep a minimal idempotency marker until the configured TTL.
                tx.set(ref, {"cancelled": True, "purgeAt": now + timedelta(days=1)})
                tx.set(self.player, player)
                return {"cancelled": True}
            result = games.award(player, run["state"], now.date())
            result.update(id=run_id, finished=now, started=run["started"])
            tx.create(history, result)
            tx.set(self.player, player)
            tx.set(self.row, public_row(player))
            tx.delete(ref)
            return result

        return self._commit(save)

    def erase_data(self) -> None:
        # Prevent new games while draining both subcollections, including when
        # the operation is retried after a network interruption.
        batch = self.db.batch()
        batch.set(self.player, {"deleting": True})
        batch.delete(self.row)
        batch.commit()
        for collection in (self.runs, self.history):
            while docs := list(collection.limit(400).stream()):
                batch = self.db.batch()
                for doc in docs:
                    batch.delete(doc.reference)
                batch.commit()
