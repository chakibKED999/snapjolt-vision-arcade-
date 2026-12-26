"""Package a portable source archive and a runnable Lab kit with an explicit allowlist."""

from __future__ import annotations

import argparse
from hashlib import sha256
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile, ZipInfo

from check_apk import inspect

ROOT = Path(__file__).resolve().parents[1]
DIST = ROOT / "dist"
KIT_APK = DIST / "SnapJolt-Lab.apk"
SOURCE = DIST / "SnapJolt-source.zip"
KIT = DIST / "SnapJolt-PlayKit.zip"
EXACT = """
.gitattributes .gitignore .metadata analysis_options.yaml firebase.json firestore.indexes.json
firestore.rules package.json package-lock.json pubspec.yaml pubspec.lock README.md THIRD_PARTY.md
ruff.toml Install-and-play.cmd Play-USB.cmd Play-Web.cmd Run-Flutter.cmd
android/.gitignore android/gradle.properties android/build.gradle.kts android/settings.gradle.kts
android/gradlew android/gradlew.bat android/gradle/wrapper/gradle-wrapper.properties
android/gradle/wrapper/gradle-wrapper.jar android/key.properties.example android/app/build.gradle.kts
backend/.dockerignore backend/.gcloudignore backend/Dockerfile backend/requirements.txt
backend/requirements-dev.txt backend/models/efficientdet_lite2.tflite backend/models/gesture_recognizer.task
web/index.html web/bolt.svg
""".split()
TYPES = {
    "lib": {".dart"}, "integration_test": {".dart"}, "test_driver": {".dart"},
    "test": {".dart"}, "tool": {".dart", ".py", ".cjs"},
    "android/app/src": {".kt", ".xml"},
    "backend/arcade": {".py", ".css", ".js"}, "backend/tests": {".py"},
    "assets": {".ttf", ".txt", ".png", ".wav"},
    "web/firebasejs": {".js", ".txt"}, "docs": {".md", ".png"},
}
EXCLUDE = {"camera.png", "french.png"}
SENSITIVE = {".local", ".venv", "node_modules", "__pycache__", ".pytest_cache", "local.properties",
             "key.properties", "google-services.json", ".env", "state", ".git", ".idea",
             "firebase-export-metadata.json", "generatedpluginregistrant.java"}
BANNED_EXTENSIONS = {".jks",".keystore",".pem",".pyc",".log",".pfx",".dat",".key",".sqlite",".lockb"}
STORED = {".png",".apk",".jar",".gz",".zip"}


def files(kit: bool) -> list[Path]:
    paths = {ROOT / f for f in EXACT}
    for name, allowed in TYPES.items():
        for file in (ROOT / name).rglob("*"):
            if file.suffix.lower() not in allowed or not file.is_file():
                continue
            if name == "docs" and file.name in EXCLUDE:
                continue
            paths.add(file)
    if kit:
        paths.add(KIT_APK)
        paths.update(x for x in (ROOT / "build/web").rglob("*") if x.is_file()
                     and x.name != ".last_build_id" and not x.name.endswith(".map"))
    return sorted(paths)


def safe_name(file: Path) -> str:
    if not file.is_file() or file.resolve() != file:
        raise SystemExit("Missing file or symbolic link: " + str(file))
    rel = file.relative_to(ROOT)
    if (SENSITIVE.intersection(x.lower() for x in rel.parts) or
            file.suffix.lower() in BANNED_EXTENSIONS or "adminsdk" in file.name.lower()):
        raise SystemExit("Unexpected file in package: " + str(rel))
    return "snapjolt/" + rel.as_posix()


def archive(dest: Path, kit: bool) -> None:
    sources = files(kit)
    with ZipFile(dest, mode="w", allowZip64=True) as bundle:
        for path in sources:
            entry = ZipInfo(safe_name(path), date_time=(2026, 12, 26, 12, 0, 0))
            entry.create_system = 3
            entry.external_attr = (0o100755 if path.name == "gradlew" else 0o100644) << 16
            entry.compress_type = ZIP_STORED if path.suffix in STORED else ZIP_DEFLATED
            data = path.read_bytes()
            if path.suffix.lower() in (".cmd", ".bat"):
                data = data.replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")
            bundle.writestr(entry, data)
    with ZipFile(dest) as z:
        if z.testzip() is not None or len(z.namelist()) != len(sources):
            raise SystemExit(f"Archive failed verification: {dest}")
        for expected in ["README.md","lib/main.dart","backend/arcade/api.py","tool/local.py",
                         "tool/package.py", "web/index.html","docs/PROJET_SEM.md",
                         "assets/mascots/duel.png","docs/showcase.png"]:
            z.getinfo("snapjolt/" + expected)
        if kit:
            for expected in ["dist/SnapJolt-Lab.apk", "build/web/main.dart.js",
                             "build/web/firebasejs/13.3.0/firebase-app.js",
                             "build/web/canvaskit/canvaskit.wasm"]:
                z.getinfo("snapjolt/" + expected)
            if sha256(z.read(safe_name(KIT_APK))).digest() != sha256(KIT_APK.read_bytes()).digest():
                raise SystemExit("APK mismatch")
        elif any(name.startswith(("snapjolt/dist/", "snapjolt/build/")) for name in z.namelist()):
            raise SystemExit("An artifact leaked into the source archive.")
    print(f"{dest.name} verified, {len(sources)} files, {dest.stat().st_size/1e6:.1f} MB")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-only", action="store_true")
    args = parser.parse_args()
    DIST.mkdir(exist_ok=True)
    archive(SOURCE, False)
    if args.source_only:
        return
    inspect(KIT_APK)
    archive(KIT, True)
    names = [KIT_APK, SOURCE, KIT]
    checksums = "".join(f"{sha256(p.read_bytes()).hexdigest()}  {p.name}\n" for p in names)
    (DIST / "SHA256SUMS.txt").write_text(checksums, encoding="ascii")
    print(checksums)


if __name__ == "__main__":
    main()
