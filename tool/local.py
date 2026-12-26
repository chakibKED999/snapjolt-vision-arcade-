"""One-command local Firebase + FastAPI stack for SnapJolt, with optional Flutter."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import platform
import shutil
import signal
import socket
import subprocess
import sys
import time
import webbrowser
from pathlib import Path
from urllib.error import URLError
from urllib.request import urlopen, urlretrieve

ROOT = Path(__file__).resolve().parents[1]
BACK = ROOT / "backend"
CACHE = ROOT / ".local"
WIN = platform.system() == "Windows"
PYTHON = BACK / ".venv" / ("Scripts/python.exe" if WIN else "bin/python")
FIREBASE = ROOT / "node_modules/firebase-tools/lib/bin/firebase.js"
PORTS = (19139, 18139, 18140)
SAMPLES = [
    "fist",
    "victory",
    "pointing_up",
    "thumb_up",
    "left_hands",
    "right_hands",
    "multi_objects",
    "cats_and_dogs",
]
ENV = {
    **os.environ,
    "SNAPJOLT_PROJECT": "demo-snapjolt",
    "SNAPJOLT_LOCAL": "1",
    "FIREBASE_AUTH_EMULATOR_HOST": "127.0.0.1:19139",
    "FIRESTORE_EMULATOR_HOST": "127.0.0.1:18139",
    "GCLOUD_PROJECT": "demo-snapjolt",
    "PYTHONUTF8": "1",
    "FIREBASE_CLI_DISABLE_TELEMETRY": "1",
    "CI": "true",
}
children: list[subprocess.Popen] = []
mappings: list[tuple[str, int]] = []


def executable(name: str) -> str:
    found = shutil.which(name)
    if not found:
        raise SystemExit(f"Install {name} and add it to PATH first.")
    return found


def setup(refresh: bool) -> None:
    CACHE.mkdir(exist_ok=True)
    if sys.version_info < (3, 11):
        raise SystemExit("Install 64-bit Python 3.13 and run this script with that Python.")
    executable("java")
    executable("node")
    if not PYTHON.exists():
        subprocess.run([sys.executable, "-m", "venv", str(BACK / ".venv")], check=True)
        refresh = True
    marker = CACHE / "python-ready"
    pinned = hashlib.sha256(
        b"".join(
            (BACK / name).read_bytes() for name in ("requirements.txt", "requirements-dev.txt")
        )
    ).hexdigest()
    if refresh or not marker.exists() or marker.read_text(encoding="utf-8") != pinned:
        subprocess.run(
            [str(PYTHON), "-m", "pip", "install", "-r", str(BACK / "requirements-dev.txt")],
            check=True,
        )
        marker.write_text(pinned, encoding="utf-8")
    if refresh or not FIREBASE.exists():
        subprocess.run(
            [
                executable("npm.cmd" if WIN else "npm"),
                "ci",
                "--ignore-scripts",
                "--no-fund",
                "--no-audit",
            ],
            cwd=ROOT,
            check=True,
        )


def adb() -> str:
    sdk = os.environ.get("ANDROID_SDK_ROOT") or os.environ.get("ANDROID_HOME")
    if WIN and not sdk:
        sdk = str(Path.home() / "AppData/Local/Android/Sdk")
    candidate = Path(sdk or "") / "platform-tools" / ("adb.exe" if WIN else "adb")
    return str(candidate) if candidate.is_file() else executable("adb")


def forward(serial: str | None) -> str:
    devices = subprocess.check_output([adb(), "devices"], text=True)
    found = [row.split()[0] for row in devices.splitlines() if row.endswith("\tdevice")]
    if not serial and len(found) == 1:
        serial = found[0]
    if not serial or serial not in found:
        raise SystemExit(
            "Connect one USB debugging phone or emulator and authorize it. "
            "Use --device SERIAL if several devices are present."
        )
    existing = subprocess.check_output([adb(), "-s", serial, "reverse", "--list"], text=True)
    for port in PORTS:
        if any(row.split()[-2:] == [f"tcp:{port}", f"tcp:{port}"] for row in existing.splitlines()):
            continue
        if any(
            len(row.split()) >= 2 and row.split()[-2] == f"tcp:{port}"
            for row in existing.splitlines()
        ):
            raise SystemExit(f"Phone port {port} is used by another app. Check adb reverse --list.")
        subprocess.run([adb(), "-s", serial, "reverse", f"tcp:{port}", f"tcp:{port}"], check=True)
        mappings.append((serial, port))
    return serial


def install_lab(serial: str) -> None:
    apk = ROOT / "dist/SnapJolt-Lab.apk"
    if not apk.is_file():
        raise SystemExit(
            "Missing dist/SnapJolt-Lab.apk. Extract the complete Play Kit, or use Run-Flutter.cmd."
        )
    print("Installing SnapJolt Lab. Accept the Android install prompt if one appears.", flush=True)
    subprocess.run([adb(), "-s", serial, "install", "-r", str(apk)], check=True)
    subprocess.run(
        [
            adb(),
            "-s",
            serial,
            "shell",
            "am",
            "start",
            "-n",
            "dev.chakib.snapjolt.lab/dev.chakib.snapjolt.MainActivity",
        ],
        check=True,
    )


def launch(args: list[str], cwd: Path, name: str) -> subprocess.Popen:
    with (CACHE / f"{name}.log").open("w", encoding="utf-8") as log:
        process = subprocess.Popen(
            args,
            cwd=cwd,
            env=ENV,
            stdout=log,
            stderr=subprocess.STDOUT,
            stdin=subprocess.PIPE if name == "firebase" else None,
            creationflags=subprocess.CREATE_NEW_PROCESS_GROUP if WIN else 0,
            start_new_session=not WIN,
        )
    children.append(process)
    return process


def alive(port: int) -> bool:
    try:
        with socket.create_connection(("127.0.0.1", port), timeout=0.5):
            return True
    except OSError:
        return False


def wait_ready(ports: tuple[int, ...], name: str) -> None:
    for _ in range(360):
        if any(p.poll() is not None for p in children):
            break
        if all(alive(p) for p in ports):
            return
        time.sleep(0.5)
    raise SystemExit(f"{name} did not start. Check .local/{name}.log")


def stop() -> None:
    for proc in reversed(children):
        if proc.poll() is not None:
            continue
        try:
            if proc.stdin:
                proc.stdin.close()
            elif WIN:
                proc.send_signal(signal.CTRL_BREAK_EVENT)
            else:
                os.killpg(proc.pid, signal.SIGINT)
            proc.wait(timeout=12)
        except (ProcessLookupError, OSError, subprocess.TimeoutExpired):
            if proc.poll() is None:
                if WIN:
                    subprocess.run(
                        ["taskkill", "/PID", str(proc.pid), "/T", "/F"],
                        stdout=subprocess.DEVNULL,
                        check=False,
                    )
                else:
                    os.killpg(proc.pid, signal.SIGTERM)

    children.clear()
    for serial, port in mappings:
        try:
            subprocess.run(
                [adb(), "-s", serial, "reverse", "--remove", f"tcp:{port}"],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=4,
                check=False,
            )
        except (OSError, subprocess.TimeoutExpired):
            pass
    mappings.clear()


def samples() -> None:
    folder = CACHE / "samples"
    folder.mkdir(exist_ok=True)
    for name in SAMPLES:
        dest = folder / f"{name}.jpg"
        if not dest.exists():
            urlretrieve("https://storage.googleapis.com/mediapipe-assets/" + dest.name, dest)


def start_stack(state: Path | None) -> None:
    command = [
        executable("node"),
        "--require",
        str(ROOT / "tool/finish.cjs"),
        str(FIREBASE),
        "emulators:start",
        "--only",
        "auth,firestore",
        "--project",
        "demo-snapjolt",
        "--non-interactive",
    ]
    if state is not None:
        if (state / "firebase-export-metadata.json").exists():
            command += ["--import", str(state)]
        command += ["--export-on-exit", str(state)]
    print("Starting local Firebase Auth and Firestore...", flush=True)
    launch(command, ROOT, "firebase")
    wait_ready(PORTS[:2], "firebase")
    launch(
        [
            str(PYTHON),
            "-m",
            "uvicorn",
            "arcade.api:app",
            "--host",
            "127.0.0.1",
            "--port",
            str(PORTS[2]),
            "--no-access-log",
        ],
        BACK,
        "server",
    )
    wait_ready(PORTS[2:], "server")
    with urlopen("http://127.0.0.1:18140/health", timeout=5) as response:
        health = json.load(response)
        if (
            health.get("service") != "snapjolt"
            or health.get("local") is not True
            or health.get("project") != "demo-snapjolt"
        ):
            raise SystemExit("Unexpected host. Stop other Lab servers and try again.")
    print("SnapJolt ready on 127.0.0.1:18140. Ctrl+C to stop.", flush=True)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    for option in ("android", "usb", "install", "web", "verify", "setup", "serve", "browser-test"):
        group.add_argument("--" + option, action="store_true")
    parser.add_argument("--device")
    parser.add_argument("--driver", help="Path to a matching chromedriver for --browser-test")
    parser.add_argument(
        "--no-open", action="store_true", help="Serve the web client without opening a browser"
    )
    args = parser.parse_args()
    os.chdir(ROOT)
    setup(args.setup)
    if args.setup:
        return
    if any(alive(port) for port in PORTS):
        raise SystemExit("Local ports are already in use. Close the previous SnapJolt host first.")
    serial = forward(args.device) if args.android or args.usb or args.install else None
    if args.verify or args.browser_test:
        samples()
    if args.web and not (ROOT / "build/web/main.dart.js").exists():
        flutter = executable("flutter.bat" if WIN else "flutter")
        subprocess.run(
            [
                flutter,
                "build",
                "web",
                "--release",
                "--dart-define=SNAPJOLT_LAB=true",
                "--no-web-resources-cdn",
            ],
            cwd=ROOT,
            check=True,
        )
    start_stack(None if args.verify or args.browser_test else CACHE / "state")
    if args.verify:
        raise SystemExit(
            subprocess.call(
                [str(PYTHON), "-m", "pytest", "-q", "tests"],
                cwd=BACK,
                env={**ENV, "SNAPJOLT_INTEGRATION": "1"},
            )
        )
    if args.android:
        flutter = executable("flutter.bat" if WIN else "flutter")
        subprocess.run([flutter, "pub", "get"], check=True)
        raise SystemExit(subprocess.call([flutter, "run", "-d", serial], cwd=ROOT))
    if args.install:
        install_lab(serial)
        print("Keep this window open and your USB cable connected as you play.", flush=True)
    elif args.usb:
        print("Open the installed SnapJolt Lab app. Keep the cable connected.", flush=True)
    if args.web:
        if alive(18440):
            raise SystemExit("Port 18440 is already in use.")
        launch(
            [str(PYTHON), "-m", "http.server", "18440", "--bind", "127.0.0.1"],
            ROOT / "build/web",
            "webhost",
        )
        wait_ready((18440,), "webhost")
        url = "http://127.0.0.1:18440/"
        print(url, flush=True)
        if not args.no_open:
            webbrowser.open(url)
    if args.browser_test:
        driver = str(Path(args.driver).resolve()) if args.driver else executable("chromedriver")
        if alive(18442):
            raise SystemExit("Port 18442 is already in use.")
        launch([driver, "--port=18442"], ROOT, "driver")
        wait_ready((18442,), "driver")
        subprocess.run(
            [str(PYTHON), "tool/site_test.py"],
            cwd=ROOT,
            check=True,
            env={**ENV, "SNAPJOLT_INTEGRATION": "1"},
        )
        # Supply the official MediaPipe fist sample to Chromium instead of a real webcam.
        fixture = CACHE / "test.mjpeg"
        fixture.write_bytes((CACHE / "samples/fist.jpg").read_bytes() * 30)
        flutter = executable("flutter.bat" if WIN else "flutter")
        raise SystemExit(
            subprocess.call(
                [
                    flutter,
                    "drive",
                    "-d",
                    "web-server",
                    "--driver-port=18442",
                    "--headless",
                    "--no-pub",
                    "--no-web-resources-cdn",
                    "--dart-define=SNAPJOLT_LAB=true",
                    "--dart-define=TEST_CAMERA=true",
                    "--driver=test_driver/integration_test.dart",
                    "--target=integration_test/live_test.dart",
                    "--web-browser-flag=--use-fake-device-for-media-stream",
                    "--web-browser-flag=--use-fake-ui-for-media-stream",
                    "--web-browser-flag=--disable-background-networking",
                    # Chrome bypasses the proxy for the loopback test stack only.
                    "--web-browser-flag=--proxy-server=http://127.0.0.1:1",
                    "--web-browser-flag=--host-resolver-rules=MAP *.gstatic.com ~NOTFOUND",
                    f"--web-browser-flag=--use-file-for-fake-video-capture={fixture}",
                ],
                cwd=ROOT,
                timeout=360,
            )
        )
    while all(p.poll() is None for p in children):
        time.sleep(1)
    raise SystemExit("A service stopped. Check .local/firebase.log and .local/server.log")


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print("Saving Lab state and stopping local services...")
    except (subprocess.CalledProcessError, URLError) as exc:
        raise SystemExit(str(exc)) from None
    finally:
        stop()
