"""Test export, server restart, sign-in and game resumption without touching .local/state."""

from __future__ import annotations

import json
import tempfile
from base64 import b64encode
from pathlib import Path
from urllib.request import Request, urlopen
from uuid import uuid4

import local

AUTH = "http://127.0.0.1:19139/identitytoolkit.googleapis.com/v1/accounts:"
API = "http://127.0.0.1:18140/v1/"


def call(path, data=None, method=None, token=None):
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    request = Request(
        path,
        data=json.dumps(data).encode() if data is not None else None,
        method=method,
        headers=headers,
    )
    with urlopen(request, timeout=15) as response:
        return json.load(response)


def main():
    local.setup(False)
    if any(local.alive(port) for port in local.PORTS):
        raise SystemExit("Close any running local SnapJolt first.")
    local.samples()
    with tempfile.TemporaryDirectory(prefix="restart-", dir=local.CACHE) as tmp:
        state = Path(tmp) / "state"
        email = f"restart-{uuid4().hex}@example.test"
        login = {"email": email, "password": uuid4().hex, "returnSecureToken": True}
        try:
            local.start_stack(state)
            first = call(AUTH + "signUp?key=demo", login)
            token = first["idToken"]
            new = call(API + "me", {"first": "Test", "last": "Restart"}, method="PUT", token=token)
            run = call(API + "runs", {"id": str(uuid4()), "game": "bingo"}, token=token)
            base = API + "runs/" + run["id"]
            turn = str(uuid4())
            picture = b64encode((local.CACHE / "samples/multi_objects.jpg").read_bytes()).decode()
            prediction = call(
                base + "/classify",
                {"id": turn, "version": 0, "target": "clock", "jpeg": picture},
                token=token,
            )
            assert prediction["label"] == "clock"
        finally:
            local.stop()
        assert (state / "firebase-export-metadata.json").is_file(), "Missing emulator export"
        try:
            local.start_stack(state)
            second = call(AUTH + "signInWithPassword?key=demo", login)
            assert first["localId"] == second["localId"]
            token = second["idToken"]
            profile = call(API + "me", token=token)
            assert profile["nickname"] == new["nickname"] and profile["activeId"] == run["id"]
            assert call(base, token=token)["pending"] == turn
            for _ in range(2):
                assert call(base + "/validate", {"id": turn}, token=token)["score"] == 50
            assert call(base + "/finish", {}, token=token)["score"] == 50
            assert call(API + "me", token=token)["points"] == 50
            assert call(API + "me", method="DELETE", token=token)["deleted"]
            print(
                "Restart passed. Authentication and the pending move survived. Exactly 50 points awarded."
            )
        finally:
            local.stop()


if __name__ == "__main__":
    main()
