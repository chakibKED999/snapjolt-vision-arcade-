"""Verify the debug-signed Lab artifact before handing it to testers."""

from __future__ import annotations

import argparse
import os
import re
import struct
import subprocess
from hashlib import sha256
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
APK = ROOT / "build/app/outputs/flutter-apk/app-release.apk"
LAB_ID = "dev.chakib.snapjolt.lab"


def build_tools() -> Path:
    home = os.getenv("ANDROID_HOME") or os.getenv("ANDROID_SDK_ROOT")
    path = Path(home) if home else Path.home() / "AppData/Local/Android/Sdk"
    installed = sorted(
        (p for p in (path / "build-tools").glob("*") if re.fullmatch(r"\d+\.\d+\.\d+", p.name)),
        key=lambda p: tuple(map(int, p.name.split("."))),
        reverse=True,
    )
    if not installed:
        raise SystemExit("Set ANDROID_HOME to an SDK with recent Android build tools.")
    return installed[0]


def inspect_native(lib: bytes) -> list[int]:
    """Read ELF64 PT_LOAD alignments as specified in the Android page size guide."""
    if lib[:6] != b"\x7fELF\x02\x01":
        raise ValueError("Expected a little-endian 64-bit shared library.")
    (offset,) = struct.unpack_from("<Q", lib, 32)
    stride, count = struct.unpack_from("<HH", lib, 54)
    loads = []
    for i in range(count):
        start = offset + i * stride
        if struct.unpack_from("<I", lib, start)[0] == 1:
            (alignment,) = struct.unpack_from("<Q", lib, start + 48)
            loads.append(alignment)
    return loads


def inspect(path: Path):
    tools = build_tools()

    def run(exe, *args):
        if os.name == "nt":
            exe += ".bat" if exe == "apksigner" else ".exe"
        return subprocess.check_output(
            [str(tools / exe), *args, str(path)], encoding="utf-8", errors="replace"
        )

    def require(check, reason):
        if not check:
            raise SystemExit(reason)

    signed = run("apksigner", "verify", "--verbose")
    require(
        "Verified using v2 scheme (APK Signature Scheme v2): true" in signed
        or re.search(r"Verified using v[23].*: true", signed),
        "No verified v2/v3 signature.",
    )
    run("zipalign", "-c", "-P", "16", "4")
    info = run("aapt", "dump", "badging")
    require(f"package: name='{LAB_ID}'" in info, "Expected a Lab APK.")
    require("application-label:'SnapJolt Lab'" in info, "Wrong application label.")
    require(
        "sdkVersion:'24'" in info and "targetSdkVersion:'36'" in info,
        "Recheck minSdk and targetSdk.",
    )
    permissions = set(re.findall(r"uses-permission[^:]*: name='([^']+)'", info))
    for needed in ("CAMERA", "INTERNET", "POST_NOTIFICATIONS"):
        require("android.permission." + needed in permissions, f"Missing {needed}")
    for forbidden in (
        "RECORD_AUDIO",
        "EXTERNAL_STORAGE",
        "READ_MEDIA_",
        "ACCESS_FINE_LOCATION",
        "ACCESS_COARSE_LOCATION",
        "AD_ID",
    ):
        require(not any(forbidden in x for x in permissions), f"Review permission {forbidden}")
    checked = 0
    with ZipFile(path) as apk:
        require(apk.testzip() is None, "Corrupted APK.")
        for name in apk.namelist():
            require(
                not name.endswith((".tflite", ".task", ".py", ".jks", ".keystore")),
                "Unexpected server or private file in the client.",
            )
            if name.startswith(("lib/arm64-v8a/", "lib/x86_64/")) and name.endswith(".so"):
                segments = inspect_native(apk.read(name))
                require(segments and min(segments) >= 16384, f"Review ELF alignment for {name}")
                checked += 1
        for abi in ["arm64-v8a", "armeabi-v7a", "x86_64"]:
            require(f"lib/{abi}/libapp.so" in apk.namelist(), f"Missing {abi}")
    require(checked >= 4, "No 64-bit app/engine pair.")
    print(
        "\n".join(
            line
            for line in info.splitlines()
            if line.startswith(
                (
                    "package:",
                    "sdkVersion:",
                    "targetSdkVersion:",
                    "application-label:",
                    "native-code:",
                )
            )
        )
    )
    print("Permissions:", ", ".join(sorted(permissions)))
    print(f"Signature, ZIP alignment and {checked} 64-bit ELF libraries verified for 16 KiB.")
    print("SHA-256:", sha256(path.read_bytes()).hexdigest())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path, nargs="?", default=APK)
    inspect(parser.parse_args().apk)
