# From SnapJolt Lab to Google Play

The supplied APK and locally tested AAB use the **Lab** identity. They are for emulators, a connected phone and internal development. Publishing requires the owner’s Firebase project, an HTTPS backend, a private upload key and Play Console access. No cloud resource, developer account, key or publication is created by the launchers.

| Setting | Lab | Play |
| --- | --- | --- |
| Android package | `dev.chakib.snapjolt.lab` | `dev.chakib.snapjolt` |
| Firebase | Local `demo-snapjolt` emulators | The project you register |
| Server | USB forwarding or browser loopback | Public HTTPS origin |
| Signature | Local Android debug key | Your private upload key |
| Cleartext HTTP | Enabled for local connections | Disabled in the Android release manifest |

The Play ID is a proposed identifier. Confirm availability and the app name in your developer account before the first upload. If you change it, update `applicationId` in `android/app/build.gradle.kts`, `PACKAGE` in `tool/release.py`, `LAB_ID` in `tool/check_apk.py` and the target package in `tool/local.py`. Keep the activity’s fully qualified Kotlin class consistent with the namespace. Re-register the app in Firebase and rebuild the clients.

## 1. Configure the production Firebase project

1. In the [Firebase console](https://console.firebase.google.com/), create or select a dedicated project. In Authentication enable **Email/Password**. Configure the account recovery e-mail, sender and authorized domains. Set a password policy compatible with the client’s eight-character minimum. Check sign-up, sign-in and recovery with addresses you control.
2. Create the default Cloud Firestore database in Native mode. Select a region that fits the players and your data handling obligations. Use a dedicated database to avoid overwriting rules used by another application.
3. Register the Android package `dev.chakib.snapjolt`. Download its **Android** `google-services.json` into `android/app/google-services.json`. This app initializes Firebase from explicit options. `tool/release.py` extracts the Android values and passes a local build configuration to Flutter. Never put a service account private key in this file or in the app.
4. Register a Firebase web app in the same project for the public deletion page. Set `SNAPJOLT_WEB_API_KEY` to that app’s public Firebase key. Review [Firebase key restrictions](https://firebase.google.com/docs/projects/api-keys). Restrict the web key to the required Google APIs and, where appropriate, the deployed site’s referrers. For the Android key, configure the application ID and the signing certificate fingerprint used on installed devices, including the Google Play app signing certificate. A local upload certificate can differ from the Play app signing certificate.
5. From the project root install the pinned tools. Log in using the Firebase CLI and confirm the selected project. The deployment below replaces that project’s Firestore rules and may change indexes. Review the proposed changes and use a staging project first.

```powershell
npm.cmd ci --ignore-scripts --no-fund --no-audit
npx.cmd firebase login
$project = 'YOUR_FIREBASE_PROJECT_ID'
npx.cmd firebase deploy --only firestore:rules,firestore:indexes --project $project
```

Verify the [TTL policy](https://firebase.google.com/docs/firestore/ttl) on `runs.purgeAt`. An unused run that was explicitly cancelled gets an expiry timestamp one day later. TTL deletion is asynchronous. Active runs and finished history do not carry this timestamp. The emulator may keep expired markers until the local account is deleted.

## 2. Run the Python service over HTTPS

The service needs an x86-64 Linux host compatible with the pinned MediaPipe wheel, a persistent Firestore database and credentials supplied by its runtime. `backend/Dockerfile` loads the models at build time as a check, runs under an unprivileged user and listens on `PORT`. One worker loads both models once. The server holds a lock during inference. Start with modest concurrency and load-test before increasing it.

| Production environment variable | Value |
| --- | --- |
| `SNAPJOLT_PROJECT` | Same Firebase project ID as the Android app |
| `SNAPJOLT_PUBLISHER` | Real publisher or developer name shown in the policy |
| `SNAPJOLT_SUPPORT_EMAIL` | Working support mailbox shown to players |
| `SNAPJOLT_WEB_API_KEY` | Public Firebase web app key for browser sign-in and password reset |

Leave `SNAPJOLT_LOCAL`, `FIRESTORE_EMULATOR_HOST` and `FIREBASE_AUTH_EMULATOR_HOST` unset. Production refuses demo projects and emulator hosts. Never expose the local emulator suite to a network.

For Cloud Run, use a dedicated runtime service account with [Firestore data access](https://docs.cloud.google.com/firestore/native/docs/security/iam) such as `roles/datastore.user` on the intended database. Grant only the [Firebase Auth permissions](https://firebase.google.com/docs/projects/iam/permissions) needed to get and delete users, including `firebaseauth.users.get` and `firebaseauth.users.delete`. Verify revoked-token checks and real account erasure in staging. Keep build and runtime permissions separate. Use [Application Default Credentials](https://cloud.google.com/docs/authentication/application-default-credentials) supplied by the service identity.

### Example deployment from the project root

Use a billing-enabled project only after reviewing pricing, quotas, access and region. This example uses [Cloud Run source deployment](https://cloud.google.com/run/docs/deploying-source-code), which uploads the allowlisted backend files for a remote container build. The `backend` directory is the entire build context. Replace every example value. Enable the appropriate Cloud Run, Cloud Build and Artifact Registry services and give the deployer the required access.

```powershell
$project = 'YOUR_FIREBASE_PROJECT_ID'
$region = 'YOUR_REGION'
$identity = "snapjolt-api@$project.iam.gserviceaccount.com"
$publicConfig = @(
    "SNAPJOLT_PROJECT=$project"
    "SNAPJOLT_PUBLISHER=YOUR_PUBLISHER"
    "SNAPJOLT_SUPPORT_EMAIL=YOUR_SUPPORT_EMAIL"
    "SNAPJOLT_WEB_API_KEY=YOUR_FIREBASE_WEB_KEY"
) -join ','
gcloud run deploy snapjolt-api --project $project --source backend --region $region --service-account $identity --allow-unauthenticated --cpu 2 --memory 2Gi --concurrency 4 --min-instances 0 --max-instances 3 --timeout 60 --set-env-vars $publicConfig
```

An unauthenticated Cloud Run ingress permits browsers to open the public privacy and deletion pages. Game and account endpoints still verify Firebase bearer tokens. Do not include commas in example environment values when using the comma-separated command. Use a reviewed environment file for complex strings.

Use the resulting origin without a trailing path, for example `https://play.your-domain.example`. The Android client calls the API directly. A separately hosted public Flutter website would need its own Firebase web configuration and a narrow production CORS allowlist. The bundled Flutter web app is a local demonstration client. The privacy and account management pages are served by FastAPI itself.

Before launch, set billing alerts and abuse limits, review provider request logging and backups, and load-test latencies including cold starts. Per-user limits in the service are per worker. For a public competition, assess distributed throttling, app attestation and replay protection. A camera classifier alone cannot prove liveness or exclude photos of other images.

## 3. Keep account and privacy pages reachable

Use the final public HTTPS addresses in the Play listing.

| Path | What to check |
| --- | --- |
| `/health` | The expected project, `ready=true` and `local=false` |
| `/privacy` and `/privacy?lang=fr` | Correct publisher, support, actual processing, retention, language links and erasure link |
| `/account/delete` and `/account/delete?lang=fr` | Works without installing the app. Test a real staging reset and deletion using a disposable user |

The public deletion page sends the password directly to Firebase Authentication. It sends only the resulting ID token to the SnapJolt API. The app reauthenticates before deletion. The server requires an authentication time within five minutes, removes the score row, history and runs, deletes the Firebase Auth account, then removes its private record. Review and retry interrupted requests. Document an operator support process for partial failures or inaccessible accounts.

Review [Google Play account deletion](https://support.google.com/googleplay/android-developer/answer/13327111?hl=en), [Firebase’s disclosure guidance](https://firebase.google.com/docs/android/play-data-disclosure) and [MediaPipe’s terms](https://developers.google.com/edge/mediapipe/legal/tos). Customize `backend/arcade/policy.py` to match actual hosting locations, logs, processors, contact and retention periods before publishing. Review the audience, local consent requirements, Data safety declarations, content rating and access instructions for reviewers. Include names, e-mail, identifiers, score data and camera uploads in the assessment. A photo is transmitted to the server for transient analysis. The fact that the app does not archive photos does not make the processing local to the phone. MediaPipe can send technical metrics from the backend.

## 4. Sign a production bundle privately

Follow [Flutter’s Android release instructions](https://docs.flutter.dev/deployment/android). Create an upload key only if you do not already own one for this package. Protect it with strong credentials and keep a secure backup outside the project. Example for a new key on Windows, with the values entered at the prompts, follows.

```powershell
keytool -genkeypair -v -keystore "$HOME/snapjolt-upload.jks" -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Copy `android/key.properties.example` to `android/key.properties` if that target does not already exist. Supply the absolute private key path using forward slashes, the alias and both passwords. Keep these files private. The project ignores them and the package builder never includes them.

```powershell
flutter pub get
flutter analyze
flutter test
python tool/local.py --verify
$origin = 'https://YOUR_DEPLOYED_HOST'
python tool/release.py --api $origin --check
python tool/release.py --api $origin
```

The release tool checks the package ID, project, upload key settings, public health response and both languages of the account pages. It writes only public client parameters to `.local/release.local.json`. It builds `build/app/outputs/bundle/release/app-release.aab` with Lab mode disabled. It never uploads the result. The Lab bundle test uses that same build output path, so retain each approved store build separately. Increase the build number in `pubspec.yaml` for each Play update.

## 5. Verify the signed build

Use the Play internal test track and check real devices before wider rollout. Include a small device, an Android 13+ notification permission flow and a [16 KB page-size environment](https://developer.android.com/guide/practices/page-sizes). Check the [current target API requirement](https://developer.android.com/google/play/requirements/target-sdk) at the time of submission. The project currently targets API 36 and compiles against API 37. Test the real HTTPS host over mobile data without the PC or USB. Confirm signup, recovery, camera denial and regrant, all three games, interruptions, badges, notifications, private score sharing, account deletion and ranking updates between users.

The [store listing draft](STORE_LISTING.md) and [test matrix](VERIFY.md) are starting points for that final review.
