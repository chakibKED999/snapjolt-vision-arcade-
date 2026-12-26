"""Small WebDriver test of our public deletion flow on disposable local emulators."""

from __future__ import annotations

import os
import time
from uuid import uuid4

import httpx

HOST = "http://127.0.0.1:18140"
DRIVER = "http://127.0.0.1:18442"
AUTH = "http://127.0.0.1:19139/identitytoolkit.googleapis.com/v1/accounts:"
ELEMENT = "element-6066-11e4-a52e-4f735466cecf"


def main():
    assert os.getenv("SNAPJOLT_INTEGRATION") == "1", "Run via tool/local.py --browser-test"
    with httpx.Client(timeout=30, trust_env=False) as h:
        version = h.get(HOST + "/health").raise_for_status().json()
        assert version["local"] and version["project"] == "demo-snapjolt"
        login = {
            "email": f"browser-{uuid4().hex}@example.test",
            "password": uuid4().hex,
            "returnSecureToken": True,
        }
        firebase = h.post(AUTH + "signUp?key=demo", json=login).raise_for_status().json()
        auth = {"Authorization": "Bearer " + firebase["idToken"]}
        h.put(
            HOST + "/v1/me", headers=auth, json={"first": "Test", "last": "Local"}
        ).raise_for_status()
        capabilities = {
            "capabilities": {
                "alwaysMatch": {
                    "browserName": "chrome",
                    "goog:chromeOptions": {
                        "args": [
                            "--headless=new",
                            "--window-size=390,844",
                            "--disable-background-networking",
                            "--no-first-run",
                            "--no-default-browser-check",
                        ]
                    },
                }
            }
        }
        session_id = (
            h.post(DRIVER + "/session", json=capabilities)
            .raise_for_status()
            .json()["value"]["sessionId"]
        )
        session = DRIVER + "/session/" + session_id

        def post(path, data):
            return h.post(session + path, json=data).raise_for_status().json()["value"]

        def element(css):
            ref = post("/element", {"using": "css selector", "value": css})
            return "/element/" + ref[ELEMENT]

        def click(css):
            post(element(css) + "/click", {})

        def wait_for(value):
            for _ in range(100):
                text = (
                    h.get(session + element("#message") + "/text")
                    .raise_for_status()
                    .json()["value"]
                )
                if value in text:
                    return
                time.sleep(0.1)
            raise AssertionError("Expected the deletion page to show " + value)

        try:
            post("/url", {"url": HOST + "/privacy?lang=fr"})
            click("a.action")
            for name, value in (("#email", login["email"]), ("#pass", login["password"])):
                post(element(name) + "/value", {"text": value})
            click("#erase")
            wait_for("Coche")
            assert h.get(HOST + "/v1/me", headers=auth).status_code == 200
            click("#reset")
            wait_for("Consulte")
            post(element("#pass") + "/value", {"text": login["password"]})
            click("#confirm")
            click("#erase")
            wait_for("ont été supprimés")
            assert h.get(HOST + "/v1/me", headers=auth).status_code == 401
            print("Privacy, reset and account deletion passed in headless Chrome.", flush=True)
        finally:
            h.delete(session)


if __name__ == "__main__":
    main()
