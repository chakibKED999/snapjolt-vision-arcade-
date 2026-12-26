# SnapJolt

A real-time **camera arcade** for mobile and web built with **Flutter**, **FastAPI**, **MediaPipe**, and **Firebase**. Snap real-world hand gestures and everyday objects with your camera while a server-authoritative vision backend scores every round in memory without saving photos.

## Screenshots

### Gameplay & Arcade

| Home & Daily Challenge | Game Modes | Live Camera | Jolt Duel Verdict |
| :---: | :---: | :---: | :---: |
| <img src="docs/screens/home.png" width="190" alt="Home screen" /> | <img src="docs/screens/games.png" width="190" alt="Games selection screen" /> | <img src="docs/screens/camera.png" width="190" alt="Live camera viewfinder" /> | <img src="docs/screens/duel.png" width="190" alt="Jolt Duel round verdict" /> |

| Echo Pop (Memory) | Snap Bingo (Scavenger) | Results & Badges | Global Leaderboard |
| :---: | :---: | :---: | :---: |
| <img src="docs/screens/echo.png" width="190" alt="Echo Pop memory game" /> | <img src="docs/screens/bingo.png" width="190" alt="Snap Bingo 3x3 board" /> | <img src="docs/screens/results.png" width="190" alt="Round results and badges" /> | <img src="docs/screens/standings.png" width="190" alt="Global leaderboard" /> |

<details>
<summary>More screens (Rules, Profile, History, Settings, Auth & French UI)</summary>

| How to Play | Player Profile | Game History | Settings |
| :---: | :---: | :---: | :---: |
| <img src="docs/screens/instructions.png" width="190" alt="How to play screen" /> | <img src="docs/screens/profile.png" width="190" alt="Player profile and badges" /> | <img src="docs/screens/history.png" width="190" alt="Filterable game history" /> | <img src="docs/screens/settings.png" width="190" alt="App settings screen" /> |

| Sign In | Create Account | Bilingual UI (French) |
| :---: | :---: | :---: |
| <img src="docs/screens/login.png" width="190" alt="Sign in screen" /> | <img src="docs/screens/signup.png" width="190" alt="Create account screen" /> | <img src="docs/screens/french.png" width="190" alt="French localized home screen" /> |

</details>

## Game Modes

- **Jolt Duel** *(Blitz)* — Strategy Rock-Paper-Scissors duel against Blitz. Use each turn's elimination clue and throw Rock, Paper, or Scissors (`Closed_Fist`, `Open_Palm`, `Victory`) to win 3 of 5 rounds within 10 photos.
- **Echo Pop** *(Pip)* — Memory sequence challenge across 3 escalating levels. Memorize Pip's hand signs (`rock`, `paper`, `scissors`, `up`, `point`) and snap them back in order with 3 hearts and 15 photos.
- **Snap Bingo** *(Pico)* — 3×3 real-world object scavenger hunt across **Office**, **Lounge**, and **Kitchen** rooms. Snap objects around you to complete any row, column, or diagonal within 10 photos.

## Highlights

- **Server-authoritative vision scoring:** Camera JPEG frames are decoded in memory by FastAPI + MediaPipe (`gesture_recognizer.task` and `efficientdet_lite2.tflite`) and never persisted.
- **Progression & social competition:** Daily featured challenge (+75 bonus points), play streaks, 8 unlockable badges, personal bests, filterable run history, and a Top 50 global leaderboard with anonymous player nicknames.
- **Accessibility & bilingual support:** Full English and French UI (`English • Français`), optional 3-second shutter timer, game audio, haptics, and reduce-motion mode.

## Tech Stack

- **Client:** Flutter (Android & Web), `camera`, `firebase_core`, `firebase_auth`, `cloud_firestore`, `just_audio`, `flutter_localizations`
- **Backend:** Python, FastAPI, Uvicorn, MediaPipe Tasks (`GestureRecognizer` & `ObjectDetector`), Pillow, Pydantic
- **Platform:** Firebase Auth & Cloud Firestore (plus local Firebase Emulator Suite support)

## Quick Start (Local Lab Mode)

Run the one-command local stack (Firebase Auth/Firestore emulators + FastAPI vision backend):

- **Installed Android Lab APK over USB:** Run `Play-USB.cmd` (or `python tool\local.py --usb`), then open **SnapJolt Lab** on your phone.
- **Build & run on Android via Flutter:** Run `Run-Flutter.cmd` (or `python tool\local.py --android`).
- **Build & run in browser:** Run `Play-Web.cmd` (or `python tool\local.py --web`).
