# Continuous Fitness OS

Offline-first iOS & Android mobile application (Flutter + Riverpod + Drift SQLite) backed by a Python 3.12 FastAPI + SQLModel service.

## Repository Structure

```text
fitness-os-mobile/
├── .antigravityignore
├── .antigravity/rules.md
├── specs/
│   ├── 01_schema.md
│   ├── 02_formulas.md
│   ├── 03_validations.md
│   ├── 04_screens_ux.md
│   ├── 05_golden_tests.md
│   ├── 06_scripts_and_ui.md
│   └── openapi.json
├── seed_data/
│   ├── 02_seed_reference_data.json
│   └── 03_user_history_migration.json
├── backend/     # Python 3.12 + FastAPI + SQLModel + pytest
└── mobile/      # Flutter (Dart) + Riverpod + Drift (SQLite)
```

## 1. Backend Setup & Run (`backend/`)

```powershell
cd backend
.venv\Scripts\python.exe scripts\seed_db.py
.venv\Scripts\python.exe -m uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Run backend test suite:

```powershell
cd backend
.venv\Scripts\python.exe -m pytest -v
```

API docs are available at `http://localhost:8000/docs` and exported in `specs/openapi.json`.

## 2. Mobile Setup & Run (`mobile/`)

Requires Flutter SDK (`>=3.4.0` Dart SDK). Once Flutter is installed:

```bash
cd mobile
flutter create . --platforms=android,ios
flutter pub get
flutter analyze
flutter test
```

### Run on Android Emulator / APK

> Android emulator reaches host `localhost:8000` via `http://10.0.2.2:8000` (configured as the default API base URL).

```bash
cd mobile
flutter run -d android
flutter build apk --release
```

### Run on iOS Simulator / Codemagic Build

> iOS simulator reaches host `localhost:8000` via `http://127.0.0.1:8000` (editable under **More -> Edit Targets -> FastAPI Base URL**).

```bash
cd mobile
flutter run -d ios
flutter build ipa --no-codesign
```

### Wearable Sync Native Setup (Android & iOS)

- **Android (Health Connect):** Pre-configured with `minSdk >= 26`, `FlutterFragmentActivity`, and Health Connect `READ_*` permissions in `mobile/android/app/src/main/AndroidManifest.xml`. Works with Wear OS, Samsung Health (Galaxy Watch), Garmin Connect, Fitbit, and Zepp/Amazfit via Health Connect.
- **iOS (Apple HealthKit):** `NSHealthShareUsageDescription` and `NSHealthUpdateUsageDescription` are configured in `mobile/ios/Runner/Info.plist`. Before building an iOS release in Xcode:
  1. Open `mobile/ios/Runner.xcworkspace` in Xcode.
  2. Select the **Runner** target -> **Signing & Capabilities** -> click **+ Capability** -> add **HealthKit**.

### Live Web Watch Sync (Chrome: Fitbit PKCE & Strava OAuth 2.0)

Run Flutter Web on a fixed port matching your OAuth redirect URI (`http://localhost:53546`):

```bash
cd mobile
flutter run -d chrome --web-port=53546
# Optional build-time public Client IDs (or paste inside Connect Watch modal):
flutter run -d chrome --web-port=53546 --dart-define=FITBIT_CLIENT_ID=<id> --dart-define=STRAVA_CLIENT_ID=<id> --dart-define=STRAVA_PROXY_URL=<proxy_url>
```

- **Fitbit:** Register an OAuth 2.0 **Client / PKCE** app at [dev.fitbit.com](https://dev.fitbit.com/apps) with Callback URL `http://localhost:53546`.
- **Strava:** Register at [strava.com/settings/api](https://www.strava.com/settings/api) with Authorization Callback Domain `localhost`. Deploy a Token Exchange Proxy using [`docs/strava_proxy.md`](docs/strava_proxy.md) so your `client_secret` is never committed to git.
