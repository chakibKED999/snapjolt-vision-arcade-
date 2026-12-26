"""Launch the optimized web client with a disposable backend in isolated headless Chrome."""

import argparse
import base64
import json
import time
from pathlib import Path
from urllib.request import Request, urlopen

import local

DRIVER_URL = "http://127.0.0.1:18442"
WEB_URL = "http://127.0.0.1:18440/"


def call(method, path, body=None):
    request = Request(DRIVER_URL + path, method=method,
                      headers={"Content-Type":"application/json"},
                      data=None if body is None else json.dumps(body).encode("utf-8"))
    with urlopen(request, timeout=40) as response:
        return json.load(response)["value"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--driver", type=Path, required=True)
    args = parser.parse_args()
    local.setup(False)
    if any(local.alive(p) for p in (*local.PORTS, 18440,18442)):
        raise SystemExit("Close running Lab servers first.")
    folder = local.ROOT / "build/web"
    if not (folder/"main.dart.js").exists():
        raise SystemExit("Build the Lab web client first.")
    local.start_stack(None)
    local.launch([str(local.PYTHON),"-m","http.server","18440","--bind","127.0.0.1"],
                 folder,"webhost")
    local.wait_ready((18440,),"webhost")
    local.launch([str(args.driver.resolve()),"--port=18442"],local.ROOT,"driver")
    local.wait_ready((18442,), "driver")
    config = {"capabilities":{"alwaysMatch":{"browserName":"chrome","goog:chromeOptions":{
        "args":["--headless=new","--no-default-browser-check","--no-first-run",
                "--disable-background-networking","--proxy-server=http://127.0.0.1:1",
                "--host-resolver-rules=MAP *.gstatic.com ~NOTFOUND",
                "--use-fake-device-for-media-stream","--lang=en-US"],
        "mobileEmulation":{"deviceMetrics":{"width":390,"height":844,"pixelRatio":1.0}}
    }}}}
    session = "/session/" + call("POST","/session",config)["sessionId"]
    try:
        call("POST",session+"/url",{"url": WEB_URL})
        web_log = local.CACHE / "webhost.log"
        for _ in range(100):
            requests = web_log.read_text(encoding="utf-8",errors="replace")
            if all(f'GET {name} HTTP/' in requests for name in (
                    "/main.dart.js", "/firebasejs/13.3.0/firebase-app.js",
                    "/firebasejs/13.3.0/firebase-auth.js",
                    "/firebasejs/13.3.0/firebase-firestore-pipelines.js",
                    "/assets/assets/mascots/bingo.png")):
                break
            time.sleep(.2)
        else:
            raise SystemExit("Missing release asset. Inspect .local/webhost.log.")
        time.sleep(1.5)
        png = base64.b64decode(call("GET",session+"/screenshot"))
        if len(png) < 40_000:
            raise SystemExit("Unexpected empty first screen")
        (local.CACHE / "release-first-screen.png").write_bytes(png)
        print("Optimized web client loaded local SDK, app and character assets.")
    finally:
        call("DELETE",session)


if __name__ == "__main__":
    try:
        main()
    finally:
        local.stop()
