"""Rebuild local artifacts with the isolated Lab identity and loopback services."""

import argparse
import os
import shutil
import subprocess
from pathlib import Path

from check_apk import APK, inspect

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bundle", action="store_true", help="Exercise the AAB pipeline in Lab mode")
    args = parser.parse_args()
    flutter = shutil.which("flutter.bat" if os.name == "nt" else "flutter")
    if not flutter:
        raise SystemExit("Add the Flutter SDK to PATH.")
    for kind in ("apk", "web", "appbundle"):
        if kind == "appbundle" and not args.bundle:
            continue
        print(f"Building local {kind}...", flush=True)
        # Keep dependency generation enabled. Release registrants must exclude
        # integration_test even if the preceding command was a debug test run.
        cmd = [flutter, "build", kind, "--release", "--dart-define=SNAPJOLT_LAB=true"]
        if kind == "web":
            cmd.append("--no-web-resources-cdn")
        subprocess.run(cmd, cwd=ROOT, check=True)
        if kind == "apk":
            inspect(APK)
            dist = ROOT / "dist"
            dist.mkdir(exist_ok=True)
            shutil.copyfile(APK, dist / "SnapJolt-Lab.apk")
        if kind == "web":
            built = ROOT / "build/web"
            for module in (ROOT / "web/firebasejs/13.3.0").iterdir():
                if module.read_bytes() != (built/"firebasejs/13.3.0"/module.name).read_bytes():
                    raise SystemExit(f"Invalid local Firebase module: {module.name}")
    print("Verified Lab artifacts. These use a test identity and must stay out of Google Play.")


if __name__ == "__main__":
    main()
