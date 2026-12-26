# SnapJolt

A camera arcade for Android, built with Flutter, Firebase and two pretrained vision models running in Python. Play in English or French. The browser edition lets you demonstrate the same games with a webcam.

[Guide de démarrage en français](docs/DEMARRAGE.md) · [Projet SEM et soutenance](docs/PROJET_SEM.md) · [Tests](docs/VERIFY.md) · [Google Play setup](docs/RELEASE.md)

![Game selection, Snap Bingo and a Jolt Duel result rendered in Flutter with sample data](docs/showcase.png)

## Play on this PC

Open **`Play-Web.cmd`** from the extracted project folder. Wait for the browser to open at [127.0.0.1 on port 18440](http://127.0.0.1:18440/). Use a made-up address such as `player@example.test` and a unique test password. Choose **Create account**, then **Games**. The camera explanation appears when you start your first game.

Keep the terminal open while playing. Press **Ctrl+C once** and wait for the server to save and exit. An abruptly closed console may lose the most recent local changes.

The release APK in the Play Kit is **SnapJolt Lab**. It uses your PC for Firebase Authentication, Firestore and the two vision models. An APK installed on its own cannot reach these services. A public release connects to your live Firebase project and HTTPS server.

## Play on an Android phone

1. Extract the whole Play Kit. On a phone you control, enable USB debugging, plug in a data cable and authorize the PC.
2. Start **`Install-and-play.cmd`**. It installs or updates `dist/SnapJolt-Lab.apk`, opens the app and connects the local services over USB. Check the phone for an install prompt. No phone IP address or code changes are needed.
3. For later sessions, open **`Play-USB.cmd`** and launch **SnapJolt Lab**. Keep the cable connected. Use Ctrl+C in the terminal after playing. You can then disconnect and disable USB debugging.

Run just one launcher at a time. On a PC with multiple devices, use `python tool/local.py --install --device SERIAL`. To develop from source, choose `Run-Flutter.cmd` with a connected phone.

## What to play

| Game | How to win | Small advantage |
| --- | --- | --- |
| **Jolt Duel** | Win three of five rock, paper, scissors throws against Blitz. | Blitz rules out one move before you take your photo. Use the clue. |
| **Echo Pop** | Memorize Pip’s sequence and reproduce it one sign per photo. Clear all three levels. | Replay the signs when you need a reminder. Unclear frames cost a shot and spare your hearts. |
| **Snap Bingo** | Pick an Office, Lounge or Kitchen grid. Photograph objects to complete any line of three. | Look around before choosing a row. A center square opens four different lines. |

The daily challenge rotates at midnight UTC. Clear it once that day for 75 extra points. The profile tracks streaks, personal bests and eight badges. The top 50 and your own rank update from Firebase. Under **Game history** you can filter results and preview a score card that omits personal information and camera images.

## On a fresh computer

The local host was tested with 64-bit Python 3.13, Node.js 24 with npm, and JDK 21. These must be on PATH. The first setup downloads dependencies and the Firebase emulator runtime. The supplied Play Kit includes both model weights and a prebuilt browser client. Android requires the SDK platform tools with `adb`. For source builds, install Flutter 3.47.7 with Dart 3.13, Android SDK 37 and recent build tools.

```powershell
python tool/local.py --setup
python tool/local.py --web
```

If you only have the source ZIP, the first web launch uses Flutter to build the client. To regenerate the APK and web client from source, run `python tool/build_lab.py`. Rebuild after editing Flutter code. For faster development use `python tool/local.py --serve` in one terminal and `flutter run -d chrome` in a second.

## Where things live

| Directory | Purpose |
| --- | --- |
| `lib/core` | Session restoration, Firebase and HTTP adapters, preferences, notifications and audio |
| `lib/ui` | Dashboard, game library, profiles, rankings, history, localization and reusable components |
| `lib/play` | Camera lifecycle, rules, in-game UI, retry handling, result and score cards |
| `backend/arcade` | FastAPI, rules, model inference, transactions and public account pages |
| `backend/models` | Server-only Gesture Recognizer and EfficientDet-Lite2 weights, verified at startup |
| `tool`, `test`, `integration_test` | Launchers, verification, package builder and Flutter tests |
| `docs/screens`, `docs/store` | Example screenshots rendered from the widgets and localized Play artwork |

## Troubleshooting

- **Already in use** — close the first SnapJolt host with Ctrl+C. The local ports are 19139 for Auth, 18139 for Firestore, 18140 for FastAPI and 18440 for the web client.
- **No USB device** — check `adb devices`, the authorization prompt and cable. Reconnect and rerun the launcher after a disconnect.
- **No camera** — close other camera apps. Grant camera access to SnapJolt or the loopback browser site. Keep a single hand in good light, with the wrist and fingertips visible. For Bingo, choose an item on the current board and fill the frame with it.
- **Forgot a Lab password** — request a reset in the app and open the latest reset link from `.local/firebase.log` on this PC. The emulator writes the link locally. Live Firebase sends email.
- **Trouble after updating dependencies** — run `python tool/local.py --setup` and check `.local/firebase.log` and `.local/server.log`. Keep these logs and `.local/state` private.

## Before publishing

Use the [release guide](docs/RELEASE.md) and [store copy](docs/STORE_LISTING.md). An upload key, your public host, real Firebase configuration, publisher contact and physical Android tests are still required. Nothing here publishes a release. Review the [verification report](docs/VERIFY.md), [artwork notes](docs/ARTWORK.md) and [third-party notices](THIRD_PARTY.md) before distribution.
