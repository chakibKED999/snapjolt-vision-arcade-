"""Verify the public host and build a signed Play AAB using your Firebase Android config."""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
from pathlib import Path
from urllib.error import URLError
from urllib.parse import urlsplit
from urllib.request import urlopen

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = "dev.chakib.snapjolt"


def config(origin: str, services: dict) -> dict[str, str]:
    origin = origin.rstrip("/")
    url = urlsplit(origin)
    if (
        url.scheme != "https"
        or not url.hostname
        or url.username is not None
        or url.password is not None
        or url.path
        or url.query
        or url.fragment
        or url.hostname in ("localhost", "::1", "127.0.0.1")
        or url.hostname.endswith((".localhost", ".test", ".invalid"))
        or any(char.isspace() for char in origin)
    ):
        raise ValueError("Give the HTTPS origin of the deployed host, without a path.")
    project = services["project_info"]
    project_id = project["project_id"]
    number = str(project["project_number"])
    if (
        not re.fullmatch(r"[a-z][a-z0-9-]{4,28}[a-z0-9]", project_id)
        or project_id.startswith("demo-")
        or not number.isdigit()
    ):
        raise ValueError("Select your Firebase production project.")
    for client in services["client"]:
        info = client["client_info"]
        if info.get("android_client_info", {}).get("package_name") == PACKAGE:
            app_id = info["mobilesdk_app_id"]
            api_key = client["api_key"][0]["current_key"]
            if not app_id.startswith(f"1:{number}:android:") or not re.fullmatch(
                r"AIza[\w-]{30,45}", api_key
            ):
                raise ValueError("Invalid Android Firebase app ID or public key.")
            return {
                "FIREBASE_PROJECT_ID": project_id,
                "FIREBASE_APP_ID": app_id,
                "FIREBASE_API_KEY": api_key,
                "FIREBASE_SENDER_ID": number,
                "API_ORIGIN": origin,
                "SNAPJOLT_LAB": "false",
            }
    raise ValueError(f"Register Android app {PACKAGE} and download its google-services.json.")


def probe(settings: dict[str, str]) -> None:
    def check(path: str, expected: str) -> str:
        address = settings["API_ORIGIN"] + path
        with urlopen(address, timeout=40) as response:
            if (
                response.geturl() != address
                or response.status != 200
                or response.headers.get_content_type() != expected
            ):
                raise ValueError(f"Unexpected response at {path}.")
            return response.read(128_000).decode("utf-8")

    health = json.loads(check("/health", "application/json"))
    if (
        health.get("service") != "snapjolt"
        or health.get("ready") is not True
        or health.get("version") != 1
        or health.get("local") is not False
        or health.get("project") != settings["FIREBASE_PROJECT_ID"]
    ):
        raise ValueError("The host does not serve the expected project in production mode.")
    for lang in ("en", "fr"):
        privacy = check("/privacy?lang=" + lang, "text/html")
        deletion = check("/account/delete?lang=" + lang, "text/html")
        if (
            "/account/delete" not in privacy
            or "mailto:" not in privacy
            or "https://identitytoolkit.googleapis.com/" not in deletion
            or "127.0.0.1" in deletion
            or 'id="confirm"' not in deletion
        ):
            raise ValueError("Check the privacy and account deletion configuration.")
    check("/account/action.js", "application/javascript")
    check("/account/style.css", "text/css")


def validate_signing() -> None:
    keys = ROOT / "android/key.properties"
    if not keys.is_file():
        raise ValueError("Set up android/key.properties with your upload key per docs/RELEASE.md.")
    values = dict(
        line.strip().split("=", 1)
        for line in keys.read_text(encoding="utf-8-sig").splitlines()
        if line.strip() and not line.lstrip().startswith(("#", "!")) and "=" in line
    )
    for field in ("keyAlias", "storeFile", "keyPassword", "storePassword"):
        if not values.get(field) or "REPLACE_WITH" in values[field]:
            raise ValueError(f"Missing {field} in android/key.properties.")
    store = ROOT / "android" / values["storeFile"]
    if (
        store.name.lower() == "debug.keystore"
        or values["keyAlias"].lower() == "androiddebugkey"
        or not store.is_file()
    ):
        raise ValueError("Select a private upload keystore using a path with forward slashes.")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--api", required=True, help="Public HTTPS origin of the deployed FastAPI server"
    )
    parser.add_argument("--services", type=Path, default=ROOT / "android/app/google-services.json")
    parser.add_argument("--check", action="store_true", help="Verify the setup without building")
    args = parser.parse_args()
    try:
        values = config(args.api, json.loads(args.services.read_text(encoding="utf-8-sig")))
        validate_signing()
        probe(values)
    except (ValueError, KeyError, IndexError, TypeError, OSError, URLError) as error:
        raise SystemExit(f"Release checks failed. {error}") from None
    print(f"Verified {PACKAGE} against {values['FIREBASE_PROJECT_ID']}.")
    if args.check:
        return
    flutter = shutil.which("flutter.bat" if os.name == "nt" else "flutter")
    if not flutter:
        raise SystemExit("Install Flutter and add it to PATH.")
    defines = ROOT / ".local" / "release.local.json"
    defines.parent.mkdir(exist_ok=True)
    defines.write_text(json.dumps(values), encoding="utf-8")
    subprocess.run(
        [flutter, "build", "appbundle", "--release", f"--dart-define-from-file={defines}"],
        cwd=ROOT,
        check=True,
    )
    print("Signed production bundle: build/app/outputs/bundle/release/app-release.aab")
    print("Test it in the Play internal track before publishing.")


if __name__ == "__main__":
    main()
