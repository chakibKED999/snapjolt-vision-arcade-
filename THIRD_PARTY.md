# SnapJolt third-party notices

## Client resources

- **Bricolage Grotesque** by the Bricolage Grotesque Project Authors. [Upstream](https://github.com/ateliertriay/bricolage) · [SIL Open Font License](assets/fonts/BricolageGrotesque-OFL.txt).
- **Plus Jakarta Sans** by the Plus Jakarta Sans Project Authors. [Upstream](https://github.com/tokotype/PlusJakartaSans) · [SIL Open Font License](assets/fonts/PlusJakartaSans-OFL.txt).
- **Google Noto Emoji** color PNG pictograms. [Source assets](https://github.com/googlefonts/noto-emoji/tree/main/png/128) · [Apache 2.0 notice](assets/glyphs/LICENSE.txt). The bottle, remote and fork are drawn in Flutter.
- Flutter bundles the SDK and client package notices in its generated license registry. See **Profile → Settings → Open-source licenses**. Dart versions are locked in `pubspec.lock`.
- **Firebase JavaScript SDK 13.3.0**, Google LLC. The Lab website includes the official [App](https://www.gstatic.com/firebasejs/13.3.0/firebase-app.js), [Authentication](https://www.gstatic.com/firebasejs/13.3.0/firebase-auth.js) and [Firestore Pipelines](https://www.gstatic.com/firebasejs/13.3.0/firebase-firestore-pipelines.js) ES modules as downloaded, with the [Apache 2.0 and protobuf BSD notices](web/firebasejs/13.3.0/LICENSE.txt). An import map redirects their module requests to the local host. See the [official distribution guide](https://firebase.google.com/docs/web/alt-setup).
- The Android build uses the **Gradle wrapper**. See the [Gradle license](https://github.com/gradle/gradle/blob/master/LICENSE). Flutter and its transitive libraries have separate notices in the built application.

## Server resources

The backend loads both pretrained Google MediaPipe model artifacts from `backend/models`. No weights are embedded in the Android application. The server checks these SHA-256 digests at startup.

| Model | Official artifact | SHA-256 |
| --- | --- | --- |
| [MediaPipe Gesture Recognizer](https://developers.google.com/edge/mediapipe/solutions/vision/gesture_recognizer) | [Float16 v1](https://storage.googleapis.com/mediapipe-models/gesture_recognizer/gesture_recognizer/float16/1/gesture_recognizer.task) | `97952348cf6a6a4915c2ea1496b4b37ebabc50cbbf80571435643c455f2b0482` |
| [EfficientDet-Lite2](https://developers.google.com/edge/mediapipe/solutions/vision/object_detector) | [Float32 v1](https://storage.googleapis.com/mediapipe-models/object_detector/efficientdet_lite2/float32/1/efficientdet_lite2.tflite) | `ad2abbf2b4e10585e15176fd7b5ef03c28dda959ae26fc142549fdd1814db91d` |

Review [MediaPipe API terms and technical metrics](https://developers.google.com/edge/mediapipe/legal/tos) and the [MediaPipe software license](https://github.com/google-ai-edge/mediapipe/blob/master/LICENSE). Review the current terms applicable to the model artifacts for your public or commercial use, especially before redistributing model files in a separate public package. The Python package licenses and model artifact terms may differ. The app’s disclosure describes server-side inference and the SDK’s possible transmission of technical metrics.

The development host uses npm packages locked in `package-lock.json` and Python dependencies listed in `backend/requirements.txt` and `backend/requirements-dev.txt`. The Firebase CLI and emulator binaries run only during local development. Installation fetches these dependencies from their official registries.

## Test data and original work

`tool/local.py` downloads only the named MediaPipe examples under [Google’s MediaPipe assets bucket](https://storage.googleapis.com/mediapipe-assets/fist.jpg) when running vision tests. The samples, browser driver and camera test files stay under `.local`. They are excluded from both distributed archives and from the application.

See [artwork provenance](docs/ARTWORK.md) for the original mascots. The game-specific Dart interface, Python rules, launcher graphics and short sound cues were prepared for SnapJolt. No earlier project repository needs to be cloned or modified to run this project.
