"""Run via python tool/local.py --verify. Only the named demo emulators are used."""
import base64
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
from uuid import uuid4

import httpx
import pytest

pytestmark = pytest.mark.skipif(os.getenv("SNAPJOLT_INTEGRATION") != "1",
                                reason="Start the real local stack with tool/local.py --verify")
AUTH = "http://127.0.0.1:19139/identitytoolkit.googleapis.com/v1/accounts:"
DOCS = "http://127.0.0.1:18139/v1/projects/demo-snapjolt/databases/(default)/documents/"
API = "http://127.0.0.1:18140/v1/"
SAMPLES = Path(__file__).resolve().parents[2] / ".local/samples"
SIGNS = {"rock":"fist", "paper":"left_hands", "scissors":"victory",
         "point":"pointing_up", "up":"thumb_up"}


def ok(response):
    assert response.status_code == 200, (response.status_code, response.text[:240])
    return response.json()


def photo(filename, version, target=None):
    raw = (SAMPLES / f"{filename}.jpg").read_bytes()
    return {"jpeg": base64.b64encode(raw).decode(), "id": str(uuid4()), "version":version,
            "target": target}


def account():
    info = {"email": f"arcade-{uuid4().hex}@example.test", "password": uuid4().hex,
            "returnSecureToken": True}
    result = ok(httpx.post(AUTH + "signUp?key=demo", json=info))
    client = httpx.Client(base_url=API, headers={"Authorization":"Bearer " + result["idToken"]},
                          timeout=20, trust_env=False)
    assert client.get("me").status_code == 404
    player = ok(client.put("me", json={"first":"Élia","last":"Amine","avatar":"echo"}))
    assert player["email"] == info["email"] and player["points"] == 0
    assert player["first"] == "Élia" and player["last"] == "Amine"
    return client, result["localId"], info


def start(client, game):
    data = {"id":str(uuid4()), "game":game}
    state = ok(client.post("runs", json=data))
    return "runs/" + state["id"], state


def play(client, url, image):
    ok(client.post(url + "/classify", json=image))
    return ok(client.post(url + "/validate", json={"id":image["id"]}))


def test_enforced_auth_and_private_profiles():
    assert httpx.get(API + "me").status_code == 401
    a, uid, info = account()
    b, _, _ = account()
    assert a.get(DOCS + "players/" + uid).status_code == 200
    assert b.get(DOCS + "players/" + uid).status_code == 403
    assert b.get(DOCS + "players/" + uid + "/history").status_code == 403
    public = ok(b.get(DOCS + "standings/" + uid))["fields"]
    assert set(public) == {"nickname","avatar","points","played"}
    for collection in ("players","standings"):
        assert a.patch(DOCS + collection + "/" + uid, json={
            "fields":{"points":{"integerValue":"9000"}}}).status_code == 403
    assert a.put("me", json={"first":"A","last":"B","points":999}).status_code == 422
    assert a.put("me", json={"first":"   ","last":"B"}).status_code == 422
    login = ok(httpx.post(AUTH+"signInWithPassword?key=demo",json=info))
    assert login["localId"] == uid
    assert ok(httpx.post(AUTH+"sendOobCode?key=demo",
                         json={"email":info["email"],"requestType":"PASSWORD_RESET"}))
    assert ok(a.delete("me"))["deleted"]
    assert a.get("me").status_code == 401
    assert b.get(DOCS + "standings/" + uid).status_code == 404
    ok(b.delete("me"))


def test_real_vision_and_transactional_gameplay():
    a, uid, _ = account()
    b, _, _ = account()
    games = ok(a.get("games"))
    assert {g["id"] for g in games["games"]} == {"duel","echo","bingo"}
    url, run = start(a,"duel")
    assert "_bot" not in run and run["attempts"] == 0
    assert start(a, "duel")[0] == url
    assert b.get(url).status_code == 404
    assert b.post(url + "/finish").status_code == 404
    assert a.get(DOCS + "players/" + uid + "/" + url).status_code == 403
    assert a.post("runs", json={"game":"echo","id":str(uuid4())}).status_code == 409
    assert a.post(url+"/validate",json={"id":str(uuid4()),"label":"paper"}).status_code == 422
    assert a.post(url+"/validate",json={"id":str(uuid4())}).status_code == 409
    assert a.post(url+"/classify",json={"id":str(uuid4()),"version":0,"jpeg":"A"*80}).status_code == 422
    for n, sign in enumerate(["rock","scissors","paper","rock","paper"]):
        data = photo(SIGNS[sign], n)
        result = ok(a.post(url+"/classify",json=data))
        assert result["label"] == sign and result["confidence"] > .5
        assert ok(a.get(url))["pending"] == data["id"]
        assert a.post(url+"/finish").status_code == 409
        assert a.post(url+"/classify",json=photo("fist", n)).status_code == 409
        assert ok(a.post(url+"/classify",json=data)) == result
        turn = {"id":data["id"]}
        new = ok(a.post(url+"/validate", json=turn))
        assert new["last"]["bot"] != run["excluded"]
        assert ok(a.post(url+"/validate", json=turn)) == new
        assert new["attempts"] == n + 1 and new["turn"] == n + 1
        run = new
    assert run["over"]
    with ThreadPoolExecutor(3) as pool:
        results = list(pool.map(lambda _: ok(a.post(url+"/finish")),range(3)))
    assert results[0] == results[1] == results[2]
    total = results[0]["score"]
    player = ok(a.get("me"))
    assert player["played"] == 1 and player["points"] == total and player["activeId"] is None
    url, run = start(a,"echo")
    assert run["hearts"] == 3
    run = play(a,url,photo("cats_and_dogs",0))
    assert run["hearts"] == 3 and run["last"]["outcome"] == "unclear"
    for _ in range(9):
        target = run["sequence"][run["position"]]
        run = play(a,url,photo(SIGNS[target],run["attempts"]))
    assert run["cleared"] and run["score"] == 405
    history = ok(a.post(url+"/finish"))
    assert history["bonus"] == (75 if games["daily"] == "echo" else 0)
    total += history["score"]
    url, run = start(a,"bingo")
    assert "clock" in run["board"]
    run = play(a,url,photo("multi_objects",0, "clock"))
    assert run["score"] == 50 and run["last"]["label"] == "clock"
    assert a.post(url+"/classify",json=photo("multi_objects",1,"clock")).status_code == 422
    saved = ok(a.post(url+"/finish"))
    assert saved["attempts"] == 1 and saved["early"]
    total += saved["score"]
    player = ok(a.get("me"))
    assert player["points"] == total and player["rank"] == 1
    assert ok(b.get("me"))["rank"] == 2
    rows = ok(a.get(DOCS + "players/" + uid + "/history"))["documents"]
    assert len(rows) == 3 and all("jpeg" not in str(row) for row in rows)
    active, _ = start(a,"bingo")
    assert ok(a.post(active+"/finish")) == {"cancelled":True}
    assert ok(a.get("me"))["played"] == 3
    ok(a.delete("me"))
    assert ok(b.get("me"))["rank"] == 1
    assert a.get("me").status_code == 401
    ok(b.delete("me"))
